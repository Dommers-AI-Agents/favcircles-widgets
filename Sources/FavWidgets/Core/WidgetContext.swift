import SwiftUI
import FavWidgetsCore

/// Holds one `WidgetStateController` per document id so a widget's card and
/// full view (and the tab's preload) share the same in-memory model.
@MainActor
public final class WidgetStateCache {
    private var controllers: [String: AnyObject] = [:]
    private let store: WidgetDataStore
    /// Documents the tab's batch already fetched (nil = known absent), so a
    /// controller created afterwards (a card scrolled into view) starts
    /// loaded instead of fetching again.
    private var seeded: [String: WidgetDocument?] = [:]
    /// Awaited by controllers created while the batch is in flight.
    public var preloadGate: (() async -> Void)?

    public init(store: WidgetDataStore) {
        self.store = store
    }

    public func controller<M: WidgetModel>(_ type: M.Type, documentId: String, schemaVersion: Int) -> WidgetStateController<M> {
        if let existing = controllers[documentId] as? WidgetStateController<M> {
            return existing
        }
        let controller = WidgetStateController<M>(documentId: documentId, schemaVersion: schemaVersion, store: store)
        controllers[documentId] = controller
        if let entry = seeded[documentId] {
            controller.adopt(entry)
        } else {
            controller.preloadGate = preloadGate
        }
        return controller
    }

    /// Records the batch's documents for controllers created later; ids in
    /// `requested` that came back empty are remembered as absent.
    public func seed(_ documents: [String: WidgetDocument], requested: [String]) {
        for id in requested { seeded[id] = .some(documents[id]) }
    }

    /// Every controller created so far, for flush/refresh sweeps.
    public var all: [any WidgetSyncing] {
        controllers.values.compactMap { $0 as? any WidgetSyncing }
    }
}

/// Type-erased view of a state controller for sweeps.
@MainActor
public protocol WidgetSyncing: AnyObject {
    var documentId: String { get }
    func flush() async
    func reload() async
    func adopt(_ document: WidgetDocument?)
    func restorePendingEdit()
}

extension WidgetStateController: WidgetSyncing {}

/// A photo the host hands a widget to start from, rather than making the
/// person pick one they are already looking at (Moments → "send as postcard").
public struct WidgetLaunchPhoto {
    public let image: PostcardPlatformImage
    /// Where the photo was taken, when the host knows. This is better evidence
    /// of the place than anything the widget could work out for itself.
    public let place: WidgetPlaceRef?

    public init(image: PostcardPlatformImage, place: WidgetPlaceRef? = nil) {
        self.image = image
        self.place = place
    }
}

/// What a widget's views receive: the host, the theme, its descriptor, and
/// access to its documents.
@MainActor
public final class WidgetContext: ObservableObject {
    public let host: FavWidgetHost
    public let theme: WidgetTheme
    /// Updated in place when the widget's details change (a store renamed
    /// itself, 2026-12-01: "i changed the store name to KnightATV but the
    /// widget name didn't change"); the id never changes.
    @Published public internal(set) var descriptor: FavWidgetDescriptor
    public let calendar: Calendar
    let cache: WidgetStateCache

    /// Set by the tab so a card's primary action can open the full screen.
    public var openFullView: () -> Void = {}
    /// Set by the tab so a full view can close itself (after Send, etc.).
    public var closeFullView: () -> Void = {}

    /// A full view that wants the navigation bar's back button for itself
    /// (a live workout returning to the widget's home page) sets this while
    /// that screen is up and clears it after. Return true to consume the
    /// tap; false lets the host pop the widget as usual.
    public var handleBack: (() -> Bool)?

    /// Set by the host immediately before `openFullView` so a widget opens
    /// with a photo already in place. The widget clears it as it reads it, so
    /// the photo is used once and a later visit starts empty.
    public var launchPhoto: WidgetLaunchPhoto?
    /// A printed-postcard order the host wants shown (the "your postcard is
    /// printing" push). The postcard page reads and clears it on appear and
    /// opens that card's detail, topping up history from the server first
    /// if this phone never recorded the send.
    public var launchPostcardOrderId: String?

