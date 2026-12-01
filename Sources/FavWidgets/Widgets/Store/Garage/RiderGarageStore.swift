import SwiftUI
import FavWidgetsCore

/// The rider's garage (`widgets/garage`) and this store's Rider Builds wall
/// (`widgets/stores/<id>/builds`), shared by the store page and its sheets.
@MainActor
final class RiderGarageStore: RemoteStore {
    @Published private(set) var garage = RiderGarage()
    @Published private(set) var builds: [RiderBuild] = []
    @Published private(set) var wallLoaded = false
    /// Vehicles this store hid from its wall (the rider sees why it isn't there)
    @Published private(set) var hiddenByStore: Set<String> = []
    let context: WidgetContext

    init(context: WidgetContext) { self.context = context }

    static func shared(in context: WidgetContext) -> RiderGarageStore {
        context.transient("rider-garage") { RiderGarageStore(context: context) }
    }

    private var widgetId: String { context.descriptor.id }

    private struct VehicleResponse: Decodable { let vehicle: RiderVehicle }
    private struct ShareResponse: Decodable { let vehicle: RiderVehicle; let hiddenByStore: Bool? }
    private struct RideResponse: Decodable { let ride: RiderRide }
    private struct WallResponse: Decodable { let builds: [RiderBuild] }
    private struct BuildResponse: Decodable { let build: RiderBuild }

    func refresh(force: Bool = false) async {
        let fetch: @MainActor () async throws -> Void = { [weak self] in
            guard let self else { return }
            self.garage = try await self.context.api(.get, "widgets/garage")
        }
        if force { await load(fetch) } else { await loadIfNeeded(staleAfter: 120, fetch) }
    }

    func loadWall() async {
        do {
            let response: WallResponse = try await context.api(.get, "widgets/stores/\(widgetId)/builds")
            builds = response.builds
            wallLoaded = true
        } catch {
            wallLoaded = true
        }
    }

    func vehicle(_ id: String) -> RiderVehicle? { garage.vehicles.first { $0.id == id } }

    // MARK: Vehicles

    @discardableResult
    func save(_ vehicle: RiderVehicle) async throws -> RiderVehicle {
        let response: VehicleResponse = vehicle.id.isEmpty
            ? try await context.api(.post, "widgets/garage/vehicles", body: vehicle.body)
            : try await context.api(.put, "widgets/garage/vehicles/\(vehicle.id)", body: vehicle.body)
        upsert(response.vehicle)
        context.track(vehicle.id.isEmpty ? "garage_vehicle_added" : "garage_vehicle_edited")
        return response.vehicle
    }

    func delete(vehicleId: String) async throws {
        _ = try await context.apiData(.delete, "widgets/garage/vehicles/\(vehicleId)")
        garage.vehicles.removeAll { $0.id == vehicleId }
        builds.removeAll { $0.id == vehicleId }
    }

    func share(vehicleId: String, shared: Bool, showRides: Bool? = nil) async throws {
        var body: [String: Any] = ["widgetId": widgetId, "shared": shared]
        if let showRides { body["showRides"] = showRides }
        let response: ShareResponse = try await context.api(.put, "widgets/garage/vehicles/\(vehicleId)/share", body: body)
        upsert(response.vehicle)
        if response.hiddenByStore == true { hiddenByStore.insert(vehicleId) } else { hiddenByStore.remove(vehicleId) }
        context.track(shared ? "garage_build_shared" : "garage_build_unshared")
        await loadWall()
    }

    // MARK: Build log

    func save(_ mod: RiderMod, vehicleId: String) async throws {
        let response: VehicleResponse = mod.id.isEmpty
            ? try await context.api(.post, "widgets/garage/vehicles/\(vehicleId)/mods", body: mod.body)
            : try await context.api(.put, "widgets/garage/vehicles/\(vehicleId)/mods/\(mod.id)", body: mod.body)
        upsert(response.vehicle)
        context.track(mod.id.isEmpty ? "garage_mod_added" : "garage_mod_edited", ["bought_here": mod.boughtAtVenueId != nil ? "1" : "0"])
    }

    func delete(modId: String, vehicleId: String) async throws {
        let response: VehicleResponse = try await context.api(.delete, "widgets/garage/vehicles/\(vehicleId)/mods/\(modId)")
        upsert(response.vehicle)
    }

    // MARK: Rides

    func save(_ ride: RiderRide) async throws {
        let response: RideResponse = ride.id.isEmpty
            ? try await context.api(.post, "widgets/garage/rides", body: ride.body)
            : try await context.api(.put, "widgets/garage/rides/\(ride.id)", body: ride.body)
        context.track(ride.id.isEmpty ? "garage_ride_logged" : "garage_ride_edited")
        _ = response
        // Ride counts live on the vehicles: reload the garage
        await refresh(force: true)
    }

    func delete(rideId: String) async throws {
        _ = try await context.apiData(.delete, "widgets/garage/rides/\(rideId)")
        await refresh(force: true)
    }

    // MARK: Wall

    func build(_ id: String) async throws -> RiderBuild {
        let response: BuildResponse = try await context.api(.get, "widgets/stores/\(widgetId)/builds/\(id)")
        return response.build
    }

    func hide(buildId: String) async throws {
        _ = try await context.apiData(.post, "widgets/stores/\(widgetId)/builds/\(buildId)/hide", body: ["hidden": true])
        builds.removeAll { $0.id == buildId }
        context.track("garage_build_hidden_by_store")
    }

    func report(buildId: String, reason: String) async throws {
        _ = try await context.apiData(.post, "widgets/stores/\(widgetId)/builds/\(buildId)/report", body: ["reason": reason])
        builds.removeAll { $0.id == buildId }
    }

    func block(authorId: String) async throws {
        _ = try await context.apiData(.post, "widgets/stores/\(widgetId)/builds/block/\(authorId)")
        builds.removeAll { $0.authorId == authorId }
    }

    private func upsert(_ vehicle: RiderVehicle) {
        if let i = garage.vehicles.firstIndex(where: { $0.id == vehicle.id }) {
            garage.vehicles[i] = vehicle
        } else {
            garage.vehicles.append(vehicle)
        }
    }
}

enum RiderGarageErrors {
    static func message(_ error: Error) -> String {
        if let api = error as? WidgetAPIError, !api.message.isEmpty { return api.message }
        return WidgetErrorText.message(for: error) ?? "Check your connection and try again."
    }
}

/// A build's share card: the vehicle and what's on it, linking to the store's page.
enum RiderBuildShare {
    static func content(title: String, specs: String?, mods: [String], modCount: Int, rideCount: Int,
                        storeName: String, installURL: URL?, image: Data?) -> WidgetShareCardContent {
        let detail = mods.prefix(3).joined(separator: " · ")
        return WidgetShareCardContent(
            kicker: "🏁 Rider build · \(storeName)",
            headline: title,
            detail: [specs, detail.isEmpty ? nil : detail].compactMap { $0 }.joined(separator: "\n"),
            stats: [.init("\(modCount)", modCount == 1 ? "mod" : "mods"), .init("\(rideCount)", rideCount == 1 ? "ride" : "rides")],
            imageJPEG: image,
            linkTitle: "See it on \(storeName)'s builds",
            url: installURL
        )
    }
}
