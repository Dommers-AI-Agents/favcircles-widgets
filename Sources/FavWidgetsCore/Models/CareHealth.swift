import Foundation

// How Are You health (Wes, 2026-12-11): a parent's Oura ring and Apple Health,
// shared with their care team by the parent's choice. Server shapes from
// /api/widgets/health/* and /care/plans/:id/health, plus pure display rules.

/// One day (the morning you wake up). Oura's numbers where it has them, Apple Health filling in.
public struct CareHealthDay: Codable, Equatable, Identifiable, Sendable {
    public var day: String
    public var sleepScore: Double?
    public var readinessScore: Double?
    public var activityScore: Double?
    public var sleepMinutes: Double?
    public var deepMinutes: Double?
    public var remMinutes: Double?
    public var lightMinutes: Double?
    public var awakeMinutes: Double?
    public var efficiency: Double?
    public var bedtimeStart: String?
    public var bedtimeEnd: String?
    public var lowestHeartRate: Double?
    public var averageHeartRate: Double?
    public var restingHeartRate: Double?
    public var averageHrv: Double?
    public var temperatureDeviation: Double?
    public var spo2: Double?
    public var breathingIndex: Double?
    public var respiratoryRate: Double?
    public var steps: Double?
    public var activeCalories: Double?
    public var nonWearMinutes: Double?
    public var sources: [String]?

    public var id: String { day }

    public init(day: String) { self.day = day }

    public subscript(metric: CareHealthMetric) -> Double? {
        switch metric {
        case .sleepScore: return sleepScore
        case .readiness: return readinessScore
        case .sleepTime: return sleepMinutes
        case .restingHeartRate: return lowestHeartRate ?? restingHeartRate
        case .hrv: return averageHrv
        case .steps: return steps
        case .spo2: return spo2
        case .temperature: return temperatureDeviation
        }
    }

    /// Anything from the night itself (the ring was worn / the phone tracked sleep).
    public var hasNight: Bool { sleepMinutes != nil || sleepScore != nil || readinessScore != nil }
}

public struct CareHealthConnections: Codable, Equatable, Sendable {
    public struct Oura: Codable, Equatable, Sendable {
        public var connected: Bool
        public var lastSyncAt: String?
        public var needsReconnect: Bool?
        public var available: Bool?
    }
    public struct AppleHealth: Codable, Equatable, Sendable {
        public var connected: Bool
        public var lastUploadAt: String?
    }
    public var oura: Oura
    public var appleHealth: AppleHealth
}

public struct CareHealthHeadsUp: Codable, Equatable, Identifiable, Sendable {
    public var dayKey: String
    public var texts: [String]
    public var id: String { dayKey }
}

public struct CareHealthDashboard: Codable, Equatable, Sendable {
    public var planId: String?
    public var parentName: String?
    public var sharing: Bool?
    public var isParent: Bool?
    public var today: String?
    public var days: [CareHealthDay]
    public var usual: [String: Double]
    public var connections: CareHealthConnections?
    public var headsUps: [CareHealthHeadsUp]

    public init(days: [CareHealthDay] = [], usual: [String: Double] = [:], headsUps: [CareHealthHeadsUp] = []) {
        self.days = days
        self.usual = usual
        self.headsUps = headsUps
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        planId = try c.decodeIfPresent(String.self, forKey: .planId)
        parentName = try c.decodeIfPresent(String.self, forKey: .parentName)
        sharing = try c.decodeIfPresent(Bool.self, forKey: .sharing)
        isParent = try c.decodeIfPresent(Bool.self, forKey: .isParent)
        today = try c.decodeIfPresent(String.self, forKey: .today)
        days = (try? c.decode([CareHealthDay].self, forKey: .days)) ?? []
        usual = (try? c.decode([String: Double].self, forKey: .usual)) ?? [:]
        connections = try? c.decodeIfPresent(CareHealthConnections.self, forKey: .connections)
        headsUps = (try? c.decode([CareHealthHeadsUp].self, forKey: .headsUps)) ?? []
    }

    /// The most recent day with a night in it (last night, or the last one worn).
    public var lastNight: CareHealthDay? { days.last { $0.hasNight } }
    public var hasAnyData: Bool { !days.isEmpty }

    public func usual(_ metric: CareHealthMetric) -> Double? {
        switch metric {
        case .restingHeartRate: return usual["lowestHeartRate"] ?? usual["restingHeartRate"]
        default: return metric.usualKey.flatMap { usual[$0] }
        }
    }
}

