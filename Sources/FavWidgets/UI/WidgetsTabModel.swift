import SwiftUI
import FavWidgetsCore

/// Drives the tab: preferences, ordering, the batch preload, and the
/// per-widget contexts. One per signed-in user.
@MainActor
public final class WidgetsTabModel: ObservableObject {
    public let host: FavWidgetHost
    public let theme: WidgetTheme
    /// The registry (or the injected list) plus the customer's store
    /// widgets and, with two or more, "My Stores". Rebuilt when the store
    /// list changes.
    public private(set) var widgets: [any FavWidget]
    private let baseWidgets: [any FavWidget]
    /// The store widgets this account added (2026-11-30).
    public let stores: StoreWidgetDirectory
    public let cache: WidgetStateCache
    public let prefs: WidgetStateController<WidgetPreferences>

    @Published public private(set) var visible: [FavWidgetDescriptor] = []
    @Published public private(set) var isLoading = false
    @Published public private(set) var loadError: String?
    @Published public private(set) var hasLoaded = false
    /// The disk cache painted at least one card: no spinner over them
    @Published public private(set) var hasCachedContent = false
    /// The spinner is only for a first open with nothing cached
    public var showsLoadingSpinner: Bool { isLoading && !hasLoaded && !hasCachedContent }
    /// Whether the Widgets tab is on screen (the app reports it; the tab is
    /// hidden with isHidden, so SwiftUI's onDisappear never fires)
    public private(set) var isTabVisible = true

    /// Most ids one batch read asks for (the server's limit was 30 when the
    /// tab grew to 41 and every open got a 400 — 2026-10-14)
    public static let batchChunkSize = 30

    /// The app sets this to push a full view.
    public var onOpen: (any FavWidget, WidgetContext) -> Void = { _, _ in }
    /// The app sets this to present Manage.
    public var onManage: () -> Void = {}

    private var contexts: [String: WidgetContext] = [:]
    private let calendar: Calendar

    /// `widgets` defaults to the registry (resolved here, not in the default
    /// argument, because the registry is main-actor isolated).
    public init(host: FavWidgetHost, theme: WidgetTheme = .default, widgets: [any FavWidget]? = nil, calendar: Calendar = .current) {
        self.host = host
        self.theme = theme
        let base = widgets ?? FavWidgetRegistry.all
        self.baseWidgets = base
        let directory = StoreWidgetDirectory(host: host)
        self.stores = directory
        self.widgets = Self.combine(base: base, stores: directory.stores)
        self.calendar = calendar
        self.cache = WidgetStateCache(store: host.dataStore)
        self.prefs = cache.controller(WidgetPreferences.self, documentId: WidgetPreferences.documentId, schemaVersion: WidgetPreferences.schemaVersion)
        // Weather's places and units are the account's (2026-11-01); the
        // home header reads them too, so they load even with the card off
        FavWeather.shared.bind(cache.controller(WeatherPrefs.self, documentId: WeatherPrefs.documentId, schemaVersion: 1))
        directory.onChange = { [weak self] in self?.rebuildWidgets() }
        directory.isPromoted = { [weak self] id in self?.prefs.model.isPromoted(id) ?? false }
        directory.setPromoted = { [weak self] id, promoted in self?.setPromoted(promoted, storeId: id) }
        recomputeVisible()
    }

    static func combine(base: [any FavWidget], stores: [StoreWidgetSummary]) -> [any FavWidget] {
        let known = Set(base.map(\.descriptor.id))
        var result = base
        result += stores.filter { !known.contains($0.widgetId) }.map { StoreWidget(summary: $0) as any FavWidget }
        if stores.count >= 2, !known.contains(StoreWidgetIds.myStores) { result.append(MyStoresWidget()) }
        return result
    }

    private func rebuildWidgets() {
        widgets = Self.combine(base: baseWidgets, stores: stores.stores)
        let ids = Set(descriptors.map(\.id))
        for id in contexts.keys where !ids.contains(id) { contexts[id] = nil }
        // A renamed store (or recolored one) shows its new details on screens already open
        for widget in widgets {
            if let context = contexts[widget.descriptor.id], context.descriptor != widget.descriptor {
                context.descriptor = widget.descriptor
            }
        }
        recomputeVisible()
    }

