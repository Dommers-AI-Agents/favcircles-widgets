import SwiftUI
import PhotosUI
import FavWidgetsCore

/// A photo button for a form: shows the picked photo, else the saved one, else a symbol.
struct RiderPhotoPicker: View {
    let context: WidgetContext
    let savedUrl: String?
    let symbol: String
    @Binding var photo: PostcardPlatformImage?
    var height: CGFloat = 180
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                if let photo {
                    Image(postcardImage: photo).resizable().scaledToFill()
                        .frame(maxWidth: .infinity).frame(height: height).clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    WidgetUI.thumbnail(url: savedUrl.flatMap(URL.init(string:)), width: 360, height: height, cornerRadius: 14,
                                       background: context.accent.opacity(0.12), fallbackSymbol: symbol,
                                       fallbackColor: context.accent, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                }
                Image(systemName: "camera.circle.fill").font(.system(size: 34)).foregroundStyle(context.accent)
                    .background(Circle().fill(context.theme.background)).padding(8)
            }
        }
        .buttonStyle(.plain)
        .onChange(of: item) { picked in
            guard let picked else { return }
            Task { @MainActor in
                if let data = try? await picked.loadTransferable(type: Data.self) { photo = PostcardPlatformImage(data: data) }
            }
        }
    }
}

/// Uploads a picked photo (if any) and returns the URL to save.
@MainActor
enum RiderPhotoUpload {
    static func url(_ photo: PostcardPlatformImage?, keeping saved: String?, context: WidgetContext) async throws -> String? {
        guard let photo, let jpeg = EventImagePrep.jpeg(photo) else { return saved }
        return try await context.host.uploadImage(jpeg).absoluteString
    }
}

private struct RiderField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let theme: WidgetTheme
    var numeric = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
            WidgetUI.textField(placeholder, text: $text, theme: theme, numeric: numeric)
        }
    }
}

private func parseNumber(_ text: String) -> Double? {
    Double(text.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces))
}

private func numberText(_ value: Double?) -> String {
    guard let value else { return "" }
    return value.rounded() == value ? String(Int(value)) : String(format: "%.2f", value)
}

// MARK: - Vehicle

struct RiderVehicleEditor: View {
    let context: WidgetContext
    @ObservedObject var garage: RiderGarageStore
    let vehicle: RiderVehicle?
    var onSaved: (RiderVehicle) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var nickname = ""
    @State private var year = ""
    @State private var make = ""
    @State private var model = ""
    @State private var kind: RiderVehicleKind = .atv
    @State private var photo: PostcardPlatformImage?
    @State private var busy = false

    private var valid: Bool {
        ![nickname, make, model].allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            && (year.isEmpty || Int(year) != nil)
    }

    var body: some View {
        let theme = context.theme
        WidgetSheet(title: vehicle == nil ? "Add your ride" : "Edit vehicle", theme: theme,
                    confirm: (label: busy ? "Saving…" : "Save", enabled: valid && !busy, action: save), cancelDisabled: busy) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    RiderPhotoPicker(context: context, savedUrl: vehicle?.photoUrl, symbol: kind.symbolName, photo: $photo)
                    RiderField(label: "Nickname", placeholder: "The Raptor", text: $nickname, theme: theme)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Type").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        Picker("Type", selection: $kind) {
                            ForEach(RiderVehicleKind.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.menu).tint(context.accent)
                    }
                    RiderField(label: "Year", placeholder: "2021", text: $year, theme: theme, numeric: true)
                    RiderField(label: "Make", placeholder: "Yamaha", text: $make, theme: theme)
                    RiderField(label: "Model", placeholder: "Raptor 700R", text: $model, theme: theme)
                }
                .padding(16)
            }
        }
        .interactiveDismissDisabled(busy)
        .onAppear {
            guard let vehicle else { return }
            nickname = vehicle.nickname; make = vehicle.make; model = vehicle.model; kind = vehicle.kind
            year = vehicle.year.map(String.init) ?? ""
        }
    }

    private func save() {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                var draft = vehicle ?? RiderVehicle()
                draft.nickname = nickname.trimmingCharacters(in: .whitespaces)
                draft.make = make.trimmingCharacters(in: .whitespaces)
                draft.model = model.trimmingCharacters(in: .whitespaces)
                draft.year = Int(year.trimmingCharacters(in: .whitespaces))
                draft.kind = kind
                draft.photoUrl = try await RiderPhotoUpload.url(photo, keeping: vehicle?.photoUrl, context: context)
                let saved = try await garage.save(draft)
                context.host.haptic(.success)
                dismiss()
                onSaved(saved)
            } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't save", message: RiderGarageErrors.message(error)))
            }
        }
    }
}

