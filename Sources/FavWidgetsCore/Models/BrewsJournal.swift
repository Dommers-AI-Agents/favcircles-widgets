import Foundation

/// Who sees a rating. Followers = people who follow you and your connections.
public enum BrewAudience: String, Codable, CaseIterable, Sendable {
    case followers, connections, innerCircle, `private`

    public var label: String {
        switch self {
        case .followers: return "Followers & connections"
        case .connections: return "Connections"
        case .innerCircle: return "Inner Circle"
        case .private: return "Just me"
        }
    }

    public var symbol: String {
        switch self {
        case .followers: return "person.3.fill"
        case .connections: return "person.2.fill"
        case .innerCircle: return "star.circle.fill"
        case .private: return "lock.fill"
        }
    }
}

/// One beer the person had and rated. Lives in the month's shard
/// (`brews_YYYY-MM`), never pruned; mirrored to the server for the feed.
public struct BrewEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var beerId: String
    public var name: String
    public var brewery: String?
    public var style: String?
    public var abv: Double?
    public var aspects: BeerAspects
    public var notes: String?
    public var audience: BrewAudience
    public var audienceListId: String?
    public var place: WidgetPlaceRef?
    public var createdAt: Date
    /// When the server last took this version; nil = still to send.
    public var syncedAt: Date?

    public init(id: String = UUID().uuidString, beerId: String, name: String, brewery: String?, style: String?, abv: Double?,
                aspects: BeerAspects, notes: String?, audience: BrewAudience, audienceListId: String? = nil,
                place: WidgetPlaceRef?, createdAt: Date = Date(), syncedAt: Date? = nil) {
        self.id = id
        self.beerId = beerId
        self.name = name
        self.brewery = brewery
        self.style = style
        self.abv = abv
        self.aspects = aspects
        self.notes = notes
        self.audience = audience
        self.audienceListId = audienceListId
        self.place = place
        self.createdAt = createdAt
        self.syncedAt = syncedAt
    }

    public var score: Int { BeerScore.score(aspects) }
    public var band: BeerScoreBand { BeerScore.band(score) }
    public var styleInfo: BeerStyle? { BeerStyleMapper.style(for: style) }

    /// The PUT body for /widgets/brews/ratings/:id.
    public func uploadBody(iso: (Date) -> String) -> [String: Any] {
        var aspectBody: [String: Any] = ["overall": aspects.overall]
        if let v = aspects.look { aspectBody["look"] = v }
        if let v = aspects.aroma { aspectBody["aroma"] = v }
        if let v = aspects.taste { aspectBody["taste"] = v }
        if let v = aspects.feel { aspectBody["feel"] = v }
        var body: [String: Any] = ["beerId": beerId, "aspects": aspectBody, "audience": audience.rawValue, "createdAt": iso(createdAt)]
        if let notes, !notes.isEmpty { body["notes"] = notes }
        if let audienceListId { body["audienceListId"] = audienceListId }
        if let place { body["place"] = ["id": place.id, "name": place.name, "city": place.city ?? ""] }
        return body
    }
}

/// One month's shard.
public struct BrewsMonth: WidgetModel {
    public var entries: [BrewEntry]
    public static var empty: BrewsMonth { BrewsMonth(entries: []) }
    public init(entries: [BrewEntry]) { self.entries = entries }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entries = (try? c.decode([BrewEntry].self, forKey: .entries)) ?? []
    }

    /// Two devices saved: keep every entry from both, the newer edit of each.
    public static func merge(local: BrewsMonth, remote: BrewsMonth) -> BrewsMonth {
        var byId: [String: BrewEntry] = [:]
        for e in remote.entries { byId[e.id] = e }
        for e in local.entries {
            // An unsynced local edit is the newest; between two synced copies the later sync wins
            if let other = byId[e.id], let theirs = other.syncedAt, let ours = e.syncedAt, theirs > ours { continue }
            byId[e.id] = e
        }
        return BrewsMonth(entries: byId.values.sorted { $0.createdAt > $1.createdAt })
    }

    public mutating func upsert(_ entry: BrewEntry) {
        if let i = entries.firstIndex(where: { $0.id == entry.id }) { entries[i] = entry } else { entries.append(entry) }
        entries.sort { $0.createdAt > $1.createdAt }
    }

    public mutating func markSynced(_ id: String, at date: Date) {
        if let i = entries.firstIndex(where: { $0.id == id }) { entries[i].syncedAt = date }
    }
}

// MARK: - Stats & "Try next"

public struct BrewStats: Equatable, Sendable {
    public var count: Int
    public var uniqueBeers: Int
    public var breweries: Int
    public var averageScore: Int?
    public var averageAbv: Double?
    /// Best first; ties → most recent.
    public var topBeers: [BrewEntry]
    /// Style ids with how many and the average score, most loved first.
    public var topStyles: [(style: BeerStyle, count: Int, average: Int)]

    public static func == (a: BrewStats, b: BrewStats) -> Bool {
        a.count == b.count && a.uniqueBeers == b.uniqueBeers && a.breweries == b.breweries && a.averageScore == b.averageScore
            && a.averageAbv == b.averageAbv && a.topBeers == b.topBeers && a.topStyles.map(\.style.id) == b.topStyles.map(\.style.id)
    }

