import SwiftUI
import FavWidgetsCore

/// The Wake Up page before any alarm is set: three steps and a filled-in
/// example drawn with the real alarm rows. View-only constants; never saved,
/// never scheduled, nothing tappable.
struct WakeUpEmptyExample: View {
    let accent: Color
    let theme: WidgetTheme
    let calendar: Calendar

    var body: some View {
        WidgetHowItWorks([
            .init("alarm", "Set a time and the days it rings."),
            .init("music.note", "Pick a station or playlist to wake up to."),
            .init("sun.max", "Tap Stop and your music starts. Snooze buys a few more minutes."),
        ], accent: accent, theme: theme)
        WidgetExampleSection(note: "Your own alarms show up here instead.", theme: theme) {
            VStack(spacing: 8) {
                ForEach(WakeUpExamples.alarms) { alarm in
                    WakeAlarmRow(time: AlarmClockPlan.timeText(alarm.minutes, calendar: calendar),
                                 detail: WakeUpExamples.detail(alarm, calendar: calendar),
                                 isOn: .constant(alarm.enabled), accent: accent, theme: theme) {}
                }
            }
        }
    }
}

private enum WakeUpExamples {
    static let station = MusicStation(id: "example-station", name: "Morning Coffee",
                                      link: "https://open.spotify.com/playlist/example")

    static let alarms: [WakeAlarm] = [
        WakeAlarm(id: "example-weekday", minutes: 6 * 60 + 45, days: [2, 3, 4, 5, 6], label: "Work",
                  stationId: station.id, enabled: true),
        WakeAlarm(id: "example-weekend", minutes: 8 * 60 + 30, days: [1, 7], label: "Slow morning",
                  stationId: station.id, enabled: false),
    ]

    /// The same line the real rows show: days · label · station.
    static func detail(_ alarm: WakeAlarm, calendar: Calendar) -> String {
        [AlarmClockPlan.daysText(alarm.days, calendar: calendar), alarm.label, station.name]
            .joined(separator: " · ")
    }
}
