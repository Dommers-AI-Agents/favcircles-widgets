import SwiftUI
import Combine
import Charts
import FavWidgetsCore

/// The last year of workouts as numbers (WorkoutStats), kept fresh as each
/// month's document loads. Shared by the home's bar and the report.
@MainActor
final class WorkoutStatsSource: ObservableObject {
    @Published private(set) var stats: WorkoutStats
    private let controllers: [WidgetStateController<WorkoutMonth>]
    private let calendar: Calendar
    private var watching: [AnyCancellable] = []

    init(context: WidgetContext) {
        var months: [MonthKey] = []
        var month = context.currentMonth
        for _ in 0..<WorkoutStats.monthsShown {
            months.append(month)
            month = month.previous
        }
        controllers = months.map { context.month(WorkoutMonth.self, $0) }
        calendar = context.calendar
        stats = WorkoutStats.make(sessions: controllers.flatMap(\.model.sessions), now: Date(), calendar: context.calendar)
        for controller in controllers {
            watching.append(controller.$model.dropFirst().receive(on: RunLoop.main).sink { [weak self] _ in self?.refresh() })
        }
    }

    static func shared(_ context: WidgetContext) -> WorkoutStatsSource {
        context.transient("workout.stats") { WorkoutStatsSource(context: context) }
    }

    func refresh() {
        stats = WorkoutStats.make(sessions: controllers.flatMap(\.model.sessions), now: Date(), calendar: calendar)
    }
}

/// The slim bar at the top of the Workouts home (Wes, 2026-12-18: "it should
/// not be overwhelming on the homepage because the purpose of the homepage is
/// to start a new workout"): three numbers and one line of feedback. Tap for
/// the full report.
struct WorkoutStatsBar: View {
    let context: WidgetContext
    @ObservedObject var source: WorkoutStatsSource
    let onOpen: () -> Void

    private var theme: WidgetTheme { context.theme }