    /// A quote the host wants opened in the reel — the "quote of the day"
    /// push carries its id. The quotes page reads and clears it on appear.
    public var launchQuoteId: String?

    /// A shared workout the host wants shown (a tapped `workout_shared` row
    /// in the activity feed). The Workouts page reads and clears it on
    /// appear and opens the post, where the viewer can copy it as a routine.
    public var launchWorkoutPostId: String?
    /// Brew Journal: a rating to open (a cheer or comment push).
    public var launchBrewsRatingId: String?
    /// How Are You: a health heads-up opens that plan's health dashboard.
    public var launchCareHealthPlanId: String?

    /// A drink the host wants shown (a friend's sent drink, tapped in chat).
    /// The drink page reads and clears it on appear and opens that recipe.
    public var launchDrinkId: String?
    /// A Coach Mane line to open the Motivation page on (`MotivationLines.id`),
    /// from a notification's "Send to someone" or a friend's chat card.
    public var launchMotivationLineId: String?
    /// With `launchMotivationLineId`: also open the send sheet (the
    /// notification's Send action), rather than only showing the line.
    public var launchMotivationSend = false
    /// A Coach Mane video to open playing (`/app/widget/motivation?video=gym`,
    /// the player's Share link): the page opens with the player up.
    public var launchMotivationVideoId: String?
    /// A received postcard to show (`postcardShares` token), from the printed
    /// card's QR or the web page's "Open it in the app".
    public var launchPostcardShareToken: String?
    /// An event invite link's token (`/app/event/<token>`, a push's invite):
    /// the Events page opens on the join screen.
    public var launchEventToken: String?
    /// An event to open (a "joined" or "new photos" push).
    public var launchEventId: String?

    /// A shared run to open in FavRun (a "watch my run" push or feed row),
    /// or the link token of one to join. The Run page reads and clears them.
    public var launchRunId: String?
    public var launchRunToken: String?

    /// A How Are You? answer to open (its answer, reaction or comment push):
    /// the answer, reactions and comments, and that question's history.
    public var launchCareAskId: String?

    /// A mailed Fridge Mail card to open (its "printing / out for delivery /
    /// delivered" push or bell row): the card as printed, its message and
    /// where it is (Wes, 2026-10-18 — the tap used to open a blank postcard).
    public var launchFridgeMailCardId: String?

    /// A club invite link's token (`/app/club/<token>`, a `club_invite`
    /// push): the Clubs page opens on the join screen.
    public var launchClubToken: String?
    /// A club to open (a bulletin, new-event, reply or joined push).
    public var launchClubId: String?
    /// With `launchClubId`: a post to open on top of the club (a bulletin
    /// or a reply push), so the tap lands on what was said.
    public var launchClubPostId: String?

    /// A Dog Park post to open (`/app/widget/dogs?post=<id>`, a `dog_pet`
    /// or `dog_comment` push): Can I Pet Dat Dog opens on that post.
    public var launchDogPostId: String?
    /// A Daily Dog to open full screen (`?daily=<id>`, the `daily_dog` push).
    public var launchDailyDogId: String?

    /// Await before presenting a launch target (a sheet or cover opened from
    /// launchWorkoutPostId and friends). On the first open the page is still
    /// being pushed, and a sheet presented mid-push flashed blank and closed;
    /// the second tap worked (Wes, 2026-10-02).
    public func waitForPageToSettle() async {
        try? await Task.sleep(nanoseconds: 600_000_000)
    }

    /// Set by the host each time it opens the page: true when the page was
    /// opened to reach a launch target (a push or link) and so appeared
    /// without its push animation (Wes, 2026-11-05: a tap should land on the
    /// thing, not on the widget and then slide to it).
    public var openedForLaunch = false

