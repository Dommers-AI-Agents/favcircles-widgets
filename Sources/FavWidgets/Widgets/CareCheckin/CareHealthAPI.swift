import Foundation
import FavWidgetsCore
#if canImport(HealthKit) && os(iOS)
import HealthKit
#endif

enum CareHealthAPI {
    static func status(context: WidgetContext) async throws -> CareHealthStatus {
        try await context.api(.get, "widgets/health/status")
    }

    static func mine(context: WidgetContext) async throws -> CareHealthDashboard {
        let tz = TimeZone.current.identifier.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return try await context.api(.get, "widgets/health/mine?tz=\(tz)")
    }

    static func planDashboard(context: WidgetContext, planId: String) async throws -> CareHealthDashboard {
        try await context.api(.get, "widgets/care/plans/\(planId)/health")
    }

    static func connectOura(context: WidgetContext) async throws -> URL? {
        let response: CareHealthConnectResponse = try await context.api(.post, "widgets/health/oura/connect")
        return URL(string: response.url)
    }

    static func disconnectOura(context: WidgetContext) async throws {
        _ = try await context.apiData(.delete, "widgets/health/oura")
    }

    static func syncOura(context: WidgetContext) async throws {
        _ = try await context.apiData(.post, "widgets/health/oura/sync")
    }

    /// Health & Body notes to yourself (opt-in pushes); the zone dates them.
    static func setNotes(context: WidgetContext, enabled: Bool) async throws {
        _ = try await context.apiData(.put, "widgets/health/prefs", body: ["notify": enabled, "timezone": TimeZone.current.identifier])
    }

    static func setSharing(context: WidgetContext, planId: String, enabled: Bool) async throws {
        _ = try await context.apiData(.put, "widgets/care/plans/\(planId)/health-sharing", body: ["enabled": enabled])
    }

    static func uploadAppleHealth(context: WidgetContext, days: [AppleHealthDayUpload]) async throws {
        guard !days.isEmpty else { return }
        _ = try await context.apiData(.post, "widgets/health/apple", body: ["days": days.map(\.body)])
    }
}

/// Reads the parent's Apple Health (read-only) and sends it up: sleep (the
/// Sleep widget's reader), resting heart rate, HRV, steps, active calories,
/// blood oxygen and breathing rate, one row per day. The Oura app writes
/// into Apple Health too, so this works with the ring or with just the phone.
enum CareHealthReader {
    private static let lastUploadKey = "care.health.appleUploadAt"
    private static let enabledKey = "care.health.appleEnabled"

    static var isAvailable: Bool { SleepHealthReader.isAvailable }

    /// This phone sends Apple Health (set when they tap Connect).
    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    #if canImport(HealthKit) && os(iOS)
    private static let store = HKHealthStore()
    private static let quantities: [(HKQuantityTypeIdentifier, String, HKUnit, HKStatisticsOptions)] = [
        (.restingHeartRate, "restingHeartRate", HKUnit.count().unitDivided(by: .minute()), .discreteAverage),
        (.heartRateVariabilitySDNN, "hrv", .secondUnit(with: .milli), .discreteAverage),
        (.stepCount, "steps", .count(), .cumulativeSum),
        (.activeEnergyBurned, "activeCalories", .kilocalorie(), .cumulativeSum),
        (.oxygenSaturation, "spo2", .percent(), .discreteAverage),
        (.respiratoryRate, "respiratoryRate", HKUnit.count().unitDivided(by: .minute()), .discreteAverage)
    ]
    #endif

    /// Apple's permission sheet (first time only). Health never says whether
    /// READ access was granted, so this just asks and the reads find out.
    static func requestAccess() async -> Bool {
        #if canImport(HealthKit) && os(iOS)
        guard isAvailable else { return false }
        var types: Set<HKObjectType> = [HKCategoryType(.sleepAnalysis)]
        for (id, _, _, _) in quantities { types.insert(HKQuantityType(id)) }
        do {
            try await store.requestAuthorization(toShare: [], read: types)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    /// Reads the last `days` days and uploads them. `force` ignores the
    /// two-hour spacing (the Connect button, pull to refresh).
    static func syncIfDue(context: WidgetContext, days: Int = 30, force: Bool = false) async {
        guard isEnabled, isAvailable else { return }
        let last = UserDefaults.standard.double(forKey: lastUploadKey)
        if !force, last > 0, Date().timeIntervalSince1970 - last < 2 * 3600 { return }
        let nights = await SleepHealthReader.nights(days: days)
        let daily = await dailyValues(days: days)
        let iso = ISO8601DateFormatter()
        let rows = AppleHealthDays.build(nights: nights, daily: daily) { iso.string(from: $0) }
        do {
            try await CareHealthAPI.uploadAppleHealth(context: context, days: rows)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastUploadKey)
        } catch {
            // Offline: the next open tries again
        }
    }

    /// Per-day values keyed "YYYY-MM-DD".
    private static func dailyValues(days: Int) async -> [String: [String: Double]] {
        #if canImport(HealthKit) && os(iOS)
        let calendar = Calendar.current
        let end = Date()
        let start = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -days, to: end) ?? end)
        let keyFormat = DateFormatter()
        keyFormat.calendar = calendar
        keyFormat.dateFormat = "yyyy-MM-dd"
        var out: [String: [String: Double]] = [:]
        for (id, name, unit, option) in quantities {
            let type = HKQuantityType(id)
            let collection: HKStatisticsCollection? = await withCheckedContinuation { continuation in
                let query = HKStatisticsCollectionQuery(quantityType: type,
                                                        quantitySamplePredicate: HKQuery.predicateForSamples(withStart: start, end: end),
                                                        options: option, anchorDate: start, intervalComponents: DateComponents(day: 1))
                query.initialResultsHandler = { _, results, _ in continuation.resume(returning: results) }
                store.execute(query)
            }
            collection?.enumerateStatistics(from: start, to: end) { stats, _ in
                let quantity = option == .cumulativeSum ? stats.sumQuantity() : stats.averageQuantity()
                guard let quantity else { return }
                out[keyFormat.string(from: stats.startDate), default: [:]][name] = quantity.doubleValue(for: unit)
            }
        }
        return out
        #else
        return [:]
        #endif
    }
}
