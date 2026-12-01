import Foundation

// Rider garage + Rider Builds (2026-12-01). KnightATV: "For riders to show off
// their builds. Keep track of what they have done to their vehicles and where
// they have gone riding. And of course some way to shop at knight ATV."
//
// The garage is the rider's own (`widgets/garage`): it stays theirs if they
// remove a store's widget. A store's wall (`widgets/stores/<id>/builds`) shows
// only what a rider shared there: never cost or notes, and ride places only
// when the rider turned them on.

/// What kind of machine it is; drives the icon and the editor's picker.
public enum RiderVehicleKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case atv, utv, dirtbike, motorcycle, truck, jeep, snowmobile, other

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .atv: return "ATV / quad"
        case .utv: return "UTV / side-by-side"
        case .dirtbike: return "Dirt bike"
        case .motorcycle: return "Motorcycle"
        case .truck: return "Truck"
        case .jeep: return "Jeep / 4x4"
        case .snowmobile: return "Snowmobile"
        case .other: return "Other"
        }
    }

    public var symbolName: String {
        switch self {
        case .atv, .utv, .jeep: return "car.side.fill"
        case .dirtbike, .motorcycle: return "motorcycle"
        case .truck: return "truck.pickup.side.fill"
        case .snowmobile: return "snowflake"
        case .other: return "wrench.and.screwdriver.fill"
        }
    }

    /// Unknown kinds from a newer server read as "other".
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = RiderVehicleKind(rawValue: raw) ?? .other
    }
}

/// One build-log entry: a part, a mod, a service.
public struct RiderMod: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    /// yyyy-MM-dd
    public var date: String
    public var notes: String
    public var cost: Double?
    public var photoUrl: String?
    /// The store the part came from (a flag, never a link)
    public var boughtAtVenueId: String?

    public init(id: String = "", title: String = "", date: String = "", notes: String = "", cost: Double? = nil,
                photoUrl: String? = nil, boughtAtVenueId: String? = nil) {
        self.id = id; self.title = title; self.date = date; self.notes = notes; self.cost = cost
        self.photoUrl = photoUrl; self.boughtAtVenueId = boughtAtVenueId
    }

    private enum CodingKeys: String, CodingKey { case id, title, date, notes, cost, photoUrl, boughtAtVenueId }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        cost = try c.decodeIfPresent(Double.self, forKey: .cost)
        photoUrl = try c.decodeIfPresent(String.self, forKey: .photoUrl)
        boughtAtVenueId = try c.decodeIfPresent(String.self, forKey: .boughtAtVenueId)
    }

    /// The body the server takes (create and edit).
    public var body: [String: Any] {
        var out: [String: Any] = ["title": title, "date": date, "notes": notes]
        out["cost"] = cost ?? NSNull()
        out["photoUrl"] = photoUrl ?? NSNull()
        out["boughtAtVenueId"] = boughtAtVenueId ?? NSNull()
        return out
    }
}

/// A rider's vehicle, as its owner sees it (everything).
public struct RiderVehicle: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var nickname: String
    public var make: String
    public var model: String
    public var year: Int?
    public var kind: RiderVehicleKind
    public var photoUrl: String?
    public var mods: [RiderMod]
    public var rideCount: Int
    public var sharedVenueIds: [String]
    public var showRides: Bool

    public init(id: String = "", nickname: String = "", make: String = "", model: String = "", year: Int? = nil,
                kind: RiderVehicleKind = .atv, photoUrl: String? = nil, mods: [RiderMod] = [], rideCount: Int = 0,
                sharedVenueIds: [String] = [], showRides: Bool = false) {
        self.id = id; self.nickname = nickname; self.make = make; self.model = model; self.year = year
        self.kind = kind; self.photoUrl = photoUrl; self.mods = mods; self.rideCount = rideCount
        self.sharedVenueIds = sharedVenueIds; self.showRides = showRides
    }

    private enum CodingKeys: String, CodingKey { case id, nickname, make, model, year, kind, photoUrl, mods, rideCount, sharedVenueIds, showRides }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? ""
        make = try c.decodeIfPresent(String.self, forKey: .make) ?? ""
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? ""
        year = try c.decodeIfPresent(Int.self, forKey: .year)
        kind = try c.decodeIfPresent(RiderVehicleKind.self, forKey: .kind) ?? .other
        photoUrl = try c.decodeIfPresent(String.self, forKey: .photoUrl)
        mods = try c.decodeIfPresent([RiderMod].self, forKey: .mods) ?? []
        rideCount = try c.decodeIfPresent(Int.self, forKey: .rideCount) ?? 0
        sharedVenueIds = try c.decodeIfPresent([String].self, forKey: .sharedVenueIds) ?? []
        showRides = try c.decodeIfPresent(Bool.self, forKey: .showRides) ?? false
    }

    public var body: [String: Any] {
        var out: [String: Any] = ["nickname": nickname, "make": make, "model": model, "kind": kind.rawValue]
        out["year"] = year ?? NSNull()
        out["photoUrl"] = photoUrl ?? NSNull()
        return out
    }

    public func isShared(at venueId: String?) -> Bool {
        guard let venueId else { return false }
        return sharedVenueIds.contains(venueId)
    }
}

