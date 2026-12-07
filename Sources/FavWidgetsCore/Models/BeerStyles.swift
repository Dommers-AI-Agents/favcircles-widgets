import Foundation

/// The Brew Journal style guide: our own short write-ups (nothing copied from
/// any beer site). Ranges are typical, not rules. `similar` drives "Try next".
public enum BeerFamily: String, Codable, CaseIterable, Sendable {
    case paleLager, darkLager, wheat, paleAle, ipa, belgian, amber, brownAle, porterStout, strongAle, sour, hybrid, specialty, ciderSeltzer

    public var label: String {
        switch self {
        case .paleLager: return "Pale lagers"
        case .darkLager: return "Amber & dark lagers"
        case .wheat: return "Wheat beers"
        case .paleAle: return "Pale ales"
        case .ipa: return "IPAs"
        case .belgian: return "Belgian & farmhouse"
        case .amber: return "Amber & red ales"
        case .brownAle: return "Brown ales"
        case .porterStout: return "Porters & stouts"
        case .strongAle: return "Strong ales"
        case .sour: return "Sours & wild"
        case .hybrid: return "Hybrids"
        case .specialty: return "Fruit, spice & specialty"
        case .ciderSeltzer: return "Ciders, meads & seltzers"
        }
    }

    public var emoji: String {
        switch self {
        case .paleLager: return "🌾"
        case .darkLager: return "🍂"
        case .wheat: return "☁️"
        case .paleAle: return "🌼"
        case .ipa: return "🌲"
        case .belgian: return "🏰"
        case .amber: return "🍁"
        case .brownAle: return "🌰"
        case .porterStout: return "☕️"
        case .strongAle: return "🔥"
        case .sour: return "🍋"
        case .hybrid: return "🔀"
        case .specialty: return "🍓"
        case .ciderSeltzer: return "🍏"
        }
    }

    /// Glass tint for a style without a label photo (straw → black).
    public var colorHex: String {
        switch self {
        case .paleLager, .ciderSeltzer: return "#F3C94B"
        case .wheat: return "#F0D27A"
        case .paleAle, .ipa: return "#E3A33B"
        case .belgian, .hybrid: return "#D98E32"
        case .amber, .darkLager: return "#B5562A"
        case .brownAle: return "#7A3E1E"
        case .porterStout: return "#2B1A12"
        case .strongAle: return "#8E3A1F"
        case .sour, .specialty: return "#D8506A"
        }
    }
}

public struct BeerStyle: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let family: BeerFamily
    /// What it tastes like, in a sentence or two.
    public let flavor: String
    public let abv: ClosedRange<Double>
    public let ibu: ClosedRange<Int>
    public let glass: String
    public let pairing: String
    public let similar: [String]

    public var abvText: String { "\(Self.fmt(abv.lowerBound))–\(Self.fmt(abv.upperBound))% ABV" }
    public var ibuText: String { "\(ibu.lowerBound)–\(ibu.upperBound) IBU" }
    public static func fmt(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v) }
}

public enum BeerStyleLibrary {
    public static func style(id: String) -> BeerStyle? { byId[id] }
    public static func styles(in family: BeerFamily) -> [BeerStyle] { all.filter { $0.family == family } }
    static let byId: [String: BeerStyle] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static func s(_ id: String, _ name: String, _ family: BeerFamily, _ flavor: String, _ abv: ClosedRange<Double>, _ ibu: ClosedRange<Int>, _ glass: String, _ pairing: String, _ similar: [String]) -> BeerStyle {
        BeerStyle(id: id, name: name, family: family, flavor: flavor, abv: abv, ibu: ibu, glass: glass, pairing: pairing, similar: similar)
    }

