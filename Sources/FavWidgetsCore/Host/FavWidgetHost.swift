import Foundation

/// A person the user can send things to (an accepted connection).
public struct WidgetContact: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let avatarURL: URL?

    public init(id: String, displayName: String, avatarURL: URL? = nil) {
        self.id = id
        self.displayName = displayName
        self.avatarURL = avatarURL
    }
}

/// A lightweight pointer to a FavCircles place.
public struct WidgetPlaceRef: Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let city: String?
    /// True when `id` is a canonical globalPlaces id (vs a save-record id).
    public let isGlobal: Bool

    public init(id: String, name: String, city: String? = nil, isGlobal: Bool = true) {
        self.id = id
        self.name = name
        self.city = city
        self.isGlobal = isGlobal
    }
}

public struct WidgetAnalyticsEvent: Sendable {
    public let name: String
    public let parameters: [String: String]

    public init(_ name: String, _ parameters: [String: String] = [:]) {
        self.name = name
        self.parameters = parameters
    }
}

public enum WidgetHaptic: Sendable {
    case light, medium, success, warning, selection
}

/// House rule (Wes, 2026-10-09): EVERY widget has a share card — minimal content that
/// says what was shared, linking back to the app and that widget
/// (`FavWidget.shareCard(context:)`, rendered by `WidgetShareKit`; generic card by default).
/// House rule (Wes, 2026-10-05): a Share is ONE Messages bubble — the card as a
/// `.link` (see `WidgetShareCard`). Never add text that repeats the card, a
/// "get it on FavCircles" line or an App Store URL; only words the user typed.
public enum WidgetShareItem: Sendable {
    case text(String)
    case imageJPEG(Data)
    case url(URL)
    /// A link that Messages draws as one tappable bubble showing `imageJPEG`
    /// (the host hands the share sheet the preview itself, so no web fetch)
    case link(URL, title: String, imageJPEG: Data?)
    /// A local file shared as itself (an event video, contract 0.44.0)
    case file(URL)
}

public struct WidgetAlert: Sendable {
    public let title: String
    public let message: String

    public init(title: String, message: String) {
        self.title = title
        self.message = message
    }
}

/// Everything the postcard widget hands the app to deliver.
public struct WidgetPostcardSend: Sendable {
    public let recipientId: String
    public let imageJPEG: Data
    public let message: String
    public let templateId: String
    public let place: WidgetPlaceRef?
    /// "Sent a postcard to Mom" in the sender's own Activity; off keeps a
    /// surprise off the record (Wes, 2026-10-08)
    public let recordActivity: Bool

    public init(recipientId: String, imageJPEG: Data, message: String, templateId: String, place: WidgetPlaceRef?,
                recordActivity: Bool = true) {
        self.recipientId = recipientId
        self.imageJPEG = imageJPEG
        self.message = message
        self.templateId = templateId
        self.place = place
        self.recordActivity = recordActivity
    }
}

public struct WidgetPostcardReceipt: Sendable {
    public let messageId: String
    public let conversationId: String
    public let imageURL: URL?

    public init(messageId: String, conversationId: String, imageURL: URL?) {
        self.messageId = messageId
        self.conversationId = conversationId
        self.imageURL = imageURL
    }
}


// MARK: - Payment (0.5.0)

/// What the app needs to put a payment sheet on screen. Deliberately carries
/// no Stripe type: the widget package never imports a payment SDK, so the app
/// can change processor without the widgets knowing.
public struct WidgetPaymentRequest: Sendable {
    public let publishableKey: String
    public let merchantDisplayName: String
    public let applePayMerchantId: String
    public let amountCents: Int
    public let currency: String
    /// The single line item shown in the Wallet sheet.
    public let summaryLabel: String

    /// Produces the payment's client secret, called *after* the wallet
    /// authorizes.
    ///
    /// This is a closure rather than a value because Apple requires the
    /// payment sheet to be presented directly from the user's tap, "before
    /// any asynchronous or long-running code". Creating the order up front
    /// and passing a secret in would put a network round trip in front of the
    /// sheet and Apple Pay would refuse to appear.
    public let clientSecret: @Sendable () async throws -> String

    public init(publishableKey: String, merchantDisplayName: String, applePayMerchantId: String,
                amountCents: Int, currency: String, summaryLabel: String,
                clientSecret: @escaping @Sendable () async throws -> String) {
        self.publishableKey = publishableKey
        self.merchantDisplayName = merchantDisplayName
        self.applePayMerchantId = applePayMerchantId
        self.amountCents = amountCents
        self.currency = currency
        self.summaryLabel = summaryLabel
        self.clientSecret = clientSecret
    }
}

public enum WidgetPaymentResult: Sendable {
    case completed
    /// The person dismissed the wallet. Not an error, and nothing was held.
    case canceled
}

