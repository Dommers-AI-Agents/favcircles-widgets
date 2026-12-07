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

// MARK: - Entry, ratings, social

extension BrewsAPI {
    static func resolve(context: WidgetContext, name: String, brewery: String?, style: String?, abv: Double?, upc: String?) async throws -> BrewBeer {
        var body: [String: Any] = ["name": name]
        if let brewery, !brewery.isEmpty { body["brewery"] = brewery }
        if let style, !style.isEmpty { body["style"] = style }
        if let abv { body["abv"] = abv }
        if let upc { body["upc"] = upc }
        let response: BrewResolveResponse = try await context.api(.post, "widgets/brews/beers/resolve", body: body)
        return response.beer
    }

    static func upc(context: WidgetContext, code: String) async throws -> BrewUpcResponse {
        try await context.api(.get, "widgets/brews/upc/\(code)")
    }

    static func scanLabel(context: WidgetContext, jpegBase64: String) async throws -> BrewLabelDraft {
        let response: BrewScanResponse = try await context.api(.post, "widgets/brews/scan", body: ["images": [jpegBase64]])
        return response.draft
    }

    static func saveRating(context: WidgetContext, entry: BrewEntry) async throws {
        _ = try await context.apiData(.put, "widgets/brews/ratings/\(entry.id)", body: entry.uploadBody(iso: BrewTime.iso))
    }

    static func deleteRating(context: WidgetContext, entryId: String) async throws {
        _ = try await context.apiData(.delete, "widgets/brews/ratings/\(entryId)")
    }

    static func feed(context: WidgetContext, before: String?) async throws -> BrewFeedResponse {
        var path = "widgets/brews/feed"
        if let before, let q = before.addingPercentEncoding(withAllowedCharacters: .alphanumerics) { path += "?before=\(q)" }
        return try await context.api(.get, path)
    }

    static func beerRatings(context: WidgetContext, beerId: String) async throws -> BrewBeerRatingsResponse {
        try await context.api(.get, "widgets/brews/beers/\(beerId)/ratings")
    }

    static func rating(context: WidgetContext, id: String) async throws -> BrewRatingRow {
        let response: BrewRatingResponse = try await context.api(.get, "widgets/brews/rating/\(id)")
        return response.rating
    }

    static func cheer(context: WidgetContext, ratingId: String, on: Bool) async throws -> BrewCheerResponse {
        try await context.api(on ? .post : .delete, "widgets/brews/rating/\(ratingId)/cheer")
    }

    static func comments(context: WidgetContext, ratingId: String) async throws -> [BrewComment] {
        let response: BrewCommentsResponse = try await context.api(.get, "widgets/brews/rating/\(ratingId)/comments")
        return response.comments
    }

    static func addComment(context: WidgetContext, ratingId: String, text: String) async throws {
        _ = try await context.apiData(.post, "widgets/brews/rating/\(ratingId)/comments", body: ["text": text])
    }

    static func deleteComment(context: WidgetContext, commentId: String) async throws {
        _ = try await context.apiData(.delete, "widgets/brews/comments/\(commentId)")
    }

    static func report(context: WidgetContext, ratingId: String?, commentId: String?, reason: String) async throws {
        var body: [String: Any] = ["reason": reason]
        if let ratingId { body["ratingId"] = ratingId }
        if let commentId { body["commentId"] = commentId }
        _ = try await context.apiData(.post, "widgets/brews/report", body: body)
    }
}

/// The person's journal across month shards, and the push of unsent
/// entries/deletes to the server (retried on every open; a PUT per entry id is
/// idempotent, so a retry never doubles a rating).
@MainActor
final class BrewsJournal: ObservableObject {
    @Published private(set) var months: [MonthKey] = []
    private let context: WidgetContext
    private var syncing = false

    static func shared(_ context: WidgetContext) -> BrewsJournal {
        context.transient("brews.journal") { BrewsJournal(context: context) }
    }

    init(context: WidgetContext) {
        self.context = context
        months = [context.currentMonth, context.currentMonth.previous]
    }

