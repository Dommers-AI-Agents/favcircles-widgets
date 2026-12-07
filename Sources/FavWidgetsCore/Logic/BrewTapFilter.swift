import Foundation

/// The Discover tab's tap list filters: a menu (floor), a style family,
/// local only, and words matched against name, brewery and style. Pure.
public struct BrewTapFilter: Equatable, Sendable {
    public var menu: String?
    public var family: BeerFamily?
    public var localOnly: Bool
    public var query: String

    public init(menu: String? = nil, family: BeerFamily? = nil, localOnly: Bool = false, query: String = "") {
        self.menu = menu
        self.family = family
        self.localOnly = localOnly
        self.query = query
    }

    public var isEmpty: Bool { menu == nil && family == nil && !localOnly && query.trimmingCharacters(in: .whitespaces).isEmpty }

    public func apply(_ taps: [BrewTap]) -> [BrewTap] {
        let words = BeerStyleMapper.fold(query).split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return taps.filter { tap in
            if let menu, tap.menu != menu { return false }
            if localOnly && !tap.local { return false }
            if let family, tap.styleInfo?.family != family { return false }
            if words.isEmpty { return true }
            let haystack = BeerStyleMapper.fold([tap.name, tap.brewery, tap.style, tap.styleInfo?.name, tap.breweryCity].compactMap { $0 }.joined(separator: " "))
            return words.allSatisfy { haystack.contains($0) }
        }
    }

    /// The menus present, in the order they first appear.
    public static func menus(in taps: [BrewTap]) -> [String] {
        var seen = Set<String>()
        return taps.compactMap(\.menu).filter { seen.insert($0).inserted }
    }

    /// Style families present, most beers first.
    public static func families(in taps: [BrewTap]) -> [BeerFamily] {
        var counts: [BeerFamily: Int] = [:]
        for tap in taps { if let f = tap.styleInfo?.family { counts[f, default: 0] += 1 } }
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }.map(\.key)
    }
}
