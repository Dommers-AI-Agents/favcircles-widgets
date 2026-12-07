import Foundation

/// The group a widget belongs to (Wes, 2026-12-07: "do the groups"). THE one
/// list: Manage shows widgets under these, and favcircles.com/widgets.html is
/// checked against it (website/tools/build-widgets-page.js fails on a widget
/// filed under another group, or a group titled differently). Case order is
/// display order. Raw values are stable ids — never rename one.
public enum FavWidgetCategory: String, Codable, CaseIterable, Sendable {
    case stores
    case move
    case health
    case sleep
    case goingOut = "going-out"
    case family
    case handy
    case moneyNews = "money-news"

    public var title: String {
        switch self {
        case .stores: return "My Stores"
        case .move: return "Move"
        case .health: return "Health"
        case .sleep: return "Sleep"
        case .goingOut: return "Going out"
        case .family: return "Family & friends"
        case .handy: return "Handy"
        case .moneyNews: return "Money & news"
        }
    }

    /// SF Symbol for the group's header.
    public var symbolName: String {
        switch self {
        case .stores: return "storefront"
        case .move: return "figure.run"
        case .health: return "heart.fill"
        case .sleep: return "moon.zzz.fill"
        case .goingOut: return "fork.knife"
        case .family: return "person.2.fill"
        case .handy: return "wrench.and.screwdriver.fill"
        case .moneyNews: return "chart.line.uptrend.xyaxis"
        }
    }

    /// Descriptors grouped in display order; empty groups left out, and each
    /// group keeps the order the descriptors came in (the person's order).
    public static func grouped(_ descriptors: [FavWidgetDescriptor]) -> [(category: FavWidgetCategory, descriptors: [FavWidgetDescriptor])] {
        allCases.compactMap { category in
            let members = descriptors.filter { $0.category == category }
            return members.isEmpty ? nil : (category, members)
        }
    }
}

/// How a widget stores its data (see `WidgetShardPlanner`).
///
/// - `single`: one document for all time (compact, counter-style data).
/// - `monthly`: a small settings document under the widget id plus one log
///   document per month (`<id>_YYYY-MM`) for entry-style data that grows.
public enum FavWidgetStorage: String, Codable, Sendable {
    case single, monthly
    /// Never saves a document (Weather, Recent Contacts): nothing to fetch
    /// at tab open (2026-10-14: the tab asked for them anyway)
    case none
}

/// The static identity of a widget. `id` doubles as the backend document
/// key, so it is lowercase and stable forever.
public struct FavWidgetDescriptor: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    /// SF Symbol name.
    public let symbolName: String
    /// "#RRGGBB"; the UI layer turns it into a Color.
    public let accentHex: String
    public let category: FavWidgetCategory
    public let storage: FavWidgetStorage
    public let defaultEnabled: Bool
    /// Bump when the Codable model changes shape; stamped on every save so
    /// a future migration knows what it is reading.
    public let schemaVersion: Int
    /// The line after "<title> on FavCircles — " in the share sheet, when the
    /// card's subtitle isn't the right pitch for someone who doesn't have the
    /// app. Absent, the subtitle is used.
    public let shareBlurb: String?

    /// What the share message says about the widget.
    public var shareText: String { shareBlurb ?? subtitle }

    public init(
        id: String,
        title: String,
        subtitle: String,
        symbolName: String,
        accentHex: String,
        category: FavWidgetCategory,
        storage: FavWidgetStorage = .single,
        defaultEnabled: Bool = true,
        schemaVersion: Int = 1,
        shareBlurb: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.accentHex = accentHex
        self.category = category
        self.storage = storage
        self.defaultEnabled = defaultEnabled
        self.schemaVersion = schemaVersion
        self.shareBlurb = shareBlurb
    }

    /// Backend document-key rule (mirrors `WIDGET_ID_RE` server-side).
    public static let idPattern = "^[a-z][a-z0-9_-]{1,47}$"

    public static func isValidId(_ id: String) -> Bool {
        id.range(of: idPattern, options: .regularExpression) != nil
    }
}
