import Foundation
import FavWidgetsCore

enum QuotesAPI {
    static func settings(context: WidgetContext) async throws -> QuoteSettingsResponse {
        try WidgetJSON.decode(QuoteSettingsResponse.self, from: await context.host.request(WidgetAPIRequest(.get, "widgets/quotes/settings")))
    }

    /// The reel: `start` first, then the quotes most like it. Unauthenticated
    /// content, but it rides the widget API channel like everything else.
    static func feed(context: WidgetContext, start: String?) async throws -> QuoteFeedResponse {
        var path = "widgets/quotes/feed"
        if let start, !start.isEmpty,
           let escaped = start.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            path += "?start=\(escaped)"
        }
        return try WidgetJSON.decode(QuoteFeedResponse.self, from: await context.host.request(WidgetAPIRequest(.get, path)))
    }

    /// Only the fields being changed are sent; the server merges the rest.
    static func update(context: WidgetContext, enabled: Bool? = nil, categories: [String]? = nil,
                       times: [String]? = nil, email: Bool? = nil) async throws -> QuoteSettingsResponse {
        var body: [String: Any] = [:]
        if let enabled { body["enabled"] = enabled }
        if let categories { body["categories"] = categories }
        if let times { body["times"] = times; body["time"] = times.first ?? "08:00" }
        if let email { body["email"] = email }
        return try await context.api(.put, "widgets/quotes/settings", body: body)
    }
}

@MainActor
final class QuotesStore: RemoteStore {
    @Published var prefs = QuoteSettings()
    @Published var categories: [QuoteCategory] = []
    @Published var today: DailyQuote?
    /// A few real quotes for someone who hasn't been sent one yet, so the
    /// page shows what it's about instead of a switch on a blank page
    /// (Wes, 2026-12-18: "Why is this view mostly blank?")
    @Published var preview: [QuoteReelItem] = []

    /// Lives with the widget's context like the other stores (a static
    /// dictionary here used to outlive the context and never emptied).
    static func shared(_ context: WidgetContext) -> QuotesStore {
        context.transient("quotes.store") { QuotesStore() }
    }

    func loadIfNeeded(context: WidgetContext) async {
        await loadIfNeeded { self.apply(try await QuotesAPI.settings(context: context)) }
        await loadPreviewIfNeeded(context: context)
    }

    func load(context: WidgetContext) async {
        await load { self.apply(try await QuotesAPI.settings(context: context)) }
        await loadPreviewIfNeeded(context: context)
    }

    /// Never sent a quote: the first few from the reel stand in.
    private func loadPreviewIfNeeded(context: WidgetContext) async {
        guard today == nil, preview.isEmpty else { return }
        if let feed = try? await QuotesAPI.feed(context: context, start: nil) {
            preview = Array(feed.quotes.prefix(5))
        }
    }

    func apply(_ response: QuoteSettingsResponse) {
        prefs = response.prefs
        if !response.categories.isEmpty { categories = response.categories }
        today = response.today ?? today
    }
}
