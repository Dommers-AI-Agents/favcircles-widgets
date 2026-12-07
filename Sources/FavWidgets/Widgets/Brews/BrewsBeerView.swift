import SwiftUI
import FavWidgetsCore

/// One beer: what it is, the brewery's own words (credited), our tasting note
/// when theirs was thin, its style, and where it's on tap.
struct BrewsBeerView: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    let journal: BrewsJournal
    let beerId: String
    let fallbackName: String
    var tap: BrewTap?

    @State private var response: BrewBeerResponse?
    @State private var error: String?
    @State private var network: BrewBeerRatingsResponse?
    @State private var rating = false

    private var beer: BrewBeer? { response?.beer }
    private var styleInfo: BeerStyle? { beer?.styleInfo ?? tap?.styleInfo }

    var body: some View {
        let theme = context.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if let beer { about(beer) } else if let error {
                    Text(error).font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
                WidgetUI.primaryButton(myEntry == nil ? "Rate it" : "Rated \(myEntry!.score) · rate again", color: context.accent) { rating = true }
                if let network, !network.ratings.isEmpty { networkSection(network) }
                if let response, !response.onTapAt.isEmpty { whereOnTap(response.onTapAt) }
                if let styleInfo {
                    NavigationLink {
                        BrewsStyleView(context: context, style: styleInfo)
                    } label: {
                        HStack {
                            Text("\(styleInfo.family.emoji) About \(styleInfo.name)")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(context.accent)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(theme.secondaryLabel)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(theme.background)
        .widgetInlineNavigationTitle(beer?.name ?? fallbackName)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { wantButton }
        }
        .sheet(isPresented: $rating, onDismiss: { Task { await loadNetwork() } }) {
            BrewsAddSheet(context: context, state: state, journal: journal,
                          prefill: beer ?? BrewBeer(id: beerId, name: tap?.name ?? fallbackName, brewery: tap?.brewery, style: tap?.style,
                                                    category: tap?.category, abv: tap?.abv))
        }
        .task { await loadNetwork() }
        .task {
            guard response == nil else { return }
            do { response = try await BrewsAPI.beer(context: context, id: beerId) } catch { if let text = WidgetErrorText.message(for: error) { self.error = text } }
        }
    }

    private var myEntry: BrewEntry? { journal.entries.first { $0.beerId == beerId } }

    private func loadNetwork() async {
        if let fresh = try? await BrewsAPI.beerRatings(context: context, beerId: beerId) { network = fresh }
    }

    /// What people you know thought, and their average.
    private func networkSection(_ network: BrewBeerRatingsResponse) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                WidgetUI.header("Your network", theme: theme)
                Spacer()
                if let avg = network.networkAverage {
                    Text("avg \(avg) · \(network.networkCount) \(network.networkCount == 1 ? "rating" : "ratings")")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                }
            }
            ForEach(network.ratings.prefix(10)) { row in
                NavigationLink {
                    BrewsRatingView(context: context, state: state, journal: journal, row: row)
                } label: {
                    HStack(spacing: 10) {
                        BrewAvatar(url: row.avatarUrl, name: row.userName, size: 30)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.isMine ? "You" : row.userName).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                            Text(row.notes ?? row.place.map { "at \($0.name)" } ?? BrewTime.ago(row.createdAt))
                                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        ScoreBadge(score: row.score)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var header: some View {
        let theme = context.theme
        let name = beer?.name ?? tap?.name ?? fallbackName
        let brewery = beer?.brewery ?? tap?.brewery
        let city = beer?.breweryCity ?? tap?.breweryCity
        return HStack(alignment: .top, spacing: 14) {
            BrewGlass(style: styleInfo, size: 72)
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.system(size: 24, weight: .bold)).foregroundStyle(theme.label)
                if let brewery {
                    Text([brewery, city].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                }
                HStack(spacing: 8) {
                    if let s = styleInfo?.name ?? beer?.style ?? tap?.style { pill(s) }
                    if let abv = BrewText.abv(beer?.abv ?? tap?.abv) { pill("\(abv) ABV") }
                    if let ibu = beer?.ibu ?? tap?.ibu, ibu > 0 { pill("\(Int(ibu)) IBU") }
                }
            }
        }
    }

    private func pill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(context.accent)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Capsule().fill(context.accent.opacity(0.14)))
            .lineLimit(1)
    }

    @ViewBuilder private func about(_ beer: BrewBeer) -> some View {
        let theme = context.theme
        if let note = beer.tastingNote {
            VStack(alignment: .leading, spacing: 6) {
                Text("FAVCIRCLES TASTING NOTE").font(.system(size: 12, weight: .bold)).foregroundStyle(context.accent)
                Text(note).font(.system(size: 16)).foregroundStyle(theme.label)
            }
        }
        if let text = beer.breweryDescription {
            VStack(alignment: .leading, spacing: 6) {
                Text(text).font(.system(size: 16)).foregroundStyle(theme.label)
                if let brewery = beer.brewery {
                    Text("— from \(brewery)").font(.system(size: 13, weight: .medium)).foregroundStyle(theme.secondaryLabel)
                }
            }
        }
        if beer.tastingNote == nil && beer.breweryDescription == nil, let style = styleInfo {
            Text(style.flavor).font(.system(size: 16)).foregroundStyle(theme.label)
        }
    }

    private func whereOnTap(_ places: [BrewOnTap]) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header("On tap at", theme: theme)
            ForEach(places, id: \.globalPlaceId) { place in
                Button {
                    context.host.openPlace(WidgetPlaceRef(id: place.globalPlaceId, name: place.name ?? "Venue"))
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(place.name ?? "Venue").font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                            if let menu = BrewText.menu(place.menu) {
                                Text(menu).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                        ForEach(place.pours ?? [], id: \.self) { pour in
                            Text(pour.summary).font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var wantButton: some View {
        let wants = state.model.wants(beerId)
        return Button {
            context.host.haptic(.light)
            let name = beer?.name ?? tap?.name ?? fallbackName
            state.update { $0.toggleWant(BrewBeerRef(beerId: beerId, name: name, brewery: beer?.brewery ?? tap?.brewery, style: styleInfo?.name)) }
            context.track(wants ? "brews_want_removed" : "brews_want_added")
        } label: {
            Image(systemName: wants ? "bookmark.fill" : "bookmark")
        }
        .accessibilityLabel(wants ? "Remove from want to try" : "Want to try")
    }
}
