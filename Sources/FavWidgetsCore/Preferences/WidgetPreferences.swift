import Foundation

/// Per-user tab layout: which widgets show and in what order. Stored under
/// the reserved document id `prefs` through the same store as everything
/// else.
public struct WidgetPreferences: WidgetModel {
    public static let documentId = "prefs"
    public static let schemaVersion = 1

    /// Widget ids in display order. Ids not listed follow in registry order.
    public var order: [String]
    public var disabled: Set<String>
    /// Hint keys the user has dismissed (per account, not per device).
    public var seenHints: Set<String>
    /// List (one card per widget) or tiles (a grid, more on screen); optional
    /// so documents saved before the toggle existed still decode (Wes,
    /// 2026-11-20: "a toggle view between list and tile view").
    public var layout: WidgetTabLayout?
    /// Store widgets the customer shows as their own card instead of inside
    /// the "My Stores" stack (2026-11-30). Optional so older documents decode.
    public var promotedStores: Set<String>?
    /// The tab shows its widgets under their group headers (Wes, 2026-12-08:
    /// "I don't see any categories"). nil = on; off is the flat tab from
    /// before, chosen in Manage. Optional so older documents decode.
    public var groupedTab: Bool?
    /// Nudge cards put off with "Not now", by hint key (HintSnooze). Optional
    /// so older documents decode.
    public var hintSnoozes: [String: HintSnooze]?

    public init(order: [String] = [], disabled: Set<String> = [], seenHints: Set<String> = [], layout: WidgetTabLayout? = nil,
                promotedStores: Set<String>? = nil, groupedTab: Bool? = nil, hintSnoozes: [String: HintSnooze]? = nil) {
        self.order = order
        self.disabled = disabled
        self.seenHints = seenHints
        self.layout = layout
        self.promotedStores = promotedStores
        self.groupedTab = groupedTab
        self.hintSnoozes = hintSnoozes
    }

    public var showsGroups: Bool { groupedTab ?? true }

    public func isPromoted(_ storeId: String) -> Bool { promotedStores?.contains(storeId) ?? false }

    public mutating func setPromoted(_ promoted: Bool, storeId: String) {
        var set = promotedStores ?? []
        if promoted { set.insert(storeId) } else { set.remove(storeId) }
        promotedStores = set
    }

    public var tabLayout: WidgetTabLayout { layout ?? .list }

    public static let empty = WidgetPreferences()

    public static func merge(local: WidgetPreferences, remote: WidgetPreferences) -> WidgetPreferences {
        // Layout: local wins. Hints: union, a dismissed hint stays dismissed.
        WidgetPreferences(order: local.order, disabled: local.disabled,
                          seenHints: local.seenHints.union(remote.seenHints), layout: local.layout ?? remote.layout,
                          promotedStores: local.promotedStores ?? remote.promotedStores,
                          groupedTab: local.groupedTab ?? remote.groupedTab,
                          hintSnoozes: mergedSnoozes(local.hintSnoozes, remote.hintSnoozes))
    }

    private static func mergedSnoozes(_ a: [String: HintSnooze]?, _ b: [String: HintSnooze]?) -> [String: HintSnooze]? {
        guard a != nil || b != nil else { return nil }
        var out: [String: HintSnooze] = [:]
        for key in Set((a ?? [:]).keys).union((b ?? [:]).keys) {
            out[key] = HintSnooze.merge(a?[key], b?[key])
        }
        return out
    }

    public func isEnabled(_ descriptor: FavWidgetDescriptor) -> Bool {
        if disabled.contains(descriptor.id) { return false }
        return descriptor.defaultEnabled || order.contains(descriptor.id)
    }

    public mutating func setEnabled(_ enabled: Bool, id: String) {
        if enabled {
            disabled.remove(id)
            if !order.contains(id) { order.append(id) }
        } else {
            disabled.insert(id)
        }
    }
}

public enum WidgetOrdering {
    /// Every registered widget in the user's order (disabled ones included),
    /// unknown ids dropped, unlisted widgets appended in registry order.
    public static func all(prefs: WidgetPreferences, descriptors: [FavWidgetDescriptor]) -> [FavWidgetDescriptor] {
        let byId = Dictionary(uniqueKeysWithValues: descriptors.map { ($0.id, $0) })
        var seen = Set<String>()
        var result: [FavWidgetDescriptor] = []
        for id in prefs.order {
            guard let descriptor = byId[id], !seen.contains(id) else { continue }
            seen.insert(id)
            result.append(descriptor)
        }
        for descriptor in descriptors where !seen.contains(descriptor.id) {
            result.append(descriptor)
        }
        return result
    }