// MARK: - Build log entry

struct RiderModEditor: View {
    let context: WidgetContext
    @ObservedObject var garage: RiderGarageStore
    let vehicleId: String
    let mod: RiderMod
    let payload: StoreWidgetPayload
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var date = Date()
    @State private var cost = ""
    @State private var notes = ""
    @State private var boughtHere = false
    @State private var photo: PostcardPlatformImage?
    @State private var busy = false
    @State private var confirmDelete = false

    private var storeName: String { payload.store.title }

    var body: some View {
        let theme = context.theme
        WidgetSheet(title: mod.id.isEmpty ? "Add to the build" : "Edit entry", theme: theme,
                    confirm: (label: busy ? "Saving…" : "Save", enabled: !title.trimmingCharacters(in: .whitespaces).isEmpty && !busy, action: save),
                    cancelDisabled: busy) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    RiderField(label: "What did you do?", placeholder: "Skid plates, clutch kit, oil change…", text: $title, theme: theme)
                    DatePicker("When", selection: $date, in: ...Date(), displayedComponents: .date).tint(context.accent)
                    if payload.store.venueId != nil {
                        Toggle("Bought at \(storeName)", isOn: $boughtHere).tint(context.accent)
                        if boughtHere, !payload.shop.isEmpty {
                            Text("It shows as a part from \(storeName) on your build.")
                                .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                        }
                    }
                    RiderField(label: "Cost (only you see this)", placeholder: "$189.99", text: $cost, theme: theme, numeric: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notes (only you see these)").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        TextField("Part number, torque specs, how it went…", text: $notes, axis: .vertical)
                            .lineLimit(3...8).font(.system(size: 15)).padding(10)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.secondaryBackground))
                    }
                    Text("Photo").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                    RiderPhotoPicker(context: context, savedUrl: mod.photoUrl, symbol: "wrench.adjustable.fill", photo: $photo, height: 140)
                    if !mod.id.isEmpty {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Delete entry", systemImage: "trash").font(.system(size: 15, weight: .semibold))
                        }
                        .padding(.top, 6)
                    }
                }
                .padding(16)
            }
        }
        .interactiveDismissDisabled(busy)
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { remove() }
        }
        .onAppear {
            title = mod.title; notes = mod.notes; cost = numberText(mod.cost)
            date = RiderGarageCopy.date(mod.date, calendar: context.calendar) ?? Date()
            boughtHere = mod.boughtAtVenueId != nil && mod.boughtAtVenueId == payload.store.venueId
        }
    }

    private func save() {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                var draft = mod
                draft.title = title.trimmingCharacters(in: .whitespaces)
                draft.date = RiderGarageCopy.day(date, calendar: context.calendar)
                draft.cost = parseNumber(cost)
                draft.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                // Only this store's flag changes here; a part from another store keeps its flag
                if boughtHere { draft.boughtAtVenueId = payload.store.venueId }
                else if draft.boughtAtVenueId == payload.store.venueId { draft.boughtAtVenueId = nil }
                draft.photoUrl = try await RiderPhotoUpload.url(photo, keeping: mod.photoUrl, context: context)
                try await garage.save(draft, vehicleId: vehicleId)
                context.host.haptic(.success)
                dismiss()
            } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't save", message: RiderGarageErrors.message(error)))
            }
        }
    }

    private func remove() {
        Task { @MainActor in
            do { try await garage.delete(modId: mod.id, vehicleId: vehicleId); dismiss() } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't delete", message: RiderGarageErrors.message(error)))
            }
        }
    }
}

// MARK: - Ride

