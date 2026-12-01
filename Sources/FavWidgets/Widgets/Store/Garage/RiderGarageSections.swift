import SwiftUI
import FavWidgetsCore

/// The card every store section sits in.
struct StoreSectionCard<Content: View>: View {
    let title: String
    let theme: WidgetTheme
    var trailing: AnyView? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                    .textCase(.uppercase)
                Spacer()
                if let trailing { trailing }
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous).fill(theme.secondaryBackground))
    }
}

/// What a sheet from the garage is showing.
enum GarageSheet: Identifiable {
    case addVehicle
    case vehicle(String)
    case logRide(vehicleId: String?)
    case build(RiderBuild)

    var id: String {
        switch self {
        case .addVehicle: return "add"
        case .vehicle(let id): return "v-\(id)"
        case .logRide(let id): return "ride-\(id ?? "")"
        case .build(let build): return "b-\(build.id)"
        }
    }
}

/// "My garage" on a store's page: the rider's vehicles, their build logs and
/// rides. Before the first vehicle it shows what a garage looks like.
struct RiderGarageSection: View {
    let context: WidgetContext
    let payload: StoreWidgetPayload
    @ObservedObject var garage: RiderGarageStore
    @Binding var sheet: GarageSheet?

    private var theme: WidgetTheme { context.theme }
    private var storeName: String { payload.store.title }

    var body: some View {
        StoreSectionCard(title: "My garage", theme: theme) {
            if garage.garage.vehicles.isEmpty {
                example
            } else {
                ForEach(garage.garage.vehicles) { vehicle in
                    Button { sheet = .vehicle(vehicle.id) } label: { row(vehicle) }
                        .buttonStyle(.plain)
                }
                if let last = garage.garage.rides.first {
                    Text("Last ride: \(last.placeName) · \(RiderGarageCopy.display(last.date, calendar: context.calendar))")
                        .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                }
                HStack(spacing: 10) {
                    pill("Log a ride", symbol: "flag.checkered") { sheet = .logRide(vehicleId: garage.garage.vehicles.first?.id) }
                    pill("Add a vehicle", symbol: "plus") { sheet = .addVehicle }
                }
            }
        }
    }

    /// The new rider's garage: what it holds, by example, and one button.
    private var example: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "car.side.fill").font(.system(size: 22)).foregroundStyle(context.accent)
                    .frame(width: 64, height: 64)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(context.accent.opacity(0.15)))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Like: “The Raptor”").font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                    Text("2021 Yamaha Raptor 700R").font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                    Text("Skid plates · LED light bar · 12 rides").font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
            }
            .opacity(0.75)
            Text("Keep track of everything you've done to your ride and everywhere you've ridden it. Show it off on \(storeName)'s Rider Builds when you're ready.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            WidgetUI.primaryButton("Add your ride", color: context.accent) { sheet = .addVehicle }
        }
    }

    private func row(_ vehicle: RiderVehicle) -> some View {
        HStack(spacing: 12) {
            WidgetUI.thumbnail(url: vehicle.photoUrl.flatMap(URL.init(string:)), width: 64, height: 64, cornerRadius: 12,
                               background: context.accent.opacity(0.15), fallbackSymbol: vehicle.kind.symbolName,
                               fallbackColor: context.accent, contentMode: .fill)
            VStack(alignment: .leading, spacing: 2) {
                Text(RiderGarageCopy.title(nickname: vehicle.nickname, year: vehicle.year, make: vehicle.make, model: vehicle.model))
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
                if let sub = RiderGarageCopy.subtitle(nickname: vehicle.nickname, year: vehicle.year, make: vehicle.make, model: vehicle.model) {
                    Text(sub).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                }
                Text(RiderGarageCopy.stats(mods: vehicle.mods.count, rides: vehicle.rideCount))
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
            }
            Spacer()
            if vehicle.isShared(at: payload.store.venueId) {
                Image(systemName: "eye.fill").font(.system(size: 12)).foregroundStyle(context.accent)
                    .accessibilityLabel("Shared on Rider Builds")
            }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
        }
        .contentShape(Rectangle())
    }

    private func pill(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .background(Capsule().fill(context.accent.opacity(0.14)))
                .foregroundStyle(context.accent)
        }
        .buttonStyle(.plain)
    }
}

/// The store's Rider Builds wall: what riders chose to show off here.
struct RiderBuildsSection: View {
    let context: WidgetContext
    let payload: StoreWidgetPayload
    @ObservedObject var garage: RiderGarageStore
    @Binding var sheet: GarageSheet?

    private var theme: WidgetTheme { context.theme }

    var body: some View {
        StoreSectionCard(title: "Rider builds", theme: theme) {
            if garage.builds.isEmpty {
                Text(garage.wallLoaded
                     ? (payload.sections.garage
                        ? "No builds yet. Add your ride in My garage and share it to be the first."
                        : "No builds yet.")
                     : "Loading builds…")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(garage.builds) { build in
                            Button { sheet = .build(build) } label: { card(build) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .task { if !garage.wallLoaded { await garage.loadWall() } }
    }

    private func card(_ build: RiderBuild) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            WidgetUI.thumbnail(url: build.photoUrl.flatMap(URL.init(string:)), width: 170, height: 120, cornerRadius: 12,
                               background: context.accent.opacity(0.15), fallbackSymbol: build.kind.symbolName,
                               fallbackColor: context.accent, contentMode: .fill)
            Text(RiderGarageCopy.title(nickname: build.nickname, year: build.year, make: build.make, model: build.model))
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
            Text(build.isMine ? "Yours" : build.authorName).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
            Text(RiderGarageCopy.stats(mods: build.modCount, rides: build.rideCount))
                .font(.system(size: 12)).foregroundStyle(context.accent)
        }
        .frame(width: 170, alignment: .leading)
    }
}
