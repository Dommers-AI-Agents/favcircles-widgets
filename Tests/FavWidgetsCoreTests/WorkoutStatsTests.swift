import Foundation
import Testing
@testable import FavWidgetsCore

/// The Workouts dashboard (Wes, 2026-12-18: how many workouts, best week or
/// month, feedback on performance and consistency).
struct WorkoutStatsTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.firstWeekday = 1
        return c
    }

    private func day(_ text: String, hour: Int = 18) -> Date {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour))!
    }

    private func workout(_ text: String, name: String = "Push", minutes: Int = 45, sets: Int = 3) -> WorkoutSession {
        let start = day(text)
        let entries = (0..<sets).map { _ in SetEntry(exerciseId: "bench_press", reps: 5, weight: 100, completedAt: start) }
        return WorkoutSession(name: name, startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60), sets: entries)
    }

    // Friday 2026-12-18; the week began Sunday 12-13
    private var now: Date { day("2026-12-18", hour: 12) }

    @Test func countsThisWeekMonthAndTheStreak() {
        let sessions = [
            workout("2026-12-14"), workout("2026-12-16"),          // this week: 2
            workout("2026-12-09"),                                  // last week: 1
            workout("2026-12-02"),                                  // the week before
            workout("2026-11-20"), workout("2026-11-10"), workout("2026-11-11")
        ]
        let stats = WorkoutStats.make(sessions: sessions, now: now, calendar: calendar)
        #expect(stats.total == 7)
        #expect(stats.thisWeek == 2)
        #expect(stats.lastWeek == 1)
        #expect(stats.thisMonth == 4)
        #expect(stats.lastMonth == 3)
        #expect(stats.weekStreak == 3)
        #expect(stats.bestMonth == WorkoutStats.Month(month: MonthKey(year: 2026, month: 12), count: 4))
        #expect(stats.bestWeek?.count == 2)
        #expect(stats.weeks.count == WorkoutStats.weeksShown)
        #expect(stats.weeks.last?.count == 2)
        #expect(stats.months.last?.month == MonthKey(year: 2026, month: 12))
        #expect(stats.totalMinutes == 7 * 45)
        #expect(stats.totalSets == 21)
    }

    @Test func anEmptyWeekSoFarKeepsLastWeeksStreak() {
        let sessions = [workout("2026-12-09"), workout("2026-12-02"), workout("2026-11-25")]
        let stats = WorkoutStats.make(sessions: sessions, now: now, calendar: calendar)
        #expect(stats.thisWeek == 0)
        #expect(stats.weekStreak == 3)
        #expect(WorkoutStatsCopy.feedback(stats) == "Keep the 3-week streak going: one workout this week.")
    }

    @Test func aGapEndsTheStreakButTheBestIsKept() {
        let sessions = [
            workout("2026-12-16"),
            workout("2026-11-25"), workout("2026-11-18"), workout("2026-11-11"), workout("2026-11-04")
        ]
        let stats = WorkoutStats.make(sessions: sessions, now: now, calendar: calendar)
        #expect(stats.weekStreak == 1)
        #expect(stats.bestWeekStreak == 4)
    }

    @Test func emptyAndUnfinishedWorkoutsDontCount() {
        let empty = WorkoutSession(name: "Workout", startedAt: day("2026-12-15"), endedAt: day("2026-12-15", hour: 19))
        var running = workout("2026-12-17")
        running.endedAt = nil
        let stats = WorkoutStats.make(sessions: [empty, running], now: now, calendar: calendar)
        #expect(stats.total == 0)
        #expect(WorkoutStatsCopy.feedback(stats) == "Your first workout starts the count.")
    }

    @Test func topRoutinesAndExercises() {
        let sessions = [workout("2026-12-14", name: "Legs"), workout("2026-12-15", name: "Push"), workout("2026-12-16", name: "Legs")]
        let stats = WorkoutStats.make(sessions: sessions, now: now, calendar: calendar)
        #expect(stats.topRoutines.first == WorkoutStats.Tally(name: "Legs", count: 2))
        #expect(stats.topExerciseIds.first == WorkoutStats.Tally(name: "bench_press", count: 9))
    }

    @Test func feedbackWhenAheadOfLastWeek() {
        let sessions = [workout("2026-12-14"), workout("2026-12-16"), workout("2026-12-09")]
        let stats = WorkoutStats.make(sessions: sessions, now: now, calendar: calendar)
        #expect(WorkoutStatsCopy.feedback(stats) == "Ahead of last week. Keep it up!")
    }
}
