import Foundation

/// Brew Journal's own 0–100 "Fav Score". Four aspects (look, aroma, taste,
/// feel) and an overall, each 1–5 in half steps; overall counts double.
/// Quick ratings give only an overall.
public struct BeerAspects: Codable, Equatable, Sendable {
    public var look: Double?
    public var aroma: Double?
    public var taste: Double?
    public var feel: Double?
    public var overall: Double

    public init(look: Double? = nil, aroma: Double? = nil, taste: Double? = nil, feel: Double? = nil, overall: Double) {
        self.look = look
        self.aroma = aroma
        self.taste = taste
        self.feel = feel
        self.overall = overall
    }

    public var isQuick: Bool { [look, aroma, taste, feel].allSatisfy { $0 == nil } }
}

public enum BeerScoreBand: String, Codable, CaseIterable, Sendable {
    case legendary, excellent, solid, fine, meh, pass

    public var label: String {
        switch self {
        case .legendary: return "Legendary"
        case .excellent: return "Excellent"
        case .solid: return "Solid"
        case .fine: return "Fine"
        case .meh: return "Meh"
        case .pass: return "Pass"
        }
    }

    public var emoji: String {
        switch self {
        case .legendary: return "🏆"
        case .excellent: return "🤩"
        case .solid: return "👍"
        case .fine: return "🙂"
        case .meh: return "😐"
        case .pass: return "👎"
        }
    }

    public var colorHex: String {
        switch self {
        case .legendary: return "#C68A00"
        case .excellent: return "#2E9E5B"
        case .solid: return "#4A8FD9"
        case .fine: return "#8C8C99"
        case .meh: return "#C77B30"
        case .pass: return "#C94A4A"
        }
    }
}

public enum BeerScore {
    public static let steps: [Double] = stride(from: 1.0, through: 5.0, by: 0.5).map { $0 }

    /// Snap to the nearest half star in 1...5.
    public static func clampStep(_ value: Double) -> Double {
        min(5, max(1, (value * 2).rounded() / 2))
    }

    /// 0–100: the weighted mean of the given aspects (overall ×2), mapped so
    /// 1 → 20 and 5 → 100.
    public static func score(_ a: BeerAspects) -> Int {
        var total = clampStep(a.overall) * 2
        var weight = 2.0
        for value in [a.look, a.aroma, a.taste, a.feel].compactMap({ $0 }) {
            total += clampStep(value)
            weight += 1
        }
        return Int((total / weight * 20).rounded())
    }

    public static func band(_ score: Int) -> BeerScoreBand {
        switch score {
        case 95...: return .legendary
        case 88..<95: return .excellent
        case 80..<88: return .solid
        case 70..<80: return .fine
        case 60..<70: return .meh
        default: return .pass
        }
    }

    /// The average of several scores, rounded; nil for none.
    public static func average(_ scores: [Int]) -> Int? {
        guard !scores.isEmpty else { return nil }
        return Int((Double(scores.reduce(0, +)) / Double(scores.count)).rounded())
    }
}
