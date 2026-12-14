import Foundation

/// "Not now" on a nudge card (Wes, 2026-12-14: "If I click not now, it
/// should remember and not show me every time. Maybe remind me once in a
/// while upon entry"). Each Not now hides the card for longer: 14 days, then
/// 30, then 60; the fourth puts it away for good. Saved in WidgetPreferences
/// so it follows the account.
public struct HintSnooze: Codable, Equatable, Sendable {
    /// How many times the person said Not now.
    public var count: Int
    /// Hidden until this moment; nil = hidden for good.
    public var until: Date?

    public init(count: Int, until: Date?) {
        self.count = count
        self.until = until
    }

    /// Days hidden after the 1st, 2nd, 3rd Not now; past the list, for good.
    public static let gapsInDays = [14, 30, 60]

    /// The snooze after one more Not now at `now`.
    public static func after(_ previous: HintSnooze?, now: Date, calendar: Calendar = .current) -> HintSnooze {
        let count = (previous?.count ?? 0) + 1
        guard count <= gapsInDays.count else { return HintSnooze(count: count, until: nil) }
        let until = calendar.date(byAdding: .day, value: gapsInDays[count - 1], to: now) ?? now
        return HintSnooze(count: count, until: until)
    }

    /// Whether the card stays hidden at `now`.
    public func hides(at now: Date) -> Bool {
        guard let until else { return true }
        return now < until
    }

    /// Two devices' snoozes for one card: the one with more Not nows wins.
    public static func merge(_ a: HintSnooze?, _ b: HintSnooze?) -> HintSnooze? {
        guard let a else { return b }
        guard let b else { return a }
        return a.count >= b.count ? a : b
    }
}
