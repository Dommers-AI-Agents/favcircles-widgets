import Foundation

/// Maps the style names venues use ("IPA - New England / Hazy",
/// "Sour - Fruited Gose", "Lager - American Light") to a Brew Journal style.
/// Rules run in order, most specific first; every pattern must all appear
/// (case- and accent-insensitive). nil = we don't know (shown as written).
public enum BeerStyleMapper {
    private static let rules: [(all: [String], id: String)] = [
        // IPAs, specific first
        (["ipa", "triple", "hazy"], "double-hazy"),
        (["ipa", "double", "hazy"], "double-hazy"),
        (["ipa", "imperial", "hazy"], "double-hazy"),
        (["ipa", "session", "hazy"], "session-ipa"),
        (["ipa", "milkshake"], "milkshake-ipa"),
        (["ipa", "fruited"], "fruited-ipa"),
        (["ipa", "sour"], "fruited-ipa"),
        (["ipa", "black"], "black-ipa"),
        (["cascadian"], "black-ipa"),
        (["ipa", "brut"], "brut-ipa"),
        (["ipa", "cold"], "cold-ipa"),
        (["ipa", "rye"], "rye-ipa"),
        (["ipa", "english"], "english-ipa"),
        (["ipa", "session"], "session-ipa"),
        (["ipa", "hazy"], "hazy-ipa"),
        (["ipa", "new england"], "hazy-ipa"),
        (["ipa", "double"], "double-ipa"),
        (["ipa", "imperial"], "double-ipa"),
        (["ipa", "white"], "american-wheat"),
        (["ipa"], "west-coast-ipa"),
        // Pale ales
        (["pale ale", "hazy"], "hazy-ipa"),
        (["pale ale", "belgian"], "belgian-pale"),
        (["pale ale", "english"], "english-bitter"),
        (["bitter"], "english-bitter"),
        (["esb"], "english-bitter"),
        (["pale ale"], "pale-ale"),
        (["blonde"], "blonde-ale"),
        (["golden ale"], "blonde-ale"),
        (["cream ale"], "cream-ale"),
        // Sours
        (["smoothie"], "smoothie-sour"),
        (["sour", "pastry"], "smoothie-sour"),
        (["gose"], "gose"),
        (["berliner"], "berliner-weisse"),
        (["flanders"], "flanders-red"),
        (["oud bruin"], "flanders-red"),
        (["kriek"], "fruit-lambic"),
        (["framboise"], "fruit-lambic"),
        (["lambic", "fruit"], "fruit-lambic"),
        (["gueuze"], "lambic"),
        (["lambic"], "lambic"),
        (["wild ale"], "wild-ale"),
        (["sour", "fruited"], "fruited-sour"),
        (["sour"], "fruited-sour"),
        // Stouts & porters
        (["stout", "barrel"], "barrel-aged-stout"),
        (["stout", "pastry"], "pastry-stout"),
        (["stout", "imperial", "coffee"], "imperial-stout"),
        (["stout", "imperial"], "imperial-stout"),
        (["stout", "double"], "imperial-stout"),
        (["stout", "milk"], "milk-stout"),
        (["stout", "sweet"], "milk-stout"),
        (["stout", "oatmeal"], "oatmeal-stout"),
        (["stout", "white"], "coffee-beer"),
        (["stout", "golden"], "coffee-beer"),
        (["stout", "dry"], "dry-stout"),
        (["stout"], "dry-stout"),
        (["porter", "coffee"], "coffee-beer"),
        (["porter", "baltic"], "porter"),
        (["porter"], "porter"),
        // Lagers
        (["lager", "light"], "light-lager"),
        (["lager", "mexican"], "mexican-lager"),
        (["lager", "helles"], "helles"),
        (["helles", "bock"], "maibock"),
        (["maibock"], "maibock"),
        (["doppelbock"], "doppelbock"),
        (["bock"], "bock"),
        (["helles"], "helles"),
        (["dunkel", "weizen"], "dunkelweizen"),
        (["dunkelweizen"], "dunkelweizen"),
        (["munich dunkel"], "dunkel"),
        (["tmave"], "dunkel"),
        (["lager", "dark"], "dunkel"),
        (["schwarzbier"], "schwarzbier"),
        (["vienna"], "vienna-lager"),
        (["marzen"], "marzen"),
        (["oktoberfest"], "marzen"),
        (["festbier"], "festbier"),
        (["dortmunder"], "dortmunder"),
        (["lager", "amber"], "vienna-lager"),
        (["lager", "red"], "vienna-lager"),
        (["lager", "fruited"], "fruit-beer"),
        (["pilsner", "czech"], "pilsner-czech"),
        (["pilsner", "bohemian"], "pilsner-czech"),
        (["pilsner", "italian"], "italian-pils"),
        (["pilsner"], "pilsner-german"),
        (["pils"], "pilsner-german"),
        (["lager", "pale"], "american-lager"),
        (["lager"], "american-lager"),
        (["rauchbier"], "smoked-beer"),
        (["smoked"], "smoked-beer"),
        (["steinbier"], "smoked-beer"),
        // Wheat
        (["hefeweizen"], "hefeweizen"),
        (["witbier"], "witbier"),
        (["wheat", "fruited"], "fruit-beer"),
        (["wheatwine"], "wheatwine"),
        (["wheat wine"], "wheatwine"),
        (["wheat"], "american-wheat"),
        // Belgian
        (["saison"], "saison"),
        (["farmhouse"], "saison"),
        (["tripel"], "tripel"),
        (["dubbel"], "dubbel"),
        (["quadrupel"], "quad"),
        (["belgian", "dark strong"], "quad"),
        (["belgian strong golden"], "belgian-strong-golden"),
        (["belgian", "strong"], "belgian-strong-golden"),
        (["belgian", "blonde"], "belgian-blonde"),
        // Amber, brown, strong
        (["red ale", "irish"], "irish-red"),
        (["irish red"], "irish-red"),
        (["red ale"], "amber-ale"),
        (["amber ale"], "amber-ale"),
        (["scotch"], "scottish-ale"),
        (["scottish"], "scottish-ale"),
        (["wee heavy"], "scottish-ale"),
        (["altbier"], "altbier"),
        (["brown ale"], "brown-ale"),
        (["dark ale"], "brown-ale"),
        (["barleywine"], "barleywine"),
        (["kolsch"], "kolsch"),
        (["california common"], "california-common"),
        // Ciders & friends
        (["perry"], "perry"),
        (["pear", "cider"], "perry"),
        (["cider"], "cider"),
        (["mead"], "mead"),
        (["seltzer"], "hard-seltzer"),
        (["ginger beer"], "cider"),
        (["kombucha"], "hard-seltzer"),
        (["iced tea"], "hard-seltzer"),
        // Specialty
        (["non alcoholic"], "non-alcoholic"),
        (["non-alcoholic"], "non-alcoholic"),
        (["gluten"], "gluten-free"),
        (["pumpkin"], "spice-beer"),
        (["winter"], "spice-beer"),
        (["spiced"], "spice-beer"),
        (["chile"], "spice-beer"),
        (["chilli"], "spice-beer"),
        (["coffee"], "coffee-beer"),
        (["fruit beer"], "fruit-beer"),
    ]

    /// Folded for matching: lowercase, accents off ("Kölsch" → "kolsch").
    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
    }

    /// The style for a venue's style name, or its category as a fallback.
    public static func styleId(for style: String?, category: String? = nil) -> String? {
        for text in [style, category].compactMap({ $0 }).map(fold) where !text.isEmpty {
            if let rule = rules.first(where: { $0.all.allSatisfy { text.contains($0) } }) { return rule.id }
        }
        return nil
    }

    public static func style(for style: String?, category: String? = nil) -> BeerStyle? {
        styleId(for: style, category: category).flatMap(BeerStyleLibrary.style(id:))
    }
}
