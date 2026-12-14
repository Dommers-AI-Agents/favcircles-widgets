import XCTest
@testable import FavWidgetsCore

/// The widget groups (Wes, 2026-12-07): one list, shown in Manage and checked
/// against favcircles.com/widgets.html by website/tools/build-widgets-page.js.
final class WidgetGroupTests: XCTestCase {
    private func d(_ id: String, _ category: FavWidgetCategory) -> FavWidgetDescriptor {
        FavWidgetDescriptor(id: id, title: id, subtitle: "", symbolName: "star", accentHex: "#000000", category: category)
    }

    func testDisplayOrderStoresFirstMoneyLast() {
        XCTAssertEqual(FavWidgetCategory.allCases.first, .stores)
        XCTAssertEqual(FavWidgetCategory.allCases.last, .moneyNews)
        XCTAssertEqual(FavWidgetCategory.allCases.count, 8)
    }

    func testTitlesAndRawValuesAreUnique() {
        let titles = FavWidgetCategory.allCases.map(\.title)
        XCTAssertEqual(Set(titles).count, titles.count)
        XCTAssertEqual(FavWidgetCategory.goingOut.rawValue, "going-out")
        XCTAssertEqual(FavWidgetCategory.moneyNews.rawValue, "money-news")
        XCTAssertEqual(FavWidgetCategory.family.title, "Family & friends")
    }

    func testGroupedKeepsGroupOrderAndThePersonsOrderInside() {
        let input = [d("quotes", .moneyNews), d("run", .move), d("water", .health), d("workouts", .move), d("weather", .handy)]
        let groups = FavWidgetCategory.grouped(input)
        XCTAssertEqual(groups.map(\.category), [.move, .health, .handy, .moneyNews])
        XCTAssertEqual(groups[0].descriptors.map(\.id), ["run", "workouts"])
    }

    func testEmptyGroupsAreLeftOut() {
        XCTAssertTrue(FavWidgetCategory.grouped([]).isEmpty)
        XCTAssertEqual(FavWidgetCategory.grouped([d("a", .sleep)]).map(\.category), [.sleep])
    }
}

/// Group headers on the tab (Wes, 2026-12-08): on unless turned off in Manage.
final class GroupedTabPreferenceTests: XCTestCase {
    func testOnByDefaultIncludingOlderDocuments() throws {
        XCTAssertTrue(WidgetPreferences().showsGroups)
        let old = Data(#"{"order":["water"],"disabled":[],"seenHints":[]}"#.utf8)
        XCTAssertTrue(try JSONDecoder().decode(WidgetPreferences.self, from: old).showsGroups)
    }

    func testOffSurvivesMergeLocalWins() {
        let off = WidgetPreferences(groupedTab: false)
        XCTAssertFalse(WidgetPreferences.merge(local: off, remote: WidgetPreferences()).showsGroups)
        XCTAssertFalse(WidgetPreferences.merge(local: WidgetPreferences(), remote: off).showsGroups)
        XCTAssertTrue(WidgetPreferences.merge(local: WidgetPreferences(groupedTab: true), remote: off).showsGroups)
    }
}

/// "Not now" on a nudge card (Wes, 2026-12-14): remembered, back once in a while.
final class HintSnoozeTests: XCTestCase {
    private let cal = Calendar(identifier: .gregorian)
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func days(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: t0)! }

    func testBackAfter14ThenThirtyThenSixtyDaysThenNever() {
        let first = HintSnooze.after(nil, now: t0, calendar: cal)
        XCTAssertEqual(first.count, 1)
        XCTAssertTrue(first.hides(at: days(13)))
        XCTAssertFalse(first.hides(at: days(14)))
        let second = HintSnooze.after(first, now: days(14), calendar: cal)
        XCTAssertTrue(second.hides(at: days(14 + 29)))
        XCTAssertFalse(second.hides(at: days(14 + 30)))
        let third = HintSnooze.after(second, now: days(44), calendar: cal)
        XCTAssertFalse(third.hides(at: days(44 + 60)))
        let fourth = HintSnooze.after(third, now: days(104), calendar: cal)
        XCTAssertNil(fourth.until)
        XCTAssertTrue(fourth.hides(at: days(10_000)))
    }

    func testSyncKeepsTheMoreDismissedSideAndOlderDocumentsDecode() throws {
        let once = HintSnooze(count: 1, until: days(14))
        let twice = HintSnooze(count: 2, until: days(30))
        let merged = WidgetPreferences.merge(local: WidgetPreferences(hintSnoozes: ["k": once]),
                                             remote: WidgetPreferences(hintSnoozes: ["k": twice, "j": once]))
        XCTAssertEqual(merged.hintSnoozes?["k"], twice)
        XCTAssertEqual(merged.hintSnoozes?["j"], once)
        let old = Data(#"{"order":[],"disabled":[],"seenHints":["store-coach:store-k"]}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(WidgetPreferences.self, from: old).hintSnoozes)
    }
}
