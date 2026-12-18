import SwiftUI
import FavWidgetsCore

/// The Medications page before anything is added: three steps and a
/// filled-in example drawn with the real Today rows. Generic, made-up
/// medications; view-only constants, never saved, never scheduled as
/// reminders, nothing tappable.
struct MedsEmptyExample: View {
    let accent: Color
    let theme: WidgetTheme
    let calendar: Calendar

    var body: some View {
        WidgetHowItWorks([
            .init("pills", "Add what you take and when, or scan the label on the bottle."),
            .init("bell", "Your phone reminds you at each time, even from the Lock Screen."),
            .init("checkmark.circle", "Tap Took it, and see how your week went."),
        ], accent: accent, theme: theme)
        WidgetExampleSection(note: "Your own medications show up here instead. Only you can see them.", theme: theme) {
            VStack(alignment: .leading, spacing: 8) {
                WidgetUI.header("Today", theme: theme)
                ForEach(MedsExamples.today, id: \.med.id) { entry in
                    MedSlotRow(label: entry.med.label, minutes: entry.minutes, state: entry.state,
                               accent: accent, theme: theme, calendar: calendar) {
                        if entry.state == .upcoming || entry.state == .due {
                            MedSlotRow<EmptyView>.tookItLabel(accent: accent)
                        }
                    }
                }
                WidgetUI.header("Medications", theme: theme).padding(.top, 6)
                ForEach(MedsExamples.today, id: \.med.id) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.med.label).font(.system(size: 16, weight: .medium)).foregroundStyle(theme.label)
                        Text(MedSchedule.summary(entry.med, calendar: calendar))
                            .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

private enum MedsExamples {
    struct Entry { let med: Med; let minutes: Int; let state: MedPlan.State }

    static let today: [Entry] = [
        Entry(med: Med(id: "example-vitamin-d", name: "Vitamin D", dose: "1000 IU", times: [8 * 60]),
              minutes: 8 * 60, state: .taken),
        Entry(med: Med(id: "example-fish-oil", name: "Fish oil", dose: "1 capsule", times: [20 * 60]),
              minutes: 20 * 60, state: .upcoming),
    ]
}
