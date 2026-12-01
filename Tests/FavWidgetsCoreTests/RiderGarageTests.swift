import Testing
import Foundation
@testable import FavWidgetsCore

/// Rider garage + Rider Builds (2026-12-01, KnightATV).
struct RiderGarageTests {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    @Test func garageAndBuildsAreOffUnlessTheStoreTurnsThemOn() throws {
        let old = try decode(StoreWidgetPayload.Sections.self, #"{"points":true,"alerts":false}"#)
        #expect(old.garage == false && old.builds == false)
        #expect(old.points && !old.alerts && old.specials)
        let on = try decode(StoreWidgetPayload.Sections.self, #"{"garage":true,"builds":true}"#)
        #expect(on.garage && on.builds)
        #expect(StoreWidgetPayload.Sections.all.garage == false)
    }

    @Test func payloadCarriesRideSpotsAndTeam() throws {
        let p = try decode(StoreWidgetPayload.self, #"{"store":{"widgetId":"store-k","title":"K"},"me":{"isTeam":true},"rideSpots":[{"title":"Uwharrie OHV","globalPlaceId":"g1"}]}"#)
        #expect(p.me.isTeam)
        #expect(p.rideSpots == [.init(title: "Uwharrie OHV", globalPlaceId: "g1")])
        let bare = try decode(StoreWidgetPayload.self, #"{"store":{"widgetId":"store-k","title":"K"}}"#)
        #expect(bare.rideSpots.isEmpty && !bare.me.isTeam)
    }

    @Test func garageDecodesAndUnknownKindsReadAsOther() throws {
        let g = try decode(RiderGarage.self, #"""
        {"vehicles":[{"id":"v1","nickname":"Raptor","year":2021,"make":"Yamaha","model":"Raptor 700R","kind":"hovercraft",
          "mods":[{"id":"m1","title":"Skid plates","date":"2026-11-02","cost":189.99,"boughtAtVenueId":"ven"}],
          "rideCount":2,"sharedVenueIds":["ven"]}],
         "rides":[{"id":"r1","vehicleId":"v1","placeName":"Uwharrie","date":"2026-11-22","miles":31},
                  {"id":"r2","vehicleId":"other","placeName":"Brown Mtn","date":"2026-11-01"}]}
        """#)
        let v = try #require(g.vehicles.first)
        #expect(v.kind == .other)
        #expect(v.isShared(at: "ven") && !v.isShared(at: "x") && !v.isShared(at: nil))
        #expect(v.mods.first?.cost == 189.99)
        #expect(g.rides(for: "v1").map(\.id) == ["r1"])
    }

    @Test func bodiesSendNullsForClearedFields() {
        let mod = RiderMod(title: "Exhaust", date: "2026-11-01")
        #expect(mod.body["cost"] is NSNull)
        #expect(mod.body["boughtAtVenueId"] is NSNull)
        let v = RiderVehicle(nickname: "Raptor", kind: .utv)
        #expect(v.body["kind"] as? String == "utv")
        #expect(v.body["year"] is NSNull)
        let ride = RiderRide(placeName: "Trail", date: "2026-11-01", miles: 12.5)
        #expect(ride.body["miles"] as? Double == 12.5)
    }

    @Test func wallBuildDecodesWithDefaults() throws {
        let b = try decode(RiderBuild.self, #"{"id":"v1","mods":[{"id":"m","title":"Lift kit","date":"2026-10-01","boughtHere":true}]}"#)
        #expect(b.authorName == "A rider")
        #expect(b.modCount == 1)
        #expect(b.rides.isEmpty && !b.isMine)
    }

    @Test func titlesAndSpecs() {
        #expect(RiderGarageCopy.title(nickname: "Raptor", year: 2021, make: "Yamaha", model: "700R") == "Raptor")
        #expect(RiderGarageCopy.title(nickname: " ", year: 2021, make: "Yamaha", model: "700R") == "2021 Yamaha 700R")
        #expect(RiderGarageCopy.title(nickname: "", year: nil, make: "", model: "") == "My ride")
        #expect(RiderGarageCopy.subtitle(nickname: "Raptor", year: nil, make: "Yamaha", model: "") == "Yamaha")
        #expect(RiderGarageCopy.subtitle(nickname: "", year: 2021, make: "Yamaha", model: "") == nil)
        #expect(RiderGarageCopy.stats(mods: 1, rides: 12) == "1 mod · 12 rides")
        #expect(RiderGarageCopy.boughtHere(2, store: "KnightATV") == "2 parts from KnightATV")
        #expect(RiderGarageCopy.boughtHere(0, store: "KnightATV") == nil)
    }

    @Test func moneyMilesAndDays() {
        #expect(RiderGarageCopy.cost(40) == "$40")
        #expect(RiderGarageCopy.cost(189.99) == "$189.99")
        #expect(RiderGarageCopy.cost(0) == nil && RiderGarageCopy.cost(nil) == nil)
        #expect(RiderGarageCopy.totalSpent([RiderMod(cost: 100), RiderMod(cost: 89.99), RiderMod()]) == "$189.99")
        #expect(RiderGarageCopy.miles(31) == "31 mi")
        #expect(RiderGarageCopy.miles(12.5) == "12.5 mi")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let date = cal.date(from: DateComponents(year: 2026, month: 11, day: 22, hour: 23, minute: 30))!
        #expect(RiderGarageCopy.day(date, calendar: cal) == "2026-11-22")
        #expect(RiderGarageCopy.date("2026-11-22", calendar: cal).map { RiderGarageCopy.day($0, calendar: cal) } == "2026-11-22")
        #expect(RiderGarageCopy.date("nope", calendar: cal) == nil)
    }

    @Test func placesAreDistinctMostRecentFirst() {
        let rides = [RiderRide(placeName: "Uwharrie"), RiderRide(placeName: "Brown Mtn"), RiderRide(placeName: "uwharrie")]
        #expect(RiderGarageCopy.places(rides) == ["Uwharrie", "Brown Mtn"])
    }
}
