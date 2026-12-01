import SwiftUI
import FavWidgetsCore

/// One build on the store's wall: the photo, the build log, where it rides
/// (when the rider shows that), the store's shop, and Report / Block / Hide.
struct RiderBuildView: View {
    let context: WidgetContext
    let payload: StoreWidgetPayload
    @ObservedObject var garage: RiderGarageStore
    @State var build: RiderBuild
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReport = false
    @State private var confirmBlock = false
    @State private var confirmHide = false

    private var theme: WidgetTheme { context.theme }
    private var storeName: String { payload.store.title }
    private var title: String { RiderGarageCopy.title(nickname: build.nickname, year: build.year, make: build.make, model: build.model) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    WidgetUI.thumbnail(url: build.photoUrl.flatMap(URL.init(string:)), width: 360, height: 220, cornerRadius: 14,
                                       background: context.accent.opacity(0.15), fallbackSymbol: build.kind.symbolName,
                                       fallbackColor: context.accent, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.system(size: 24, weight: .bold)).foregroundStyle(theme.label)
                        if let sub = RiderGarageCopy.subtitle(nickname: build.nickname, year: build.year, make: build.make, model: build.model) {
                            Text(sub).font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                        }
                        Button {
                            if !build.isMine { context.host.openProfile(userId: build.authorId) }
                        } label: {
                            Text(build.isMine ? "Your build" : "Built by \(build.authorName)")
                                .font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
                        }
                        .buttonStyle(.plain)
                        Text(RiderGarageCopy.stats(mods: build.modCount, rides: build.rideCount))
                            .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                    }
                    StoreSectionCard(title: "Build log", theme: theme) {
                        if build.mods.isEmpty {
                            Text("Nothing logged yet.").font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                        }
                        ForEach(build.mods) { mod in
                            HStack(spacing: 10) {
                                if let url = mod.photoUrl.flatMap(URL.init(string:)) {
                                    WidgetUI.thumbnail(url: url, width: 44, height: 44, cornerRadius: 8, background: theme.tertiaryBackground, contentMode: .fill)
                                } else {
                                    Image(systemName: "wrench.adjustable.fill").font(.system(size: 16)).foregroundStyle(context.accent)
                                        .frame(width: 44, height: 44)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(context.accent.opacity(0.12)))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mod.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                                    Text(RiderGarageCopy.display(mod.date, calendar: context.calendar))
                                        .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                                }
                                Spacer()
                                if mod.boughtHere {
                                    Text("From \(storeName)").font(.system(size: 11, weight: .semibold))
                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(Capsule().fill(context.accent.opacity(0.14)))
                                        .foregroundStyle(context.accent)
                                }
                            }
                        }
                    }
                    if !build.rides.isEmpty {
                        StoreSectionCard(title: "Where it rides", theme: theme) {
                            ForEach(build.rides, id: \.self) { ride in
                                HStack {
                                    Image(systemName: "flag.checkered").foregroundStyle(context.accent)
                                    Text(ride.placeName).font(.system(size: 15)).foregroundStyle(theme.label)
                                    Spacer()
                                    Text(RiderGarageCopy.display(ride.date, calendar: context.calendar))
                                        .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                                }
                            }
                        }
                    }
                    shop
                }
                .padding(16)
            }
            .background(theme.background.ignoresSafeArea())
            .widgetInlineNavigationTitle("Rider build")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { menu }
            }
        }
        .task {
            // The wall sends the first few mods; the page shows them all
            if let full = try? await garage.build(build.id) { build = full }
        }
        .confirmationDialog("Report this build?", isPresented: $confirmReport, titleVisibility: .visible) {
            ForEach(["Inappropriate photo", "Spam or selling", "Offensive", "Something else"], id: \.self) { reason in
                Button(reason) { report(reason) }
            }
        } message: {
            Text("FavCircles reviews every report.")
        }
        .confirmationDialog("Block \(build.authorName)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) { block() }
        } message: {
            Text("You won't see each other's builds, posts or profiles anywhere in FavCircles.")
        }
        .confirmationDialog("Take this build off \(storeName)'s wall?", isPresented: $confirmHide, titleVisibility: .visible) {
            Button("Hide from our wall", role: .destructive) { hide() }
        } message: {
            Text("It stays in the rider's garage. It won't come back to your wall.")
        }
    }

    /// The store's shop: where the "From KnightATV" parts came from.
    @ViewBuilder private var shop: some View {
        if payload.sections.shop, let first = payload.shop.first, let url = URL(string: first.url) {
            VStack(alignment: .leading, spacing: 8) {
                Text(RiderGarageCopy.boughtHere(build.boughtHereCount, store: storeName) ?? "Want a build like this?")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                WidgetUI.primaryButton("Shop \(storeName)", color: context.accent) {
                    context.track("garage_build_shop_tapped")
                    context.host.openURL(url)
                }
            }
        }
    }

    private var menu: some View {
        Menu {
            Button { shareOut() } label: { Label("Share", systemImage: "square.and.arrow.up") }
            if payload.me.isTeam {
                Button(role: .destructive) { confirmHide = true } label: { Label("Hide from our wall", systemImage: "eye.slash") }
            }
            if !build.isMine {
                Button(role: .destructive) { confirmReport = true } label: { Label("Report", systemImage: "flag") }
                Button(role: .destructive) { confirmBlock = true } label: { Label("Block \(build.authorName)", systemImage: "hand.raised") }
            }
        } label: { Image(systemName: "ellipsis.circle") }
    }

    private func shareOut() {
        Task { @MainActor in
            let image = await DogShareImages.jpeg(build.photoUrl.flatMap(URL.init(string:)))
            let content = RiderBuildShare.content(
                title: title,
                specs: RiderGarageCopy.subtitle(nickname: build.nickname, year: build.year, make: build.make, model: build.model),
                mods: build.mods.map(\.title), modCount: build.modCount, rideCount: build.rideCount,
                storeName: storeName, installURL: payload.installURL, image: image)
            context.host.share(WidgetShareKit.items(descriptor: context.descriptor, content: content))
        }
    }

    private func run(_ failTitle: String, _ op: @escaping () async throws -> Void, done: String? = nil) {
        Task { @MainActor in
            do {
                try await op()
                if let done { context.host.presentAlert(WidgetAlert(title: done, message: "")) }
                dismiss()
            } catch {
                context.host.presentAlert(WidgetAlert(title: failTitle, message: RiderGarageErrors.message(error)))
            }
        }
    }

    private func report(_ reason: String) {
        run("Couldn't report", { try await garage.report(buildId: build.id, reason: reason) }, done: "Thanks, we'll take a look")
    }

    private func block() {
        run("Couldn't block", { try await garage.block(authorId: build.authorId) })
    }

    private func hide() {
        run("Couldn't hide it", { try await garage.hide(buildId: build.id) })
    }
}
