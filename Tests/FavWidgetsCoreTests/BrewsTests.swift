import Foundation
import Testing
@testable import FavWidgetsCore

/// Brew Journal core: the style guide is self-consistent, every style name on
/// Charlotte Beer Garden's list (2026-12-07) maps to a style, the Fav Score
/// and its bands, the beer-of-the-day pick, and the settings merge.
struct BrewsTests {
    @Test func everySimilarStyleExists() {
        let ids = Set(BeerStyleLibrary.all.map(\.id))
        #expect(ids.count == BeerStyleLibrary.all.count, "duplicate style id")
        for style in BeerStyleLibrary.all {
            for id in style.similar { #expect(ids.contains(id), "\(style.id) → \(id)") }
            #expect(!style.similar.contains(style.id))
            #expect(style.abv.lowerBound <= style.abv.upperBound)
        }
        #expect(BeerStyleLibrary.all.count >= 70)
        for family in BeerFamily.allCases where family != .hybrid {
            #expect(!BeerStyleLibrary.styles(in: family).isEmpty, "\(family) has no styles")
        }
    }

    /// Every style string on the Charlotte Beer Garden tap list, 2026-12-07 ("Other" aside).
    static let tapListStyles = [
        "Altbier - Traditional", "Barleywine - English", "Belgian Blonde", "Belgian Strong Golden Ale", "Belgian Tripel",
        "Bitter - Extra Special / Strong (ESB)", "Bitter - Session / Ordinary", "Blonde / Golden Ale - American", "Blonde / Golden Ale - Other",
        "Bock - Doppelbock", "Bock - Single / Traditional", "Brown Ale - American", "Brown Ale - English", "Brown Ale - Imperial / Double",
        "Brown Ale - Other", "California Common", "Chilli / Chile Beer", "Cider - Applewine", "Cider - Dry", "Cider - Herbed / Spiced",
        "Cider - Other Fruit", "Cider - Sweet", "Cider - Traditional / Apfelwein", "Cream Ale", "Dark Ale", "Farmhouse Ale - Saison",
        "Festbier", "Fruit Beer", "Hard Ginger Beer", "Hard Kombucha / Jun", "Hard Seltzer", "Historical Beer - Steinbier",
        "IPA - American", "IPA - Black / Cascadian Dark Ale", "IPA - Fruited", "IPA - Imperial / Double",
        "IPA - Imperial / Double New England / Hazy", "IPA - New England / Hazy", "IPA - Other", "IPA - Session",
        "IPA - Session New England / Hazy", "IPA - Sour", "IPA - Triple New England / Hazy", "IPA - White / Wheat", "Kölsch",
        "Lager - Amber / Red", "Lager - American", "Lager - American Amber / Red", "Lager - American Light", "Lager - Dark",
        "Lager - Fruited", "Lager - Helles", "Lager - Mexican", "Lager - Munich Dunkel", "Lager - Other", "Lager - Pale",
        "Lager - Tmavé (Czech Dark)", "Lager - Vienna", "Märzen", "Pale Ale - American", "Pale Ale - Belgian", "Pale Ale - English",
        "Pale Ale - New England / Hazy", "Pale Ale - New Zealand", "Pale Ale - XPA (Extra Pale)", "Pilsner - American",
        "Pilsner - Czech / Bohemian", "Pilsner - German", "Pilsner - Other", "Porter - American", "Porter - Baltic", "Porter - Coffee",
        "Porter - Other", "Pumpkin / Yam Beer", "RTD - Hard Iced Tea", "Red Ale - American Amber / Red", "Red Ale - Imperial / Double",
        "Red Ale - Irish", "Schwarzbier", "Sour - Berliner Weisse", "Sour - Fruited", "Sour - Fruited Berliner Weisse",
        "Sour - Fruited Gose", "Sour - Other", "Sour - Smoothie / Pastry", "Stout - Imperial / Double", "Stout - Imperial / Double Coffee",
        "Stout - Imperial / Double Pastry", "Stout - Irish Dry", "Stout - Milk / Sweet", "Stout - Oatmeal", "Stout - Other",
        "Stout - Pastry", "Stout - Russian Imperial", "Stout - White / Golden", "Wheat Beer - American Pale Wheat", "Wheat Beer - Fruited",
        "Wheat Beer - Hefeweizen", "Wheat Beer - Other", "Wheat Beer - Witbier / Blanche", "Winter Ale"
    ]

    @Test func everyTapListStyleMaps() {
        let missing = Self.tapListStyles.filter { BeerStyleMapper.styleId(for: $0) == nil }
        #expect(missing.isEmpty, "unmapped: \(missing)")
        for name in Self.tapListStyles {
            if let id = BeerStyleMapper.styleId(for: name) { #expect(BeerStyleLibrary.style(id: id) != nil, "\(name) → \(id)") }
        }
    }

    @Test func mapperPicksTheSpecificStyle() {
        #expect(BeerStyleMapper.styleId(for: "IPA - Imperial / Double New England / Hazy") == "double-hazy")
        #expect(BeerStyleMapper.styleId(for: "IPA - New England / Hazy") == "hazy-ipa")
        #expect(BeerStyleMapper.styleId(for: "IPA - American") == "west-coast-ipa")
        #expect(BeerStyleMapper.styleId(for: "Sour - Fruited Gose") == "gose")
        #expect(BeerStyleMapper.styleId(for: "Cider - Herbed / Spiced") == "cider")
        #expect(BeerStyleMapper.styleId(for: "Kölsch") == "kolsch")
        #expect(BeerStyleMapper.styleId(for: "Lager - American Light") == "light-lager")
        #expect(BeerStyleMapper.styleId(for: "Stout - Imperial / Double Pastry") == "pastry-stout")
        #expect(BeerStyleMapper.styleId(for: "Bitter - Session / Ordinary") == "english-bitter")
        #expect(BeerStyleMapper.styleId(for: "Other", category: "IPA (New England)") == "hazy-ipa")
        #expect(BeerStyleMapper.styleId(for: "Other") == nil)
    }

    @Test func favScoreAndBands() {
        #expect(BeerScore.score(BeerAspects(overall: 5)) == 100)
        #expect(BeerScore.score(BeerAspects(overall: 1)) == 20)
        #expect(BeerScore.score(BeerAspects(look: 4, aroma: 4, taste: 5, feel: 4, overall: 5)) == 90)   // (4+4+5+4+5×2)/6 = 4.5
        #expect(BeerScore.score(BeerAspects(overall: 4.3)) == 90)   // snapped to 4.5
        #expect(BeerScore.band(95) == .legendary)
        #expect(BeerScore.band(94) == .excellent)
        #expect(BeerScore.band(80) == .solid)
        #expect(BeerScore.band(79) == .fine)
        #expect(BeerScore.band(60) == .meh)
        #expect(BeerScore.band(59) == .pass)
        #expect(BeerScore.average([90, 85]) == 88)
        #expect(BeerScore.average([]) == nil)
    }

    private func tap(_ id: String, style: String = "Lager - Pale", local: Bool = false) -> BrewTap {
        BrewTap(beerId: id, name: id, style: style, isLocal: local)
    }

    @Test func beerOfTheDayIsStableFreshAndLeansLocal() {
        let taps = [tap("a"), tap("b", local: true), tap("c", local: true), tap("d")]
        let day = DayKey(rawValue: "2026-12-07")
        let first = BeerOfTheDayPicker.pick(from: taps, day: day, userId: "u1", recent: [])
        #expect(first == BeerOfTheDayPicker.pick(from: taps.reversed(), day: day, userId: "u1", recent: []))
        #expect(first?.local == true)
        let next = BeerOfTheDayPicker.pick(from: taps, day: day, userId: "u1", recent: ["b", "c"])
        #expect(next.map { ["a", "d"].contains($0.beerId) } == true)
        let liked = BeerOfTheDayPicker.pick(from: taps + [tap("s", style: "Stout - Milk / Sweet")], day: day, userId: "u1", recent: [], likedStyleIds: ["milk-stout"])
        #expect(liked?.beerId == "s")
        #expect(BeerOfTheDayPicker.pick(from: [], day: day, userId: nil, recent: []) == nil)
    }

    @Test func settingsMergeKeepsEveryWant() {
        var a = BrewsSettings.empty
        a.toggleWant(BrewBeerRef(beerId: "1", name: "One", brewery: nil, style: nil))
        var b = BrewsSettings.empty
        b.ageConfirmed = true
        b.toggleWant(BrewBeerRef(beerId: "2", name: "Two", brewery: nil, style: nil))
        let merged = BrewsSettings.merge(local: a, remote: b)
        #expect(merged.ageConfirmed)
        #expect(Set(merged.wantList.map(\.beerId)) == ["1", "2"])
        a.toggleWant(BrewBeerRef(beerId: "1", name: "One", brewery: nil, style: nil))
        #expect(a.wantList.isEmpty)
    }

    @Test func settingsDecodeOldOrPartialDocuments() throws {
        let decoded = try JSONDecoder().decode(BrewsSettings.self, from: Data("{}".utf8))
        #expect(decoded == .empty)
    }

    @Test func pourAndMenuText() {
        #expect(BrewPour(label: "16oz Draft", oz: 16, price: 6.5, calories: 220).summary == "16oz Draft · $6.50 · 220 cal")
        #expect(BrewText.menu("Local (1st Floor)") == "Local · 1st Floor")
        #expect(BrewText.subtitle(style: "Hazy IPA", abv: 6.8, place: "Asheville, NC") == "Hazy IPA · 6.8% · Asheville, NC")
    }

    @Test func beerSpotsAreBarsOrBeerNamedRankedSensibly() {
        func place(_ id: String, _ name: String, _ category: String, lat: Double) -> WidgetPlaceCandidate {
            WidgetPlaceCandidate(id: id, name: name, coordinate: WidgetCoordinate(latitude: lat, longitude: -80.85), category: category, source: .mine)
        }
        let here = WidgetCoordinate(latitude: 35.22, longitude: -80.85)
        let places = [
            place("far-brew", "Resident Culture Brewing", "restaurant", lat: 35.30),
            place("near-bar", "Sea Level", "bar", lat: 35.221),
            place("near-brew", "Sycamore Brewing", "restaurant", lat: 35.21),
            place("cafe", "Not Just Coffee", "cafe", lat: 35.22),
            place("cbg", "Charlotte Beer Garden", "restaurant", lat: 35.40),
            place("near-bar", "Sea Level", "bar", lat: 35.221)
        ]
        let ranked = BeerSpotRanker.rank(places, near: here, tapListPlaceIds: ["cbg"]).map(\.id)
        #expect(ranked == ["cbg", "near-brew", "far-brew", "near-bar"])
        #expect(BeerSpotRanker.isBeerNamed("Wooden Robot Brewery"))
        #expect(!BeerSpotRanker.isBeerNamed("Taco Palace"))   // "tap" must be a whole word
    }

    @Test func tapFilterCombinesMenuFamilyLocalAndWords() {
        let taps = [
            BrewTap(beerId: "1", name: "Gaelic Ale", brewery: "Highland", style: "Red Ale - American Amber / Red", menu: "Local (1st Floor)", isLocal: true),
            BrewTap(beerId: "2", name: "Hazy Jane", brewery: "BrewDog", style: "IPA - New England / Hazy", menu: "International (2nd Floor)"),
            BrewTap(beerId: "3", name: "Juicy Bits", brewery: "Weldwerks", style: "IPA - New England / Hazy", menu: "International (2nd Floor)"),
            BrewTap(beerId: "4", name: "Kölsch", brewery: "Sycamore", style: "Kölsch", menu: "Local (1st Floor)", isLocal: true)
        ]
        #expect(BrewTapFilter().apply(taps).count == 4)
        #expect(BrewTapFilter(family: .ipa).apply(taps).map(\.beerId) == ["2", "3"])
        #expect(BrewTapFilter(localOnly: true).apply(taps).map(\.beerId) == ["1", "4"])
        #expect(BrewTapFilter(menu: "International (2nd Floor)", query: "brewdog").apply(taps).map(\.beerId) == ["2"])
        #expect(BrewTapFilter(query: "kolsch").apply(taps).map(\.beerId) == ["4"])
        #expect(BrewTapFilter(query: "hazy weld").apply(taps).map(\.beerId) == ["3"])
        #expect(BrewTapFilter.menus(in: taps) == ["Local (1st Floor)", "International (2nd Floor)"])
        #expect(BrewTapFilter.families(in: taps).first == .ipa)
    }
}
