import SwiftUI
import FavWidgetsCore

struct BrewsFullView: View {
    enum Tab: String, CaseIterable { case discover = "Discover", feed = "Feed", mine = "My Beers", learn = "Learn" }

    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    @ObservedObject var store: BrewsStore
    @State private var tab: Tab = .discover
    @State private var sheet: BrewsSheet?

    /// Shared per context, like the other stores.
    private var journal: BrewsJournal { BrewsJournal.shared(context) }
    private var feed: BrewsFeedStore { BrewsFeedStore.shared(context) }

    var body: some View {
        let theme = context.theme
        Group {
            if state.model.ageConfirmed {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Picker("Section", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        switch tab {
                        case .discover:
                            BrewsDiscoverView(context: context, state: state, store: store, open: { sheet = $0 })
                        case .feed:
                            BrewsFeedView(context: context, feed: feed, store: store, open: { sheet = $0 }, rate: { sheet = .rate(nil) })
                        case .mine:
                            BrewsMyBeersView(context: context, state: state, journal: journal, store: store,
                                             open: { sheet = $0 }, rate: { sheet = .rate(nil) }, edit: { sheet = .edit($0) })
                        case .learn:
                            BrewsLearnView(context: context, open: { sheet = $0 })
                        }
                    }
                    .padding(16)
                }
                .refreshable {
                    switch tab {
                    case .feed: await feed.reload(context: context)
                    case .mine: await journal.sync(settings: state)
                    default: await store.load(context: context)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button { sheet = .rate(nil) } label: { Image(systemName: "plus.circle.fill") }
                            .accessibilityLabel("Rate a beer")
                    }
                }
            } else {
                ageGate
            }
        }
        .background(theme.background)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .rate(let beer):
                BrewsAddSheet(context: context, state: state, journal: journal, prefill: beer)
            case .edit(let entry):
                BrewsAddSheet(context: context, state: state, journal: journal, editing: entry)
            default:
                BrewsSheetHost(context: context, state: state, journal: journal, feed: feed, sheet: sheet)
            }
        }
        .onChange(of: sheet == nil) { closed in
            // A new or edited rating shows in the feed next time it's opened
            if closed { Task { await feed.reload(context: context) } }
        }
        .task {
            await state.loadIfNeeded()
            await store.loadIfNeeded(context: context)
            await journal.load()
            state.pickBeerOfTheDay(context: context, store: store, liked: BrewStats.likedStyleIds(journal.entries))
            await openLaunchTarget()
            await journal.sync(settings: state)
        }
    }

    /// A cheer or comment push: straight onto that rating.
    private func openLaunchTarget() async {
        guard let id = context.launchBrewsRatingId else { return }
        context.launchBrewsRatingId = nil
        if !state.model.ageConfirmed { return }
        guard let row = try? await BrewsAPI.rating(context: context, id: id) else { return }
        tab = .feed
        await context.presentLaunched { sheet = .rating(row) }
    }

    /// Asked once, before anything about beer is shown.
    private var ageGate: some View {
        let theme = context.theme
        return VStack(spacing: 16) {
            Spacer()
            Text("🍺").font(.system(size: 64))
            Text("Brew Journal")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(theme.label)
            Text("What's on tap near you, what your friends are drinking, and a guide to every beer style. This part of FavCircles is about beer, so it's for people of legal drinking age.")
                .font(.system(size: 16))
                .foregroundStyle(theme.secondaryLabel)
                .multilineTextAlignment(.center)
            WidgetUI.primaryButton("I'm of legal drinking age", color: context.accent) {
                context.track("brews_age_confirmed")
                context.host.haptic(.success)
                state.update { $0.ageConfirmed = true }
                Task { await openLaunchTarget() }
            }
            Text("Please drink responsibly.")
                .font(.system(size: 13))
                .foregroundStyle(theme.secondaryLabel)
            Spacer()
        }
        .padding(24)
    }
}

/// What the main screen opens. The full view sits in the app's UIKit
/// navigation (no SwiftUI stack), so deeper pages open in a sheet that
/// carries its own stack; links inside it (beer → style → similar) push there.
enum BrewsSheet: Identifiable {
    case beer(id: String, name: String, tap: BrewTap?)
    case style(BeerStyle)
    case beer101(Beer101View.Section)
    case rating(BrewRatingRow)
    case rate(BrewBeer?)
    case edit(BrewEntry)

    var id: String {
        switch self {
        case .beer(let id, _, _): return "beer-\(id)"
        case .style(let style): return "style-\(style.id)"
        case .beer101(let section): return "101-\(section)"
        case .rating(let row): return "rating-\(row.ratingId)"
        case .rate(let beer): return "rate-\(beer?.id ?? "new")"
        case .edit(let entry): return "edit-\(entry.id)"
        }
    }
}

struct BrewsSheetHost: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    let journal: BrewsJournal
    let feed: BrewsFeedStore
    let sheet: BrewsSheet
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch sheet {
                case .beer(let id, let name, let tap):
                    BrewsBeerView(context: context, state: state, journal: journal, beerId: id, fallbackName: name, tap: tap)
                case .style(let style): BrewsStyleView(context: context, style: style)
                case .beer101(let section): Beer101View(context: context, section: section)
                case .rating(let row):
                    BrewsRatingView(context: context, state: state, journal: journal, row: row) { feed.replace($0) }
                case .rate, .edit: EmptyView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

/// A glass tinted for the beer's style: our stand-in for a label photo.
struct BrewGlass: View {
    let style: BeerStyle?
    var size: CGFloat = 44

    var body: some View {
        let tint = Color(hex: style?.family.colorHex ?? "#E3A33B")
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(tint.opacity(0.18))
            Image(systemName: "mug.fill")
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// One beer in a list: glass, name, brewery, style · ABV.
struct BrewTapRow: View {
    let context: WidgetContext
    let tap: BrewTap

    var body: some View {
        let theme = context.theme
        HStack(spacing: 12) {
            BrewGlass(style: tap.styleInfo)
            VStack(alignment: .leading, spacing: 2) {
                Text(tap.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.label)
                    .lineLimit(2)
                if let brewery = tap.brewery {
                    Text(brewery).font(.system(size: 14)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                }
                Text(BrewText.subtitle(style: tap.styleInfo?.name ?? tap.style, abv: tap.abv, place: nil))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(context.accent)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if tap.local {
                Text("Local")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(context.accent)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(context.accent.opacity(0.15)))
            }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
