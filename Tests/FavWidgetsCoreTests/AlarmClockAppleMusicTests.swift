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

/// "Try it" alarms don't pile up (2026-12-18).
struct AlarmClockTestAlarmTests {
    @Test func aRungTestAlarmGoesAwayAndARealOneIsJustSwitchedOff() {
        let past = Date(timeIntervalSince1970: 1_000)
        let test = WakeAlarm(id: "t", minutes: 600, label: AlarmClockPlan.testLabel, enabled: true, onceAt: past)
        let real = WakeAlarm(id: "r", minutes: 420, label: "Gym", enabled: true, onceAt: past)
        var settings = AlarmClockSettings(alarms: [test, real])
        let changed = AlarmClockPlan.expireRungOnce(&settings, now: Date(timeIntervalSince1970: 2_000))
        #expect(Set(changed) == ["t", "r"])
        #expect(settings.alarms.map(\.id) == ["r"])
        #expect(settings.alarms.first?.enabled == false)
    }

    @Test func anOldSwitchedOffTestAlarmIsClearedToo() {
        var settings = AlarmClockSettings(alarms: [WakeAlarm(id: "old", label: AlarmClockPlan.testLabel, enabled: false)])
        #expect(AlarmClockPlan.expireRungOnce(&settings, now: Date()) == ["old"])
        #expect(settings.alarms.isEmpty)
    }
}