    public static let all: [BeerStyle] = [
        // Pale lagers
        s("light-lager", "Light Lager", .paleLager, "Very pale, very crisp and barely bitter. Built to be cold and easy, with a whisper of grain.", 3.2...4.5, 5...12, "Shaker pint", "Wings, hot dogs, ballpark food", ["american-lager", "kolsch", "mexican-lager"]),
        s("american-lager", "American Lager", .paleLager, "Clean and bubbly with a light cracker sweetness and a dry, fast finish.", 4.2...5.3, 8...18, "Shaker pint", "Burgers, pizza, fried chicken", ["light-lager", "mexican-lager", "helles"]),
        s("mexican-lager", "Mexican Lager", .paleLager, "Bright and corn-crisp, often served with lime. Light body, refreshing on a hot day.", 4.0...5.0, 8...18, "Bottle or pint", "Tacos, ceviche, grilled shrimp", ["american-lager", "vienna-lager", "light-lager"]),
        s("pilsner-german", "German Pilsner", .paleLager, "Straw-gold and snappy, with herbal, flowery hops and a clean, dry bitterness.", 4.4...5.2, 22...40, "Pilsner flute", "Bratwurst, pretzels, salads", ["pilsner-czech", "helles", "kolsch"]),
        s("pilsner-czech", "Czech Pilsner", .paleLager, "Rounder and maltier than the German kind, with soft bread, spicy hops and a lingering bitter finish.", 4.2...5.4, 30...45, "Mug or tulip pilsner", "Roast pork, sausages, goulash", ["pilsner-german", "helles", "italian-pils"]),
        s("italian-pils", "Italian Pilsner", .paleLager, "A pilsner dry-hopped for extra floral, grassy aroma. Crisp, aromatic and dry.", 4.5...5.5, 25...40, "Pilsner flute", "Pizza, prosciutto, bitter greens", ["pilsner-german", "cold-ipa", "helles"]),
        s("helles", "Munich Helles", .paleLager, "Soft, bready and gently sweet with just enough hop to keep it clean. Pure comfort.", 4.5...5.5, 16...22, "Mug", "Pretzels, roast chicken, mild cheese", ["pilsner-german", "kolsch", "festbier"]),
        s("festbier", "Festbier", .paleLager, "Golden fest lager: fuller malt than a helles, smooth, a little toasty, dangerously drinkable.", 5.8...6.3, 18...25, "Maß (liter mug)", "Roast chicken, sausages, pretzels", ["helles", "marzen", "dortmunder"]),
        s("dortmunder", "Dortmunder Export", .paleLager, "A golden lager balanced right in the middle: bready malt, firm hops, a touch of minerality.", 4.8...6.0, 20...30, "Pint", "Ham sandwiches, potato salad", ["helles", "pilsner-german", "festbier"]),
        s("cold-ipa", "Cold IPA", .paleLager, "Brewed lean and crisp like a lager but hopped like an IPA. Bright tropical-citrus hops, bone-dry finish.", 6.0...7.5, 40...65, "Tulip", "Spicy noodles, fish tacos", ["west-coast-ipa", "italian-pils", "pale-ale"]),

        // Amber & dark lagers
        s("vienna-lager", "Vienna Lager", .darkLager, "Copper-colored with toasty, lightly sweet malt and a smooth, dry finish.", 4.7...5.5, 18...30, "Pint", "Mexican food, roast pork", ["marzen", "amber-ale", "mexican-lager"]),
        s("marzen", "Märzen / Oktoberfest", .darkLager, "Amber, toasty and bready with a clean malt richness and little hop flavor.", 5.6...6.3, 18...24, "Mug", "Sausages, schnitzel, roast chicken", ["vienna-lager", "festbier", "bock"]),
        s("dunkel", "Munich Dunkel", .darkLager, "Brown lager with bread crust, toffee and a soft chocolate edge, yet light on its feet.", 4.5...5.6, 18...28, "Mug", "Roast pork, mushrooms, rye bread", ["schwarzbier", "marzen", "brown-ale"]),
        s("schwarzbier", "Schwarzbier", .darkLager, "A black lager: looks like a stout, drinks light. Gentle roast and cocoa, crisp finish.", 4.4...5.4, 20...35, "Pint", "Barbecue, smoked sausage", ["dunkel", "porter", "dry-stout"]),
        s("bock", "Bock", .darkLager, "Strong, malty lager with toasted bread and caramel, warming but smooth.", 6.3...7.2, 20...27, "Stein or goblet", "Roast meats, aged cheese", ["doppelbock", "marzen", "maibock"]),
        s("maibock", "Maibock / Helles Bock", .darkLager, "A pale, strong spring lager: honeyed malt, a touch of spicy hop and a dry finish.", 6.3...7.4, 23...35, "Goblet", "Ham, spicy dishes, soft cheese", ["bock", "helles", "tripel"]),
        s("doppelbock", "Doppelbock", .darkLager, "Rich and dark with dark fruit, toasted bread and caramel. A meal in a glass.", 7.0...10.0, 16...26, "Goblet", "Roast duck, chocolate desserts", ["bock", "barleywine", "quad"]),

        // Wheat
        s("hefeweizen", "Hefeweizen", .wheat, "Cloudy German wheat beer bursting with banana and clove from the yeast. Soft, fizzy and light.", 4.3...5.6, 8...15, "Tall weizen vase", "Brunch, white sausage, salads", ["dunkelweizen", "witbier", "american-wheat"]),
        s("dunkelweizen", "Dunkelweizen", .wheat, "A dark hefeweizen: banana and clove over caramel and bread crust.", 4.3...5.6, 10...18, "Weizen vase", "Banana bread, roast pork", ["hefeweizen", "dunkel", "brown-ale"]),
        s("witbier", "Witbier", .wheat, "Hazy Belgian wheat beer brewed with orange peel and coriander. Zesty, peppery, refreshing.", 4.5...5.5, 8...20, "Tumbler", "Mussels, salads, seafood", ["hefeweizen", "saison", "american-wheat"]),
        s("american-wheat", "American Wheat", .wheat, "Clean, light wheat ale without the banana-clove yeast, often with a touch of citrus hop.", 4.0...5.5, 15...30, "Pint", "Salads, fish, light pasta", ["witbier", "kolsch", "blonde-ale"]),
        s("berliner-weisse", "Berliner Weisse", .sour, "Low-strength, tart wheat beer. Sharp, lemony and fizzy; often served with fruit.", 2.8...3.8, 3...8, "Bowl or tulip", "Goat cheese, salads, oysters", ["gose", "fruited-sour", "witbier"]),

        // Pale ales
        s("blonde-ale", "Blonde Ale", .paleAle, "Easy golden ale with light honey-bread malt and a gentle hop touch. A great first craft beer.", 4.1...5.5, 15...28, "Pint", "Salads, grilled chicken, sushi", ["kolsch", "american-wheat", "cream-ale"]),
        s("cream-ale", "Cream Ale", .paleAle, "Light, crisp and a little sweet, often with corn. Smooth, not creamy as in dairy.", 4.2...5.6, 8...20, "Pint", "Fried fish, nachos", ["blonde-ale", "american-lager", "kolsch"]),
        s("pale-ale", "American Pale Ale", .paleAle, "Balanced and bright: citrus and pine hops over a light caramel backbone.", 4.5...6.2, 30...50, "Pint", "Burgers, fish and chips, cheddar", ["session-ipa", "west-coast-ipa", "amber-ale"]),
        s("english-bitter", "English Bitter / ESB", .paleAle, "Biscuity malt, earthy-fruity English hops and a balanced bitterness. Best a little cool, not ice cold.", 3.8...6.2, 25...45, "Nonic pint", "Fish and chips, pub food", ["pale-ale", "amber-ale", "brown-ale"]),
        s("session-ipa", "Session IPA", .ipa, "All the hop aroma of an IPA in a lighter, lower-alcohol beer.", 3.5...5.0, 30...50, "Pint", "Tacos, grain bowls", ["pale-ale", "west-coast-ipa", "hazy-ipa"]),

        // IPAs
        s("west-coast-ipa", "West Coast IPA", .ipa, "Clear, dry and assertively bitter with pine, grapefruit and resin.", 6.0...7.5, 50...80, "Tulip or pint", "Spicy food, burgers, sharp cheddar", ["pale-ale", "double-ipa", "cold-ipa"]),
        s("hazy-ipa", "Hazy / New England IPA", .ipa, "Juicy and soft: a cloudy pour full of tropical fruit and citrus with low bitterness and a pillowy body.", 6.0...7.5, 25...50, "Tulip or teku", "Fried chicken, Thai food", ["double-hazy", "session-ipa", "fruited-ipa"]),
        s("double-ipa", "Double / Imperial IPA", .ipa, "A bigger IPA: intense hops, more malt to balance and a warming finish.", 7.5...10.0, 60...100, "Tulip", "Spicy curry, blue cheese, carrot cake", ["west-coast-ipa", "double-hazy", "barleywine"]),
        s("double-hazy", "Double Hazy IPA", .ipa, "Hazy IPA turned up: thick, juicy, sweet-ish and strong.", 7.5...9.5, 30...60, "Teku", "Spicy fried chicken, mango desserts", ["hazy-ipa", "double-ipa", "fruited-ipa"]),
        s("fruited-ipa", "Fruited IPA", .ipa, "An IPA with real fruit or purée: hop citrus meets mango, passion fruit or berries.", 5.5...8.0, 25...60, "Tulip", "Ceviche, jerk chicken", ["hazy-ipa", "fruited-sour", "double-hazy"]),
        s("milkshake-ipa", "Milkshake IPA", .ipa, "Hazy IPA with lactose (and often vanilla and fruit): sweet, creamy and dessert-like.", 6.0...8.0, 20...40, "Teku", "Spicy food, fruit desserts", ["fruited-ipa", "double-hazy", "pastry-stout"]),
        s("black-ipa", "Black IPA", .ipa, "Dark as a porter, hopped like an IPA: pine and citrus with a light roast edge.", 6.0...8.0, 50...80, "Tulip", "Barbecue, blackened fish", ["west-coast-ipa", "schwarzbier", "porter"]),
        s("english-ipa", "English IPA", .ipa, "More malt and earthy, marmalade hops than the American kind; firmly bitter, less fruity.", 5.0...7.5, 40...60, "Nonic pint", "Curry, fish and chips", ["english-bitter", "pale-ale", "west-coast-ipa"]),
        s("brut-ipa", "Brut IPA", .ipa, "Bone-dry and sparkling like champagne, with bright hop aroma and very little bitterness.", 6.0...7.5, 15...30, "Flute", "Oysters, fried snacks", ["cold-ipa", "hazy-ipa", "saison"]),
        s("rye-ipa", "Rye IPA", .ipa, "An IPA with rye for a spicy, slightly earthy edge and a drier body.", 6.0...8.0, 50...75, "Tulip", "Pastrami, smoked meats", ["west-coast-ipa", "amber-ale", "black-ipa"]),

        // Belgian & farmhouse
        s("saison", "Saison / Farmhouse", .belgian, "Dry, fizzy and peppery with fruity yeast and sometimes a rustic funk.", 5.0...7.5, 20...35, "Tulip", "Roast chicken, salads, goat cheese", ["witbier", "belgian-blonde", "tripel"]),
        s("belgian-blonde", "Belgian Blonde", .belgian, "Golden and smooth with honeyed malt, fruity yeast and a soft spice.", 6.0...7.5, 15...30, "Chalice", "Mussels, roast chicken", ["tripel", "saison", "belgian-pale"]),
        s("belgian-pale", "Belgian Pale Ale", .belgian, "Copper and toasty with fruity, slightly spicy yeast and a moderate bitterness.", 4.8...5.5, 20...30, "Tulip", "Mussels, frites", ["belgian-blonde", "english-bitter", "amber-ale"]),
        s("dubbel", "Dubbel", .belgian, "Dark Belgian ale with raisin, plum and caramel, dry and warming.", 6.0...7.6, 15...25, "Chalice", "Stews, roast pork, brie", ["quad", "brown-ale", "doppelbock"]),
        s("tripel", "Tripel", .belgian, "Golden, strong and surprisingly light-bodied: fruity, spicy, honeyed and dry.", 7.5...9.5, 20...40, "Chalice", "Thai food, roast turkey, washed-rind cheese", ["belgian-blonde", "belgian-strong-golden", "maibock"]),
        s("belgian-strong-golden", "Belgian Strong Golden", .belgian, "Pale, very bubbly and strong but deceptively light, with pear, pepper and a dry finish.", 7.5...10.5, 22...35, "Tulip", "Lobster, spicy dishes", ["tripel", "belgian-blonde", "brut-ipa"]),
        s("quad", "Quadrupel / Belgian Dark Strong", .belgian, "Rich, dark and warming with fig, dark sugar, raisin and spice.", 8.0...12.0, 20...35, "Chalice", "Roast duck, dark chocolate, aged cheese", ["dubbel", "doppelbock", "barleywine"]),

        // Amber & red
        s("amber-ale", "American Amber / Red Ale", .amber, "Caramel and toast in the middle, citrusy hops around it. Balanced and food-friendly.", 4.5...6.2, 25...45, "Pint", "Barbecue, burgers, pizza", ["pale-ale", "vienna-lager", "irish-red"]),
        s("irish-red", "Irish Red Ale", .amber, "Smooth caramel and toffee with a light roasted dryness at the end. Easy and malty.", 3.8...5.0, 18...28, "Nonic pint", "Shepherd's pie, corned beef", ["amber-ale", "brown-ale", "scottish-ale"]),
        s("scottish-ale", "Scottish Ale / Wee Heavy", .amber, "Malt-forward and caramel-rich; the strong 'wee heavy' version is toffee-sweet and warming.", 3.0...10.0, 10...35, "Thistle glass", "Lamb, smoked salmon, shortbread", ["irish-red", "barleywine", "doppelbock"]),
        s("altbier", "Altbier", .amber, "A copper German ale fermented cool: toasty malt, firm bitterness, clean finish.", 4.3...5.5, 25...50, "Stange", "Sausages, rye bread", ["kolsch", "amber-ale", "vienna-lager"]),

        // Brown
        s("brown-ale", "Brown Ale", .brownAle, "Nutty, toasty and lightly chocolatey with a smooth, easy body.", 4.2...6.3, 20...40, "Nonic pint", "Roast pork, mushrooms, nuts", ["dunkel", "porter", "irish-red"]),

        // Porters & stouts
        s("porter", "Porter", .porterStout, "Dark and smooth with chocolate, coffee and caramel, lighter than it looks.", 4.5...6.5, 25...45, "Nonic pint", "Barbecue, chili, chocolate cake", ["dry-stout", "brown-ale", "schwarzbier"]),
        s("dry-stout", "Irish Dry Stout", .porterStout, "Black and creamy (often on nitro) with dry roasted-coffee flavors and a light body.", 3.8...5.0, 25...45, "Nonic pint", "Oysters, stew, shepherd's pie", ["porter", "milk-stout", "oatmeal-stout"]),
        s("milk-stout", "Milk / Sweet Stout", .porterStout, "Lactose makes it sweet and creamy: coffee with cream and milk chocolate.", 4.0...6.0, 20...40, "Pint", "Brownies, ice cream, barbecue", ["oatmeal-stout", "dry-stout", "pastry-stout"]),
        s("oatmeal-stout", "Oatmeal Stout", .porterStout, "Silky and smooth from oats, with coffee, cocoa and a gentle sweetness.", 4.2...6.0, 25...40, "Pint", "Oysters, chili, oatmeal cookies", ["milk-stout", "dry-stout", "porter"]),
        s("imperial-stout", "Imperial Stout", .porterStout, "Big, black and warming: dark chocolate, espresso, dark fruit and roast.", 8.0...12.0, 50...90, "Snifter", "Chocolate, blue cheese, smoked meats", ["barrel-aged-stout", "pastry-stout", "barleywine"]),
        s("pastry-stout", "Pastry Stout", .porterStout, "An imperial stout made like dessert, with vanilla, cacao, coffee, maple or coconut.", 8.0...14.0, 25...60, "Snifter", "Dessert on its own", ["imperial-stout", "milk-stout", "barrel-aged-stout"]),
        s("barrel-aged-stout", "Barrel-Aged Stout", .porterStout, "Imperial stout rested in bourbon or other spirit barrels: vanilla, oak, coconut and booze.", 10.0...16.0, 40...80, "Snifter", "Crème brûlée, aged gouda", ["imperial-stout", "pastry-stout", "barleywine"]),

        // Strong ales
        s("barleywine", "Barleywine", .strongAle, "Very strong and rich: toffee, dark fruit and hops, built for slow sipping.", 8.0...12.0, 35...100, "Snifter", "Stilton, fruitcake", ["imperial-stout", "scottish-ale", "quad"]),
        s("wheatwine", "Wheatwine", .strongAle, "A strong, honeyed wheat ale: bready, fruity and warming.", 8.5...12.0, 30...60, "Snifter", "Fruit tarts, soft cheese", ["barleywine", "tripel", "belgian-strong-golden"]),

        // Sours
        s("gose", "Gose", .sour, "Tart and lightly salty with coriander; bright, refreshing, often fruited.", 4.0...5.5, 5...12, "Stange or tulip", "Ceviche, oysters, salads", ["berliner-weisse", "fruited-sour", "witbier"]),
        s("fruited-sour", "Fruited Sour / Kettle Sour", .sour, "Tangy and juicy with lots of fruit, from raspberry to passion fruit. Sweet-tart and lively.", 4.0...7.0, 3...12, "Tulip", "Goat cheese, fruit desserts", ["gose", "berliner-weisse", "fruited-ipa"]),
        s("smoothie-sour", "Smoothie Sour", .sour, "A thick, fruit-loaded sour, often with lactose or vanilla: like a tart fruit smoothie.", 5.0...7.5, 3...12, "Teku", "Dessert on its own", ["fruited-sour", "milkshake-ipa", "gose"]),
        s("flanders-red", "Flanders Red / Oud Bruin", .sour, "Barrel-aged Belgian sour with cherry, red wine and balsamic tang.", 5.0...8.0, 8...25, "Tulip", "Duck, steak salad, chocolate", ["lambic", "wild-ale", "dubbel"]),
        s("lambic", "Lambic / Gueuze", .sour, "Spontaneously fermented Belgian sour: dry, funky, earthy and complex. Gueuze blends old and young.", 5.0...8.0, 0...10, "Tulip or flute", "Mussels, goat cheese", ["flanders-red", "wild-ale", "fruit-lambic"]),
        s("fruit-lambic", "Kriek / Fruit Lambic", .sour, "Lambic aged on whole fruit, usually cherry (kriek) or raspberry (framboise). Tart and vivid.", 4.0...7.0, 0...10, "Flute", "Chocolate, cheesecake", ["lambic", "fruited-sour", "flanders-red"]),
        s("wild-ale", "American Wild Ale", .sour, "Brewed with wild yeasts or bacteria, often in barrels: funky, tart, layered.", 5.0...9.0, 5...30, "Tulip", "Charcuterie, washed-rind cheese", ["lambic", "saison", "flanders-red"]),

        // Hybrids
        s("kolsch", "Kölsch", .hybrid, "Pale, delicate and crisp: an ale that drinks like a lager, with a soft fruity whisper.", 4.4...5.2, 18...30, "Stange", "Salads, sushi, light fish", ["helles", "blonde-ale", "pilsner-german"]),
        s("california-common", "California Common", .hybrid, "Lager yeast fermented warm: toasty, woody-minty hops and a firm, dry finish.", 4.5...5.5, 30...45, "Pint", "Sourdough, burgers", ["amber-ale", "vienna-lager", "altbier"]),

        // Specialty
        s("fruit-beer", "Fruit Beer", .specialty, "Any beer brewed with fruit; the fruit should taste real, from light and bright to jammy.", 4.0...7.0, 5...30, "Tulip", "Salads, fruit desserts", ["fruited-sour", "american-wheat", "fruited-ipa"]),
        s("spice-beer", "Spiced / Pumpkin / Winter Beer", .specialty, "Seasonal beers with spices like cinnamon, nutmeg, ginger or pumpkin: warm and festive.", 5.0...9.0, 10...30, "Snifter or tulip", "Holiday food, pie", ["brown-ale", "scottish-ale", "milk-stout"]),
        s("coffee-beer", "Coffee Beer", .specialty, "Beer brewed with coffee, often a stout or porter, but sometimes a blonde or cream ale.", 4.5...12.0, 20...60, "Pint or snifter", "Brunch, tiramisu", ["porter", "milk-stout", "imperial-stout"]),
        s("smoked-beer", "Smoked Beer / Rauchbier", .specialty, "Malt dried over a wood fire: smoky like bacon or campfire, on a smooth lager or ale base.", 4.5...6.5, 20...30, "Mug", "Barbecue, smoked cheese", ["marzen", "porter", "schwarzbier"]),
        s("non-alcoholic", "Non-Alcoholic Beer", .specialty, "Under 0.5% ABV. Today's best taste like the real thing: crisp lagers, hoppy IPAs, even stouts.", 0.0...0.5, 5...60, "Any", "Anything", ["light-lager", "session-ipa", "american-wheat"]),
        s("gluten-free", "Gluten-Free Beer", .specialty, "Brewed from sorghum, millet or rice, or with gluten removed. Flavor ranges from crisp to hoppy.", 4.0...7.0, 10...50, "Pint", "Anything", ["american-lager", "pale-ale", "fruit-beer"]),

        // Ciders, meads & seltzers
        s("cider", "Cider", .ciderSeltzer, "Fermented apple juice, from bone-dry and tart to sweet and fruity. Naturally gluten-free.", 4.0...8.5, 0...0, "Tulip or pint", "Pork, sharp cheddar, salads", ["perry", "fruited-sour", "hard-seltzer"]),
        s("perry", "Perry / Pear Cider", .ciderSeltzer, "Like cider, but from pears: softer, floral and a little sweeter.", 4.0...8.0, 0...0, "Flute", "Soft cheese, salads", ["cider", "belgian-strong-golden"]),
        s("mead", "Mead", .ciderSeltzer, "Honey wine: from light and sparkling to rich and dessert-sweet, often with fruit or spice.", 6.0...14.0, 0...0, "Wine glass", "Cheese, fruit desserts", ["cider", "wheatwine"]),
        s("hard-seltzer", "Hard Seltzer", .ciderSeltzer, "Sparkling water with alcohol and fruit flavor: light, very dry, low in calories.", 4.0...6.0, 0...0, "Can or highball", "Light snacks, the beach", ["cider", "light-lager", "gose"]),
    ]
}