/// What a widget may ask of the app. No UIKit types cross this boundary
/// (`Data`, not `UIImage`) so the core stays testable on a Mac and the app
/// owns every presentation decision.
public protocol FavWidgetHost: AnyObject {
    var dataStore: WidgetDataStore { get }
    var currentUserId: String? { get }

    func track(_ event: WidgetAnalyticsEvent)
    func haptic(_ kind: WidgetHaptic)
    func openURL(_ url: URL)
    func share(_ items: [WidgetShareItem])
    func presentAlert(_ alert: WidgetAlert)

    /// The user's accepted connections.
    func fetchConnections() async throws -> [WidgetContact]
    /// Uploads the rendered postcard and delivers it as a message.
    func sendPostcard(_ postcard: WidgetPostcardSend) async throws -> WidgetPostcardReceipt
    /// A place the user is at or near right now, if the app knows one.
    func nearbyOrCurrentPlace() async -> WidgetPlaceRef?

    // MARK: Places (added in 0.2.0)

    /// The device's current location, or nil when unavailable/denied.
    func currentLocation() async -> WidgetCoordinate?
    /// Saved places matching `query` from the user's own lists and the
    /// people they're connected to / follow.
    func fetchPlaces(_ query: WidgetPlaceQuery) async throws -> [WidgetPlaceCandidate]
    /// Opens the place's page in the app.
    func openPlace(_ place: WidgetPlaceRef)

    // MARK: API channel (added in 0.3.0)

    /// An authenticated call to the FavCircles API on the widget's behalf.
    /// Paths are relative ("widgets/nextbar/rounds") and the app only
    /// allows the `widgets/` prefix, so a widget can own its own endpoints
    /// without an app change.
    func request(_ request: WidgetAPIRequest) async throws -> Data

    // MARK: Media (added in 0.4.0)

    /// Uploads a JPEG through the app's image pipeline; returns its public URL.
    /// That pipeline compresses and may downsize, which is right for anything
    /// shown on a screen and wrong for anything going to a printer.
    func uploadImage(_ jpeg: Data) async throws -> URL

    // MARK: Paid print (added in 0.5.0)

    /// Uploads print-resolution artwork with no resizing and a larger size
    /// cap. Separate from `uploadImage` because the ordinary path would
    /// silently reduce a 1875x1275 card to 1280px and ruin the print.
    func uploadPrintImage(_ jpeg: Data) async throws -> URL

    /// False when this device can't pay at all (no wallet, no card). Paid
    /// options are hidden rather than shown as dead buttons.
    var supportsPayment: Bool { get }

    /// Presents the payment sheet and waits for the person to finish with it.
    /// Must be called straight from a user gesture.
    func collectPayment(_ request: WidgetPaymentRequest) async throws -> WidgetPaymentResult

    // MARK: Notifications (added in 0.17.0)

    /// The account's quiet hours, so a widget scheduling local reminders can
    /// stay silent when the server would. nil = none set.
    var quietHours: WidgetQuietHours? { get }

    // MARK: Events (added in 0.26.0)

    /// Saves a photo to the person's Photos library (asks for add-only
    /// access the first time). Throws when they decline.
    func saveImageToPhotos(_ jpeg: Data) async throws
    /// Any venue matching `text` near a point (Apple Maps search), not only
    /// saved places — tagging the bar a party bus just pulled up to.
    func searchPlaces(_ text: String, near: WidgetCoordinate?) async throws -> [WidgetPlaceCandidate]

    /// FavRun's lock-screen / Dynamic Island display (a Live Activity in
    /// the app). Called on start, every few seconds while running, on
    /// pause/resume; nil ends it. Default: nothing.
    func runLiveActivity(_ update: WidgetRunLiveUpdate?)

    /// The workout in progress on the lock screen / Dynamic Island, with a
    /// Done button for the next set (contract 0.54.0). Called whenever the
    /// session changes; nil ends it. Default: nothing.
    func workoutLiveActivity(_ update: WidgetWorkoutLiveUpdate?)

    /// An event on the lock screen / Dynamic Island, kept current by the
    /// server's pushes. Returns false when the phone has Live Activities off.
    func startEventLiveActivity(_ event: WidgetEventLiveStart) async -> Bool
    func stopEventLiveActivity(eventId: String) async
    func isEventLiveActivityOn(eventId: String) -> Bool

    // MARK: Notification permission (added in 0.33.0)

    /// Whether this phone lets FavCircles send pushes.
    func notificationPermission() async -> WidgetNotificationPermission
    /// Shows the iPhone prompt (only possible while `.notDetermined`) and
    /// registers for pushes when allowed. Returns whether they're on now.
    func requestNotificationPermission() async -> Bool
    /// FavCircles in iPhone Settings, for someone who said no before.
    func openNotificationSettings()

