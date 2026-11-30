import Foundation
import Combine
import FavWidgetsCore

/// The store widgets this customer added (`GET widgets/stores/mine`), kept
/// on the phone so the tab, the app-icon shortcuts and a cold start from a
/// shortcut all know them offline. The server is the source of truth (the
/// store's owner sees how many customers added them).
@MainActor
public final class StoreWidgetDirectory: ObservableObject {
    @Published public private(set) var stores: [StoreWidgetSummary]
    /// The tab rebuilds its widget list when this fires.
    public var onChange: () -> Void = {}
    /// Set by the tab: whether a store shows as its own card, and changing it.
    public var isPromoted: (String) -> Bool = { _ in false }
    public var setPromoted: (String, Bool) -> Void = { _, _ in }

    private let host: FavWidgetHost
    private let defaults: UserDefaults

    public init(host: FavWidgetHost, defaults: UserDefaults = .standard) {
        self.host = host
        self.defaults = defaults
        self.stores = Self.cachedSummaries(userId: host.currentUserId, defaults: defaults)
    }

    // MARK: - Phone cache (read by the app's shortcut menu too)

    public static func cacheKey(userId: String?) -> String { "favwidgets.stores.\(userId ?? "anon")" }

    /// The last list this phone saw for the account, without a network call.
    public static func cachedSummaries(userId: String?, defaults: UserDefaults = .standard) -> [StoreWidgetSummary] {
        guard let data = defaults.data(forKey: cacheKey(userId: userId)),
              let list = try? JSONDecoder().decode([StoreWidgetSummary].self, from: data) else { return [] }
        return list.filter { StoreWidgetIds.isStore($0.widgetId) }
    }

    /// Every descriptor store widgets add to the app: each store, plus "My
    /// Stores" once there are two. The app's shortcut catalog uses this.
    public static func cachedDescriptors(userId: String?, defaults: UserDefaults = .standard) -> [FavWidgetDescriptor] {
        descriptors(for: cachedSummaries(userId: userId, defaults: defaults))
    }

    public static func descriptors(for stores: [StoreWidgetSummary]) -> [FavWidgetDescriptor] {
        var result = stores.map(\.descriptor)
        if stores.count >= 2 { result.append(MyStoresWidget.descriptorValue) }
        return result
    }

    /// Signing out forgets the account's list on this phone.
    public static func clearCache(userId: String?, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: cacheKey(userId: userId))
    }

    public func summary(id: String) -> StoreWidgetSummary? { stores.first { $0.widgetId == id } }

    // MARK: - Server

    private struct MineResponse: Decodable { let stores: [StoreWidgetSummary] }
    private struct AddResponse: Decodable { let store: StoreWidgetSummary }

    /// Pulls the account's list. A failure keeps what's cached.
    public func refresh() async {
        guard host.currentUserId != nil else { return }
        do {
            let data = try await host.request(WidgetAPIRequest(.get, "widgets/stores/mine"))
            let response = try WidgetJSON.decode(MineResponse.self, from: data)
            replace(response.stores.filter { StoreWidgetIds.isStore($0.widgetId) })
        } catch {
            // Offline: the cached list stands
        }
    }

    /// Adds a store's widget (from its link, QR or page). Idempotent.
    @discardableResult
    public func add(_ widgetId: String) async throws -> StoreWidgetSummary {
        let data = try await host.request(WidgetAPIRequest(.post, "widgets/stores/\(widgetId)/add"))
        let added = try WidgetJSON.decode(AddResponse.self, from: data).store
        var next = stores.filter { $0.widgetId != added.widgetId }
        next.append(added)
        replace(next)
        host.track(WidgetAnalyticsEvent("store_widget_added", ["widget_id": added.widgetId]))
        return added
    }

    /// Takes a store off the account (its own page's "Remove").
    public func remove(_ widgetId: String) async throws {
        _ = try await host.request(WidgetAPIRequest(.delete, "widgets/stores/\(widgetId)"))
        replace(stores.filter { $0.widgetId != widgetId })
        host.track(WidgetAnalyticsEvent("store_widget_removed", ["widget_id": widgetId]))
    }

    /// The page loaded fresher details (a renamed store, a new color).
    func update(from payload: StoreWidgetPayload) {
        guard let index = stores.firstIndex(where: { $0.widgetId == payload.store.widgetId }) else { return }
        let old = stores[index]
        let fresh = StoreWidgetSummary(widgetId: old.widgetId, venueId: payload.store.venueId ?? old.venueId,
                                       title: payload.store.title, subtitle: payload.store.subtitle ?? old.subtitle,
                                       symbolName: old.symbolName, accentHex: old.accentHex,
                                       coverUrl: payload.store.coverUrl.flatMap(URL.init(string:)) ?? old.coverUrl)
        guard fresh != old else { return }
        var next = stores
        next[index] = fresh
        replace(next)
    }

    private func replace(_ next: [StoreWidgetSummary]) {
        guard next != stores else { return }
        stores = next
        if let data = try? JSONEncoder().encode(next) {
            defaults.set(data, forKey: Self.cacheKey(userId: host.currentUserId))
        }
        onChange()
        NotificationCenter.default.post(name: .favWidgetsStoresChanged, object: nil)
    }
}

public extension Notification.Name {
    /// The account's store widgets changed (the app rebuilds its icon menu).
    static let favWidgetsStoresChanged = Notification.Name("favWidgetsStoresChanged")
}