    /// The widgets that should render on the tab.
    public static func visible(prefs: WidgetPreferences, descriptors: [FavWidgetDescriptor]) -> [FavWidgetDescriptor] {
        all(prefs: prefs, descriptors: descriptors).filter { prefs.isEnabled($0) }
    }

    /// A new full order after the user drags a card on the tab, where only
    /// the visible (enabled) widgets are on screen. `source`/`destination`
    /// are List `onMove` offsets into `visibleIds`. Disabled widgets keep
    /// their slots; the visible ones are re-dealt into the visible slots in
    /// the new order, so Manage and the tab always agree.
    public static func movingVisible(all: [String], visibleIds: [String], fromOffsets source: IndexSet, toOffset destination: Int) -> [String] {
        let picked = source.sorted().compactMap { $0 < visibleIds.count ? visibleIds[$0] : nil }
        var reordered = visibleIds.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let removedBefore = source.filter { $0 < destination }.count
        reordered.insert(contentsOf: picked, at: max(0, min(reordered.count, destination - removedBefore)))
        let visibleSet = Set(visibleIds)
        var next = reordered.makeIterator()
        return all.map { id in visibleSet.contains(id) ? (next.next() ?? id) : id }
    }

    /// A new `order` to save after a reorder, keeping the ids this build
    /// doesn't know (a store widget whose details haven't loaded yet, a
    /// widget from a newer build) in their old places. Without this, a drag
    /// on a phone that was offline at launch would erase a customer's store
    /// from their layout for good (2026-11-30).
    public static func preservingUnknown(previous: [String], reordered: [String]) -> [String] {
        let known = Set(reordered)
        var result: [String] = []
        var next = reordered.makeIterator()
        var seen = Set<String>()
        for id in previous {
            if known.contains(id) {
                // A known slot takes the next id of the new order
                if let id = next.next() { result.append(id); seen.insert(id) }
            } else if !seen.contains(id) {
                result.append(id); seen.insert(id)
            }
        }
        // New ids (more known than before) follow at the end
        while let id = next.next() {
            if !seen.contains(id) { result.append(id); seen.insert(id) }
        }
        return result
    }
}

/// Stacks store widgets into "My Stores" (2026-11-30): with two or more
/// store widgets on and not promoted to their own card, the tab shows one
/// "My Stores" card in their place, so ten stores never push everything
/// else off the screen. One store, or a promoted one, is a normal card.
public enum StoreStackPlan {
    /// The store ids that go inside the stack, in the user's order.
    public static func stacked(prefs: WidgetPreferences, ordered: [FavWidgetDescriptor]) -> [String] {
        ordered.filter { StoreWidgetIds.isStore($0.id) && prefs.isEnabled($0) && !prefs.isPromoted($0.id) }.map(\.id)
    }

    /// Whether the stack shows at all.
    public static func isStacking(prefs: WidgetPreferences, ordered: [FavWidgetDescriptor]) -> Bool {
        stacked(prefs: prefs, ordered: ordered).count >= 2
    }

    /// The tab's visible list with the stack applied: stacked stores out,
    /// "My Stores" in where it sits in the order. Without a stack, the
    /// "My Stores" entry itself is hidden.
    public static func apply(prefs: WidgetPreferences, ordered: [FavWidgetDescriptor]) -> [FavWidgetDescriptor] {
        let enabled = ordered.filter { prefs.isEnabled($0) }
        let stack = Set(stacked(prefs: prefs, ordered: ordered))
        guard stack.count >= 2 else { return enabled.filter { $0.id != StoreWidgetIds.myStores } }
        return enabled.filter { !stack.contains($0.id) }
    }
}

/// How the Widgets tab lays its widgets out.
public enum WidgetTabLayout: String, Codable, Sendable, CaseIterable {
    case list, tiles

    public var toggled: WidgetTabLayout { self == .list ? .tiles : .list }
    /// The toggle button shows what tapping switches TO.
    public var toggleSymbolName: String { self == .list ? "square.grid.2x2" : "list.bullet" }
    public var toggleTitle: String { self == .list ? "Tiles" : "List" }
}
