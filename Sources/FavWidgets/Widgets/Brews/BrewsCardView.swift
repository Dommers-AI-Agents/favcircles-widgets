import SwiftUI
import FavWidgetsCore

struct BrewsCardView: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    @ObservedObject var store: BrewsStore

    var body: some View {
        let theme = context.theme
        WidgetCard(context: context) {
            if !state.model.ageConfirmed {
                WidgetUI.summary("What's on tap, beer styles and Beer 101", theme: theme)
            } else if let pick = state.model.beerOfTheDay, pick.day == context.today {
                Text("Beer of the day: \(pick.name)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.label)
                    .lineLimit(1)
                WidgetUI.summary(cardDetail(pick), theme: theme)
            } else if let venue = store.venues.first {
                Text("\(venue.onTapCount) beers on tap")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.label)
                WidgetUI.summary(venue.name ?? "Near you", theme: theme)
            } else {
                WidgetUI.summary("Beer styles, tap lists and your ratings", theme: theme)
            }
        }
        .task {
            await state.loadIfNeeded()
            await store.loadIfNeeded(context: context)
            state.pickBeerOfTheDay(context: context, store: store)
        }
    }

    private func cardDetail(_ pick: BrewPick) -> String {
        let style = BeerStyleMapper.style(for: pick.style, category: pick.category)?.name ?? pick.style
        return [pick.brewery, style, BrewText.abv(pick.abv)].compactMap { $0 }.joined(separator: " · ")
    }
}
