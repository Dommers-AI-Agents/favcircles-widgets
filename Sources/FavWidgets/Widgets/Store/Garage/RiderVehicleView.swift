import SwiftUI
import FavWidgetsCore

/// One of the rider's vehicles: its build log, its rides, and whether it's on
/// this store's Rider Builds wall.
struct RiderVehicleView: View {
    let context: WidgetContext
    let vehicleId: String
    let payload: StoreWidgetPayload
    @ObservedObject var garage: RiderGarageStore
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var modDraft: RiderMod?
    @State private var rideDraft: RiderRide?
    @State private var confirmDelete = false
    @State private var busy = false

    private var theme: WidgetTheme { context.theme }
    private var storeName: String { payload.store.title }
    private var vehicle: RiderVehicle? { garage.vehicle(vehicleId) }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let vehicle {
                    VStack(alignment: .leading, spacing: 16) {
                        header(vehicle)
                        if payload.sections.builds { shareCard(vehicle) }
                        buildLog(vehicle)
                        rides(vehicle)
                    }
                    .padding(16)
                } else {
                    Text("This vehicle isn't in your garage anymore.").foregroundStyle(theme.secondaryLabel).padding(24)
                }
            }
            .background(theme.background.ignoresSafeArea())
            .widgetInlineNavigationTitle(vehicle.map { RiderGarageCopy.title(nickname: $0.nickname, year: $0.year, make: $0.make, model: $0.model) } ?? "Garage")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { editing = true } label: { Label("Edit vehicle", systemImage: "pencil") }
                        Button(role: .destructive) { confirmDelete = true } label: { Label("Remove from garage", systemImage: "trash") }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
        }
        .sheet(isPresented: $editing) {
            if let vehicle { RiderVehicleEditor(context: context, garage: garage, vehicle: vehicle) }
        }
        .sheet(item: $modDraft) { mod in
            RiderModEditor(context: context, garage: garage, vehicleId: vehicleId, mod: mod, payload: payload)
        }
        .sheet(item: $rideDraft) { ride in
            RiderRideEditor(context: context, garage: garage, ride: ride, payload: payload)
        }
        .confirmationDialog("Remove this vehicle from your garage?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { remove() }
        } message: {
            Text("It comes off every store's Rider Builds too.")
        }
    }

    private func header(_ vehicle: RiderVehicle) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetUI.thumbnail(url: vehicle.photoUrl.flatMap(URL.init(string:)), width: 360, height: 200, cornerRadius: 14,
                               background: context.accent.opacity(0.15), fallbackSymbol: vehicle.kind.symbolName,
                               fallbackColor: context.accent, contentMode: .fill)
                .frame(maxWidth: .infinity)
            if let sub = RiderGarageCopy.subtitle(nickname: vehicle.nickname, year: vehicle.year, make: vehicle.make, model: vehicle.model) {
                Text(sub).font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
            }
            HStack(spacing: 14) {
                stat("\(vehicle.mods.count)", vehicle.mods.count == 1 ? "mod" : "mods")
                stat("\(vehicle.rideCount)", vehicle.rideCount == 1 ? "ride" : "rides")
                if let spent = RiderGarageCopy.totalSpent(vehicle.mods) { stat(spent, "in parts") }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.system(size: 20, weight: .bold)).foregroundStyle(theme.label)
            Text(label).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
        }
    }

    // MARK: Show it off

    private func shareCard(_ vehicle: RiderVehicle) -> some View {
        let shared = vehicle.isShared(at: payload.store.venueId)
        return StoreSectionCard(title: "Show it off", theme: theme) {
            Toggle(isOn: Binding(get: { shared }, set: { setShared($0, showRides: nil) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("On \(storeName)'s Rider Builds").font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                    Text("Your photo and build log. Never what you paid or your notes.")
                        .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
            }
            .tint(context.accent)
            .disabled(busy)
            if shared {
                Toggle(isOn: Binding(get: { vehicle.showRides }, set: { setShared(true, showRides: $0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show where I ride").font(.system(size: 15)).foregroundStyle(theme.label)
                        Text("The trail names, never a route.").font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                    }
                }
                .tint(context.accent)
                .disabled(busy)
                if garage.hiddenByStore.contains(vehicle.id) {
                    Text("\(storeName) removed this build from their Rider builds.").font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
                Button { shareOut(vehicle) } label: {
                    Label("Share this build", systemImage: "square.and.arrow.up").font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(context.accent)
            }
        }
    }

    private func setShared(_ shared: Bool, showRides: Bool?) {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do { try await garage.share(vehicleId: vehicleId, shared: shared, showRides: showRides) } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't change that", message: RiderGarageErrors.message(error)))
            }
        }
    }

    private func shareOut(_ vehicle: RiderVehicle) {
        Task { @MainActor in
            let image = await DogShareImages.jpeg(vehicle.photoUrl.flatMap(URL.init(string:)))
            let content = RiderBuildShare.content(
                title: RiderGarageCopy.title(nickname: vehicle.nickname, year: vehicle.year, make: vehicle.make, model: vehicle.model),
                specs: RiderGarageCopy.subtitle(nickname: vehicle.nickname, year: vehicle.year, make: vehicle.make, model: vehicle.model),
                mods: vehicle.mods.map(\.title), modCount: vehicle.mods.count, rideCount: vehicle.rideCount,
                storeName: storeName, installURL: payload.installURL, image: image)
            context.host.share(WidgetShareKit.items(descriptor: context.descriptor, content: content))
            context.track("garage_build_shared_out")
        }
    }

    // MARK: Build log

    private func buildLog(_ vehicle: RiderVehicle) -> some View {
        StoreSectionCard(title: "Build log", theme: theme, trailing: AnyView(addButton { modDraft = newMod() })) {
            if vehicle.mods.isEmpty {
                Text("Every part, mod and service, with the date. Like “Skid plates”, “Clutch kit” or “Oil change”.")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(vehicle.mods) { mod in
                Button { modDraft = mod } label: { modRow(mod) }.buttonStyle(.plain)
            }
        }
    }

    private func modRow(_ mod: RiderMod) -> some View {
        HStack(spacing: 10) {
            if let url = mod.photoUrl.flatMap(URL.init(string:)) {
                WidgetUI.thumbnail(url: url, width: 44, height: 44, cornerRadius: 8, background: theme.tertiaryBackground, contentMode: .fill)
            } else {
                Image(systemName: "wrench.adjustable.fill").font(.system(size: 16)).foregroundStyle(context.accent)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(context.accent.opacity(0.12)))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(mod.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
                Text([RiderGarageCopy.display(mod.date, calendar: context.calendar), RiderGarageCopy.cost(mod.cost),
                      mod.boughtAtVenueId == payload.store.venueId && mod.boughtAtVenueId != nil ? "from \(storeName)" : nil]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
            }
            Spacer()
        }
        .contentShape(Rectangle())
    }

    private func newMod() -> RiderMod {
        RiderMod(date: RiderGarageCopy.day(Date(), calendar: context.calendar))
    }

    // MARK: Rides

    private func rides(_ vehicle: RiderVehicle) -> some View {
        let list = garage.garage.rides(for: vehicle.id)
        return StoreSectionCard(title: "Rides", theme: theme, trailing: AnyView(addButton {
            rideDraft = RiderRide(vehicleId: vehicle.id, date: RiderGarageCopy.day(Date(), calendar: context.calendar))
        })) {
            if list.isEmpty {
                Text("Log where you rode it: the trail, the park, the day.")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
            }
            ForEach(list) { ride in
                Button { rideDraft = ride } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "flag.checkered").font(.system(size: 15)).foregroundStyle(context.accent).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ride.placeName).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
                            Text([RiderGarageCopy.display(ride.date, calendar: context.calendar), RiderGarageCopy.miles(ride.miles)]
                                .compactMap { $0 }.joined(separator: " · "))
                                .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func addButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label("Add", systemImage: "plus.circle.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
        }
        .buttonStyle(.plain)
    }

    private func remove() {
        Task { @MainActor in
            do {
                try await garage.delete(vehicleId: vehicleId)
                dismiss()
            } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't remove it", message: RiderGarageErrors.message(error)))
            }
        }
    }
}
