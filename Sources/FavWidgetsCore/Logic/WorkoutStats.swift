import Foundation

/// How you're doing, from your finished workouts (Wes, 2026-12-18: "a
/// high-level dashboard at the top of the workout widget home view … how many
/// workouts you've done and perhaps your best week or month … feedback on
/// your performance and consistency"). The home shows a slim bar from this;
/// tapping it opens the full report. Pure.
public struct WorkoutStats: Equatable, Sendable {

    public struct Week: Equatable, Sendable {
        /// The first day of the week (the calendar's first weekday)
        public let start: Date
        public let count: Int
    }

    public struct Month: Equatable, Sendable {
        public let month: MonthKey
        public let count: Int
    }

    public struct Tally: Equatable, Sendable {
        public let name: String
        public let count: Int
    }

    /// Finished workouts in the window looked at
    public let total: Int
    public let thisWeek: Int
    public let lastWeek: Int
    public let thisMonth: Int
    public let lastMonth: Int
    /// Weeks in a row with at least one workout, ending this week (or last
    /// week while this one is still empty)
    public let weekStreak: Int
    public let bestWeekStreak: Int
    public let bestWeek: Week?
    public let bestMonth: Month?
    /// Oldest first, ending this week
    public let weeks: [Week]
    /// Oldest first, ending this month
    public let months: [Month]
    /// Average workouts a week over the weeks shown (0 when none)
    public let weeklyAverage: Double
    public let totalMinutes: Int
    public let totalSets: Int
    public let totalVolume: Double
    /// Most-done routines and most-trained exercises (by working sets)
    public let topRoutines: [Tally]
    public let topExerciseIds: [Tally]

    public static let weeksShown = 12
    public static let monthsShown = 12

    public static func make(sessions: [WorkoutSession], now: Date, calendar: Calendar = .current) -> WorkoutStats {
        // A finished workout with something logged in it (an empty one opened and closed doesn't count)
        let done = sessions.filter { !$0.isActive && ($0.sets.contains(where: WorkoutSessionLogic.holdsUserData) || $0.cardio.contains(where: \.holdsUserData)) }
        let thisWeekStart = weekStart(now, calendar)
        let thisMonth = MonthKey(now, calendar: calendar)

        // Per week and per month, over everything given
        var byWeek: [Date: Int] = [:]
        var byMonth: [MonthKey: Int] = [:]
        for session in done {
            byWeek[weekStart(session.startedAt, calendar), default: 0] += 1
            byMonth[MonthKey(session.startedAt, calendar: calendar), default: 0] += 1
        }

        var weeks: [Week] = []
        var cursor = thisWeekStart
        for _ in 0..<weeksShown {
            weeks.append(Week(start: cursor, count: byWeek[cursor] ?? 0))
            cursor = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) ?? cursor
        }
        weeks.reverse()

        var months: [Month] = []
        var monthCursor = thisMonth
        for _ in 0..<monthsShown {
            months.append(Month(month: monthCursor, count: byMonth[monthCursor] ?? 0))
            monthCursor = monthCursor.previous
        }
        months.reverse()

        let lastWeekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeekStart) ?? thisWeekStart

        // Streaks over every week that has a workout
        var current = 0
        var probe = (byWeek[thisWeekStart] ?? 0) > 0 ? thisWeekStart : lastWeekStart
        while (byWeek[probe] ?? 0) > 0 {
            current += 1
            guard let earlier = calendar.date(byAdding: .weekOfYear, value: -1, to: probe) else { break }
            probe = earlier
        }
        var best = 0
        var run = 0
        var previousWeek: Date?
        for week in byWeek.keys.sorted() {
            if let previousWeek, calendar.date(byAdding: .weekOfYear, value: 1, to: previousWeek) == week {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previousWeek = week
        }

        // Best week and month: the most workouts, the most recent on a tie
        let bestWeek = byWeek.max { a, b in a.value == b.value ? a.key < b.key : a.value < b.value }
            .map { Week(start: $0.key, count: $0.value) }
        let bestMonth = byMonth.max { a, b in a.value == b.value ? a.key < b.key : a.value < b.value }
            .map { Month(month: $0.key, count: $0.value) }

        var routines: [String: Int] = [:]
        var exercises: [String: Int] = [:]
        var minutes = 0
        var sets = 0
        var volume = 0.0
        for session in done {
            routines[session.name, default: 0] += 1
            if let end = session.endedAt { minutes += max(0, Int(end.timeIntervalSince(session.startedAt) / 60)) }
            let working = session.sets.filter { !$0.isWarmup && WorkoutSessionLogic.holdsUserData($0) }
            sets += working.count
            volume += session.totalVolume
            for set in working { exercises[set.exerciseId, default: 0] += 1 }
        }
        let tallies = { (map: [String: Int]) in
            map.map { Tally(name: $0.key, count: $0.value) }
                .sorted { $0.count == $1.count ? $0.name < $1.name : $0.count > $1.count }
        }

        let shownTotal = weeks.reduce(0) { $0 + $1.count }
        return WorkoutStats(
            total: done.count,
            thisWeek: byWeek[thisWeekStart] ?? 0,
            lastWeek: byWeek[lastWeekStart] ?? 0,
            thisMonth: byMonth[thisMonth] ?? 0,
            lastMonth: byMonth[thisMonth.previous] ?? 0,
            weekStreak: current,
            bestWeekStreak: max(best, current),
            bestWeek: bestWeek,
            bestMonth: bestMonth,
            weeks: weeks,
            months: months,
            weeklyAverage: Double(shownTotal) / Double(weeksShown),
            totalMinutes: minutes,
            totalSets: sets,
            totalVolume: volume,
            topRoutines: Array(tallies(routines).prefix(3)),
            topExerciseIds: Array(tallies(exercises).prefix(5))
        )
    }

    static func weekStart(_ date: Date, _ calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }
}

/// The few words of feedback the bar and the report lead with. Pure.
public enum WorkoutStatsCopy {
    /// One line: how this week is going against last week and the streak
    public static func feedback(_ stats: WorkoutStats) -> String {
        if stats.total == 0 { return "Your first workout starts the count." }
        if stats.thisWeek == 0 {
            return stats.weekStreak > 0
                ? "Keep the \(stats.weekStreak)-week streak going: one workout this week."
                : "A workout this week starts a new streak."
        }
        if stats.thisWeek > stats.lastWeek && stats.lastWeek > 0 { return "Ahead of last week. Keep it up!" }
        if stats.weekStreak >= 2 { return "\(stats.weekStreak) weeks in a row. Nice and steady." }
        if let best = stats.bestWeek, stats.thisWeek >= best.count, best.count > 1 { return "Your best week yet!" }
        return "On the board this week. Nice."
    }

    public static func workouts(_ n: Int) -> String { n == 1 ? "1 workout" : "\(n) workouts" }
    public static func weeks(_ n: Int) -> String { n == 1 ? "1 week" : "\(n) weeks" }
}