    /// The widget with this id, including store widgets.
    public func widget(id: String) -> (any FavWidget)? {
        widgets.first { $0.descriptor.id == id }
    }

    /// Makes `id` openable: a known widget is; an unknown `store-…` id is
    /// added to the account first (its link, QR, page or a shortcut on a
    /// phone that hasn't seen it yet). Returns whether it can open now.
    public func resolveWidget(id: String) async -> Bool {
        if widget(id: id) != nil {
            if StoreWidgetIds.isStore(id), !stores.stores.contains(where: { $0.widgetId == id }) {
                _ = try? await stores.add(id)
            }
            return true
        }
        guard StoreWidgetIds.isStore(id) else { return false }
        do {
            try await stores.add(id)
        } catch {
            return false
        }
        if !(widget(id: id).map { prefs.model.isEnabled($0.descriptor) } ?? false) { setEnabled(true, id: id) }
        return widget(id: id) != nil
    }

    public func setPromoted(_ promoted: Bool, storeId: String) {
        prefs.update { $0.setPromoted(promoted, storeId: storeId) }
        host.track(WidgetAnalyticsEvent("store_widget_promoted", ["widget_id": storeId, "promoted": promoted ? "1" : "0"]))
        recomputeVisible()
    }

    public var descriptors: [FavWidgetDescriptor] { widgets.map(\.descriptor) }

    public func context(for descriptor: FavWidgetDescriptor) -> WidgetContext {
        if let existing = contexts[descriptor.id] {
            if existing.descriptor != descriptor { existing.descriptor = descriptor }
            return existing
        }
        let context = WidgetContext(host: host, theme: theme, descriptor: descriptor, cache: cache, calendar: calendar)
        context.stores = stores
        context.hasSeenHint = { [weak self] key in self?.hasSeenHint(key) ?? false }
        context.markHintSeen = { [weak self] key in self?.markHintSeen(key) }
        context.hintSnooze = { [weak self] key in self?.prefs.model.hintSnoozes?[key] }
        context.snoozeHint = { [weak self] key in self?.snoozeHint(key) }
        context.openWidget = { [weak self] id in
            guard let self, let target = self.widget(id: id) else { return }
            self.context(for: target.descriptor).openFullView()
        }
        context.openFullView = { [weak self] in
            guard let self, let widget = self.widgets.first(where: { $0.descriptor.id == descriptor.id }) else { return }
            self.onOpen(widget, context)
        }
        contexts[descriptor.id] = context
        return context
    }

    public func widget(for descriptor: FavWidgetDescriptor) -> (any FavWidget)? {
        widgets.first { $0.descriptor.id == descriptor.id }
    }

    // MARK: - Loading

    /// Paints from cache instantly, then one batch fetch of the hot set.
    public func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    /// Paints from the disk cache (read off the main thread), then fetches
    /// the hot set of the widgets that are SHOWN, in chunks the server
    /// accepts. Cards that appear meanwhile wait for this instead of
    /// fetching their own documents.
    public func load() async {
        isLoading = !hasLoaded
        loadError = nil
        let cachedStore = host.dataStore as? CachedWidgetDataStore
        if let cachedStore {
            let everyId = WidgetShardPlanner.hotIds(for: descriptors, now: Date(), calendar: calendar)
            let (cached, pending) = await Task.detached(priority: .userInitiated) {
                (cachedStore.cached(ids: everyId), cachedStore.pendingIds(among: everyId))
            }.value
            if !cached.isEmpty { hasCachedContent = true }
            adopt(cached)
            // Edits refused while offline last time go out again now.
            for controller in cache.all where pending.contains(controller.documentId) {
                controller.restorePendingEdit()
            }
            recomputeVisible()
        }

        // The account's stores load alongside (a failure keeps the cached list)
        Task { await self.stores.refresh() }
        let ids = shownHotIds()
        let batch = Task { try await self.fetchInChunks(ids) }
        cache.preloadGate = { _ = try? await batch.value }
        do {
            let documents = try await batch.value
            cache.seed(documents, requested: ids)
            adopt(documents)
            markLoaded(ids)
        } catch {
            // Cached cards stay as they are; a card with nothing cached
            // fetches its own document when it appears.
            if !hasCachedContent { loadError = "Couldn't load your widgets — pull to refresh" }
        }
        cache.preloadGate = nil
        hasLoaded = true
        isLoading = false
        recomputeVisible()
    }