/// One ride: a named place on a day. Never a route.
public struct RiderRide: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var vehicleId: String?
    public var placeName: String
    public var globalPlaceId: String?
    public var date: String
    public var miles: Double?
    public var notes: String
    public var photoUrl: String?

    public init(id: String = "", vehicleId: String? = nil, placeName: String = "", globalPlaceId: String? = nil,
                date: String = "", miles: Double? = nil, notes: String = "", photoUrl: String? = nil) {
        self.id = id; self.vehicleId = vehicleId; self.placeName = placeName; self.globalPlaceId = globalPlaceId
        self.date = date; self.miles = miles; self.notes = notes; self.photoUrl = photoUrl
    }

    private enum CodingKeys: String, CodingKey { case id, vehicleId, placeName, globalPlaceId, date, miles, notes, photoUrl }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        vehicleId = try c.decodeIfPresent(String.self, forKey: .vehicleId)
        placeName = try c.decodeIfPresent(String.self, forKey: .placeName) ?? ""
        globalPlaceId = try c.decodeIfPresent(String.self, forKey: .globalPlaceId)
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        miles = try c.decodeIfPresent(Double.self, forKey: .miles)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        photoUrl = try c.decodeIfPresent(String.self, forKey: .photoUrl)
    }

    public var body: [String: Any] {
        var out: [String: Any] = ["placeName": placeName, "date": date, "notes": notes]
        out["vehicleId"] = vehicleId ?? NSNull()
        out["globalPlaceId"] = globalPlaceId ?? NSNull()
        out["miles"] = miles ?? NSNull()
        out["photoUrl"] = photoUrl ?? NSNull()
        return out
    }
}

/// `GET widgets/garage`
public struct RiderGarage: Codable, Sendable, Equatable {
    public var vehicles: [RiderVehicle]
    public var rides: [RiderRide]

    public init(vehicles: [RiderVehicle] = [], rides: [RiderRide] = []) {
        self.vehicles = vehicles; self.rides = rides
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        vehicles = try c.decodeIfPresent([RiderVehicle].self, forKey: .vehicles) ?? []
        rides = try c.decodeIfPresent([RiderRide].self, forKey: .rides) ?? []
    }

    public func rides(for vehicleId: String) -> [RiderRide] { rides.filter { $0.vehicleId == vehicleId } }
}

