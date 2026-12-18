import Foundation
import FavWidgetsCore

/// What the empty Wi-Fi Here page shows (view-only; never saved or sent).
enum WiFiHereExamples {
    static let steps: [WidgetHowItWorks.Step] = [
        .init("wifi", "At a friend's place or your café? Save its Wi-Fi name and password once."),
        .init("location.fill", "Next time you're there, the password is right on the card."),
        .init("qrcode", "Guests scan the code to join. No spelling out passwords.")
    ]

    static let spots: [WiFiSpot] = [
        WiFiSpot(id: "example-1", placeName: "Mom's house", network: "Henderson-Home", password: "sunflower42",
                 createdAt: Date(timeIntervalSince1970: 1_760_000_000)),
        WiFiSpot(id: "example-2", placeName: "Corner Café", network: "CornerCafe-Guest", password: "latte2024",
                 createdAt: Date(timeIntervalSince1970: 1_760_000_000))
    ]
}
