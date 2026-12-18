import Foundation
import Testing
@testable import FavWidgetsCore

/// Wake Up plays Apple Music from the alarm's Stop (Wes, 2026-12-18): their
/// own music without a subscription, Apple Music's catalog with one.
struct AlarmClockAppleMusicTests {
    private let owned = AppleMusicChoice(kind: .playlist, source: .library, id: "1234567890", title: "Morning Mix", subtitle: "Playlist")

    @Test func anAppleMusicStationHasNoLinkAndSaysWhereItsFrom() {
        let station = MusicStation(name: "Morning Mix", link: "", appleMusic: owned)
        #expect(station.url == nil)
        #expect(station.service == .appleMusic)
        #expect(station.detail == "Apple Music · Your music")
        var catalog = station
        catalog.appleMusic?.source = .catalog
        #expect(catalog.detail == "Apple Music")
        #expect(MusicStation(name: "P", link: "https://www.pandora.com/station/1").detail == "Pandora")
    }

    @Test func theAlarmCarriesThePickToThePhone() {
        let station = MusicStation(id: "s1", name: "Morning Mix", link: "", appleMusic: owned)
        let alarm = WakeAlarm(id: UUID().uuidString, minutes: 6 * 60 + 45, days: [2, 3], stationId: "s1")
        let spec = AlarmClockPlan.specs(AlarmClockSettings(alarms: [alarm], stations: [station])).first
        #expect(spec?.appleMusic == owned)
        #expect(spec?.stationURL == nil)
        #expect(spec?.stationName == "Morning Mix")
    }

    @Test func stationsSavedBeforeAppleMusicStillRead() throws {
        let json = #"{"alarms":[],"stations":[{"id":"a","name":"Pandora mix","link":"https://www.pandora.com/station/9"}]}"#
        let settings = try JSONDecoder().decode(AlarmClockSettings.self, from: Data(json.utf8))
        #expect(settings.stations.first?.appleMusic == nil)
        #expect(settings.stations.first?.service == .pandora)
    }
}
