import Foundation

/// The words around sending Coach Mane's line to someone: the share-sheet
/// text, the chat message a FavCircles friend gets, and the confirmation.
public enum MotivationShareText {
    public static let appStoreURL = "https://apps.apple.com/us/app/favcircles/id6746807095"
    /// Longest line the server takes (the longest real line is well under).
    public static let lineLimit = 160

    /// The "go to the gym" video (Wes, 2026-10-21): played on the widget's main
    /// screen and linked wherever a line is shared, so the friend gets its thumbnail too.
    /// Papa Swolio's clip, from YouTube since 2026-12-18: TikTok's embedded player
    /// stopped playing inside other apps, and YouTube's (the one Reels for You
    /// uses) plays right in the card (Wes: "Let's just stick with YouTube").
    public static let gymVideoYouTubeID = "ehzFzyDxh68"
    public static let gymVideoURL = "https://www.youtube.com/shorts/\(gymVideoYouTubeID)"
    public static let gymVideoCaption = "▶ Go to the gym"
    public static let gymVideoLinkLine = "\(gymVideoCaption): \(gymVideoURL)"

    /// The video's id in our own link (`?video=gym`): the app opens Coach Mane
    /// with this video already playing (Wes, 2026-11-27: "click our share link
    /// and go directly to this embedded video in our app").
    public static let gymVideoShareId = "gym"
    /// What the player's Share sends: our link, not TikTok's, so the friend
    /// lands on the video inside FavCircles (or the App Store without it).
    public static let gymVideoShareURL = URL(string: WidgetShareCard.base + "motivation?video=\(gymVideoShareId)")
    /// The link title Messages shows under the video's card.
    public static let gymVideoShareTitle = "▶ Go to the gym · Coach Mane"

    /// Only when there's no card image to share (the card is the message).
    public static func shareText(line: String) -> String {
        "📣 Coach Mane says: \(line)\n\(gymVideoLinkLine)"
    }

    /// The link title Messages shows under the card.
    public static let shareTitle = "Coach Mane · FavCircles"

    /// The chat message text: also what the friend's push and chat list show.
    public static func chatText(line: String) -> String {
        "📣 Coach Mane says: \(line)\n\(gymVideoLinkLine)"
    }

    /// The card's caption under the speech bubble.
    public static let cardCaption = "Someone thinks you need to hear this."

    public static func sentConfirmation(recipientName: String) -> String {
        "Sent to \(recipientName). Coach Mane will take it from here."
    }
}
