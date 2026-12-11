import Foundation
import Testing
@testable import FavWidgetsCore

/// How Are You health (Wes, 2026-12-11): the dashboard's numbers, their tone
/// against the person's usual, and the Apple Health upload rows.
struct CareHealthTests {
    @Test func dashboardDecodesAndFindsLastNight() throws {
        let json = """
        {"planId":"p","parentName":"Sal","sharing":true,"today":"2026-12-11",
         "days":[{"day":"2026-12-10","sleepScore":80,"sleepMinutes":440,"lowestHeartRate":55,"sources":["oura"]},
                 {"day":"2026-12-11","steps":1200}],
         "usual":{"sleepScore":78,"lowestHeartRate":54,"sleepMinutes":450},
         "connections":{"oura":{"connected":true,"lastSyncAt":"2026-12-11T13:00:00.000Z"},"appleHealth":{"connected":false}},
         "headsUps":[{"dayKey":"2026-12-11","texts":["Rough night"]}]}
        """
        let d = try JSONDecoder().decode(CareHealthDashboard.self, from: Data(json.utf8))
        #expect(d.lastNight?.day == "2026-12-10")       // today has only steps so far
        #expect(d.usual(.restingHeartRate) == 54)
        #expect(d.usual(.temperature) == nil)
        #expect(d.headsUps.first?.texts == ["Rough night"])
        let sparse = try JSONDecoder().decode(CareHealthDashboard.self, from: Data(#"{"sharing":false}"#.utf8))
        #expect(sparse.days.isEmpty && sparse.lastNight == nil)
    }

    @Test func formatsEachMetric() {
        #expect(CareHealthMetric.sleepTime.format(445) == "7h 25m")
        #expect(CareHealthMetric.restingHeartRate.format(54.6) == "55 bpm")
        #expect(CareHealthMetric.temperature.format(0.34) == "+0.3°C")
        #expect(CareHealthMetric.steps.format(6400) == "6,400")
        #expect(CareHealthFormat.usualLine(.sleepScore, usual: 78) == "usually 78")
    }

    @Test func toneComparesWithTheirUsual() {
        #expect(CareHealthFormat.tone(.sleepScore, value: 79, usual: 78) == .usual)
        #expect(CareHealthFormat.tone(.sleepScore, value: 60, usual: 78) == .low)
        #expect(CareHealthFormat.tone(.sleepScore, value: 92, usual: 78) == .good)
        #expect(CareHealthFormat.tone(.restingHeartRate, value: 64, usual: 54) == .low)   // up is bad
        #expect(CareHealthFormat.tone(.restingHeartRate, value: 50, usual: 58) == .good)
        #expect(CareHealthFormat.tone(.temperature, value: 1.2, usual: nil) == .low)
        #expect(CareHealthFormat.tone(.steps, value: 6200, usual: 6000) == .usual)
    }

    @Test func appleHealthRowsJoinNightsAndDays() {
        let night = SleepNight(day: DayKey(rawValue: "2026-12-10"), bedtime: Date(timeIntervalSince1970: 0), wakeTime: Date(timeIntervalSince1970: 8 * 3600),
                               asleepMinutes: 430, awakeMinutes: 20, deepMinutes: 60, remMinutes: 90, coreMinutes: 280, source: .health)
        let rows = AppleHealthDays.build(nights: [night], daily: [
            "2026-12-10": ["restingHeartRate": 56, "steps": 7000, "spo2": 0.96],
            "2026-12-09": ["steps": 5000]
        ]) { _ in "T" }
        #expect(rows.map(\.day) == ["2026-12-10", "2026-12-09"])
        #expect(rows[0].sleepMinutes == 430 && rows[0].lightMinutes == 280 && rows[0].spo2 == 96)
        #expect((rows[0].body["steps"] as? Double) == 7000)
        #expect(rows[0].body["averageHrv"] == nil)
        #expect(AppleHealthDays.build(nights: [], daily: ["2026-12-01": [:]]) { _ in "" }.isEmpty)
    }
}
