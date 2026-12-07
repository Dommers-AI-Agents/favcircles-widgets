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