    /// Opens the app's Premium paywall, for a widget feature Premium unlocks
    /// (`reason` e.g. "event_video"; contract 0.43.0). Default: nothing.
    func presentPremiumPaywall(reason: String)

    /// Saves a local video file to the camera roll (contract 0.44.0).
    func saveVideoToPhotos(_ file: URL) async throws

    /// Opens a person's profile over the widget; closing it comes back
    /// here (contract 0.44.0).
    func openProfile(userId: String)

    // MARK: Alarms (contract 0.60.0)

    /// Whether this phone can ring real alarms for FavCircles (iOS 26+).
    func alarmPermission() async -> WidgetAlarmPermission
    /// Shows the iPhone's alarm prompt; returns whether alarms are allowed now.
    func requestAlarmPermission() async -> Bool
    /// Makes the phone's alarms exactly `alarms`: sets or replaces each one
    /// (same id = same alarm) and cancels any it set before that's missing.
    func syncAlarms(_ alarms: [WidgetAlarmSpec]) async throws

    // MARK: Apple Music (contract 0.77.0, Wake Up)

    /// Whether this phone can pick Apple Music for an alarm.
    var canPickAppleMusic: Bool { get }
    /// Shows the Apple Music picker (their own music; Apple Music's catalog
    /// too with a subscription). nil = cancelled or not allowed.
    func pickAppleMusic() async -> AppleMusicChoice?

    // MARK: App-icon shortcuts (contract 0.66.0, store widgets)

    /// Whether this widget is in the app icon's press-and-hold menu.
    func isPinnedToAppIcon(widgetId: String) -> Bool
    /// Puts the widget in the app icon's menu (the same as the pin button on
    /// its page, including the "which one goes?" prompt when the menu is
    /// full). `completion` gets whether it ended up pinned.
    func pinToAppIcon(widgetId: String, title: String, completion: @escaping (Bool) -> Void)
}

/// Alarm permission as a widget needs to know it.
public enum WidgetAlarmPermission: String, Sendable {
    /// Older iOS, or a host without alarms
    case unavailable
    case notDetermined, denied, allowed
}

/// One alarm for the phone to ring (Wake Up). Stop opens `stationURL`;
/// Snooze rings again after `snoozeMinutes` (0 = no Snooze button).
public struct WidgetAlarmSpec: Equatable, Sendable {
    /// A UUID string
    public var id: String
    public var hour: Int
    public var minute: Int
    /// 1 = Sunday … 7 = Saturday; empty = rings once
    public var weekdays: [Int]
    public var title: String
    public var stationName: String?
    public var stationURL: URL?
    public var snoozeMinutes: Int
    /// Stop plays this in the Music app instead of opening a link
    public var appleMusic: AppleMusicChoice?

    public init(id: String, hour: Int, minute: Int, weekdays: [Int], title: String,
                stationName: String?, stationURL: URL?, snoozeMinutes: Int, appleMusic: AppleMusicChoice? = nil) {
        self.id = id; self.hour = hour; self.minute = minute; self.weekdays = weekdays; self.title = title
        self.stationName = stationName; self.stationURL = stationURL; self.snoozeMinutes = snoozeMinutes
        self.appleMusic = appleMusic
    }
}

/// Push permission as a widget needs to know it.
public enum WidgetNotificationPermission: String, Sendable {
    case notDetermined, denied, allowed
}

public extension FavWidgetHost {
    func isPinnedToAppIcon(widgetId: String) -> Bool { false }
    func pinToAppIcon(widgetId: String, title: String, completion: @escaping (Bool) -> Void) { completion(false) }
    func presentPremiumPaywall(reason: String) {}
    func saveVideoToPhotos(_ file: URL) async throws {
        throw WidgetAPIError(status: 501, message: "Saving videos isn't available")
    }
    func openProfile(userId: String) {}
    var quietHours: WidgetQuietHours? { nil }
    func saveImageToPhotos(_ jpeg: Data) async throws {
        throw NSError(domain: "FavWidgetHost", code: 1, userInfo: [NSLocalizedDescriptionKey: "Saving photos isn't available"])
    }
    func searchPlaces(_ text: String, near: WidgetCoordinate?) async throws -> [WidgetPlaceCandidate] { [] }
    func runLiveActivity(_ update: WidgetRunLiveUpdate?) {}
    func workoutLiveActivity(_ update: WidgetWorkoutLiveUpdate?) {}
    func startEventLiveActivity(_ event: WidgetEventLiveStart) async -> Bool { false }
    func stopEventLiveActivity(eventId: String) async {}
    func isEventLiveActivityOn(eventId: String) -> Bool { false }
    // An app that doesn't report permission counts as allowed: no nagging
    func notificationPermission() async -> WidgetNotificationPermission { .allowed }
    func requestNotificationPermission() async -> Bool { false }
    func openNotificationSettings() {}
    func alarmPermission() async -> WidgetAlarmPermission { .unavailable }
    func requestAlarmPermission() async -> Bool { false }
    func syncAlarms(_ alarms: [WidgetAlarmSpec]) async throws {}
    var canPickAppleMusic: Bool { false }
    func pickAppleMusic() async -> AppleMusicChoice? { nil }
}

