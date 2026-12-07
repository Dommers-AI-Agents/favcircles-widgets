import Foundation

/// "Beer spots" from places the person and their network saved: bars, plus
/// any place whose name says beer (breweries are often saved as restaurants).
/// Beer-named places first, then nearest; venues with a tap list lead.
public enum BeerSpotRanker {
    static let beerWords: Set<String> = [
        "brewing", "brewery", "breweries", "brewpub", "brewhouse", "brew", "brews", "brewers", "beer", "beers",
        "taproom", "tap", "taps", "taphouse", "biergarten", "bierhaus", "ale", "ales", "aleworks", "hops", "pub", "growler", "growlers", "cidery", "meadery"
    ]

    public static func isBeerNamed(_ name: String) -> Bool {
        let words = BeerStyleMapper.fold(name).split { !$0.isLetter }.map(String.init)
        return words.contains { beerWords.contains($0) }
    }

    public static func isBeerSpot(_ place: WidgetPlaceCandidate) -> Bool {
        place.category == "bar" || isBeerNamed(place.name)
    }

    /// Unique by place id, beer spots only, ranked.
    public static func rank(_ places: [WidgetPlaceCandidate], near: WidgetCoordinate?, tapListPlaceIds: Set<String> = [], limit: Int = 15) -> [WidgetPlaceCandidate] {
        var seen = Set<String>()
        let spots = places.filter { isBeerSpot($0) && seen.insert($0.id).inserted }
        func distance(_ p: WidgetPlaceCandidate) -> Double { near.map { p.coordinate.distance(to: $0) } ?? 0 }
        return spots.sorted { a, b in
            let at = tapListPlaceIds.contains(a.id), bt = tapListPlaceIds.contains(b.id)
            if at != bt { return at }
            let an = isBeerNamed(a.name), bn = isBeerNamed(b.name)
            if an != bn { return an }
            return distance(a) < distance(b)
        }
        .prefix(limit)
        .map { $0 }
    }
}
