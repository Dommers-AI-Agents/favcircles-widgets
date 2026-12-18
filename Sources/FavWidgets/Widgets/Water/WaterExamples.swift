import SwiftUI
import FavWidgetsCore

/// What Water looks like after a few weeks, for someone who hasn't logged a
/// cup yet (Wes, 2026-12-18: "No page should ever be empty"). View-only: the
/// sample log is built here and never written to the person's log.
struct WaterExamples: View {
    let context: WidgetContext

    /// Early in a month the grid would be nearly blank, so show last month.
    private var sampleMonth: MonthKey {
        let current = context.currentMonth
        return context.today.adding(days: -7, calendar: context.calendar).rawValue < current.day(1).rawValue ? current.previous : current
    }

    /// Mostly at goal, with a few short days, up to yesterday; 6 cups today.
    private var sampleLog: WaterLog {
        var log = WaterLog(goalCups: 8)
        let pattern = [8, 6, 8, 9, 8, 5, 8, 8, 7, 8, 10, 8, 4, 8, 8, 9, 8, 6, 8, 8, 8, 7, 8, 9, 8, 8, 5, 8, 8, 8, 8]
        let today = context.today
        let month = sampleMonth
        for index in 0..<month.dayCount(calendar: context.calendar) {
            let day = month.day(index + 1)
            guard day.rawValue < today.rawValue, index < pattern.count else { break }
            log.setCups(pattern[index], on: day, calendar: context.calendar)
        }
        log.setCups(6, on: today, calendar: context.calendar)
        return log
    }

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 20) {
            WidgetHowItWorks([
                .init("plus.circle.fill", "Tap + each time you finish a glass of water."),
                .init("target", "Fill the bar to hit your daily goal and start a streak."),
                .init("bell.fill", "Turn on reminders below so you never forget.")
            ], accent: context.accent, theme: theme)

            WidgetExampleSection(note: "Your cups fill this in once you log one.", theme: theme) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill").foregroundStyle(theme.warning)
                        Text("Goal hit most days — keep it going")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(theme.label)
                        Spacer(minLength: 0)
                        Text("6 of 8 cups")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.secondaryLabel)
                    }
                    WidgetUI.progressBar(fraction: 6.0 / 8.0, color: context.accent, theme: theme)
                    WaterMonthGrid(context: context, model: sampleLog, month: sampleMonth)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
            }
        }
    }
}
