import Foundation

/// Beer 101: a pocket reference for the Brew Journal "Learn" tab. Our own
/// writing; facts are general brewing knowledge.
public enum Beer101 {
    public struct Term: Identifiable, Hashable, Sendable {
        public let term: String
        public let meaning: String
        public var id: String { term }
    }

    public struct Glass: Identifiable, Hashable, Sendable {
        public let name: String
        public let symbol: String
        public let why: String
        public let forStyles: String
        public var id: String { name }
    }

    public struct ServingTemp: Identifiable, Hashable, Sendable {
        public let range: String
        public let styles: String
        public var id: String { range }
    }

    public struct Pairing: Identifiable, Hashable, Sendable {
        public let food: String
        public let emoji: String
        public let beers: String
        public let why: String
        public var id: String { food }
    }

    public static let glossary: [Term] = [
        Term(term: "ABV", meaning: "Alcohol by volume. Most beers are 4–7%; anything over 8% is strong. A 10% beer is about two regular beers' worth of alcohol."),
        Term(term: "IBU", meaning: "International Bitterness Units, a lab measure of hop bitterness. Light lagers sit near 10, big IPAs reach 70+. Sweet malt hides bitterness, so taste can differ from the number."),
        Term(term: "SRM", meaning: "Beer color on a scale: about 2 is pale straw, 10 is amber, 20 is brown, 40+ is black."),
        Term(term: "Ale vs. lager", meaning: "Ales use top-fermenting yeast at warmer temperatures and tend to be fruitier. Lagers ferment cool and slow and taste cleaner and crisper."),
        Term(term: "Malt", meaning: "Grain (mostly barley) that's sprouted and dried. It gives beer its sugar, body and color: bread, caramel, toast, chocolate or coffee notes."),
        Term(term: "Hops", meaning: "Flowers that add bitterness and aroma, anywhere from citrus, pine and tropical fruit to herbal, floral and earthy."),
        Term(term: "Dry-hopped", meaning: "Hops added after boiling, during or after fermentation. Adds aroma without much bitterness."),
        Term(term: "Hazy", meaning: "Cloudy on purpose, from oats, wheat and lots of late hops. Usually soft, juicy and low in bitterness."),
        Term(term: "Session", meaning: "Lower in alcohol (usually under 5%) so you can have a few. A session IPA is a lighter IPA."),
        Term(term: "Double / Imperial", meaning: "A stronger, bigger version of a style: more malt, more hops, more alcohol."),
        Term(term: "Sour / Kettle sour", meaning: "Beer made tart with bacteria like lactobacillus. A kettle sour is soured quickly before boiling: clean and tangy rather than funky."),
        Term(term: "Wild / Funky", meaning: "Fermented with wild yeasts like Brettanomyces, which give earthy, barnyard and leather notes that fans love."),
        Term(term: "Barrel-aged", meaning: "Rested in wooden barrels, often ones that held bourbon or wine. Adds vanilla, oak, coconut and spirit flavor."),
        Term(term: "Nitro", meaning: "Poured with nitrogen instead of only CO₂. Smaller bubbles give a creamy body and a cascading head."),
        Term(term: "Cask / Real ale", meaning: "Unfiltered beer that finishes carbonating in the cask, served a bit warmer with gentle bubbles."),
        Term(term: "Adjunct", meaning: "Anything besides barley malt: corn, rice, oats, fruit, lactose, coffee, vanilla."),
        Term(term: "Lactose", meaning: "Milk sugar yeast can't eat, so it stays sweet and creamy. Found in milk stouts and milkshake IPAs. Not for the lactose-intolerant or vegans."),
        Term(term: "Pastry", meaning: "Dessert-style beer loaded with sweet adjuncts like vanilla, maple, cacao or marshmallow."),
        Term(term: "Body / Mouthfeel", meaning: "How heavy the beer feels: thin and crisp, medium, or full and chewy."),
        Term(term: "Finish", meaning: "The taste that stays after you swallow: dry, sweet, bitter or lingering."),
        Term(term: "Crowler / Growler", meaning: "Take-home containers filled from the tap. A crowler is a 32 oz can sealed on the spot; a growler is a refillable 64 oz jug."),
        Term(term: "Flight", meaning: "Several small pours side by side, the best way to try a brewery's range."),
        Term(term: "Collab", meaning: "A beer two or more breweries made together."),
        Term(term: "Gluten-reduced", meaning: "Made with barley but treated with an enzyme to break down gluten. Not the same as gluten-free, which uses no barley or wheat at all."),
    ]

