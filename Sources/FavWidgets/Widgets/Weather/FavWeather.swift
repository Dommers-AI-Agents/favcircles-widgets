import Foundation
import FavWidgetsCore
import CoreLocation
import WeatherKit
import Combine

/// Weather for the home header and the Weather widget (2026-10-07), from
/// Apple's WeatherKit (the app holds the WeatherKit entitlement). One
/// forecast per ~1 km for 15 minutes, shared by both, so opening the widget
/// after glancing at the header costs nothing.
@MainActor
public final class FavWeather: ObservableObject {
    public static let shared = FavWeather()

    /// What the header shows: "72°" plus the condition's SF Symbol
    public struct Header: Equatable, Sendable {
        public let text: String
        public let symbolName: String
        public let accessibilityLabel: String
    }

    @Published public private(set) var header: Header?
    @Published public private(set) var prefs = WeatherPrefs.load()
    @Published public private(set) var latest: WeatherForecast?
    /// Current location was asked for but isn't available
    @Published public private(set) var locationUnavailable = false
    /// The last fetch failed and there's nothing cached to show
    @Published public private(set) var unavailable = false
    /// Where the phone is now (the list's My Location row), whatever the
    /// header shows
    @Published public private(set) var here: WeatherForecast?
    /// Saved cities' forecasts, by `WeatherPlace.id`
    @Published public private(set) var forecasts: [String: WeatherForecast] = [:]

    /// Saved cities (by `WeatherPlace.id`) whose last fetch failed with
    /// nothing to show: their card offers a retry instead of spinning
    @Published public private(set) var failedPlaces: Set<String> = []
    /// The same for the My Location row
    @Published public private(set) var hereFailed = false

    private var cache: [String: WeatherForecast] = [:]
    /// Forecasts kept from earlier opens (on disk), shown while the new ones
    /// load; see `WeatherCachePolicy.isShowable`
    private var kept: [String: WeatherForecast] = FavWeather.loadKept()
    private var inFlight: [String: Task<WeatherForecast, Error>] = [:]
    /// The account's `weather` document (2026-11-01): choices made on this
    /// phone go up to it, and a reinstall or another phone comes back to them
    private var account: WidgetStateController<WeatherPrefs>?
    private var accountWatch: AnyCancellable?

    private init() {}

