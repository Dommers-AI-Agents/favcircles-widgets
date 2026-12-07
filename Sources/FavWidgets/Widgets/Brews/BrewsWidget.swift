import SwiftUI
import FavWidgetsCore

/// Brew Journal: what's on tap near you, a style guide and Beer 101, and (as
/// people rate) your beers and your network's. Opens full from day one: the
/// catalog is seeded from venue tap lists (Charlotte Beer Garden first).
///
/// RULE (Wes, 2026-10-01, re-confirmed 2026-12-07): nothing about beer goes to
/// the home Activity feed. Social stays inside this widget.
public struct BrewsWidget: FavWidget {
    public init() {}

    public let descriptor = FavWidgetDescriptor(
        id: "brews",
        title: "Brew Journal",
        subtitle: "What's on tap, beer styles and your ratings",
        symbolName: "mug.fill",
        accentHex: "#D98E1C",
        category: .goingOut,
        storage: .monthly,
        shareBlurb: "What's on tap near you, a beer style guide, and the beers your friends love."
    )

    public func makeCardView(context: WidgetContext) -> AnyView {
        AnyView(BrewsCardView(context: context, state: context.state(BrewsSettings.self), store: BrewsStore.shared(context)))
    }

    public func makeFullView(context: WidgetContext) -> AnyView {
        AnyView(BrewsFullView(context: context, state: context.state(BrewsSettings.self), store: BrewsStore.shared(context)))
    }

    public func refresh(context: WidgetContext) async {
        await BrewsStore.shared(context).load(context: context)
    }
}

extension WidgetStateController where Model == BrewsSettings {
    /// Today's beer, picked once a day from what's on tap; nothing before the
    /// legal-drinking-age confirm.
    @MainActor
    func pickBeerOfTheDay(context: WidgetContext, store: BrewsStore, liked: Set<String> = []) {
        guard model.ageConfirmed, model.beerOfTheDay?.day != context.today, let venue = store.venues.first,
              let taps = store.taps[venue.globalPlaceId], !taps.isEmpty else { return }
        guard let tap = BeerOfTheDayPicker.pick(from: taps, day: context.today, userId: context.host.currentUserId,
                                                recent: model.recentPickIds, likedStyleIds: liked) else { return }
        update { $0.notePick(BrewPick(day: context.today, tap: tap, venue: venue)) }
    }
}
