import SwiftUI
import FavWidgetsCore

/// The Events page before the person has an event: three steps and a
/// filled-in example drawn with the real event rows. View-only constants;
/// nothing here is saved or sent, and nothing is tappable.
struct EventsEmptyExample: View {
    let accent: Color
    let theme: WidgetTheme

    var body: some View {
        WidgetHowItWorks([
            .init("party.popper", "Start an event and give it a name, like Saturday brunch."),
            .init("message", "Drop the link in your group text. Friends join with one tap."),
            .init("photo.on.rectangle.angled", "Everyone's photos and the places you went land in one shared album."),
        ], accent: accent, theme: theme)
        WidgetExampleSection(note: "Your own events show up here instead.", theme: theme) {
            VStack(spacing: 10) {
                ForEach(EventsExamples.rows, id: \.name) { row in
                    EventRowView(emoji: row.emoji, name: row.name, subtitle: row.subtitle,
                                 isHost: row.isHost, accent: accent, theme: theme)
                }
            }
        }
    }
}

private enum EventsExamples {
    struct Row { let emoji: String; let name: String; let subtitle: String; let isHost: Bool }

    static let rows: [Row] = [
        Row(emoji: "🥂", name: "Saturday brunch",
            subtitle: "\(EventCopy.memberCount(4)) · 18 photos · 3 places", isHost: true),
        Row(emoji: "🏖️", name: "Beach weekend",
            subtitle: "Ended · \(EventCopy.memberCount(7)) · 64 photos · 5 places", isHost: false),
    ]
}
