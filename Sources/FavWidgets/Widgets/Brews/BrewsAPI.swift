import Foundation
import FavWidgetsCore

enum BrewsAPI {
    static func venues(context: WidgetContext) async throws -> [BrewVenue] {
        let response: BrewVenuesResponse = try await context.api(.get, "widgets/brews/venues")
        return response.venues
    }

    static func taps(context: WidgetContext, placeId: String) async throws -> [BrewTap] {
        let response: BrewTapsResponse = try await context.api(.get, "widgets/brews/venues/\(placeId)/taps")
        return response.taps
    }

    static func beer(context: WidgetContext, id: String) async throws -> BrewBeerResponse {
        try await context.api(.get, "widgets/brews/beers/\(id)")
    }

    static func search(context: WidgetContext, query: String) async throws -> [BrewBeer] {
        guard let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return [] }
        let response: BrewSearchResponse = try await context.api(.get, "widgets/brews/beers/search?q=\(q)")
        return response.beers
    }
}

/// Venues with tap lists and what's on at each. Shared by the card and the
/// full view; a tap list changes about once a week, so it's kept for an hour.
@MainActor
final class BrewsStore: RemoteStore {
    @Published var venues: [BrewVenue] = []
    @Published var taps: [String: [BrewTap]] = [:]

    static func shared(_ context: WidgetContext) -> BrewsStore {
        context.transient("brews.store") { BrewsStore() }
    }

    func loadIfNeeded(context: WidgetContext) async {
        await loadIfNeeded(staleAfter: 3600) { try await self.fetch(context: context) }
    }

    func load(context: WidgetContext) async {
        await load { try await self.fetch(context: context) }
    }

    private func fetch(context: WidgetContext) async throws {
        let venues = try await BrewsAPI.venues(context: context)
        var taps: [String: [BrewTap]] = [:]
        for venue in venues {
            taps[venue.globalPlaceId] = try await BrewsAPI.taps(context: context, placeId: venue.globalPlaceId)
        }
        self.venues = venues
        self.taps = taps
    }

    /// Every beer on tap anywhere we know, one row per beer.
    var allTaps: [BrewTap] {
        var seen = Set<String>()
        return venues.flatMap { taps[$0.globalPlaceId] ?? [] }.filter { seen.insert($0.beerId).inserted }
    }
}