struct RiderRideEditor: View {
    let context: WidgetContext
    @ObservedObject var garage: RiderGarageStore
    let ride: RiderRide
    let payload: StoreWidgetPayload
    @Environment(\.dismiss) private var dismiss
    @State private var vehicleId: String?
    @State private var placeName = ""
    @State private var globalPlaceId: String?
    @State private var date = Date()
    @State private var miles = ""
    @State private var notes = ""
    @State private var busy = false
    @State private var confirmDelete = false

    /// The store's places to ride, then places this rider has been
    private var suggestions: [StoreWidgetPayload.RideSpot] {
        var seen = Set<String>()
        let mine = RiderGarageCopy.places(garage.garage.rides).map { StoreWidgetPayload.RideSpot(title: $0) }
        return (payload.rideSpots + mine).filter { seen.insert($0.title.lowercased()).inserted }.prefix(12).map { $0 }
    }

    var body: some View {
        let theme = context.theme
        WidgetSheet(title: ride.id.isEmpty ? "Log a ride" : "Edit ride", theme: theme,
                    confirm: (label: busy ? "Saving…" : "Save", enabled: !placeName.trimmingCharacters(in: .whitespaces).isEmpty && !busy, action: save),
                    cancelDisabled: busy) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !garage.garage.vehicles.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Rode").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                            Picker("Vehicle", selection: $vehicleId) {
                                ForEach(garage.garage.vehicles) { v in
                                    Text(RiderGarageCopy.title(nickname: v.nickname, year: v.year, make: v.make, model: v.model)).tag(Optional(v.id))
                                }
                            }
                            .pickerStyle(.menu).tint(context.accent)
                        }
                    }
                    RiderField(label: "Where", placeholder: "Trail, park or riding area", text: $placeName, theme: theme)
                        .onChange(of: placeName) { name in
                            if !suggestions.contains(where: { $0.title == name && $0.globalPlaceId == globalPlaceId }) { globalPlaceId = nil }
                        }
                    if !suggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(suggestions, id: \.self) { spot in
                                    Button {
                                        placeName = spot.title
                                        globalPlaceId = spot.globalPlaceId
                                    } label: {
                                        Text(spot.title).font(.system(size: 13, weight: .semibold))
                                            .padding(.horizontal, 12).padding(.vertical, 7)
                                            .background(Capsule().fill(placeName == spot.title ? context.accent : context.accent.opacity(0.12)))
                                            .foregroundStyle(placeName == spot.title ? Color.white : context.accent)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    DatePicker("When", selection: $date, in: ...Date(), displayedComponents: .date).tint(context.accent)
                    RiderField(label: "Miles (optional)", placeholder: "31", text: $miles, theme: theme, numeric: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notes (only you see these)").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        TextField("Who you rode with, conditions…", text: $notes, axis: .vertical)
                            .lineLimit(3...8).font(.system(size: 15)).padding(10)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.secondaryBackground))
                    }
                    if !ride.id.isEmpty {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Delete ride", systemImage: "trash").font(.system(size: 15, weight: .semibold))
                        }
                    }
                }
                .padding(16)
            }
        }
        .interactiveDismissDisabled(busy)
        .confirmationDialog("Delete this ride?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { remove() }
        }
        .onAppear {
            vehicleId = ride.vehicleId ?? garage.garage.vehicles.first?.id
            placeName = ride.placeName; globalPlaceId = ride.globalPlaceId
            notes = ride.notes; miles = numberText(ride.miles)
            date = RiderGarageCopy.date(ride.date, calendar: context.calendar) ?? Date()
        }
    }

    private func save() {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                var draft = ride
                draft.vehicleId = vehicleId
                draft.placeName = placeName.trimmingCharacters(in: .whitespaces)
                draft.globalPlaceId = globalPlaceId
                draft.date = RiderGarageCopy.day(date, calendar: context.calendar)
                draft.miles = parseNumber(miles)
                draft.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                try await garage.save(draft)
                context.host.haptic(.success)
                dismiss()
            } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't save", message: RiderGarageErrors.message(error)))
            }
        }
    }

    private func remove() {
        Task { @MainActor in
            do { try await garage.delete(rideId: ride.id); dismiss() } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't delete", message: RiderGarageErrors.message(error)))
            }
        }
    }
}
