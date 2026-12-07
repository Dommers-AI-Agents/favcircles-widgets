import SwiftUI
import FavWidgetsCore

/// Discover: today's beer, what's on tap (Charlotte Beer Garden first), and
/// beer spots from the person's and their network's saves.
struct BrewsDiscoverView: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    @ObservedObject var store: BrewsStore
    @State private var venueId: String?
    @State private var filter = BrewTapFilter()
    @State private var showAll = false
    @State private var spots: [WidgetPlaceCandidate] = []
    @State private var here: WidgetCoordinate?

    private static let pageSize = 40

    private var venue: BrewVenue? {
        store.venues.first { $0.globalPlaceId == venueId } ?? store.venues.first
    }

    private var venueTaps: [BrewTap] { venue.flatMap { store.taps[$0.globalPlaceId] } ?? [] }

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 22) {
            beerOfTheDay
            onTap
            spotsSection
        }
        .task { await loadSpots() }
        .overlay {
            if store.venues.isEmpty && store.isLoading { ProgressView().tint(theme.secondaryLabel) }
        }
    }

    // MARK: - Beer of the day

    @ViewBuilder private var beerOfTheDay: some View {
        let theme = context.theme
        if let pick = state.model.beerOfTheDay, pick.day == context.today {
            let style = BeerStyleMapper.style(for: pick.style, category: pick.category)
            NavigationLink {
                BrewsBeerView(context: context, state: state, beerId: pick.beerId, fallbackName: pick.name)
            } label: {
                HStack(spacing: 14) {
                    BrewGlass(style: style, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("BEER OF THE DAY")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(context.accent)
                        Text(pick.name)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(theme.label)
                            .multilineTextAlignment(.leading)
                        Text([pick.brewery, style?.name ?? pick.style, BrewText.abv(pick.abv)].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 14))
                            .foregroundStyle(theme.secondaryLabel)
                            .multilineTextAlignment(.leading)
                        if let venueName = pick.venueName {
                            Label("On tap at \(venueName)", systemImage: "mappin.and.ellipse")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.secondaryLabel)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(context.accent.opacity(0.12)))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - On tap

    @ViewBuilder private var onTap: some View {
        let theme = context.theme
        if let venue {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    WidgetUI.header("On tap now", theme: theme)
                    Spacer()
                    Button {
                        context.track("brews_open_venue")
                        context.host.openPlace(WidgetPlaceRef(id: venue.globalPlaceId, name: venue.name ?? "Venue"))
                    } label: {
                        Label(venue.name ?? "Venue", systemImage: "mappin.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(context.accent)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
                if store.venues.count > 1 { venuePicker }

                searchField
                chips

                let shown = filter.apply(venueTaps)
                Text(filter.isEmpty ? "\(venueTaps.count) beers" : "\(shown.count) of \(venueTaps.count) beers")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.secondaryLabel)
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(showAll ? shown : Array(shown.prefix(Self.pageSize))) { tap in
                        NavigationLink {
                            BrewsBeerView(context: context, state: state, beerId: tap.beerId, fallbackName: tap.name, tap: tap)
                        } label: {
                            BrewTapRow(context: context, tap: tap)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(theme.separator)
                    }
                }
                if !showAll && shown.count > Self.pageSize {
                    Button("Show all \(shown.count)") { showAll = true }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(context.accent)
                        .frame(maxWidth: .infinity)
                }
                if shown.isEmpty {
                    Text("No beers match. Try fewer filters.")
                        .font(.system(size: 15))
                        .foregroundStyle(theme.secondaryLabel)
                }
            }
        } else if let error = store.loadError {
            Text(error)
                .font(.system(size: 15))
                .foregroundStyle(theme.secondaryLabel)
        }
    }

    private var venuePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.venues) { v in
                    chip(v.name ?? "Venue", on: v.globalPlaceId == venue?.globalPlaceId) {
                        venueId = v.globalPlaceId
                        filter = BrewTapFilter()
                    }
                }
            }
        }
    }

    private var searchField: some View {
        let theme = context.theme
        return HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(theme.secondaryLabel)
            TextField("Beer, brewery or style", text: $filter.query)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
                .foregroundStyle(theme.label)
            if !filter.query.isEmpty {
                Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(theme.secondaryLabel) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
    }

    private var chips: some View {
        let menus = BrewTapFilter.menus(in: venueTaps)
        let families = BrewTapFilter.families(in: venueTaps)
        return VStack(alignment: .leading, spacing: 8) {
            if menus.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("All", on: filter.menu == nil) { filter.menu = nil }
                        ForEach(menus, id: \.self) { menu in
                            chip(BrewText.menu(menu) ?? menu, on: filter.menu == menu) { filter.menu = filter.menu == menu ? nil : menu }
                        }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if venueTaps.contains(where: \.local) {
                        chip("📍 Local", on: filter.localOnly) { filter.localOnly.toggle() }
                    }
                    ForEach(families, id: \.self) { family in
                        chip("\(family.emoji) \(family.label)", on: filter.family == family) { filter.family = filter.family == family ? nil : family }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        let theme = context.theme
        return Button {
            context.host.haptic(.selection)
            showAll = false
            action()
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(on ? .white : theme.label)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(on ? context.accent : theme.secondaryBackground))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Beer spots

    @ViewBuilder private var spotsSection: some View {
        let theme = context.theme
        if !spots.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                WidgetUI.header("Beer spots you and your friends saved", theme: theme)
                ForEach(spots) { spot in
                    Button {
                        context.track("brews_open_spot")
                        context.host.openPlace(spot.placeRef)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: spot.category == "bar" ? "wineglass.fill" : "mug.fill")
                                .foregroundStyle(context.accent)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(spot.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                                Text(spotDetail(spot)).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func spotDetail(_ spot: WidgetPlaceCandidate) -> String {
        var parts: [String] = []
        if let v = store.venues.first(where: { $0.globalPlaceId == spot.id }) { parts.append("\(v.onTapCount) on tap") }
        if let here { parts.append(Self.distance(spot.coordinate.distance(to: here))) }
        parts.append(spot.source == .mine ? "You saved it" : (spot.savedByName.map { "Saved by \($0)" } ?? spot.source.label))
        return parts.joined(separator: " · ")
    }

    static func distance(_ meters: Double) -> String {
        let miles = meters / 1609.344
        return miles < 0.1 ? "Here" : (miles < 10 ? String(format: "%.1f mi", miles) : "\(Int(miles.rounded())) mi")
    }

    private func loadSpots() async {
        guard spots.isEmpty else { return }
        let location = await context.host.currentLocation()
        here = location
        let found = (try? await context.host.fetchPlaces(WidgetPlaceQuery(near: location, radiusMeters: 60_000))) ?? []
        spots = BeerSpotRanker.rank(found, near: location, tapListPlaceIds: Set(store.venues.map(\.globalPlaceId)))
    }
}
