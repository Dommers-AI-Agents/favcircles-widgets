import SwiftUI
import FavWidgetsCore

/// My Beers: the journal, stats, Try next and the want-to-try list.
struct BrewsMyBeersView: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    @ObservedObject var journal: BrewsJournal
    @ObservedObject var store: BrewsStore
    let open: (BrewsSheet) -> Void
    let rate: () -> Void
    let edit: (BrewEntry) -> Void

    var body: some View {
        let theme = context.theme
        let entries = journal.entries
        let stats = BrewStats.of(entries)
        VStack(alignment: .leading, spacing: 20) {
            WidgetUI.primaryButton("Rate a beer", color: context.accent) { rate() }

            if entries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your beer journal").font(.system(size: 20, weight: .bold)).foregroundStyle(theme.label)
                    Text("Every beer you rate lands here with your score and notes. You'll see your favorite styles, how many breweries you've tried, and what to try next.")
                        .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                }
            } else {
                statsGrid(stats)
                tryNext
                if !stats.topStyles.isEmpty {
                    WidgetUI.header("Your favorite styles", theme: theme)
                    ForEach(stats.topStyles, id: \.style.id) { item in
                        Button { open(.style(item.style)) } label: {
                            HStack(spacing: 12) {
                                BrewGlass(style: item.style, size: 34)
                                Text(item.style.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                                Spacer()
                                Text("\(item.count) · avg \(item.average)").font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !state.model.wantList.isEmpty {
                WidgetUI.header("Want to try", theme: theme)
                ForEach(state.model.wantList.reversed()) { want in
                    Button { open(.beer(id: want.beerId, name: want.name, tap: nil)) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bookmark.fill").foregroundStyle(context.accent)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(want.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                                Text([want.brewery, want.style].compactMap { $0 }.joined(separator: " · "))
                                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if !entries.isEmpty {
                WidgetUI.header("Your ratings", theme: theme)
                ForEach(entries) { entry in entryRow(entry) }
                if journal.canShowEarlier(firstMonth: state.model.firstMonth) {
                    Button("Show earlier") { Task { await journal.showEarlier() } }
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(context.accent)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .task {
            await journal.load()
            await journal.sync(settings: state)
        }
    }

    private func statsGrid(_ stats: BrewStats) -> some View {
        let cells: [(String, String)] = [
            ("\(stats.uniqueBeers)", stats.uniqueBeers == 1 ? "beer" : "beers"),
            ("\(stats.breweries)", stats.breweries == 1 ? "brewery" : "breweries"),
            (stats.averageScore.map(String.init) ?? "–", "avg score"),
            (stats.averageAbv.map { "\(BeerStyle.fmt($0))%" } ?? "–", "avg ABV")
        ]
        return HStack(spacing: 8) {
            ForEach(cells, id: \.1) { value, label in
                VStack(spacing: 2) {
                    Text(value).font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(context.theme.label)
                    Text(label).font(.system(size: 12)).foregroundStyle(context.theme.secondaryLabel)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(context.theme.secondaryBackground))
            }
        }
    }

    @ViewBuilder private var tryNext: some View {
        let theme = context.theme
        let picks = TryNextPicker.suggestions(entries: journal.entries, taps: store.allTaps)
        if !picks.isEmpty {
            WidgetUI.header("Try next", theme: theme)
            ForEach(picks, id: \.style.id) { pick in
                VStack(alignment: .leading, spacing: 6) {
                    Button { open(.style(pick.style)) } label: {
                        HStack(spacing: 12) {
                            BrewGlass(style: pick.style, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(pick.style.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                                Text("Because you liked \(pick.because.name)").font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ForEach(pick.onTap) { tap in
                        Button { open(.beer(id: tap.beerId, name: tap.name, tap: tap)) } label: {
                            Label("\(tap.name) is on tap", systemImage: "mug")
                                .font(.system(size: 13, weight: .medium)).foregroundStyle(context.accent)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 46)
                    }
                }
            }
        }
    }

    private func entryRow(_ entry: BrewEntry) -> some View {
        let theme = context.theme
        return Button { edit(entry) } label: {
            HStack(spacing: 12) {
                BrewGlass(style: entry.styleInfo, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                    Text([entry.brewery, entry.place.map { "at \($0.name)" }, Self.date(entry.createdAt)].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                    if let notes = entry.notes {
                        Text(notes).font(.system(size: 14)).foregroundStyle(theme.label).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    ScoreBadge(score: entry.score)
                    if entry.audience == .private { Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(theme.secondaryLabel) }
                    if entry.syncedAt == nil { Image(systemName: "icloud.slash").font(.system(size: 11)).foregroundStyle(theme.secondaryLabel).accessibilityLabel("Not sent yet") }
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    static func date(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year) ? "MMM d" : "MMM d, yyyy"
        return f.string(from: date)
    }
}
