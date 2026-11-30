import Testing
import Foundation
@testable import FavWidgetsCore

struct StoreWidgetTests {
    private func descriptor(_ id: String, enabled: Bool = true) -> FavWidgetDescriptor {
        FavWidgetDescriptor(id: id, title: id, subtitle: "", symbolName: "star", accentHex: "#000000",
                            category: .social, storage: .none, defaultEnabled: enabled)
    }

    @Test func storeIds() {
        #expect(StoreWidgetIds.isStore("store-knightatv"))
        #expect(!StoreWidgetIds.isStore("store-"))
        #expect(!StoreWidgetIds.isStore("water"))
        #expect(!StoreWidgetIds.isStore("store-Bad Name"))
        #expect(StoreWidgetIds.isStoreOrStack("mystores"))
    }

    @Test func summaryDecodesLeniently() throws {
        let json = #"{"widgetId":"store-knightatv","venueId":"v1","title":"KnightATV","accentHex":"red","coverUrl":""}"#
        let summary = try JSONDecoder().decode(StoreWidgetSummary.self, from: Data(json.utf8))
        #expect(summary.subtitle == StoreWidgetCopy.defaultSubtitle)
        #expect(summary.accentHex == "#1F6FEB")
        #expect(summary.coverUrl == nil)
        #expect(summary.descriptor.defaultEnabled == false)
        #expect(summary.descriptor.storage == .none)
    }

    @Test func payloadDecodesWithMissingSections() throws {
        let json = #"{"store":{"widgetId":"store-k","title":"K"},"me":{"points":12,"nextReward":{"title":"Hat","points":50}}}"#
        let payload = try WidgetJSON.decode(StoreWidgetPayload.self, from: Data(json.utf8))
        #expect(payload.sections == .all)
        #expect(payload.me.points == 12)
        #expect(StoreWidgetCopy.nextReward(payload.me) == "38 points to Hat")
        #expect(payload.installURL?.absoluteString == "https://api.favcircles.com/app/widget/store-k")
    }

    @Test func cardLinePrefersPointsThenSpecial() {
        var payload = StoreWidgetPayload(store: .init(widgetId: "store-k", title: "K"))
        #expect(StoreWidgetCopy.cardLine(payload, fallback: "tagline") == "tagline")
        payload.me.points = 1
        payload.specials = [.init(id: "o", kind: "offer", title: "10% off tires")]
        #expect(StoreWidgetCopy.cardLine(payload, fallback: "tagline") == "1 point · 10% off tires")
        payload.sections.points = false
        #expect(StoreWidgetCopy.cardLine(payload, fallback: "tagline") == "10% off tires")
    }

    @Test func rewardReadyAndProgress() {
        let me = StoreWidgetPayload.Me(points: 60, nextReward: .init(title: "Hat", points: 50))
        #expect(StoreWidgetCopy.nextReward(me) == "Ready: Hat")
        #expect(StoreWidgetCopy.progress(me) == 1)
    }

    @Test func codeNormalizes() {
        #expect(StoreWidgetCopy.normalizedCode(" ab-12 cd ") == "AB12CD")
    }

    @Test func coachWalksPinThenHold() {
        var state = StoreCoachState(pinned: false, triedHold: false)
        #expect(state.current == .pinToIcon)
        state.pinned = true
        #expect(state.current == .holdIcon)
        state.triedHold = true
        #expect(state.isComplete)
    }

    @Test func stackNeedsTwoUnpromotedStores() {
        let ordered = [descriptor("water"), descriptor("store-a", enabled: false), descriptor("store-b", enabled: false),
                       descriptor("mystores")]
        var prefs = WidgetPreferences(order: ["water", "store-a"])
        // One store: a normal card, no stack
        #expect(StoreStackPlan.apply(prefs: prefs, ordered: ordered).map(\.id) == ["water", "store-a"])
        prefs.order.append("store-b")
        #expect(StoreStackPlan.apply(prefs: prefs, ordered: ordered).map(\.id) == ["water", "mystores"])
        // Promoting one leaves one in the stack: no stack any more
        prefs.setPromoted(true, storeId: "store-a")
        #expect(StoreStackPlan.apply(prefs: prefs, ordered: ordered).map(\.id) == ["water", "store-a", "store-b"])
    }

    @Test func reorderKeepsUnknownStoreIds() {
        // store-x isn't loaded on this phone yet; a drag must not erase it
        let previous = ["water", "store-x", "habits", "weather"]
        let reordered = ["habits", "water", "weather"]
        #expect(WidgetOrdering.preservingUnknown(previous: previous, reordered: reordered)
                == ["habits", "store-x", "water", "weather"])
        // New ids the user had never ordered follow at the end
        #expect(WidgetOrdering.preservingUnknown(previous: ["store-x"], reordered: ["a", "b"]) == ["store-x", "a", "b"])
    }

    @Test func promotedSurvivesMerge() {
        let local = WidgetPreferences(promotedStores: ["store-a"])
        let remote = WidgetPreferences(promotedStores: ["store-b"])
        #expect(WidgetPreferences.merge(local: local, remote: remote).promotedStores == ["store-a"])
        #expect(WidgetPreferences.merge(local: WidgetPreferences(), remote: remote).promotedStores == ["store-b"])
    }

    @Test func oldPrefsDecode() throws {
        let json = #"{"order":["water"],"disabled":[],"seenHints":[]}"#
        let prefs = try JSONDecoder().decode(WidgetPreferences.self, from: Data(json.utf8))
        #expect(prefs.promotedStores == nil)
        #expect(!prefs.isPromoted("store-a"))
    }
}
