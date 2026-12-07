import Foundation

// MARK: - Server shapes (/api/widgets/brews/*)

public struct BrewPour: Codable, Hashable, Sendable {
    public var label: String?
    public var oz: Double?
    public var price: Double?
    public var calories: Double?

    public init(label: String? = nil, oz: Double? = nil, price: Double? = nil, calories: Double? = nil) {
        self.label = label
        self.oz = oz
        self.price = price
        self.calories = calories
    }

    /// "16oz Draft · $6.50 · 220 cal"
    public var summary: String {
        var parts: [String] = []
        if let label { parts.append(label) } else if let oz { parts.append("\(BeerStyle.fmt(oz)) oz") }
        if let price { parts.append(String(format: "$%.2f", price)) }
        if let calories, calories > 0 { parts.append("\(Int(calories)) cal") }
        return parts.joined(separator: " · ")
    }
}

/// One beer on a venue's tap list.
public struct BrewTap: Codable, Hashable, Identifiable, Sendable {
    public var beerId: String
    public var name: String
    public var brewery: String?
    public var breweryCity: String?
    public var style: String?
    public var category: String?
    public var abv: Double?
    public var ibu: Double?
    public var menu: String?
    public var isLocal: Bool?
    public var pours: [BrewPour]?
    public var firstSeenAt: String?

    public var id: String { beerId }
    public var local: Bool { isLocal == true }
    public var styleInfo: BeerStyle? { BeerStyleMapper.style(for: style, category: category) }

    public init(beerId: String, name: String, brewery: String? = nil, breweryCity: String? = nil, style: String? = nil, category: String? = nil,
                abv: Double? = nil, ibu: Double? = nil, menu: String? = nil, isLocal: Bool? = nil, pours: [BrewPour]? = nil, firstSeenAt: String? = nil) {
        self.beerId = beerId
        self.name = name
        self.brewery = brewery
        self.breweryCity = breweryCity
        self.style = style
        self.category = category
        self.abv = abv
        self.ibu = ibu
        self.menu = menu
        self.isLocal = isLocal
        self.pours = pours
        self.firstSeenAt = firstSeenAt
    }

    /// "Hazy IPA · 6.8% · Asheville, NC"
    public var subtitle: String {
        BrewText.subtitle(style: styleInfo?.name ?? style, abv: abv, place: breweryCity)
    }
}

public struct BrewVenue: Codable, Hashable, Identifiable, Sendable {
    public var globalPlaceId: String
    public var name: String?
    public var onTapCount: Int
    public var changedAt: String?
    public var id: String { globalPlaceId }
}

public struct BrewVenuesResponse: Codable, Sendable { public var venues: [BrewVenue] }

public struct BrewTapsResponse: Codable, Sendable {
    public var globalPlaceId: String
    public var taps: [BrewTap]
    public var changedAt: String?
}

/// A catalog beer as its page shows it.
public struct BrewBeer: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var brewery: String?
    public var breweryCity: String?
    public var style: String?
    public var category: String?
    public var abv: Double?
    public var ibu: Double?
    /// The brewery's own words, shown credited to them.
    public var breweryDescription: String?
    /// Ours, written once when the brewery's text was thin; labelled as ours.
    public var tastingNote: String?
    public var ratingsCount: Int?

    public init(id: String, name: String, brewery: String? = nil, breweryCity: String? = nil, style: String? = nil, category: String? = nil,
                abv: Double? = nil, ibu: Double? = nil, breweryDescription: String? = nil, tastingNote: String? = nil, ratingsCount: Int? = nil) {
        self.id = id
        self.name = name
        self.brewery = brewery
        self.breweryCity = breweryCity
        self.style = style
        self.category = category
        self.abv = abv
        self.ibu = ibu
        self.breweryDescription = breweryDescription
        self.tastingNote = tastingNote
        self.ratingsCount = ratingsCount
    }

    public var styleInfo: BeerStyle? { BeerStyleMapper.style(for: style, category: category) }
}

public struct BrewOnTap: Codable, Hashable, Sendable {
    public var globalPlaceId: String
    public var name: String?
    public var menu: String?
    public var pours: [BrewPour]?
}

public struct BrewBeerResponse: Codable, Sendable {
    public var beer: BrewBeer
    public var onTapAt: [BrewOnTap]
}

public struct BrewSearchResponse: Codable, Sendable { public var beers: [BrewBeer] }

// MARK: - The person's settings document (`brews`)

public struct BrewBeerRef: Codable, Hashable, Identifiable, Sendable {
    public var beerId: String
    public var name: String
    public var brewery: String?
    public var style: String?
    public var addedAt: Date

    public var id: String { beerId }

    public init(beerId: String, name: String, brewery: String?, style: String?, addedAt: Date = Date()) {
        self.beerId = beerId
        self.name = name
        self.brewery = brewery
        self.style = style
        self.addedAt = addedAt
    }
}

/// Today's beer, pinned to the day so the card doesn't re-roll on every render.
public struct BrewPick: Codable, Hashable, Sendable {
    public var day: DayKey
    public var beerId: String
    public var name: String
    public var brewery: String?
    public var style: String?
    public var category: String?
    public var abv: Double?
    public var venueId: String?
    public var venueName: String?

