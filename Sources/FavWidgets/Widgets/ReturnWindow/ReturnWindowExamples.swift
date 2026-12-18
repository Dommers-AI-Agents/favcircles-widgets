import Foundation
import FavWidgetsCore

/// What the empty Return Window page shows (view-only; never saved or sent).
enum ReturnWindowExamples {
    static let steps: [WidgetHowItWorks.Step] = [
        .init("camera.fill", "Snap the receipt at the register. The store and date fill in for you."),
        .init("hourglass", "See how many days are left to return it, soonest first."),
        .init("bell.badge.fill", "Get a nudge three days before the window closes.")
    ]

    /// Target with 12 days left; REI closing in 2 days. No photos.
    static func receipts(today: DayKey, calendar: Calendar) -> [Receipt] {
        [
            Receipt(id: "example-1", storeName: "REI", item: "Running shoes",
                    purchasedOn: today.adding(days: -28, calendar: calendar), windowDays: 30),
            Receipt(id: "example-2", storeName: "Target", item: "Lamp",
                    purchasedOn: today.adding(days: -18, calendar: calendar), windowDays: 30)
        ]
    }
}