    /// Whether any launch target is waiting for the page to open it.
    public var hasLaunchTarget: Bool {
        launchPostcardOrderId != nil || launchQuoteId != nil || launchWorkoutPostId != nil
            || launchDrinkId != nil || launchMotivationSend || launchPostcardShareToken != nil
            || launchEventToken != nil || launchEventId != nil || launchRunId != nil || launchRunToken != nil
            || launchCareAskId != nil || launchFridgeMailCardId != nil || launchClubToken != nil
            || launchClubId != nil || launchDogPostId != nil || launchDailyDogId != nil
            || launchMotivationVideoId != nil || launchBrewsRatingId != nil || launchCareHealthPlanId != nil
    }

    /// Presents a launch target: `show` sets the sheet or cover's state. When
    /// the host opened the page for it, the target appears at once with no
    /// animation, as if the app had gone straight there; otherwise it waits
    /// for the page's push like before.
    public func presentLaunched(_ show: () -> Void) async {
        guard openedForLaunch else {
            await waitForPageToSettle()
            show()
            return
        }
        openedForLaunch = false
        // One beat so the page is in the window before it presents
        try? await Task.sleep(nanoseconds: 80_000_000)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, show)
    }

    /// The host sets this before `openFullView` when the page was opened
    /// from the app icon's press-and-hold menu (store widgets mark their
    /// "hold the icon" step done). The page reads and clears it.
    public var launchedFromAppIcon = false

    /// Set by the tab: opens another widget's page ("My Stores" → a store).
    public var openWidget: (String) -> Void = { _ in }
    /// Set by the tab: the account's dismissed-hint keys.
    public var hasSeenHint: (String) -> Bool = { _ in false }
    public var markHintSeen: (String) -> Void = { _ in }
    /// Set by the tab: a nudge card put off with "Not now" (HintSnooze).
    public var hintSnooze: (String) -> HintSnooze? = { _ in nil }
    public var snoozeHint: (String) -> Void = { _ in }
    /// Set by the tab for store widgets: the store directory (add/remove,
    /// promote to its own card).
    public var stores: StoreWidgetDirectory?

    public init(host: FavWidgetHost, theme: WidgetTheme, descriptor: FavWidgetDescriptor, cache: WidgetStateCache, calendar: Calendar = .current) {
        self.host = host
        self.theme = theme
        self.descriptor = descriptor
        self.cache = cache
        self.calendar = calendar
    }

    /// The widget's settings/single document.
    public func state<M: WidgetModel>(_ type: M.Type) -> WidgetStateController<M> {
        cache.controller(type, documentId: descriptor.id, schemaVersion: descriptor.schemaVersion)
    }

    /// One month's shard of a monthly widget.
    public func month<M: WidgetModel>(_ type: M.Type, _ month: MonthKey) -> WidgetStateController<M> {
        cache.controller(type, documentId: WidgetShardPlanner.shardId(widgetId: descriptor.id, month: month), schemaVersion: descriptor.schemaVersion)
    }

    public var accent: Color { Color(hex: descriptor.accentHex) }

    /// Per-widget in-memory objects that outlive a single view (a fetched
    /// candidate pool, a running timer) but are not persisted. Shared by
    /// the card and the full view.
    private var transientObjects: [String: AnyObject] = [:]

    /// Drops every transient object (stores, polling pools). The tab calls
    /// this when the widget is switched off, so a hidden widget stops
    /// holding its feeds and quotes for the life of the app.
    public func clearTransients() {
        transientObjects.removeAll()
    }

    public func transient<T: AnyObject>(_ key: String, make: () -> T) -> T {
        if let existing = transientObjects[key] as? T { return existing }
        let object = make()
        transientObjects[key] = object
        return object
    }

    public func track(_ name: String, _ parameters: [String: String] = [:]) {
        var params = parameters
        params["widget_id"] = descriptor.id
        host.track(WidgetAnalyticsEvent(name, params))
    }

    public var today: DayKey { DayKey(Date(), calendar: calendar) }
    public var currentMonth: MonthKey { MonthKey(Date(), calendar: calendar) }
}
