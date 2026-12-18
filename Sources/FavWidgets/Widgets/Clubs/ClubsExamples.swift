import SwiftUI
import FavWidgetsCore

/// The Clubs page before the person is in a club: three steps and a
/// filled-in example drawn with the real club rows. View-only constants;
/// nothing here is saved or sent, and nothing is tappable.
struct ClubsEmptyExample: View {
    let accent: Color
    let theme: WidgetTheme

    var body: some View {
        WidgetHowItWorks([
            .init("figure.run", "Start a club and set the days and times you meet."),
            .init("link", "Send the link to your group. Anyone with it can join."),
            .init("hand.thumbsup", "Everyone sees the next meet and who's going, and talks on the board."),
        ], accent: accent, theme: theme)
        WidgetExampleSection(note: "Your own clubs show up here instead.", theme: theme) {
            VStack(spacing: 10) {
                ForEach(ClubsExamples.clubs()) { club in
                    ClubRowView(club: club, accent: accent, theme: theme)
                }
            }
        }
    }
}

private enum ClubsExamples {
    /// Fictional clubs. Times are worked out from today so "Next:" always
    /// reads as coming up.
    static func clubs(now: Date = Date()) -> [ClubSummary] {
        let runners = ["Ana", "Ben", "Cleo", "Dev", "Eli", "Fay"].enumerated().map {
            ClubPerson(userId: "example-run-\($0.offset)", name: $0.element)
        }
        let readers = ["Gus", "Hana", "Ivy"].enumerated().map {
            ClubPerson(userId: "example-book-\($0.offset)", name: $0.element)
        }
        return [
            ClubSummary(id: "example-run", name: "Saturday Morning Run", emoji: "🏃", kind: .run,
                        memberCount: 14, myRole: .owner,
                        next: ClubOccurrence(key: "example-run-next", kind: "meet", title: "Greenway loop",
                                             startsAt: at(daysAhead: 2, hour: 7, minute: 30, now: now), going: runners)),
            ClubSummary(id: "example-book", name: "Tuesday Book Club", emoji: "📚", kind: .book,
                        memberCount: 8, myRole: .member,
                        next: ClubOccurrence(key: "example-book-next", kind: "meet", title: "Chapter 5–9",
                                             startsAt: at(daysAhead: 4, hour: 19, minute: 0, now: now), going: readers)),
        ]
    }

    private static func at(daysAhead: Int, hour: Int, minute: Int, now: Date) -> Date {
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: daysAhead, to: cal.startOfDay(for: now)) ?? now
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }
}
