import SwiftUI
import FavWidgetsCore

/// Feed: what the person's network rated lately, inside the widget only
/// (never the home feed). Until anyone has rated, it shows what's on tap.
struct BrewsFeedView: View {
    let context: WidgetContext
    @ObservedObject var feed: BrewsFeedStore
    @ObservedObject var store: BrewsStore
    let open: (BrewsSheet) -> Void
    let rate: () -> Void

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 14) {
            if feed.ratings.isEmpty {
                if feed.isLoading && !feed.hasLoaded {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
                } else {
                    emptyState
                }
            } else {
                ForEach(feed.ratings) { row in
                    BrewRatingCard(context: context, row: row, onCheer: { toggleCheer(row) }) {
                        open(.rating(row))
                    }
                }
                if feed.hasMore {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .task { await feed.more(context: context) }
                }
            }
            if let error = feed.loadError, feed.ratings.isEmpty {
                Text(error).font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
            }
        }
        .task { await feed.loadIfNeeded(context: context) }
    }

    /// Never a bare page: an invite to rate, then what's pouring now.
    private var emptyState: some View {
        let theme = context.theme
        let taps = store.allTaps.filter(\.local).prefix(8)
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("🍻 Your beer feed").font(.system(size: 20, weight: .bold)).foregroundStyle(theme.label)
                Text("When you and your friends rate beers, they show up here. Cheer each other on and see what to try next.")
                    .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                WidgetUI.primaryButton("Rate your first beer", color: context.accent) { rate() }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(context.accent.opacity(0.1)))
            if !taps.isEmpty {
                WidgetUI.header("Pouring now: local picks", theme: theme)
                ForEach(Array(taps)) { tap in
                    Button { open(.beer(id: tap.beerId, name: tap.name, tap: tap)) } label: { BrewTapRow(context: context, tap: tap) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func toggleCheer(_ row: BrewRatingRow) {
        guard !row.isMine else { return }
        context.host.haptic(.light)
        var optimistic = row
        optimistic.cheered.toggle()
        optimistic.cheersCount += optimistic.cheered ? 1 : -1
        feed.replace(optimistic)
        Task { @MainActor in
            if let result = try? await BrewsAPI.cheer(context: context, ratingId: row.ratingId, on: optimistic.cheered) {
                var settled = optimistic
                settled.cheered = result.cheered
                settled.cheersCount = result.cheersCount
                feed.replace(settled)
            } else {
                feed.replace(row)
            }
        }
    }
}

/// One rating in a list.
struct BrewRatingCard: View {
    let context: WidgetContext
    let row: BrewRatingRow
    var showBeer = true
    let onCheer: () -> Void
    let onOpen: () -> Void

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                BrewAvatar(url: row.avatarUrl, name: row.userName, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.isMine ? "You" : row.userName).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                    Text([BrewTime.ago(row.createdAt), row.place.map { "at \($0.name)" }].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                }
                Spacer(minLength: 0)
                ScoreBadge(score: row.score)
            }
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 8) {
                    if showBeer {
                        HStack(spacing: 10) {
                            BrewGlass(style: row.beer.styleInfo, size: 40)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.beer.name).font(.system(size: 16, weight: .bold)).foregroundStyle(theme.label)
                                Text([row.beer.brewery, row.beer.styleInfo?.name ?? row.beer.style, BrewText.abv(row.beer.abv)].compactMap { $0 }.joined(separator: " · "))
                                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    if let notes = row.notes {
                        Text(notes).font(.system(size: 15)).foregroundStyle(theme.label).lineLimit(4).multilineTextAlignment(.leading)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 18) {
                Button(action: onCheer) {
                    Label(row.cheersCount > 0 ? "\(row.cheersCount)" : "Cheers", systemImage: row.cheered ? "hands.clap.fill" : "hands.clap")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(row.cheered ? context.accent : theme.secondaryLabel)
                }
                .buttonStyle(.plain)
                .disabled(row.isMine)
                .accessibilityLabel(row.cheered ? "Cheered, \(row.cheersCount)" : "Cheers, \(row.cheersCount)")
                Button(action: onOpen) {
                    Label(row.commentsCount > 0 ? "\(row.commentsCount)" : "Comment", systemImage: "bubble.left")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
    }
}

struct ScoreBadge: View {
    let score: Int
    var body: some View {
        let band = BeerScore.band(score)
        VStack(spacing: 0) {
            Text("\(score)").font(.system(size: 18, weight: .heavy, design: .rounded))
            Text(band.label).font(.system(size: 9, weight: .bold))
        }
        .foregroundStyle(.white)
        .frame(width: 54, height: 42)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: band.colorHex)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Score \(score), \(band.label)")
    }
}

struct BrewAvatar: View {
    let url: String?
    let name: String
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            Circle().fill(Color.gray.opacity(0.25))
            if let url, let u = URL(string: url) {
                AsyncImage(url: u) { image in image.resizable().scaledToFill() } placeholder: { initials }
            } else {
                initials
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var initials: some View {
        Text(String(name.prefix(1)).uppercased()).font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.secondary)
    }
}

/// One rating, its comments, cheers, report and delete.
struct BrewsRatingView: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    let journal: BrewsJournal
    @State var row: BrewRatingRow
    var onChange: (BrewRatingRow) -> Void = { _ in }

    @State private var comments: [BrewComment] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var rateThis: BrewBeer?

    var body: some View {
        let theme = context.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BrewRatingCard(context: context, row: row, onCheer: cheer) {}
                if let aspects = detail { aspects }
                NavigationLink {
                    BrewsBeerView(context: context, state: state, journal: journal, beerId: row.beer.id, fallbackName: row.beer.name)
                } label: {
                    Label("About \(row.beer.name)", systemImage: "info.circle")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(context.accent)
                }
                if !row.isMine {
                    Button {
                        rateThis = BrewBeer(id: row.beer.id, name: row.beer.name, brewery: row.beer.brewery, style: row.beer.style, category: row.beer.category, abv: row.beer.abv)
                    } label: {
                        Label("I've had this: rate it", systemImage: "star.bubble")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(context.accent)
                    }
                    .buttonStyle(.plain)
                }
                WidgetUI.header("Comments", theme: theme)
                ForEach(comments) { comment in commentRow(comment) }
                if comments.isEmpty {
                    Text("No comments yet.").font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
                }
                HStack(spacing: 8) {
                    TextField("Add a comment", text: $draft, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
                        .foregroundStyle(theme.label)
                    Button(action: send) {
                        Image(systemName: "paperplane.fill").font(.system(size: 18)).foregroundStyle(context.accent)
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending)
                    .accessibilityLabel("Send comment")
                }
            }
            .padding(16)
        }
        .background(theme.background)
        .widgetInlineNavigationTitle(row.beer.name)
        .toolbar {
            if !row.isMine {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(role: .destructive) { report(ratingId: row.ratingId, commentId: nil) } label: { Label("Report", systemImage: "flag") }
                    } label: { Image(systemName: "ellipsis.circle") }
                        .accessibilityLabel("More")
                }
            }
        }
        .task {
            comments = (try? await BrewsAPI.comments(context: context, ratingId: row.ratingId)) ?? []
            if let fresh = try? await BrewsAPI.rating(context: context, id: row.ratingId) { row = fresh; onChange(fresh) }
        }
        .sheet(item: $rateThis) { beer in
            BrewsAddSheet(context: context, state: state, journal: journal, prefill: beer)
        }
    }

    private var detail: AnyView? {
        let a = row.aspects
        guard !a.isQuick else { return nil }
        let parts: [(String, Double?)] = [("Look", a.look), ("Aroma", a.aroma), ("Taste", a.taste), ("Feel", a.feel), ("Overall", a.overall)]
        return AnyView(HStack(spacing: 0) {
            ForEach(parts, id: \.0) { label, value in
                if let value {
                    VStack(spacing: 2) {
                        Text(BeerStyle.fmt(value)).font(.system(size: 17, weight: .bold)).foregroundStyle(context.theme.label)
                        Text(label).font(.system(size: 12)).foregroundStyle(context.theme.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        })
    }

    private func commentRow(_ comment: BrewComment) -> some View {
        let theme = context.theme
        return HStack(alignment: .top, spacing: 10) {
            BrewAvatar(url: comment.avatarUrl, name: comment.userName, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(comment.userName).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.label)
                    Text(BrewTime.ago(comment.createdAt)).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
                Text(comment.text).font(.system(size: 15)).foregroundStyle(theme.label)
            }
            Spacer(minLength: 0)
            Menu {
                if comment.canDelete {
                    Button(role: .destructive) { delete(comment) } label: { Label("Delete", systemImage: "trash") }
                }
                if comment.userId != context.host.currentUserId {
                    Button(role: .destructive) { report(ratingId: nil, commentId: comment.commentId) } label: { Label("Report", systemImage: "flag") }
                }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(theme.secondaryLabel).frame(width: 28, height: 28)
            }
            .accessibilityLabel("Comment options")
        }
    }

    private func cheer() {
        guard !row.isMine else { return }
        let on = !row.cheered
        context.host.haptic(.light)
        row.cheered = on
        row.cheersCount += on ? 1 : -1
        Task { @MainActor in
            if let result = try? await BrewsAPI.cheer(context: context, ratingId: row.ratingId, on: on) {
                row.cheered = result.cheered
                row.cheersCount = result.cheersCount
            }
            onChange(row)
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        sending = true
        Task { @MainActor in
            defer { sending = false }
            do {
                try await BrewsAPI.addComment(context: context, ratingId: row.ratingId, text: text)
                draft = ""
                comments = (try? await BrewsAPI.comments(context: context, ratingId: row.ratingId)) ?? comments
                row.commentsCount = comments.count
                onChange(row)
                context.track("brews_commented")
            } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't post that", message: WidgetErrorText.message(for: error) ?? "Try again."))
            }
        }
    }

    private func delete(_ comment: BrewComment) {
        Task { @MainActor in
            try? await BrewsAPI.deleteComment(context: context, commentId: comment.commentId)
            comments.removeAll { $0.commentId == comment.commentId }
            row.commentsCount = comments.count
            onChange(row)
        }
    }

    private func report(ratingId: String?, commentId: String?) {
        Task { @MainActor in
            try? await BrewsAPI.report(context: context, ratingId: ratingId, commentId: commentId, reason: "inappropriate")
            context.host.presentAlert(WidgetAlert(title: "Thanks for telling us", message: "We'll take a look."))
        }
    }
}