    public static func of(_ entries: [BrewEntry]) -> BrewStats {
        let abvs = entries.compactMap(\.abv)
        // A beer rated twice counts once, at its latest rating
        var latest: [String: BrewEntry] = [:]
        for e in entries.sorted(by: { $0.createdAt < $1.createdAt }) { latest[e.beerId] = e }
        let top = latest.values.sorted { $0.score != $1.score ? $0.score > $1.score : $0.createdAt > $1.createdAt }
        var styles: [String: (BeerStyle, [Int])] = [:]
        for e in latest.values { if let s = e.styleInfo { styles[s.id, default: (s, [])].1.append(e.score) } }
        let topStyles = styles.values
            .map { (style: $0.0, count: $0.1.count, average: BeerScore.average($0.1) ?? 0) }
            .sorted { $0.average != $1.average ? $0.average > $1.average : $0.count > $1.count }
        return BrewStats(
            count: entries.count,
            uniqueBeers: latest.count,
            breweries: Set(entries.compactMap { $0.brewery.map(BeerStyleMapper.fold) }).count,
            averageScore: BeerScore.average(entries.map(\.score)),
            averageAbv: abvs.isEmpty ? nil : (abvs.reduce(0, +) / Double(abvs.count) * 10).rounded() / 10,
            topBeers: Array(top.prefix(10)),
            topStyles: Array(topStyles.prefix(6))
        )
    }

    /// Styles the person rated well (average ≥ 85): drives beer of the day and Try next.
    public static func likedStyleIds(_ entries: [BrewEntry]) -> Set<String> {
        Set(of(entries).topStyles.filter { $0.average >= 85 }.map(\.style.id))
    }
}

public enum TryNextPicker {
    public struct Suggestion: Equatable, Sendable {
        public var style: BeerStyle
        public var because: BeerStyle
        public var onTap: [BrewTap]
    }

    /// For each style the person loved, the similar styles they haven't had,
    /// with beers on tap now in that style they haven't rated. Up to `limit`.
    public static func suggestions(entries: [BrewEntry], taps: [BrewTap], limit: Int = 4) -> [Suggestion] {
        let stats = BrewStats.of(entries)
        let tried = Set(entries.compactMap { $0.styleInfo?.id })
        let rated = Set(entries.map(\.beerId))
        var out: [Suggestion] = []
        var used = Set<String>()
        let loved = stats.topStyles.filter { $0.average >= 80 }.map(\.style)
        for source in loved {
            for id in source.similar where !tried.contains(id) && !used.contains(id) {
                guard let style = BeerStyleLibrary.style(id: id) else { continue }
                let onTap = taps.filter { $0.styleInfo?.id == id && !rated.contains($0.beerId) }
                out.append(Suggestion(style: style, because: source, onTap: Array(onTap.prefix(3))))
                used.insert(id)
                if out.count >= limit { return out }
            }
        }
        return out
    }
}

// MARK: - Social shapes (/api/widgets/brews/feed, /rating/…)

public struct BrewRatingBeer: Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var brewery: String?
    public var style: String?
    public var category: String?
    public var abv: Double?
    public var styleInfo: BeerStyle? { BeerStyleMapper.style(for: style, category: category) }
}

public struct BrewRatingPlace: Codable, Hashable, Sendable {
    public var globalPlaceId: String
    public var name: String
    public var city: String?
}

public struct BrewRatingRow: Codable, Hashable, Identifiable, Sendable {
    public var ratingId: String
    public var userId: String
    public var userName: String
    public var avatarUrl: String?
    public var mine: Bool?
    public var beer: BrewRatingBeer
    public var aspects: BeerAspects
    public var score: Int
    public var notes: String?
    public var place: BrewRatingPlace?
    public var createdAt: String
    public var cheersCount: Int
    public var commentsCount: Int
    public var cheered: Bool

    public var id: String { ratingId }
    public var isMine: Bool { mine == true }
    public var band: BeerScoreBand { BeerScore.band(score) }
}

public struct BrewFeedResponse: Codable, Sendable {
    public var ratings: [BrewRatingRow]
    public var hasMore: Bool
    public var next: String?
}

public struct BrewBeerRatingsResponse: Codable, Sendable {
    public var ratings: [BrewRatingRow]
    public var networkAverage: Int?
    public var networkCount: Int
}

public struct BrewRatingResponse: Codable, Sendable { public var rating: BrewRatingRow }

public struct BrewCheerResponse: Codable, Sendable {
    public var cheered: Bool
    public var cheersCount: Int
}

public struct BrewComment: Codable, Hashable, Identifiable, Sendable {
    public var commentId: String
    public var userId: String
    public var userName: String
    public var avatarUrl: String?
    public var text: String
    public var createdAt: String
    public var canDelete: Bool
    public var id: String { commentId }
}

public struct BrewCommentsResponse: Codable, Sendable { public var comments: [BrewComment] }

public struct BrewResolveResponse: Codable, Sendable { public var beer: BrewBeer }

public struct BrewUpcResponse: Codable, Sendable {
    public var beer: BrewBeer?
    public var source: String?
}

public struct BrewLabelDraft: Codable, Hashable, Sendable {
    public var name: String?
    public var brewery: String?
    public var style: String?
    public var abv: Double?
    public var unsure: Bool?
}

public struct BrewScanResponse: Codable, Sendable { public var draft: BrewLabelDraft }

public enum BrewTime {
    private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let plain = ISO8601DateFormatter()

    public static func parse(_ text: String) -> Date? { fractional.date(from: text) ?? plain.date(from: text) }
    public static func iso(_ date: Date) -> String { fractional.string(from: date) }

    /// "2h", "3d", "Dec 4" from an ISO date.
    public static func ago(_ iso: String, now: Date = Date()) -> String {
        guard let date = parse(iso) else { return "" }
        let seconds = max(0, now.timeIntervalSince(date))
        if seconds < 60 { return "now" }
        if seconds < 3600 { return "\(Int(seconds / 60))m" }
        if seconds < 86_400 { return "\(Int(seconds / 3600))h" }
        if seconds < 7 * 86_400 { return "\(Int(seconds / 86_400))d" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: date)
    }
}
