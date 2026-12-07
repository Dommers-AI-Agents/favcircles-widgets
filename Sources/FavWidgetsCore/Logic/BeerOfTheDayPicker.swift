import Foundation

/// Picks the day's beer from what's on tap. Stable for a day and a person
/// (same inputs, same beer), different from the recent picks, leaning to
/// styles the person rated well, else to local beers.
public enum BeerOfTheDayPicker {
    public static func pick(from taps: [BrewTap], day: DayKey, userId: String?, recent: [String], likedStyleIds: Set<String> = []) -> BrewTap? {
        guard !taps.isEmpty else { return nil }
        let recentSet = Set(recent)
        let fresh = taps.filter { !recentSet.contains($0.beerId) }
        let base = fresh.isEmpty ? taps : fresh
        let liked = base.filter { tap in tap.styleInfo.map { likedStyleIds.contains($0.id) } ?? false }
        let local = base.filter(\.local)
        let pool = !liked.isEmpty ? liked : (!local.isEmpty ? local : base)
        // Order by id first so the pick doesn't depend on the server's order.
        let sorted = pool.sorted { $0.beerId < $1.beerId }
        let index = Int(stableHash("\(day.rawValue)|\(userId ?? "")") % UInt64(sorted.count))
        return sorted[index]
    }

    /// FNV-1a: the same on every device and every launch (Swift's hashValue isn't).
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}
