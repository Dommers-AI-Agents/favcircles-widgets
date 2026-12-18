import SwiftUI
import FavWidgetsCore

/// The How Are You? page before anyone is on it: three steps, the notes the
/// "How it works" card carries, and a filled-in example drawn with the real
/// person rows. Fictional people; view-only constants, nothing saved or sent,
/// nothing tappable.
struct CareEmptyExample: View {
    let accent: Color
    let theme: WidgetTheme
    let calendar: Calendar

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                WidgetHowItWorks([
                    .init("heart.text.square", "Pick Mom or Dad. A short \"how are you?\" reaches their phone a few times a day."),
                    .init("hand.tap", "They answer with one tap, right from the Lock Screen."),
                    .init("bell.badge", "You see every answer, and hear about it if they go quiet."),
                ], accent: accent, theme: theme)
                Text("Invite brothers, sisters or anyone close to watch with you — your parent knows who's in, and can take anyone off.")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
                Text("They need Circles on their phone with notifications on, and you need to be connected.")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            }
            WidgetExampleSection(note: "The people you check on show up here instead.", theme: theme) {
                VStack(spacing: 10) {
                    ForEach(CareExamples.rows(calendar: calendar), id: \.name) { row in
                        CarePersonRow(name: row.name, chip: "Active", active: true, line: row.line,
                                      lineIsWarning: false, accent: accent, theme: theme) {
                            Text(row.family).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                        }
                    }
                }
            }
        }
    }
}

private enum CareExamples {
    struct Row { let name: String; let family: String; let line: String }

    static func rows(calendar: Calendar, now: Date = Date()) -> [Row] {
        let morning = now.addingTimeInterval(-50 * 60)
        let lastNight = calendar.date(byAdding: .day, value: -1,
                                      to: calendar.date(bySettingHour: 19, minute: 10, second: 0, of: now) ?? now) ?? now
        return [
            Row(name: "Mom", family: "Also watching: Sam",
                line: "Mom: Doing well 😊 · \(CareCopy.relative(morning, now: now, calendar: calendar))"),
            Row(name: "Dad", family: "Also watching: Sam, Jo",
                line: "Dad: Slept great · \(CareCopy.relative(lastNight, now: now, calendar: calendar))"),
        ]
    }
}
