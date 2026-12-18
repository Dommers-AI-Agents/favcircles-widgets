import Foundation
import FavWidgetsCore

/// Two made-up runs drawn on FavRun's page before the person has run with it
/// (Wes, 2026-12-18: "No page should ever be empty"). View-only constants:
/// never saved to the person's runs.
enum RunExamples {
    /// A loop around a park in Charlotte (the app's default city).
    private static func loop(centerLat: Double, centerLon: Double, radiusMeters: Double, stretch: Double, points: Int = 48) -> String {
        let latPerMeter = 1 / 111_000.0
        let lonPerMeter = 1 / (111_000.0 * cos(centerLat * .pi / 180))
        let coords: [(Double, Double)] = (0...points).map { i in
            let t = Double(i) / Double(points) * 2 * .pi
            // A little wobble so it looks like streets, not a circle
            let r = radiusMeters * (1 + 0.08 * sin(t * 5))
            return (centerLat + r * stretch * sin(t) * latPerMeter, centerLon + r * cos(t) * lonPerMeter)
        }
        return RunGeo.encode(coords)
    }

    /// Built once, so the maps aren't rebuilt on every redraw.
    static let runs: [RunRecord] = make(now: Date())

    private static func make(now: Date) -> [RunRecord] {
        let day: TimeInterval = 24 * 60 * 60
        let first = now.addingTimeInterval(-1 * day)
        let second = now.addingTimeInterval(-3 * day)
        return [
            RunRecord(id: "example-1", startedAt: first, endedAt: first.addingTimeInterval(1640),
                      movingSeconds: 1600, distanceMeters: 5000,
                      route: loop(centerLat: 35.1935, centerLon: -80.8455, radiusMeters: 780, stretch: 0.8),
                      splitsMile: [522, 515, 508], splitsKm: [326, 322, 320, 318, 314],
                      efforts: ["1k": 314, "1mi": 508, "5k": 1600], calories: 340),
            RunRecord(id: "example-2", startedAt: second, endedAt: second.addingTimeInterval(2790),
                      movingSeconds: 2730, distanceMeters: 8047,
                      route: loop(centerLat: 35.2050, centerLon: -80.8300, radiusMeters: 1250, stretch: 1.3),
                      splitsMile: [552, 548, 545, 540, 538], splitsKm: [342, 340, 339, 337, 336, 335, 334, 333],
                      efforts: ["1k": 333, "1mi": 538, "5k": 1690], calories: 560)
        ]
    }
}
