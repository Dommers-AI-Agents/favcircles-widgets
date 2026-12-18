import SwiftUI
import FavWidgetsCore

/// What Calories looks like in use, for someone who hasn't logged anything
/// yet (Wes, 2026-12-18: "No page should ever be empty"). View-only
/// constants: never written to the person's log.
struct CalorieExamples: View {
    let context: WidgetContext
    let goal: Int

    private static let foods: [FoodEntry] = [
        FoodEntry(name: "Oatmeal with berries", kcal: 320, protein: 10, carbs: 56, fat: 6),
        FoodEntry(name: "Turkey sandwich", kcal: 480, protein: 32, carbs: 45, fat: 16),
        FoodEntry(name: "Apple", kcal: 95),
        FoodEntry(name: "Latte", kcal: 190, protein: 10, carbs: 18, fat: 7)
    ]

    var body: some View {
        let theme = context.theme
        let eaten = Self.foods.reduce(0) { $0 + $1.kcal }
        let sampleGoal = goal > eaten ? goal : 2000
        VStack(spacing: 20) {
            WidgetHowItWorks([
                .init("fork.knife", "Type what you ate and about how many calories."),
                .init("chart.pie.fill", "See what's left for the day at a glance."),
                .init("arrow.counterclockwise", "Tap a recent food to log it again in one go.")
            ], accent: context.accent, theme: theme)

            WidgetExampleSection(note: "Your foods show up here once you log one.", theme: theme) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 16) {
                        CalorieRingView(consumed: eaten, goal: sampleGoal, theme: theme, accent: context.accent, size: 72, lineWidth: 8)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(CalorieFormat.kcal(sampleGoal - eaten)) left")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.label)
                            Text("of \(CalorieFormat.kcal(sampleGoal)) kcal")
                                .font(.system(size: 13))
                                .foregroundStyle(theme.secondaryLabel)
                        }
                        Spacer(minLength: 0)
                    }
                    VStack(spacing: 8) {
                        ForEach(Self.foods) { food in
                            CalorieDayView.entryRow(food, theme: theme)
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
            }
        }
        .padding(.vertical, 8)
    }
}
