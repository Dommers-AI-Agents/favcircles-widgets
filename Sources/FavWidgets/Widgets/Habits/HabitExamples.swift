import SwiftUI
import FavWidgetsCore

/// What Habits looks like in use, for a page with no habits yet (Wes,
/// 2026-12-18: "No page should ever be empty"). View-only constants: never
/// written to the person's habits.
struct HabitExamples: View {
    let context: WidgetContext

    private struct Sample: Identifiable {
        let habit: Habit
        let streak: Int
        let done: Bool
        var id: UUID { habit.id }
    }

    private static let samples: [Sample] = [
        Sample(habit: Habit(name: "Walk 20 minutes", symbolName: "figure.walk"), streak: 12, done: true),
        Sample(habit: Habit(name: "Read 10 pages", symbolName: "book.fill"), streak: 5, done: true),
        Sample(habit: Habit(name: "Stretch", symbolName: "figure.cooldown"), streak: 3, done: false)
    ]

    var body: some View {
        let theme = context.theme
        VStack(spacing: 20) {
            WidgetHowItWorks([
                .init("plus.circle.fill", "Add a habit and pick the days it's for."),
                .init("checkmark.circle.fill", "Check it off each day, right from the Widgets tab."),
                .init("flame.fill", "Watch your streak grow and keep it going.")
            ], accent: context.accent, theme: theme)

            WidgetExampleSection(note: "Your habits show up here once you add one.", theme: theme) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        WidgetUI.header("Today", theme: theme)
                        Text("2 / 3 done")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.secondaryLabel)
                    }
                    WidgetUI.progressBar(fraction: 2.0 / 3.0, color: context.accent, theme: theme)
                    VStack(spacing: 0) {
                        ForEach(Self.samples) { sample in
                            row(sample, theme: theme)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous).fill(theme.secondaryBackground))
                }
            }
        }
    }

    /// Same look as a habit row on the real page.
    private func row(_ sample: Sample, theme: WidgetTheme) -> some View {
        HStack(spacing: 12) {
            Image(systemName: sample.habit.symbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(context.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(sample.habit.name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(theme.label)
                    .strikethrough(sample.done, color: theme.secondaryLabel)
                Text("🔥 \(sample.streak)")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.secondaryLabel)
            }
            Spacer(minLength: 0)
            Image(systemName: sample.done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(sample.done ? context.accent : theme.secondaryLabel.opacity(0.6))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}