/// A build on a store's wall: what the rider shared there, nothing more.
public struct RiderBuild: Codable, Sendable, Equatable, Identifiable {
    public struct Mod: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var date: String
        public var photoUrl: String?
        public var boughtHere: Bool
        public init(id: String, title: String, date: String, photoUrl: String? = nil, boughtHere: Bool = false) {
            self.id = id; self.title = title; self.date = date; self.photoUrl = photoUrl; self.boughtHere = boughtHere
        }
    }
    public struct Ride: Codable, Sendable, Equatable, Hashable {
        public var placeName: String
        public var date: String
    }

    public var id: String
    public var authorId: String
    public var authorName: String
    public var authorPhotoUrl: String?
    public var nickname: String
    public var make: String
    public var model: String
    public var year: Int?
    public var kind: RiderVehicleKind
    public var photoUrl: String?
    public var mods: [Mod]
    public var modCount: Int
    public var boughtHereCount: Int
    public var rideCount: Int
    public var rides: [Ride]
    public var isMine: Bool

    public init(id: String, authorId: String = "", authorName: String = "A rider", authorPhotoUrl: String? = nil,
                nickname: String = "", make: String = "", model: String = "", year: Int? = nil, kind: RiderVehicleKind = .atv,
                photoUrl: String? = nil, mods: [Mod] = [], modCount: Int = 0, boughtHereCount: Int = 0, rideCount: Int = 0,
                rides: [Ride] = [], isMine: Bool = false) {
        self.id = id; self.authorId = authorId; self.authorName = authorName; self.authorPhotoUrl = authorPhotoUrl
        self.nickname = nickname; self.make = make; self.model = model; self.year = year; self.kind = kind
        self.photoUrl = photoUrl; self.mods = mods; self.modCount = modCount; self.boughtHereCount = boughtHereCount
        self.rideCount = rideCount; self.rides = rides; self.isMine = isMine
    }

    private enum CodingKeys: String, CodingKey {
        case id, authorId, authorName, authorPhotoUrl, nickname, make, model, year, kind, photoUrl, mods, modCount,
             boughtHereCount, rideCount, rides, isMine
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        authorId = try c.decodeIfPresent(String.self, forKey: .authorId) ?? ""
        authorName = try c.decodeIfPresent(String.self, forKey: .authorName) ?? "A rider"
        authorPhotoUrl = try c.decodeIfPresent(String.self, forKey: .authorPhotoUrl)
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? ""
        make = try c.decodeIfPresent(String.self, forKey: .make) ?? ""
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? ""
        year = try c.decodeIfPresent(Int.self, forKey: .year)
        kind = try c.decodeIfPresent(RiderVehicleKind.self, forKey: .kind) ?? .other
        photoUrl = try c.decodeIfPresent(String.self, forKey: .photoUrl)
        mods = try c.decodeIfPresent([Mod].self, forKey: .mods) ?? []
        modCount = try c.decodeIfPresent(Int.self, forKey: .modCount) ?? mods.count
        boughtHereCount = try c.decodeIfPresent(Int.self, forKey: .boughtHereCount) ?? 0
        rideCount = try c.decodeIfPresent(Int.self, forKey: .rideCount) ?? 0
        rides = try c.decodeIfPresent([Ride].self, forKey: .rides) ?? []
        isMine = try c.decodeIfPresent(Bool.self, forKey: .isMine) ?? false
    }
}

/// The words the garage and the wall use, kept here so they're tested.
public enum RiderGarageCopy {
    /// "Raptor", else "2021 Yamaha Raptor 700R", else "My ride".
    public static func title(nickname: String, year: Int?, make: String, model: String) -> String {
        let name = nickname.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { return name }
        let spec = specs(year: year, make: make, model: model)
        return spec.isEmpty ? "My ride" : spec
    }

    /// "2021 Yamaha Raptor 700R" (whatever parts there are).
    public static func specs(year: Int?, make: String, model: String) -> String {
        [year.map(String.init), make, model]
            .compactMap { $0?.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// The subtitle under a named ride: its specs, when it has a nickname.
    public static func subtitle(nickname: String, year: Int?, make: String, model: String) -> String? {
        guard !nickname.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let spec = specs(year: year, make: make, model: model)
        return spec.isEmpty ? nil : spec
    }

    /// "3 mods · 12 rides"
    public static func stats(mods: Int, rides: Int) -> String {
        "\(count(mods, "mod")) · \(count(rides, "ride"))"
    }

    public static func count(_ n: Int, _ noun: String) -> String { "\(n) \(n == 1 ? noun : noun + "s")" }

    /// "2 parts from KnightATV"
    public static func boughtHere(_ n: Int, store: String) -> String? {
        n > 0 ? "\(count(n, "part")) from \(store)" : nil
    }

    /// "$189.99", "$40" (whole dollars without cents).
    public static func cost(_ value: Double?) -> String? {
        guard let value, value > 0 else { return nil }
        if value.rounded() == value { return "$\(Int(value))" }
        return String(format: "$%.2f", value)
    }

    /// Total spent on one vehicle's logged parts.
    public static func totalSpent(_ mods: [RiderMod]) -> String? {
        cost(mods.compactMap(\.cost).reduce(0, +))
    }

    /// yyyy-MM-dd for a day in the given calendar.
    public static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// The day back as a Date (noon, so time zones can't shift it).
    public static func date(_ day: String, calendar: Calendar = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// "Nov 22, 2026"
    public static func display(_ day: String, calendar: Calendar = .current) -> String {
        guard let date = date(day, calendar: calendar) else { return day }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: date)
    }

    /// Distinct places a list of rides went, most recent first.
    public static func places(_ rides: [RiderRide]) -> [String] {
        var seen = Set<String>()
        return rides.map(\.placeName).filter { seen.insert($0.lowercased()).inserted }
    }

    /// "31 mi"
    public static func miles(_ value: Double?) -> String? {
        guard let value, value > 0 else { return nil }
        return value.rounded() == value ? "\(Int(value)) mi" : String(format: "%.1f mi", value)
    }
}