    var body: some View {
        let stats = source.stats
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 0) {
                    figure("\(stats.thisWeek)", "this week")
                    divider
                    figure("\(stats.thisMonth)", "this month")
                    divider
                    figure(stats.weekStreak > 0 ? "\(stats.weekStreak)" : "–", stats.weekStreak == 1 ? "week streak" : "weeks streak")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.secondaryLabel)
                        .padding(.leading, 6)
                }
                HStack(spacing: 6) {
                    Image(systemName: "sparkles").font(.system(size: 11, weight: .semibold)).foregroundStyle(context.accent)
                    Text(WorkoutStatsCopy.feedback(stats))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.secondaryLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(
                LinearGradient(colors: [context.accent.opacity(0.22), context.accent.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(stats.thisWeek) workouts this week, \(stats.thisMonth) this month, \(stats.weekStreak) week streak. \(WorkoutStatsCopy.feedback(stats))")
        .accessibilityHint("Opens your workout report")
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(theme.label).monospacedDigit()
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var divider: some View {
        Rectangle().fill(theme.separator).frame(width: 1, height: 30).padding(.horizontal, 10)
    }
}

/// The full report behind the bar: consistency, best week and month, the
/// last 12 weeks and months, time and work done, what you do most, records.
struct WorkoutReportView: View {
    let context: WidgetContext
    @ObservedObject var settings: WidgetStateController<WorkoutSettings>
    @ObservedObject var source: WorkoutStatsSource
    @Environment(\.dismiss) private var dismiss

    private var theme: WidgetTheme { context.theme }

    var body: some View {
        let stats = source.stats
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    feedbackCard(stats)
                    tiles(stats)
                    weeksChart(stats)
                    bests(stats)
                    monthsChart(stats)
                    work(stats)
                    favorites(stats)
                    records
                }
                .padding(16)
            }
            .background(theme.background)
            .widgetInlineNavigationTitle("Your workouts")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .onAppear { context.track("workout_report_opened") }
    }

    // MARK: Sections

    private func feedbackCard(_ stats: WorkoutStats) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "flame.fill").font(.system(size: 26)).foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 3) {
                Text(stats.weekStreak > 0 ? "\(WorkoutStatsCopy.weeks(stats.weekStreak)) in a row" : "Start a streak")
                    .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                Text(WorkoutStatsCopy.feedback(stats)).font(.system(size: 14)).foregroundStyle(.white.opacity(0.9))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(
            LinearGradient(colors: [context.accent, context.accent.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)))
    }

    private func tiles(_ stats: WorkoutStats) -> some View {
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return LazyVGrid(columns: columns, spacing: 10) {
            tile("\(stats.total)", "workouts, last 12 months", "figure.strengthtraining.traditional")
            tile("\(stats.thisMonth)", compare(stats.thisMonth, stats.lastMonth, "last month"), "calendar")
            tile("\(stats.thisWeek)", compare(stats.thisWeek, stats.lastWeek, "last week"), "calendar.day.timeline.left")
            tile(String(format: "%.1f", stats.weeklyAverage), "a week, last 12 weeks", "chart.bar.fill")
            tile("\(stats.bestWeekStreak)", "best streak (weeks)", "trophy.fill")
            tile(hours(stats.totalMinutes), "time training", "clock.fill")
        }
    }

    private func weeksChart(_ stats: WorkoutStats) -> some View {
        card("Last 12 weeks") {
            Chart {
                RuleMark(y: .value("Average", stats.weeklyAverage))
                    .foregroundStyle(theme.secondaryLabel.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                ForEach(stats.weeks, id: \.start) { week in
                    BarMark(x: .value("Week", week.start, unit: .weekOfYear), y: .value("Workouts", week.count))
                        .foregroundStyle(context.accent.gradient)
                        .cornerRadius(4)
                }
            }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartXAxis { AxisMarks(values: .stride(by: .weekOfYear, count: 3)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated).day()) } }
            .frame(height: 150)
        }
    }

    private func bests(_ stats: WorkoutStats) -> some View {
        HStack(spacing: 10) {
            best("Best week", stats.bestWeek.map { WorkoutStatsCopy.workouts($0.count) } ?? "–",
                 stats.bestWeek.map { "Week of \($0.start.formatted(.dateTime.month(.abbreviated).day()))" } ?? "Log a workout")
            best("Best month", stats.bestMonth.map { WorkoutStatsCopy.workouts($0.count) } ?? "–",
                 stats.bestMonth.map { monthName($0.month) } ?? "Log a workout")
        }
    }

    private func monthsChart(_ stats: WorkoutStats) -> some View {
        card("By month") {
            Chart(stats.months, id: \.month) { month in
                BarMark(x: .value("Month", monthDate(month.month), unit: .month), y: .value("Workouts", month.count))
                    .foregroundStyle(month.month == stats.bestMonth?.month ? context.accent : context.accent.opacity(0.45))
                    .cornerRadius(4)
            }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartXAxis { AxisMarks(values: .stride(by: .month, count: 2)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
            .frame(height: 130)
        }
    }

    private func work(_ stats: WorkoutStats) -> some View {
        card("Work done, last 12 months") {
            HStack(spacing: 0) {
                figure(hours(stats.totalMinutes), "training")
                figure("\(stats.totalSets)", "working sets")
                figure(volume(stats.totalVolume), "\(settings.model.unit.label) lifted")
            }
        }
    }

    @ViewBuilder
    private func favorites(_ stats: WorkoutStats) -> some View {
        if !stats.topRoutines.isEmpty || !stats.topExerciseIds.isEmpty {
            card("What you do most") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(stats.topRoutines, id: \.name) { routine in
                        row(Image(systemName: "list.bullet.rectangle"), routine.name, WorkoutStatsCopy.workouts(routine.count))
                    }
                    ForEach(stats.topExerciseIds, id: \.name) { exercise in
                        row(Image(systemName: settings.model.exercise(id: exercise.name)?.symbolName ?? "dumbbell.fill"),
                            settings.model.exercise(id: exercise.name)?.name ?? exercise.name,
                            exercise.count == 1 ? "1 set" : "\(exercise.count) sets")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var records: some View {
        let list = settings.model.prsByExercise
            .map { (id: $0.key, name: settings.model.exercise(id: $0.key)?.name ?? $0.key, record: $0.value) }
            .sorted { $0.record.date > $1.record.date }
            .prefix(5)
        if !list.isEmpty {
            card("Latest personal records") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(list), id: \.id) { item in
                        row(Image(systemName: "trophy"), item.name,
                            "\(WorkoutFormat.set(item.record.weight, item.record.reps)) · \(WorkoutFormat.shortDate(item.record.date, calendar: context.calendar))")
                    }
                }
            }
        }
    }

    // MARK: Pieces

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel).textCase(.uppercase)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
    }

    private func tile(_ value: String, _ label: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
            Text(value).font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(theme.label).monospacedDigit()
            Text(label).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
    }

    private func best(_ title: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: "star.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(context.accent)
            Text(value).font(.system(size: 18, weight: .bold)).foregroundStyle(theme.label)
            Text(detail).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(theme.label).monospacedDigit()
            Text(label).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ icon: Image, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 10) {
            icon.font(.system(size: 14)).foregroundStyle(context.accent).frame(width: 22)
            Text(title).font(.system(size: 15)).foregroundStyle(theme.label).lineLimit(1)
            Spacer()
            Text(detail).font(.system(size: 13, weight: .medium)).foregroundStyle(theme.secondaryLabel)
        }
    }

    private func compare(_ now: Int, _ before: Int, _ what: String) -> String {
        if now > before { return "up from \(before) \(what)" }
        if now < before { return "\(before) \(what)" }
        return "same as \(what)"
    }

    private func hours(_ minutes: Int) -> String {
        minutes >= 60 ? "\(minutes / 60)h" : "\(minutes)m"
    }

    private func volume(_ value: Double) -> String {
        value >= 1_000_000 ? String(format: "%.1fM", value / 1_000_000)
            : value >= 1000 ? String(format: "%.0fk", value / 1000) : String(format: "%.0f", value)
    }

    private func monthDate(_ month: MonthKey) -> Date {
        context.calendar.date(from: DateComponents(year: month.year, month: month.month, day: 1)) ?? Date()
    }

    private func monthName(_ month: MonthKey) -> String {
        monthDate(month).formatted(.dateTime.month(.wide).year())
    }
}
