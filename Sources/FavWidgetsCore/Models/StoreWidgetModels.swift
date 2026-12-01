import Foundation

/// Store widgets (Wes, 2026-11-30): "instead of stores having their own app,
/// a store creates their own widget inside of circles." One template, filled
/// in per store on the server (`/api/widgets/stores`). Widget ids are
/// `store-<slug>`; the synthetic `mystores` widget stacks them when a
/// customer has two or more.
public enum StoreWidgetIds {
    public static let prefix = "store-"
    /// "My Stores": the stack of every store widget not shown as its own card.
    public static let myStores = "mystores"

    public static func isStore(_ id: String) -> Bool {
        id.hasPrefix(prefix) && id.count > prefix.count && FavWidgetDescriptor.isValidId(id)
    }

    /// Store ids are fine; so is the stack itself.
    public static func isStoreOrStack(_ id: String) -> Bool { isStore(id) || id == myStores }

    /// The seen-hint key for a store's "get to us faster" coach.
    public static func coachHintKey(_ id: String) -> String { "store-coach:\(id)" }
}

/// What the tab needs to show a store's widget before its content loads:
/// the server's `StoreDescriptor`. Cached on the phone so a cold start from
/// the app-icon shortcut resolves offline.
public struct StoreWidgetSummary: Codable, Hashable, Sendable, Identifiable {
    public let widgetId: String
    public let venueId: String
    public let title: String
    public let subtitle: String
    public let symbolName: String
    public let accentHex: String
    public let coverUrl: URL?

    public var id: String { widgetId }

    public init(widgetId: String, venueId: String, title: String, subtitle: String,
                symbolName: String = "storefront.fill", accentHex: String = "#1F6FEB", coverUrl: URL? = nil) {
        self.widgetId = widgetId
        self.venueId = venueId
        self.title = title
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.accentHex = accentHex
        self.coverUrl = coverUrl
    }

    private enum CodingKeys: String, CodingKey { case widgetId, venueId, title, subtitle, symbolName, accentHex, coverUrl }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        widgetId = try c.decode(String.self, forKey: .widgetId)
        venueId = try c.decodeIfPresent(String.self, forKey: .venueId) ?? ""
        title = try c.decode(String.self, forKey: .title)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? StoreWidgetCopy.defaultSubtitle
        symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "storefront.fill"
        let hex = try c.decodeIfPresent(String.self, forKey: .accentHex) ?? "#1F6FEB"
        accentHex = hex.range(of: "^#[0-9A-Fa-f]{6}$", options: .regularExpression) != nil ? hex : "#1F6FEB"
        // A bad or empty URL is no cover, not a failed decode
        coverUrl = (try? c.decodeIfPresent(String.self, forKey: .coverUrl)).flatMap { $0.flatMap(URL.init(string:)) }
    }

    /// The tab's descriptor for this store. Never defaultEnabled: a store
    /// shows because the customer added it (its id is in their order).
    public var descriptor: FavWidgetDescriptor {
        FavWidgetDescriptor(
            id: widgetId, title: title, subtitle: subtitle, symbolName: symbolName, accentHex: accentHex,
            category: .social, storage: .none, defaultEnabled: false,
            shareBlurb: "\(title) on FavCircles: points, specials and where to find them, one tap from your Home Screen."
        )
    }
}

/// Everything a store's full page shows (`GET widgets/stores/:widgetId`).
public struct StoreWidgetPayload: Codable, Sendable, Equatable {
    public struct Store: Codable, Sendable, Equatable {
        public var widgetId: String
        public var venueId: String?
        public var title: String
        public var subtitle: String?
        public var coverUrl: String?
        public var about: String?
        public var website: String?
        public var phone: String?
        public var email: String?
        public var address: String?
        public var isVirtual: Bool?
        public var globalPlaceId: String?
        public var lat: Double?
        public var lng: Double?
    }

    public struct Sections: Codable, Sendable, Equatable {
        public var points: Bool
        public var specials: Bool
        public var events: Bool
        public var shop: Bool
        public var redeem: Bool
        public var alerts: Bool
        /// The rider's garage: vehicles, build log, rides (2026-12-01; a store turns it on)
        public var garage: Bool
        /// The store's Rider Builds wall (a store turns it on)
        public var builds: Bool