public struct CareHealthStatus: Codable, Equatable, Sendable {
    public struct PlanSharing: Codable, Equatable, Identifiable, Sendable {
        public var planId: String
        public var ownerName: String?
        public var sharing: Bool
        public var id: String { planId }
    }
    public struct Prefs: Codable, Equatable, Sendable {
        /// Health & Body notes to yourself (opt-in pushes)
        public var notify: Bool
    }
    public var connections: CareHealthConnections
    public var prefs: Prefs?
    public var plans: [PlanSharing]
}

public struct CareHealthConnectResponse: Codable, Sendable { public var url: String }

// MARK: - Display

public enum CareHealthMetric: String, CaseIterable, Identifiable, Sendable {
    case sleepScore, readiness, sleepTime, restingHeartRate, hrv, steps, spo2, temperature

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .sleepScore: return "Sleep score"
        case .readiness: return "Readiness"
        case .sleepTime: return "Sleep"
        case .restingHeartRate: return "Resting heart rate"
        case .hrv: return "HRV"
        case .steps: return "Steps"
        case .spo2: return "Blood oxygen"
        case .temperature: return "Temperature"
        }
    }

    public var symbol: String {
        switch self {
        case .sleepScore: return "moon.zzz.fill"
        case .readiness: return "bolt.heart.fill"
        case .sleepTime: return "bed.double.fill"
        case .restingHeartRate: return "heart.fill"
        case .hrv: return "waveform.path.ecg"
        case .steps: return "figure.walk"
        case .spo2: return "lungs.fill"
        case .temperature: return "thermometer.medium"
        }
    }

    /// The server's `usual` key (median of the 14 days before).
    var usualKey: String? {
        switch self {
        case .sleepScore: return "sleepScore"
        case .readiness: return "readinessScore"
        case .sleepTime: return "sleepMinutes"
        case .restingHeartRate: return "lowestHeartRate"
        case .hrv: return "averageHrv"
        case .steps: return "steps"
        case .spo2: return "spo2"
        case .temperature: return nil   // already a deviation from their usual
        }
    }

    /// Up is good (scores, sleep, HRV, steps) or bad (resting heart rate).
    public var higherIsBetter: Bool? {
        switch self {
        case .restingHeartRate: return false
        case .temperature: return nil
        default: return true
        }
    }

    public func format(_ value: Double) -> String {
        switch self {
        case .sleepScore, .readiness: return "\(Int(value.rounded()))"
        case .sleepTime: return CareHealthFormat.duration(minutes: value)
        case .restingHeartRate: return "\(Int(value.rounded())) bpm"
        case .hrv: return "\(Int(value.rounded())) ms"
        case .steps: return CareHealthFormat.thousands(value)
        case .spo2: return "\(Int(value.rounded()))%"
        case .temperature: return String(format: "%+.1f°C", value)
        }
    }
}

public enum CareHealthFormat {
    public static func duration(minutes: Double) -> String {
        let m = Int(minutes.rounded())
        return "\(m / 60)h \(String(format: "%02d", m % 60))m"
    }

    public static func thousands(_ value: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: value.rounded())) ?? "\(Int(value))"
    }

    public enum Tone: Equatable, Sendable { case good, usual, low }

    /// How today compares with their usual: within ~5% (or 3 points/bpm) is usual.
    public static func tone(_ metric: CareHealthMetric, value: Double, usual: Double?) -> Tone {
        if metric == .temperature { return abs(value) >= 1 ? .low : .usual }
        guard let usual, let higherIsBetter = metric.higherIsBetter else { return .usual }
        let margin = max(abs(usual) * 0.05, metric == .steps ? 500 : 3)
        let diff = value - usual
        if abs(diff) <= margin { return .usual }
        return (diff > 0) == higherIsBetter ? .good : .low
    }

    /// "usually 7h 30m" / "usually 78".
    public static func usualLine(_ metric: CareHealthMetric, usual: Double?) -> String? {
        if metric == .temperature { return "vs their usual" }
        return usual.map { "usually \(metric.format($0))" }
    }

    /// "Synced 9:12 AM" / "Synced Tue 8:40 PM" from an ISO date.
    public static func synced(_ iso: String?, now: Date = Date(), calendar: Calendar = .current) -> String? {
        guard let iso, let date = parse(iso) else { return nil }
        let f = DateFormatter()
        f.dateFormat = calendar.isDate(date, inSameDayAs: now) ? "h:mm a" : "EEE h:mm a"
        return "Synced \(f.string(from: date))"
    }

    public static func parse(_ iso: String) -> Date? {
        let a = ISO8601DateFormatter()
        a.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return a.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    }

    /// "Wed, Dec 10" for a "YYYY-MM-DD" day.
    public static func dayLabel(_ day: String) -> String {
        let p = DateFormatter()
        p.dateFormat = "yyyy-MM-dd"
        p.locale = Locale(identifier: "en_US_POSIX")
        guard let d = p.date(from: day) else { return day }
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d"
        return f.string(from: d)
    }

    /// The points one chart draws: days with a value, oldest first.
    public static func series(_ days: [CareHealthDay], _ metric: CareHealthMetric) -> [(day: String, value: Double)] {
        days.compactMap { d in d[metric].map { (day: d.day, value: $0) } }
    }
}

