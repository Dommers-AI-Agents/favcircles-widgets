import Foundation
import FavWidgetsCore

/// What the empty Last Time page shows (view-only; never saved or sent).
enum LastTimeExamples {
    static let steps: [WidgetHowItWorks.Step] = [
        .init("plus.circle.fill", "Add the things you always wonder about, like a haircut or the air filter."),
        .init("hand.tap.fill", "Tap the tile each time you do it. One tap, done."),
        .init("bell.badge.fill", "See how long it's been, and get a nudge when it's time again.")
    ]

    static func items(now: Date) -> [LastTimeItem] {
        func ago(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }
        return [
            LastTimeItem(id: "example-1", name: "Haircut", symbolName: "scissors", everyDays: 42,
                         history: [ago(93), ago(48)], createdAt: ago(100)),
            LastTimeItem(id: "example-2", name: "Called Mom", symbolName: "phone.fill", everyDays: 7,
                         history: [ago(12), ago(6)], createdAt: ago(100)),
            LastTimeItem(id: "example-3", name: "Changed the air filter", symbolName: "wind", everyDays: 90,
                         history: [ago(34)], createdAt: ago(100)),
            LastTimeItem(id: "example-4", name: "Oil change", symbolName: "car.fill", everyDays: 180,
                         history: [ago(61)], createdAt: ago(100))
        ]
    }
}
