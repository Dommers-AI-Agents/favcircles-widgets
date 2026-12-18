import SwiftUI
import FavWidgetsCore

/// What Health & Body's Today tab looks like with a ring or Apple Health
/// connected, for someone with no data yet (Wes, 2026-12-18: "No page should
/// ever be empty"). View-only constants: never sent or saved.
struct HealthBodyExamples: View {
    let context: WidgetContext

    /// A good night, each number against a made-up usual.
    private static let tiles: [(metric: CareHealthMetric, value: Double, usual: Double)] = [
        (.sleepScore, 84, 79),
        (.sleepTime, 452, 430),
        (.readiness, 81, 77),
        (.restingHeartRate, 56, 58),
        (.hrv, 48, 44),
        (.steps, 8_420, 7_600)
    ]

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 20) {
            WidgetHowItWorks([
                .init("link", "Connect Apple Health or your Oura ring above."),
                .init("moon.zzz.fill", "Wake up to last night's sleep, heart rate and steps."),
                .init("chart.line.uptrend.xyaxis", "See each number next to your usual, and spot changes early.")
            ], accent: context.accent, theme: theme)

            WidgetExampleSection(note: "Your own numbers show up here after your first night with data.", theme: theme) {
                VStack(alignment: .leading, spacing: 10) {
                    WidgetUI.header("Last night", theme: theme)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(Self.tiles, id: \.metric) { tile in
                            CareHealthTile(context: context, metric: tile.metric, value: tile.value, usual: tile.usual)
                        }
                    }
                }
            }
        }
    }
}
