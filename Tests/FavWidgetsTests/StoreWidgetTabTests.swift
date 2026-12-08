import Testing
import Foundation
@testable import FavWidgets
@testable import FavWidgetsCore

@MainActor
struct StoreWidgetTabTests {
    private func host() -> MockWidgetHost {
        let host = MockWidgetHost()
        host.currentUserId = "u-\(UUID().uuidString)"
        return host
    }

    @Test func addingAStoreLinkAddsAndEnablesItsWidget() async {
        let host = host()
        defer { StoreWidgetDirectory.clearCache(userId: host.currentUserId) }
        host.apiResponses["POST widgets/stores/store-knightatv/add"] = Data(#"{"store":{"widgetId":"store-knightatv","venueId":"v","title":"KnightATV"}}"#.utf8)
        let model = WidgetsTabModel(host: host)
        #expect(model.widget(id: "store-knightatv") == nil)
        let ok = await model.resolveWidget(id: "store-knightatv")
        #expect(ok)
        #expect(model.visible.contains { $0.id == "store-knightatv" })
        // A second model (next launch, offline) still knows it from the phone cache
        let again = WidgetsTabModel(host: host)
        #expect(again.widget(id: "store-knightatv") != nil)
        #expect(StoreWidgetDirectory.cachedDescriptors(userId: host.currentUserId).map(\.id) == ["store-knightatv"])
    }

    @Test func aRenamedStoreRenamesItsOpenContext() async {
        let host = host()
        defer { StoreWidgetDirectory.clearCache(userId: host.currentUserId) }
        host.apiResponses["POST widgets/stores/store-k/add"] = Data(#"{"store":{"widgetId":"store-k","venueId":"v","title":"Sgroi Innovations - KnightATV"}}"#.utf8)
        let model = WidgetsTabModel(host: host)
        _ = await model.resolveWidget(id: "store-k")
        let context = model.context(for: try! #require(model.widget(id: "store-k")).descriptor)
        #expect(context.descriptor.title == "Sgroi Innovations - KnightATV")
        host.apiResponses["GET widgets/stores/mine"] = Data(#"{"stores":[{"widgetId":"store-k","venueId":"v","title":"KnightATV"}]}"#.utf8)
        await model.stores.refresh()
        #expect(context.descriptor.title == "KnightATV")
        #expect(model.widget(id: "store-k")?.descriptor.title == "KnightATV")
    }

    @Test func tileDragTakesTheSpotItIsDraggedOver() {
        let model = WidgetsTabModel(host: host())
        model.setShowsGroups(false)   // the flat tab: any tile onto any other
        let ids = model.visible.map(\.id)
        guard ids.count >= 3 else { return }
        // Forward: the first tile onto the third takes the third's spot
        model.moveVisible(id: ids[0], over: ids[2])
        #expect(Array(model.visible.map(\.id).prefix(3)) == [ids[1], ids[2], ids[0]])
        // Back: and onto the first spot again
        model.moveVisible(id: ids[0], over: ids[1])
        #expect(Array(model.visible.map(\.id).prefix(3)) == [ids[0], ids[1], ids[2]])
        // Onto itself or an unknown id: nothing moves
        model.moveVisible(id: ids[0], over: ids[0])
        model.moveVisible(id: "nope", over: ids[1])
        #expect(model.visible.map(\.id) == ids)
        // The list view sees the same order
        #expect(model.ordered.filter { ids.contains($0.id) }.map(\.id) == ids)
    }

    /// Grouped tab (2026-12-08): a tile moves inside its group, never into another.
    @Test func groupedTileDragStaysInItsGroup() {
        let model = WidgetsTabModel(host: host())
        #expect(model.showsGroups)
        let groups = model.visibleGroups
        guard let multi = groups.first(where: { $0.descriptors.count >= 2 }),
              let other = groups.first(where: { $0.category != multi.category }) else { return }
        let before = model.visible.map(\.id)
        model.moveVisible(id: multi.descriptors[0].id, over: other.descriptors[0].id)
        #expect(model.visible.map(\.id) == before)
        model.moveVisible(id: multi.descriptors[0].id, over: multi.descriptors[1].id)
        let after = model.visibleGroups.first(where: { $0.category == multi.category })!.descriptors.map(\.id)
        #expect(Array(after.prefix(2)) == [multi.descriptors[1].id, multi.descriptors[0].id])
    }

    @Test func unknownNonStoreIdDoesNotResolve() async {
        let model = WidgetsTabModel(host: host())
        #expect(await model.resolveWidget(id: "nope") == false)
    }

    @Test func twoStoresStackIntoMyStores() async {
        let host = host()
        defer { StoreWidgetDirectory.clearCache(userId: host.currentUserId) }
        host.apiResponses["POST widgets/stores/store-a/add"] = Data(#"{"store":{"widgetId":"store-a","venueId":"1","title":"A"}}"#.utf8)
        host.apiResponses["POST widgets/stores/store-b/add"] = Data(#"{"store":{"widgetId":"store-b","venueId":"2","title":"B"}}"#.utf8)
        let model = WidgetsTabModel(host: host)
        _ = await model.resolveWidget(id: "store-a")
        _ = await model.resolveWidget(id: "store-b")
        let ids = model.visible.map(\.id)
        #expect(ids.contains("mystores"))
        #expect(!ids.contains("store-a") && !ids.contains("store-b"))
        #expect(StoreWidgetDirectory.cachedDescriptors(userId: host.currentUserId).map(\.id).contains("mystores"))
        model.setPromoted(true, storeId: "store-a")
        #expect(model.visible.map(\.id).contains("store-a"))
        #expect(!model.visible.map(\.id).contains("mystores"))
    }

    @Test func storeViewsBuild() {
        let host = host()
        let model = WidgetsTabModel(host: host)
        let widget = StoreWidget(summary: StoreWidgetSummary(widgetId: "store-k", venueId: "v", title: "K", subtitle: "s"))
        let context = model.context(for: widget.descriptor)
        _ = widget.makeCardView(context: context)
        _ = widget.makeFullView(context: context)
        _ = MyStoresWidget().makeCardView(context: context)
    }

    @Test func garageViewsBuild() {
        let host = host()
        let model = WidgetsTabModel(host: host)
        let widget = StoreWidget(summary: StoreWidgetSummary(widgetId: "store-k", venueId: "v", title: "K", subtitle: "s"))
        let context = model.context(for: widget.descriptor)
        let garage = RiderGarageStore.shared(in: context)
        var payload = StoreWidgetPayload(store: .init(widgetId: "store-k", venueId: "v", title: "K"))
        payload.sections.garage = true; payload.sections.builds = true
        _ = RiderGarageSection(context: context, payload: payload, garage: garage, sheet: .constant(nil)).body
        _ = RiderBuildsSection(context: context, payload: payload, garage: garage, sheet: .constant(nil)).body
        _ = RiderVehicleView(context: context, vehicleId: "x", payload: payload, garage: garage).body
        _ = RiderBuildView(context: context, payload: payload, garage: garage, build: RiderBuild(id: "b")).body
        _ = RiderVehicleEditor(context: context, garage: garage, vehicle: nil).body
        _ = RiderModEditor(context: context, garage: garage, vehicleId: "x", mod: RiderMod(), payload: payload).body
        _ = RiderRideEditor(context: context, garage: garage, ride: RiderRide(), payload: payload).body
    }

    @Test func shareCardIsTheStoreNotTheCustomer() {
        var payload = StoreWidgetPayload(store: .init(widgetId: "store-k", title: "K"), installUrl: "https://api.favcircles.com/app/widget/store-k")
        payload.me.points = 999
        let card = StoreWidget.shareCardContent(summary: StoreWidgetSummary(widgetId: "store-k", venueId: "v", title: "K", subtitle: "Parts"), payload: payload)
        #expect(card.url?.absoluteString == "https://api.favcircles.com/app/widget/store-k")
        #expect(card.stats.isEmpty)
        #expect(!card.headline.contains("999"))
    }

    @Test func quickActionsSkipUnsafeLinksAndVirtualDirections() {
        var payload = StoreWidgetPayload(store: .init(widgetId: "store-k", title: "K"))
        payload.shop = [.init(title: "Catalog", url: "https://knightatv.com/catalog"), .init(title: "Bad", url: "javascript:alert(1)")]
        payload.store.isVirtual = true
        payload.store.lat = 40; payload.store.lng = -74
        payload.store.phone = "(732) 555-0100"
        let kinds = StoreQuickActions.build(payload).map(\.kind)
        #expect(kinds == ["shop", "call"])
    }
}