    /// The Widgets tab hands over the account's document (its batch load
    /// always includes it); the phone's copy then follows it.
    public func bind(_ controller: WidgetStateController<WeatherPrefs>) {
        guard account !== controller else { return }
        account = controller
        accountWatch = controller.$hasLoaded.combineLatest(controller.$model)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak controller] loaded, model in
                guard let self, let controller, loaded else { return }
                switch WeatherPrefsSync.decide(phone: self.prefs, account: model, accountSaved: controller.isSaved) {
                case .adoptAccount:
                    self.prefs = model
                    model.save()
                    if let latest = self.latest { self.publishHeader(latest) }
                case .uploadPhone:
                    let phone = self.prefs
                    controller.update { $0 = phone }
                case .nothing:
                    break
                }
            }
    }

    public func update(_ change: (inout WeatherPrefs) -> Void) {
        var p = prefs
        change(&p)
        guard p != prefs else { return }
        prefs = p
        p.save()
        account?.update { $0 = p }
        if let latest { publishHeader(latest) }
    }

    /// The forecast for the chosen place, or where the phone is now.
    /// `currentLocation` is the host's (the app's) one-shot location fix.
    @discardableResult
    public func refresh(force: Bool = false, currentLocation: () async -> WidgetCoordinate?) async -> WeatherForecast? {
        let target: (lat: Double, lon: Double, name: String?)
        if let place = prefs.fixedPlace {
            target = (place.latitude, place.longitude, place.name)
        } else if let spot = await currentLocation() {
            target = (spot.latitude, spot.longitude, nil)
        } else {
            locationUnavailable = true
            return latest
        }
        locationUnavailable = false
        do {
            let forecast = try await forecast(latitude: target.lat, longitude: target.lon, name: target.name, force: force)
            latest = forecast
            if prefs.fixedPlace == nil { here = forecast }
            unavailable = false
            publishHeader(forecast)
            return forecast
        } catch {
            unavailable = latest == nil
            return latest
        }
    }

    // MARK: - Saved cities

    /// My Location's row: where the phone is now.
    public func refreshHere(force: Bool = false, currentLocation: () async -> WidgetCoordinate?) async {
        guard let spot = await currentLocation() else {
            locationUnavailable = true
            return
        }
        locationUnavailable = false
        if here == nil { here = keptForecast(latitude: spot.latitude, longitude: spot.longitude) }
        if let f = try? await forecast(latitude: spot.latitude, longitude: spot.longitude, name: nil, force: force) {
            here = f
            hereFailed = false
        } else {
            hereFailed = here == nil
        }
    }

    /// One place's forecast (a saved city, or one being previewed from search).
    @discardableResult
    public func refresh(place: WeatherPlace, force: Bool = false) async -> WeatherForecast? {
        // The last forecast we had for it shows at once; the new one replaces it
        if forecasts[place.id] == nil, let last = keptForecast(latitude: place.latitude, longitude: place.longitude) {
            forecasts[place.id] = last
        }
        failedPlaces.remove(place.id)
        guard let f = try? await forecast(latitude: place.latitude, longitude: place.longitude, name: place.name, force: force) else {
            if forecasts[place.id] == nil { failedPlaces.insert(place.id) }
            return forecasts[place.id]
        }
        forecasts[place.id] = f
        return f
    }

    /// Every saved city, side by side. Places saved before time zones were
    /// kept get theirs filled in once.
    public func refreshSaved(force: Bool = false) async {
        await withTaskGroup(of: Void.self) { group in
            for place in prefs.savedPlaces {
                group.addTask { await self.refresh(place: place, force: force) }
            }
        }
        for place in prefs.savedPlaces where place.timeZoneId == nil {
            if let zone = await Self.timeZone(latitude: place.latitude, longitude: place.longitude) {
                let filled = WeatherPlace(name: place.name, latitude: place.latitude, longitude: place.longitude, timeZoneId: zone)
                update { p in
                    if let i = p.savedPlaces.firstIndex(where: { $0.sameSpot(as: place) }) { p.savedPlaces[i] = filled }
                    if p.place?.sameSpot(as: place) == true { p.place = filled }
                }
            }
        }
    }

    public func addPlace(_ place: WeatherPlace) { update { $0.addPlace(place) } }
    public func removePlace(_ place: WeatherPlace) {
        update { $0.removePlace(place) }
        forecasts[place.id] = nil
        failedPlaces.remove(place.id)
    }
    public func movePlaces(from source: IndexSet, to destination: Int) { update { $0.movePlaces(from: source, to: destination) } }

    /// The home header shows this place (nil = current location), refetched.
    public func showOnHeader(_ place: WeatherPlace?, currentLocation: () async -> WidgetCoordinate?) async {
        update { $0.showOnHeader(place) }
        await refresh(force: false, currentLocation: currentLocation)
    }

    nonisolated private static func timeZone(latitude: Double, longitude: Double) async -> String? {
        let marks = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: latitude, longitude: longitude))
        return marks?.first?.timeZone?.identifier
    }

    private func forecast(latitude: Double, longitude: Double, name: String?, force: Bool) async throws -> WeatherForecast {
        let key = WeatherCachePolicy.key(latitude: latitude, longitude: longitude)
        if !force, let hit = cache[key], WeatherCachePolicy.isFresh(hit.fetchedAt) { return hit }
        if let running = inFlight[key] { return try await running.value }
        let task = Task { try await Self.fetchWithRetry(latitude: latitude, longitude: longitude, name: name) }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        let result = try await task.value
        cache[key] = result
        kept[key] = result
        saveKept()
        return result
    }

    // MARK: - Kept forecasts

    private func keptForecast(latitude: Double, longitude: Double) -> WeatherForecast? {
        guard let last = kept[WeatherCachePolicy.key(latitude: latitude, longitude: longitude)],
              WeatherCachePolicy.isShowable(last.fetchedAt) else { return nil }
        return last
    }

    nonisolated private static var keptURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("favweather-forecasts.json")
    }

    nonisolated private static func loadKept() -> [String: WeatherForecast] {
        guard let url = keptURL, let data = try? Data(contentsOf: url),
              let all = try? JSONDecoder().decode([String: WeatherForecast].self, from: data) else { return [:] }
        return all.filter { WeatherCachePolicy.isShowable($0.value.fetchedAt) }
    }

    /// A cache, so losing it costs one spinner: written whole, old entries dropped
    private func saveKept() {
        kept = kept.filter { WeatherCachePolicy.isShowable($0.value.fetchedAt) }
        guard let url = Self.keptURL, let data = try? JSONEncoder().encode(kept) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func publishHeader(_ f: WeatherForecast) {
        let unit = prefs.resolvedUnit()
        let text = WeatherFormat.temp(f.now.tempC, unit)
        header = Header(text: text, symbolName: f.now.symbol,
                        accessibilityLabel: "\(text) and \(f.now.condition.lowercased())\(f.placeName.map { " in \($0)" } ?? ""). Weather")
    }

    // MARK: - WeatherKit

    private struct TimedOut: Error {}

    /// `fetch`, tried again once after a short wait; each try has a time
    /// limit, so a stalled request ends instead of holding its card forever.
    nonisolated private static func fetchWithRetry(latitude: Double, longitude: Double, name: String?) async throws -> WeatherForecast {
        var lastError: Error = TimedOut()
        for (index, limit) in WeatherCachePolicy.tryTimeouts.enumerated() {
            if index > 0 { try await Task.sleep(nanoseconds: UInt64(WeatherCachePolicy.retryWait * 1_000_000_000)) }
            do {
                return try await withThrowingTaskGroup(of: WeatherForecast.self) { group in
                    group.addTask { try await fetch(latitude: latitude, longitude: longitude, name: name) }
                    group.addTask {
                        try await Task.sleep(nanoseconds: UInt64(limit * 1_000_000_000))
                        throw TimedOut()
                    }
                    defer { group.cancelAll() }
                    guard let first = try await group.next() else { throw TimedOut() }
                    return first
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    nonisolated private static func fetch(latitude: Double, longitude: Double, name: String?) async throws -> WeatherForecast {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        async let placeName: String? = name != nil ? name : reverseName(location)
        let (current, hourly, daily) = try await WeatherService.shared.weather(for: location, including: .current, .hourly, .daily)
        let now = Date()
        let hours = hourly.forecast.filter { $0.date >= now.addingTimeInterval(-3600) }.prefix(24).map {
            WeatherForecast.Hour(date: $0.date, tempC: $0.temperature.converted(to: .celsius).value,
                                 symbol: $0.symbolName, precipChance: $0.precipitationChance)
        }
        let days = daily.forecast.prefix(10).map {
            WeatherForecast.Day(date: $0.date, lowC: $0.lowTemperature.converted(to: .celsius).value,
                                highC: $0.highTemperature.converted(to: .celsius).value,
                                symbol: $0.symbolName, precipChance: $0.precipitationChance)
        }
        return WeatherForecast(
            placeName: await placeName,
            now: .init(tempC: current.temperature.converted(to: .celsius).value,
                       feelsLikeC: current.apparentTemperature.converted(to: .celsius).value,
                       symbol: current.symbolName, condition: current.condition.description,
                       humidity: current.humidity,
                       windKph: current.wind.speed.converted(to: .kilometersPerHour).value,
                       uvIndex: current.uvIndex.value),
            hours: Array(hours), days: Array(days), fetchedAt: now)
    }

    nonisolated private static func reverseName(_ location: CLLocation) async -> String? {
        let marks = try? await CLGeocoder().reverseGeocodeLocation(location)
        guard let m = marks?.first else { return nil }
        return m.locality ?? m.subAdministrativeArea ?? m.administrativeArea ?? m.name
    }

    /// Apple's required "Weather" mark and data-sources link
    public func attribution() async -> (markLight: URL, markDark: URL, legal: URL)? {
        guard let a = try? await WeatherService.shared.attribution else { return nil }
        return (a.combinedMarkLightURL, a.combinedMarkDarkURL, a.legalPageURL)
    }
}