/// An Apple Health day for upload (/widgets/health/apple). Built from what the
/// phone read; only the fields the server accepts.
public struct AppleHealthDayUpload: Encodable, Equatable, Sendable {
    public var day: String
    public var sleepMinutes: Double?
    public var deepMinutes: Double?
    public var remMinutes: Double?
    public var lightMinutes: Double?
    public var awakeMinutes: Double?
    public var restingHeartRate: Double?
    public var averageHrv: Double?
    public var steps: Double?
    public var activeCalories: Double?
    public var spo2: Double?
    public var respiratoryRate: Double?
    public var bedtimeStart: String?
    public var bedtimeEnd: String?

    public init(day: String) { self.day = day }

    public var isEmpty: Bool {
        [sleepMinutes, restingHeartRate, averageHrv, steps, spo2, respiratoryRate, activeCalories].allSatisfy { $0 == nil }
    }

    public var body: [String: Any] {
        var out: [String: Any] = ["day": day]
        let pairs: [(String, Double?)] = [("sleepMinutes", sleepMinutes), ("deepMinutes", deepMinutes), ("remMinutes", remMinutes),
            ("lightMinutes", lightMinutes), ("awakeMinutes", awakeMinutes), ("restingHeartRate", restingHeartRate),
            ("averageHrv", averageHrv), ("steps", steps), ("activeCalories", activeCalories), ("spo2", spo2), ("respiratoryRate", respiratoryRate)]
        for (k, v) in pairs { if let v { out[k] = (v * 10).rounded() / 10 } }
        if let bedtimeStart { out["bedtimeStart"] = bedtimeStart }
        if let bedtimeEnd { out["bedtimeEnd"] = bedtimeEnd }
        return out
    }
}

public enum AppleHealthDays {
    /// Joins nights and per-day readings into upload rows, newest first.
    /// SpO₂ from Apple Watch reads 0–1; it's sent as a percentage.
    public static func build(nights: [SleepNight], daily: [String: [String: Double]], iso: (Date) -> String) -> [AppleHealthDayUpload] {
        var rows: [String: AppleHealthDayUpload] = [:]
        for n in nights {
            var r = rows[n.day.rawValue] ?? AppleHealthDayUpload(day: n.day.rawValue)
            r.sleepMinutes = Double(n.asleepMinutes)
            r.awakeMinutes = Double(n.awakeMinutes)
            r.deepMinutes = n.deepMinutes.map(Double.init)
            r.remMinutes = n.remMinutes.map(Double.init)
            r.lightMinutes = n.coreMinutes.map(Double.init)
            r.bedtimeStart = iso(n.bedtime)
            r.bedtimeEnd = iso(n.wakeTime)
            rows[n.day.rawValue] = r
        }
        for (day, values) in daily {
            var r = rows[day] ?? AppleHealthDayUpload(day: day)
            r.restingHeartRate = values["restingHeartRate"] ?? r.restingHeartRate
            r.averageHrv = values["hrv"] ?? r.averageHrv
            r.steps = values["steps"] ?? r.steps
            r.activeCalories = values["activeCalories"] ?? r.activeCalories
            if let o = values["spo2"] { r.spo2 = o <= 1 ? o * 100 : o }
            r.respiratoryRate = values["respiratoryRate"] ?? r.respiratoryRate
            rows[day] = r
        }
        return rows.values.filter { !$0.isEmpty }.sorted { $0.day > $1.day }
    }
}