/// What an event's lock-screen display starts with (the server updates it).
public struct WidgetEventLiveStart: Equatable, Sendable {
    public let eventId: String
    public let name: String
    public let emoji: String
    public let members: Int
    public let photos: Int
    public init(eventId: String, name: String, emoji: String, members: Int, photos: Int) {
        self.eventId = eventId; self.name = name; self.emoji = emoji; self.members = members; self.photos = photos
    }
}

/// What the lock screen shows for a workout in progress.
public struct WidgetWorkoutLiveUpdate: Equatable, Sendable {
    public let sessionId: String
    public let name: String
    /// The workout clock counts up from here by itself
    public let startedAt: Date
    public let doneSets: Int
    public let totalSets: Int
    /// The next set; all nil once every set is done
    public let exerciseName: String?
    /// "Set 2 of 4"
    public let setLabel: String?
    /// "135 lb × 8"
    public let numbers: String?
    /// What the lock screen's Done button ticks
    public let nextSetId: String?
    /// A rest countdown running, if any
    public let restEndsAt: Date?

    public init(sessionId: String, name: String, startedAt: Date, doneSets: Int, totalSets: Int, exerciseName: String?,
                setLabel: String?, numbers: String?, nextSetId: String?, restEndsAt: Date?) {
        self.sessionId = sessionId; self.name = name; self.startedAt = startedAt
        self.doneSets = doneSets; self.totalSets = totalSets; self.exerciseName = exerciseName
        self.setLabel = setLabel; self.numbers = numbers; self.nextSetId = nextSetId; self.restEndsAt = restEndsAt
    }

    public init(state: WorkoutLiveState, restEndsAt: Date?) {
        self.init(sessionId: state.sessionId.uuidString, name: state.name, startedAt: state.startedAt,
                  doneSets: state.doneSets, totalSets: state.totalSets, exerciseName: state.next?.exerciseName,
                  setLabel: state.nextSetLabel, numbers: state.nextNumbers, nextSetId: state.next?.setId.uuidString,
                  restEndsAt: restEndsAt.flatMap { $0 > Date() ? $0 : nil })
    }
}

/// What the lock screen shows for a run in progress.
public struct WidgetRunLiveUpdate: Equatable, Sendable {
    /// "3.12"
    public let distance: String
    /// "mi" / "km"
    public let unit: String
    /// "8:42" per unit
    public let pace: String
    /// Moving time so far (the clock to show while paused).
    public let movingSeconds: Double
    /// When running: the date the moving clock counts up from (now − moving
    /// time), so the lock screen ticks by itself between updates.
    public let clockStart: Date?
    public let isPaused: Bool

    public init(distance: String, unit: String, pace: String, movingSeconds: Double, clockStart: Date?, isPaused: Bool) {
        self.distance = distance; self.unit = unit; self.pace = pace
        self.movingSeconds = movingSeconds; self.clockStart = clockStart; self.isPaused = isPaused
    }
}

/// A daily window, in minutes since local midnight; may cross midnight
/// (22:00 → 08:00).
public struct WidgetQuietHours: Equatable, Sendable {
    public let startMinutes: Int
    public let endMinutes: Int

    public init(startMinutes: Int, endMinutes: Int) {
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
    }

    /// From "22:00"/"08:00" as the account stores them.
    public init?(start: String, end: String) {
        func minutes(_ text: String) -> Int? {
            let parts = text.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
            return parts[0] * 60 + parts[1]
        }
        guard let s = minutes(start), let e = minutes(end) else { return nil }
        self.init(startMinutes: s, endMinutes: e)
    }

    public func contains(minute: Int) -> Bool {
        if startMinutes == endMinutes { return false }
        if startMinutes < endMinutes { return minute >= startMinutes && minute < endMinutes }
        return minute >= startMinutes || minute < endMinutes
    }
}

public struct WidgetAPIRequest: Sendable {
    public enum Method: String, Sendable { case get = "GET", post = "POST", put = "PUT", delete = "DELETE" }
    public let method: Method
    public let path: String
    /// JSON body, already encoded.
    public let body: Data?

    public init(_ method: Method, _ path: String, body: Data? = nil) {
        self.method = method
        self.path = path
        self.body = body
    }
}

public struct WidgetAPIError: Error, LocalizedError, Sendable {
    public let status: Int
    public let code: String?
    public let message: String

    public init(status: Int, code: String? = nil, message: String) {
        self.status = status
        self.code = code
        self.message = message
    }

    public var errorDescription: String? { message }
}
