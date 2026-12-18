import SwiftUI
import FavWidgetsCore

/// What the empty Packages page shows (view-only; never saved or sent).
enum PackagesExamples {
    static let steps: [WidgetHowItWorks.Step] = [
        .init("doc.on.clipboard", "Paste, type or scan a tracking number from the order email."),
        .init("shippingbox.fill", "See everything on the way in one list, with the day it arrives."),
        .init("arrow.up.right.square", "Tap a package to open the carrier's tracking page.")
    ]

    static func packages(today: DayKey, now: Date, calendar: Calendar) -> [TrackedPackage] {
        [
            TrackedPackage(id: "example-1", number: "1Z999AA10123456784", carrier: .ups, nickname: "New running shoes",
                           addedAt: now.addingTimeInterval(-2 * 86_400), expectedOn: today),
            TrackedPackage(id: "example-2", number: "9400111899223197428490", carrier: .usps, nickname: "Birthday gift for Sam",
                           addedAt: now.addingTimeInterval(-86_400), expectedOn: today.adding(days: 2, calendar: calendar)),
            TrackedPackage(id: "example-3", number: "TBA303651234000", carrier: .amazon, nickname: "Phone charger",
                           addedAt: now.addingTimeInterval(-4 * 86_400), deliveredAt: now.addingTimeInterval(-86_400))
        ]
    }
}