    func month(_ key: MonthKey) -> WidgetStateController<BrewsMonth> { context.month(BrewsMonth.self, key) }

    var entries: [BrewEntry] { months.flatMap { month($0).model.entries }.sorted { $0.createdAt > $1.createdAt } }

    func load() async {
        for key in months { await month(key).loadIfNeeded() }
        objectWillChange.send()
    }

    func canShowEarlier(firstMonth: MonthKey?) -> Bool {
        guard let first = firstMonth, let oldest = months.last else { return false }
        return oldest > first
    }

    func showEarlier() async {
        guard let oldest = months.last else { return }
        months.append(oldest.previous)
        await month(oldest.previous).loadIfNeeded()
        objectWillChange.send()
    }

    /// Save locally first (offline-safe), then send.
    func save(_ entry: BrewEntry, settings: WidgetStateController<BrewsSettings>) async {
        let key = MonthKey(entry.createdAt, calendar: context.calendar)
        if !months.contains(key) { months.append(key); months.sort(by: >) }
        let shard = month(key)
        await shard.loadIfNeeded()
        shard.update { $0.upsert(entry) }
        settings.update {
            $0.lastAudience = entry.audience
            if $0.firstMonth.map({ key < $0 }) ?? true { $0.firstMonth = key }
        }
        objectWillChange.send()
        await sync(settings: settings)
    }

    func delete(_ entry: BrewEntry, settings: WidgetStateController<BrewsSettings>) async {
        let shard = month(MonthKey(entry.createdAt, calendar: context.calendar))
        await shard.loadIfNeeded()
        shard.update { $0.entries.removeAll { $0.id == entry.id } }
        settings.update { if !$0.pendingDeletes.contains(entry.id) { $0.pendingDeletes.append(entry.id) } }
        objectWillChange.send()
        await sync(settings: settings)
    }

    func sync(settings: WidgetStateController<BrewsSettings>) async {
        guard !syncing else { return }
        syncing = true
        defer { syncing = false }
        for key in months {
            let shard = month(key)
            for entry in shard.model.entries where entry.syncedAt == nil {
                do {
                    try await BrewsAPI.saveRating(context: context, entry: entry)
                    shard.update { $0.markSynced(entry.id, at: Date()) }
                } catch {
                    return // offline or refused: try again next time
                }
            }
        }
        for id in settings.model.pendingDeletes {
            do {
                try await BrewsAPI.deleteRating(context: context, entryId: id)
                settings.update { $0.pendingDeletes.removeAll { $0 == id } }
            } catch {
                return
            }
        }
    }
}

/// The network feed, page by page.
@MainActor
final class BrewsFeedStore: RemoteStore {
    @Published var ratings: [BrewRatingRow] = []
    @Published var hasMore = false
    private var next: String?

    static func shared(_ context: WidgetContext) -> BrewsFeedStore {
        context.transient("brews.feed") { BrewsFeedStore() }
    }

    func loadIfNeeded(context: WidgetContext) async {
        await loadIfNeeded(staleAfter: 120) { try await self.first(context: context) }
    }

    func reload(context: WidgetContext) async {
        await load { try await self.first(context: context) }
    }

    private func first(context: WidgetContext) async throws {
        let page = try await BrewsAPI.feed(context: context, before: nil)
        ratings = page.ratings
        hasMore = page.hasMore
        next = page.next
    }

    func more(context: WidgetContext) async {
        guard hasMore, let next else { return }
        guard let page = try? await BrewsAPI.feed(context: context, before: next) else { return }
        let known = Set(ratings.map(\.ratingId))
        ratings += page.ratings.filter { !known.contains($0.ratingId) }
        hasMore = page.hasMore && !page.ratings.isEmpty
        self.next = page.next
    }

    func replace(_ row: BrewRatingRow) {
        if let i = ratings.firstIndex(where: { $0.ratingId == row.ratingId }) { ratings[i] = row }
    }
}