        public static let all = Sections(points: true, specials: true, events: true, shop: true, redeem: true, alerts: true)

        public init(points: Bool, specials: Bool, events: Bool, shop: Bool, redeem: Bool, alerts: Bool,
                    garage: Bool = false, builds: Bool = false) {
            self.points = points; self.specials = specials; self.events = events
            self.shop = shop; self.redeem = redeem; self.alerts = alerts
            self.garage = garage; self.builds = builds
        }

        private enum CodingKeys: String, CodingKey { case points, specials, events, shop, redeem, alerts, garage, builds }
        // A section the server leaves out is on (older servers, partial configs)
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            points = try c.decodeIfPresent(Bool.self, forKey: .points) ?? true
            specials = try c.decodeIfPresent(Bool.self, forKey: .specials) ?? true
            events = try c.decodeIfPresent(Bool.self, forKey: .events) ?? true
            shop = try c.decodeIfPresent(Bool.self, forKey: .shop) ?? true
            redeem = try c.decodeIfPresent(Bool.self, forKey: .redeem) ?? true
            alerts = try c.decodeIfPresent(Bool.self, forKey: .alerts) ?? true
            // These two are off unless the store turned them on
            garage = try c.decodeIfPresent(Bool.self, forKey: .garage) ?? false
            builds = try c.decodeIfPresent(Bool.self, forKey: .builds) ?? false
        }
    }

    public struct NextReward: Codable, Sendable, Equatable {
        public var title: String
        public var points: Int
    }

    public struct Me: Codable, Sendable, Equatable {
        public var added: Bool
        public var points: Int
        public var nextReward: NextReward?
        public var following: Bool
        public var alerts: Bool
        /// The store's team (or a super-user): may hide builds from the wall
        public var isTeam: Bool

        public init(added: Bool = false, points: Int = 0, nextReward: NextReward? = nil, following: Bool = false, alerts: Bool = false,
                    isTeam: Bool = false) {
            self.added = added; self.points = points; self.nextReward = nextReward
            self.following = following; self.alerts = alerts; self.isTeam = isTeam
        }

        private enum CodingKeys: String, CodingKey { case added, points, nextReward, following, alerts, isTeam }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            added = try c.decodeIfPresent(Bool.self, forKey: .added) ?? false
            points = try c.decodeIfPresent(Int.self, forKey: .points) ?? 0
            nextReward = try c.decodeIfPresent(NextReward.self, forKey: .nextReward)
            following = try c.decodeIfPresent(Bool.self, forKey: .following) ?? false
            alerts = try c.decodeIfPresent(Bool.self, forKey: .alerts) ?? false
            isTeam = try c.decodeIfPresent(Bool.self, forKey: .isTeam) ?? false
        }
    }

    public struct Special: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var title: String
        public var body: String?
        public var endsAt: String?
        public var imageUrl: String?
    }

    public struct Event: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var subtitle: String?
        public var date: String?
        public var globalPlaceId: String?
    }

    public struct ShopLink: Codable, Sendable, Equatable, Hashable {
        public var title: String
        public var url: String
        public init(title: String, url: String) { self.title = title; self.url = url }
    }

    /// A place the store suggests for logging a ride (its "places to ride" circle)
    public struct RideSpot: Codable, Sendable, Equatable, Hashable {
        public var title: String
        public var globalPlaceId: String?
        public init(title: String, globalPlaceId: String? = nil) { self.title = title; self.globalPlaceId = globalPlaceId }
    }

    public var store: Store
    public var sections: Sections
    public var me: Me
    public var specials: [Special]
    public var events: [Event]
    public var shop: [ShopLink]
    public var installUrl: String?
    public var rideSpots: [RideSpot]

    private enum CodingKeys: String, CodingKey { case store, sections, me, specials, events, shop, installUrl, rideSpots }

    public init(store: Store, sections: Sections = .all, me: Me = Me(), specials: [Special] = [], events: [Event] = [],
                shop: [ShopLink] = [], installUrl: String? = nil, rideSpots: [RideSpot] = []) {
        self.store = store; self.sections = sections; self.me = me
        self.specials = specials; self.events = events; self.shop = shop; self.installUrl = installUrl
        self.rideSpots = rideSpots
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        store = try c.decode(Store.self, forKey: .store)
        sections = try c.decodeIfPresent(Sections.self, forKey: .sections) ?? .all
        me = try c.decodeIfPresent(Me.self, forKey: .me) ?? Me()
        specials = try c.decodeIfPresent([Special].self, forKey: .specials) ?? []
        events = try c.decodeIfPresent([Event].self, forKey: .events) ?? []
        shop = try c.decodeIfPresent([ShopLink].self, forKey: .shop) ?? []
        installUrl = try c.decodeIfPresent(String.self, forKey: .installUrl)
        rideSpots = try c.decodeIfPresent([RideSpot].self, forKey: .rideSpots) ?? []
    }

    /// The link that installs this store's widget (the store's page).
    public var installURL: URL? {
        installUrl.flatMap(URL.init(string:)) ?? URL(string: "https://api.favcircles.com/app/widget/\(store.widgetId)")
    }
}

