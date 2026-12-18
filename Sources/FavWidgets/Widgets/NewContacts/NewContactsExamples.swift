import Foundation
import FavWidgetsCore

/// What the Recent Contacts page shows before it can list anyone
/// (view-only, made-up people; nothing is read, saved or sent).
enum NewContactsExamples {
    static let steps: [WidgetHowItWorks.Step] = [
        .init("person.crop.circle.badge.plus", "Meet someone and add them to your phone like you always do."),
        .init("list.bullet", "They show up here, newest first, so you never lose a new name."),
        .init("phone.fill", "Call, text or open their card in one tap.")
    ]

    static func contacts(now: Date) -> [RecentContact] {
        [
            RecentContact(id: "example-1", name: "Maya from Yoga", phone: "(704) 555-0142",
                          addedAt: now.addingTimeInterval(-3 * 3600)),
            RecentContact(id: "example-2", name: "Leo the Dog Walker", phone: "(704) 555-0188",
                          addedAt: now.addingTimeInterval(-26 * 3600 - 17 * 60)),
            RecentContact(id: "example-3", name: "Riley Sample", organization: "Sample Plumbing Co.",
                          email: "riley@example.com", addedAt: now.addingTimeInterval(-4 * 86_400 - 41 * 60))
        ]
    }
}
