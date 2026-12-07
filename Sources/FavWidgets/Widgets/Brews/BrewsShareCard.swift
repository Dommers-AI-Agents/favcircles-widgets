import FavWidgetsCore

extension BrewsWidget {
    /// Today's beer of the day; the generic card otherwise. Never a rating or
    /// anything personal the person didn't choose to show.
    @MainActor
    public func shareCard(context: WidgetContext) async -> WidgetShareCardContent? {
        let state = context.state(BrewsSettings.self)
        await state.loadIfNeeded()
        guard state.model.ageConfirmed, let pick = state.model.beerOfTheDay, pick.day == context.today else { return nil }
        let style = BeerStyleMapper.style(for: pick.style, category: pick.category)?.name ?? pick.style
        return .brews(name: pick.name, brewery: pick.brewery, style: style, abv: pick.abv, venue: pick.venueName)
    }
}