/// The words a store widget uses, kept out of the views so they're tested.
public enum StoreWidgetCopy {
    public static let defaultSubtitle = "Points, specials and more"

    /// The card's one line: points first (it's why people come back), then
    /// the top special, then the tagline.
    public static func cardLine(_ payload: StoreWidgetPayload?, fallback: String) -> String {
        guard let payload else { return fallback }
        var parts: [String] = []
        if payload.sections.points, payload.me.points > 0 { parts.append(points(payload.me.points)) }
        if payload.sections.specials, let special = payload.specials.first { parts.append(special.title) }
        return parts.isEmpty ? fallback : parts.joined(separator: " · ")
    }

    public static func points(_ value: Int) -> String { value == 1 ? "1 point" : "\(value) points" }

    /// "40 points to Free sticker pack", or "Ready: Free sticker pack".
    public static func nextReward(_ me: StoreWidgetPayload.Me) -> String? {
        guard let reward = me.nextReward else { return nil }
        let left = reward.points - me.points
        return left <= 0 ? "Ready: \(reward.title)" : "\(points(left)) to \(reward.title)"
    }

    /// 0...1 progress toward the next reward.
    public static func progress(_ me: StoreWidgetPayload.Me) -> Double {
        guard let reward = me.nextReward, reward.points > 0 else { return 0 }
        return min(1, max(0, Double(me.points) / Double(reward.points)))
    }

    /// A redemption code as typed: trimmed, upper-cased, no spaces or dashes.
    public static func normalizedCode(_ text: String) -> String {
        text.uppercased().filter { $0.isLetter || $0.isNumber }
    }
}

/// The four steps a store's customers follow (Wes: "instruct their customers
/// to install the app, the widget, add a shortcut to their widget, show them
/// how to use the long hold"). The first two are done by the time anyone
/// sees this inside the app.
public enum StoreCoachStep: Int, CaseIterable, Sendable {
    case installApp, addWidget, pinToIcon, holdIcon

    public var title: String {
        switch self {
        case .installApp: return "Get FavCircles"
        case .addWidget: return "Add the widget"
        case .pinToIcon: return "Pin it to the app icon"
        case .holdIcon: return "Press and hold the FavCircles icon"
        }
    }

    public func detail(store: String) -> String {
        switch self {
        case .installApp: return "Free on the App Store."
        case .addWidget: return "\(store) is on your Widgets tab."
        case .pinToIcon: return "Puts \(store) in the menu you get when you hold the icon."
        case .holdIcon: return "On your Home Screen, hold the icon, then tap \(store). You land right here."
        }
    }
}

public struct StoreCoachState: Equatable, Sendable {
    public var pinned: Bool
    public var triedHold: Bool

    public init(pinned: Bool, triedHold: Bool) {
        self.pinned = pinned
        self.triedHold = triedHold
    }

    public func isDone(_ step: StoreCoachStep) -> Bool {
        switch step {
        case .installApp, .addWidget: return true
        case .pinToIcon: return pinned
        case .holdIcon: return triedHold
        }
    }

    /// The step to act on now; nil = all done (the coach folds away).
    public var current: StoreCoachStep? { StoreCoachStep.allCases.first { !isDone($0) } }
    public var isComplete: Bool { current == nil }
}