    public func refreshAll() async {
        loadError = nil
        await stores.refresh()
        let ids = shownHotIds()
        do {
            let documents = try await fetchInChunks(ids)
            cache.seed(documents, requested: ids)
            adopt(documents)
        } catch {
            loadError = "Couldn't refresh — check your connection"
        }
        recomputeVisible()
    }

    /// Preferences plus the documents of widgets that are turned on and
    /// store data (not Weather or Recent Contacts).
    func shownHotIds() -> [String] {
        let shown = WidgetOrdering.visible(prefs: prefs.model, descriptors: descriptors)
        var ids = WidgetShardPlanner.hotIds(for: shown, now: Date(), calendar: calendar)
        // The home header's weather choices load even with the card off
        if !ids.contains(WeatherPrefs.documentId) { ids.append(WeatherPrefs.documentId) }
        return ids
    }

    /// One request per ≤30 ids, in parallel, merged.
    func fetchInChunks(_ ids: [String]) async throws -> [String: WidgetDocument] {
        let size = Self.batchChunkSize
        guard ids.count > size else { return try await host.dataStore.load(ids: ids) }
        let chunks = stride(from: 0, to: ids.count, by: size).map { Array(ids[$0..<min($0 + size, ids.count)]) }
        let store = host.dataStore
        return try await withThrowingTaskGroup(of: [String: WidgetDocument].self) { group in
            for chunk in chunks { group.addTask { try await store.load(ids: chunk) } }
            var merged: [String: WidgetDocument] = [:]
            for try await part in group { merged.merge(part) { a, _ in a } }
            return merged
        }
    }

    /// The app reports the tab going on/off screen.
    public func setTabVisible(_ visible: Bool) {
        guard visible != isTabVisible else { return }
        isTabVisible = visible
        NotificationCenter.default.post(name: .favWidgetsTabVisibilityChanged, object: nil, userInfo: ["visible": visible])
    }

    public func flushAll() async {
        for controller in cache.all { await controller.flush() }
    }

    /// Hands each document to its controller (one decode each); the caller
    /// recomputes the visible list once.
    private func adopt(_ documents: [String: WidgetDocument]) {
        guard !documents.isEmpty else { return }
        prefs.adopt(documents[WidgetPreferences.documentId])
        for controller in cache.all where controller.documentId != WidgetPreferences.documentId {
            if let document = documents[controller.documentId] { controller.adopt(document) }
        }
    }

    /// Controllers created after the batch landed would refetch on their
    /// own; marking the batch's ids loaded (with nil) keeps that to one
    /// round-trip per open.
    private func markLoaded(_ ids: [String]) {
        for controller in cache.all where ids.contains(controller.documentId) {
            controller.adopt(nil)
        }
    }

    // MARK: - Preferences

    public func recomputeVisible() {
        // Two or more store widgets sit inside "My Stores" (StoreStackPlan)
        visible = StoreStackPlan.apply(prefs: prefs.model, ordered: ordered)
    }

    public var ordered: [FavWidgetDescriptor] {
        WidgetOrdering.all(prefs: prefs.model, descriptors: descriptors)
    }

    public func setEnabled(_ enabled: Bool, id: String) {
        prefs.update { $0.setEnabled(enabled, id: id) }
        host.track(WidgetAnalyticsEvent("widget_toggled", ["widget_id": id, "enabled": enabled ? "1" : "0"]))
        if !enabled { contexts[id]?.clearTransients() }
        recomputeVisible()
    }

    public func move(from source: IndexSet, to destination: Int) {
        var ids = ordered.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        // Ids this phone doesn't know right now keep their places
        prefs.update { $0.order = WidgetOrdering.preservingUnknown(previous: $0.order, reordered: ids) }
        recomputeVisible()
    }

    /// Reorder inside one group's section of Manage, where offsets refer to
    /// that group's widgets; the rest of the order stays put.
    public func moveInGroup(_ category: FavWidgetCategory, from source: IndexSet, to destination: Int) {
        let all = ordered
        let next = WidgetOrdering.movingVisible(all: all.map(\.id),
                                                visibleIds: all.filter { $0.category == category }.map(\.id),
                                                fromOffsets: source, toOffset: destination)
        prefs.update { $0.order = WidgetOrdering.preservingUnknown(previous: $0.order, reordered: next) }
        host.track(WidgetAnalyticsEvent("widget_reordered", ["group": category.rawValue]))
        recomputeVisible()
    }

