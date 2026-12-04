import Testing
import Foundation
@testable import FavWidgetsCore

@Suite struct QuoteReelSeedTests {
    let a = QuoteReelItem(id: "a", text: "A", author: "Ann", categories: ["calm"], context: "ctx")
    let b = QuoteReelItem(id: "b", text: "B")
    let c = QuoteReelItem(id: "c", text: "C")

    @Test func tappedQuoteInTheCacheComesFirstWithItsDetails() {
        let preview = QuoteReelItem(id: "a", text: "A", author: "Ann")
        let seeded = QuoteReelSeed.initial(startId: "a", preview: preview, cached: [b, a, c])
        #expect(seeded.map(\.id) == ["a", "b", "c"])
        #expect(seeded[0].context == "ctx")
    }

    @Test func aQuoteTheCacheDoesntHaveShowsFromThePush() {
        let fresh = QuoteReelItem(id: "new", text: "New line", author: "Someone")
        let seeded = QuoteReelSeed.initial(startId: "new", preview: fresh, cached: [b, c])
        #expect(seeded.map(\.id) == ["new", "b", "c"])
        #expect(seeded[0].text == "New line")
    }

    @Test func pushOnlyNoCacheStillShowsTheQuote() {
        let fresh = QuoteReelItem(id: "new", text: "New line")
        #expect(QuoteReelSeed.initial(startId: "new", preview: fresh, cached: []).map(\.id) == ["new"])
    }

    @Test func nothingToShowStaysEmptySoTheSpinnerShows() {
        #expect(QuoteReelSeed.initial(startId: "x", preview: nil, cached: []).isEmpty)
    }

    @Test func noStartKeepsTheCachedOrder() {
        #expect(QuoteReelSeed.initial(startId: nil, preview: nil, cached: [b, c]).map(\.id) == ["b", "c"])
    }

    @Test func aMismatchedPreviewIsIgnored() {
        let other = QuoteReelItem(id: "zzz", text: "Z")
        #expect(QuoteReelSeed.initial(startId: "b", preview: other, cached: [c, b]).map(\.id) == ["b", "c"])
    }

    @Test func theFeedLandingKeepsThePageBeingRead() {
        let fresh = [a, b, c]
        #expect(QuoteReelSeed.selection(in: fresh, keeping: "c", fallback: "a") == 2)
        #expect(QuoteReelSeed.selection(in: fresh, keeping: "gone", fallback: "b") == 1)
        #expect(QuoteReelSeed.selection(in: fresh, keeping: nil, fallback: nil) == 0)
    }

    @Test func theCacheRoundTrips() throws {
        let cache = QuoteReelCache(quotes: [a, b], categories: [QuoteCategory(id: "calm", label: "Calm", blurb: "x")])
        let data = try JSONEncoder().encode(cache)
        #expect(try JSONDecoder().decode(QuoteReelCache.self, from: data) == cache)
    }
}