    public init(day: DayKey, tap: BrewTap, venue: BrewVenue?) {
        self.day = day
        beerId = tap.beerId
        name = tap.name
        brewery = tap.brewery
        style = tap.style
        category = tap.category
        abv = tap.abv
        venueId = venue?.globalPlaceId
        venueName = venue?.name
    }
}

public struct BrewsSettings: WidgetModel {
    /// "I'm of legal drinking age", asked once before anything else.
    public var ageConfirmed: Bool
    public var beerOfTheDay: BrewPick?
    /// Recent beer-of-the-day ids so tomorrow brings something new; capped
    /// because it only exists for variety.
    public var recentPickIds: [String]
    /// Beers to try. Never trimmed.
    public var wantList: [BrewBeerRef]
    /// The audience picked last time, the default for the next rating.
    public var lastAudience: BrewAudience?
    /// Entries deleted on this phone the server hasn't heard about yet.
    public var pendingDeletes: [String] = []
    /// The month of the first entry: how far back "Show earlier" goes.
    public var firstMonth: MonthKey?

    public static let recentLimit = 30
    public static var empty: BrewsSettings { BrewsSettings(ageConfirmed: false, beerOfTheDay: nil, recentPickIds: [], wantList: []) }

    public init(ageConfirmed: Bool, beerOfTheDay: BrewPick?, recentPickIds: [String], wantList: [BrewBeerRef]) {
        self.ageConfirmed = ageConfirmed
        self.beerOfTheDay = beerOfTheDay
        self.recentPickIds = recentPickIds
        self.wantList = wantList
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ageConfirmed = (try? c.decode(Bool.self, forKey: .ageConfirmed)) ?? false
        beerOfTheDay = try? c.decodeIfPresent(BrewPick.self, forKey: .beerOfTheDay)
        recentPickIds = (try? c.decode([String].self, forKey: .recentPickIds)) ?? []
        wantList = (try? c.decode([BrewBeerRef].self, forKey: .wantList)) ?? []
        lastAudience = try? c.decodeIfPresent(BrewAudience.self, forKey: .lastAudience)
        pendingDeletes = (try? c.decode([String].self, forKey: .pendingDeletes)) ?? []
        firstMonth = try? c.decodeIfPresent(MonthKey.self, forKey: .firstMonth)
    }

    /// Another device saved first: the want lists are unioned (nothing a person
    /// added is dropped), the age confirm sticks once given.
    public static func merge(local: BrewsSettings, remote: BrewsSettings) -> BrewsSettings {
        var merged = local
        merged.ageConfirmed = local.ageConfirmed || remote.ageConfirmed
        let ids = Set(local.wantList.map(\.beerId))
        merged.wantList += remote.wantList.filter { !ids.contains($0.beerId) }
        if merged.beerOfTheDay == nil { merged.beerOfTheDay = remote.beerOfTheDay }
        merged.pendingDeletes = Array(Set(local.pendingDeletes).union(remote.pendingDeletes)).sorted()
        if merged.lastAudience == nil { merged.lastAudience = remote.lastAudience }
        merged.firstMonth = [local.firstMonth, remote.firstMonth].compactMap { $0 }.min()
        return merged
    }

    public func wants(_ beerId: String) -> Bool { wantList.contains { $0.beerId == beerId } }

    public mutating func toggleWant(_ ref: BrewBeerRef) {
        if let i = wantList.firstIndex(where: { $0.beerId == ref.beerId }) { wantList.remove(at: i) } else { wantList.append(ref) }
    }

    public mutating func notePick(_ pick: BrewPick) {
        beerOfTheDay = pick
        recentPickIds.removeAll { $0 == pick.beerId }
        recentPickIds.append(pick.beerId)
        if recentPickIds.count > Self.recentLimit { recentPickIds.removeFirst(recentPickIds.count - Self.recentLimit) }
    }
}

// MARK: - Display text

public enum BrewText {
    public static func abv(_ value: Double?) -> String? {
        guard let value, value > 0 else { return nil }
        return "\(BeerStyle.fmt(value))%"
    }

    public static func subtitle(style: String?, abv value: Double?, place: String?) -> String {
        [style, abv(value), place].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// "Local (1st Floor)" → "Local · 1st Floor"
    public static func menu(_ name: String?) -> String? {
        guard let name, !name.isEmpty else { return nil }
        return name.replacingOccurrences(of: " (", with: " · ").replacingOccurrences(of: ")", with: "")
    }
}

// MARK: - Share card

public extension WidgetShareCardContent {
    /// Today's beer: "🍺 Beer of the day" · name · brewery, style, ABV · where.
    static func brews(name: String, brewery: String?, style: String?, abv: Double?, venue: String?) -> WidgetShareCardContent {
        WidgetShareCardContent(
            kicker: "🍺 Beer of the day",
            headline: name,
            detail: [[brewery, style, BrewText.abv(abv)].compactMap { $0 }.joined(separator: " · ").nilIfEmptyBrews,
                     venue.map { "On tap at \($0)" }].compactMap { $0 }.joined(separator: "\n").nilIfEmptyBrews,
            linkTitle: "Beer of the day: \(name) 🍺")
    }
}

extension String {
    var nilIfEmptyBrews: String? { isEmpty ? nil : self }
}