    public static let glassware: [Glass] = [
        Glass(name: "Shaker pint", symbol: "cylinder", why: "Simple and sturdy, the bar default.", forStyles: "Lagers, pale ales, ambers"),
        Glass(name: "Nonic pint", symbol: "cylinder.split.1x2", why: "The bulge near the top gives grip and keeps glasses from sticking together.", forStyles: "English bitters, stouts, browns"),
        Glass(name: "Tulip", symbol: "wineglass", why: "Wide bowl and flared lip hold aroma and the head.", forStyles: "IPAs, Belgian ales, sours"),
        Glass(name: "Teku", symbol: "wineglass.fill", why: "A stemmed, angled glass that focuses aroma, the craft-bar favorite.", forStyles: "Hazy IPAs, sours, anything aromatic"),
        Glass(name: "Pilsner flute", symbol: "flame", why: "Tall and narrow to show off color and bubbles.", forStyles: "Pilsners, light lagers"),
        Glass(name: "Weizen vase", symbol: "drop", why: "Tall with room for the big fluffy head of wheat beer.", forStyles: "Hefeweizen, dunkelweizen"),
        Glass(name: "Snifter", symbol: "drop.circle", why: "A small balloon you can cup to warm the beer and swirl the aroma.", forStyles: "Imperial stouts, barleywines, barrel-aged"),
        Glass(name: "Chalice / Goblet", symbol: "trophy", why: "Wide, heavy and stemmed, made for sipping strong beer.", forStyles: "Dubbels, tripels, quads"),
        Glass(name: "Stange", symbol: "rectangle.portrait", why: "A slim straight glass for delicate beers served fresh and small.", forStyles: "Kölsch, altbier, gose"),
        Glass(name: "Mug / Stein", symbol: "mug", why: "Thick walls and a handle keep a lager cold and your hand warm.", forStyles: "German lagers, Oktoberfest"),
    ]

    public static let servingTemps: [ServingTemp] = [
        ServingTemp(range: "35–40°F (very cold)", styles: "Light lagers, hard seltzers, non-alcoholic"),
        ServingTemp(range: "40–45°F (cold)", styles: "Pilsners, helles, kölsch, wheat beers, gose and fruited sours"),
        ServingTemp(range: "45–50°F (cool)", styles: "IPAs, pale ales, ambers, saisons, dry stouts, porters"),
        ServingTemp(range: "50–55°F (cellar)", styles: "Belgian ales, English bitters, Flanders reds, lambics"),
        ServingTemp(range: "55–60°F (cellar-warm)", styles: "Imperial stouts, barleywines, quads, barrel-aged beers"),
    ]

    /// How to taste, in five steps.
    public static let howToTaste: [(title: String, detail: String)] = [
        ("Look", "Hold it to the light. Color, clarity (clear or hazy) and how the head forms and lasts."),
        ("Swirl & smell", "Give a gentle swirl and take a few short sniffs. Most of what you taste is aroma: malt (bread, caramel, roast) and hops (citrus, pine, fruit, flowers)."),
        ("Sip", "Let it cover your tongue. Sweet or dry? How bitter? Does the flavor change from first sip to swallow?"),
        ("Feel", "Light or full? Fizzy or soft? Creamy, crisp, warming?"),
        ("Finish", "Breathe out after swallowing. What lingers, and for how long? That's the finish."),
    ]

    public static let pairings: [Pairing] = [
        Pairing(food: "Spicy food", emoji: "🌶️", beers: "Hazy IPA, wheat beer, Mexican lager", why: "Fruitiness and bubbles calm the heat. Very bitter IPAs can make it hotter."),
        Pairing(food: "Burgers & barbecue", emoji: "🍔", beers: "Amber ale, porter, pale ale", why: "Caramel and roast echo the char; hops cut the fat."),
        Pairing(food: "Pizza", emoji: "🍕", beers: "Pilsner, amber ale, pale ale", why: "Crisp and toasty beers stand up to cheese and tomato."),
        Pairing(food: "Seafood & oysters", emoji: "🦪", beers: "Dry stout, gose, witbier, pilsner", why: "Light, briny or roasty beers flatter delicate fish."),
        Pairing(food: "Tacos", emoji: "🌮", beers: "Mexican lager, Vienna lager, session IPA", why: "Clean and refreshing between bites."),
        Pairing(food: "Fried food", emoji: "🍟", beers: "Pilsner, saison, West Coast IPA", why: "Carbonation and bitterness scrub away the grease."),
        Pairing(food: "Cheese", emoji: "🧀", beers: "Sharp cheddar + IPA · brie + tripel · blue + imperial stout", why: "Match intensity: strong cheese, strong beer."),
        Pairing(food: "Chocolate & dessert", emoji: "🍫", beers: "Imperial stout, milk stout, fruit lambic", why: "The dessert should be no sweeter than the beer."),
        Pairing(food: "Salads", emoji: "🥗", beers: "Kölsch, Berliner weisse, saison", why: "Light and tart beers act like a vinaigrette."),
        Pairing(food: "Roast chicken & pork", emoji: "🍗", beers: "Märzen, saison, Belgian blonde", why: "Toasty malt and peppery yeast suit roasted meat."),
    ]
}