    /// Reorder from the tab itself, where offsets refer to `visible`.
    public func moveVisible(from source: IndexSet, to destination: Int) {
        let next = WidgetOrdering.movingVisible(all: ordered.map(\.id), visibleIds: visible.map(\.id),
                                                fromOffsets: source, toOffset: destination)
        prefs.update { $0.order = WidgetOrdering.preservingUnknown(previous: $0.order, reordered: next) }
        host.track(WidgetAnalyticsEvent("widget_reordered", [:]))
        recomputeVisible()
    }

    /// Group headers on the tab (Wes, 2026-12-08); off = the flat tab.
    public var showsGroups: Bool { prefs.model.showsGroups }

    public func setShowsGroups(_ on: Bool) {
        prefs.update { $0.groupedTab = on }
        objectWillChange.send()
        host.track(WidgetAnalyticsEvent("widgets_grouped", ["on": on ? "1" : "0"]))
    }

    /// The tab's widgets under their groups, in group order.
    public var visibleGroups: [(category: FavWidgetCategory, descriptors: [FavWidgetDescriptor])] {
        FavWidgetCategory.grouped(visible)
    }

    /// Reorder inside one group on the tab, where offsets refer to that
    /// group's widgets that are on.
    public func moveVisibleInGroup(_ category: FavWidgetCategory, from source: IndexSet, to destination: Int) {
        let next = WidgetOrdering.movingVisible(all: ordered.map(\.id),
                                                visibleIds: visible.filter { $0.category == category }.map(\.id),
                                                fromOffsets: source, toOffset: destination)
        prefs.update { $0.order = WidgetOrdering.preservingUnknown(previous: $0.order, reordered: next) }
        host.track(WidgetAnalyticsEvent("widget_reordered", ["group": category.rawValue]))
        recomputeVisible()
    }

    /// Tile drag (Wes, 2026-12-01: "why can't i drag and drop to reorder the
    /// widgets in the tile view?"): puts `id` where `targetId` is now, the
    /// way a Home Screen icon takes the spot it's dragged over. Same saved
    /// order as the list view.
    public func moveVisible(id: String, over targetId: String) {
        guard id != targetId,
              let from = visible.firstIndex(where: { $0.id == id }),
              let to = visible.firstIndex(where: { $0.id == targetId }) else { return }
        // Grouped, a widget stays in its own group
        if showsGroups && visible[from].category != visible[to].category { return }
        let next = WidgetOrdering.movingVisible(all: ordered.map(\.id), visibleIds: visible.map(\.id),
                                                fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        prefs.update { $0.order = WidgetOrdering.preservingUnknown(previous: $0.order, reordered: next) }
        recomputeVisible()
    }

    /// One analytics event per finished tile drag (not one per tile passed over).
    public func finishTileReorder() {
        host.track(WidgetAnalyticsEvent("widget_reordered", ["from": "tiles"]))
    }

    /// List or tiles (Wes, 2026-11-20); saved with the ordering, so it follows the account.
    public var layout: WidgetTabLayout { prefs.model.tabLayout }

    public func toggleLayout() {
        let next = layout.toggled
        prefs.update { $0.layout = next }
        objectWillChange.send()
        host.track(WidgetAnalyticsEvent("widgets_layout", ["layout": next.rawValue]))
    }

    public func hasSeenHint(_ key: String) -> Bool { prefs.model.seenHints.contains(key) }

    public func markHintSeen(_ key: String) {
        prefs.update { $0.seenHints.insert(key) }
    }

    /// "Not now" on a nudge card: hidden for 14, 30, then 60 days, then for good.
    public func snoozeHint(_ key: String, now: Date = Date()) {
        prefs.update {
            var all = $0.hintSnoozes ?? [:]
            all[key] = HintSnooze.after(all[key], now: now)
            $0.hintSnoozes = all
        }
    }
}

public extension Notification.Name {
    /// The Widgets tab went on or off screen (userInfo["visible"]: Bool).
    static let favWidgetsTabVisibilityChanged = Notification.Name("favWidgetsTabVisibilityChanged")
}
