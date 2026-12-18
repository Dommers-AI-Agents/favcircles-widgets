import SwiftUI
import FavWidgetsCore

/// What the empty Parking page shows (view-only; never saved or sent).
enum ParkingExamples {
    static let steps: [WidgetHowItWorks.Step] = [
        .init("car.fill", "Park, then tap \u{201C}I parked here.\u{201D} That's it."),
        .init("note.text", "Add a note like \u{201C}Level 3, Row C\u{201D} or snap a photo of the spot."),
        .init("figure.walk", "Later, tap Walk there and get directions back to your car.")
    ]

    /// A spot saved two hours ago, with a meter running.
    static func spot(now: Date) -> ParkingSpot {
        ParkingSpot(latitude: 35.2271, longitude: -80.8431, savedAt: now.addingTimeInterval(-2 * 3600 - 5 * 60),
                    note: "Level 3, Row C", address: "7th Street Station, Charlotte",
                    meterEndsAt: now.addingTimeInterval(40 * 60))
    }
}
