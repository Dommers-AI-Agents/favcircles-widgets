import SwiftUI
import FavWidgetsCore

/// A store's page: the "get to us faster" coach until it's done, then the
/// store's own sections (points, specials, where to find them, shop,
/// redeem a code, follow + alerts). Each section the owner turned off is
/// simply absent.
struct StoreFullView: View {
    let context: WidgetContext
    @ObservedObject var page: StorePageStore
    @ObservedObject var garage: RiderGarageStore
    @State private var garageSheet: GarageSheet?
    @State private var code = ""
    @State private var redeemLine: String?
    @State private var redeemError: String?
    @State private var isRedeeming = false
    @State private var coach = StoreCoachState(pinned: false, triedHold: false)
    @State private var showsHoldDemo = false
    @State private var followBusy = false

    private var theme: WidgetTheme { context.theme }
    private var storeName: String { page.payload?.store.title ?? context.descriptor.title }
    private var coachKey: String { StoreWidgetIds.coachHintKey(context.descriptor.id) }
    /// "Hold the icon" done. Kept apart from coachKey, which until 2026-12-14
    /// meant held OR "Not now", so Not now ticked the last step and the card
    /// came back on every visit.
    private var coachHeldKey: String { coachKey + ".held" }
    /// Put off with "Not now" (HintSnooze: 14, 30, 60 days, then for good).
    @State private var coachSnoozed = false
    /// Drives the Pin to Home Screen bar; re-read when pins change anywhere.
    @State private var pinnedToIcon = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if !coach.isComplete && !coachSnoozed { coachCard }
                if let payload = page.payload {
                    pinBar
                    if payload.sections.points { pointsCard(payload) }
                    if payload.sections.specials, !payload.specials.isEmpty { specialsSection(payload.specials) }
                    if payload.sections.garage {
                        RiderGarageSection(context: context, payload: payload, garage: garage, sheet: $garageSheet)
                    }
                    if payload.sections.builds {
                        RiderBuildsSection(context: context, payload: payload, garage: garage, sheet: $garageSheet)
                    }
                    if payload.sections.events, !payload.events.isEmpty { eventsSection(payload.events) }
                    quickActions(payload)
                    if payload.sections.redeem { redeemCard }
                    if payload.sections.alerts, payload.store.globalPlaceId != nil { followCard(payload.me) }
                    if let about = payload.store.about, !about.isEmpty {
                        section("About") {
                            Text(about).font(.system(size: 15)).foregroundStyle(theme.label)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else if page.isLoading {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                } else if let error = page.loadError {
                    Text(error).font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
                        .frame(maxWidth: .infinity).padding(.vertical, 24)
                }
                footer
            }
            .padding(16)
        }
        .background(theme.background.ignoresSafeArea())
        .refreshable {
            await page.refresh(force: true)
            await refreshGarage(force: true)
        }
        .task {
            loadCoach()
            await page.refresh()
            await refreshGarage(force: false)
        }
        .sheet(item: $garageSheet) { sheet in
            if let payload = page.payload { garageSheetView(sheet, payload: payload) }
        }
        .sheet(isPresented: $showsHoldDemo) {
            StoreHoldDemoSheet(storeName: storeName, accent: context.accent, theme: theme) {
                showsHoldDemo = false
            }
        }
    }

    // MARK: - Garage

    private func refreshGarage(force: Bool) async {
        guard let sections = page.payload?.sections else { return }
        if sections.garage { await garage.refresh(force: force) }
        if sections.builds, force || !garage.wallLoaded { await garage.loadWall() }
    }

    @ViewBuilder
    private func garageSheetView(_ sheet: GarageSheet, payload: StoreWidgetPayload) -> some View {
        switch sheet {
        case .addVehicle:
            RiderVehicleEditor(context: context, garage: garage, vehicle: nil) { saved in
                // Straight to the new vehicle's page, to log the build
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { garageSheet = .vehicle(saved.id) }
            }
        case .vehicle(let id):
            RiderVehicleView(context: context, vehicleId: id, payload: payload, garage: garage)
        case .logRide(let vehicleId):
            RiderRideEditor(context: context, garage: garage,
                            ride: RiderRide(vehicleId: vehicleId, date: RiderGarageCopy.day(Date(), calendar: context.calendar)),
                            payload: payload)
        case .build(let build):
            RiderBuildView(context: context, payload: payload, garage: garage, build: build)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let cover = page.payload?.store.coverUrl.flatMap(URL.init(string:)) {
                CachedRemoteImage(url: cover) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    context.accent.opacity(0.15)
                }
                .frame(maxWidth: .infinity).frame(height: 150).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            HStack(spacing: 12) {
                Image(systemName: context.descriptor.symbolName)
                    .font(.system(size: 22, weight: .semibold)).foregroundStyle(context.accent)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(context.accent.opacity(0.18)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(storeName).font(.system(size: 22, weight: .bold)).foregroundStyle(theme.label)
                    Text(page.payload?.store.subtitle ?? context.descriptor.subtitle)
                        .font(.system(size: 14)).foregroundStyle(theme.secondaryLabel).lineLimit(2)
                }
            }
        }
    }

    // MARK: - Pin to Home Screen bar

    /// Pinned to the app icon's hold menu: this store, or My Stores (the hold
    /// lands there, one tap from here).
    private var isPinnedToIcon: Bool {
        context.host.isPinnedToAppIcon(widgetId: context.descriptor.id)
            || context.host.isPinnedToAppIcon(widgetId: StoreWidgetIds.myStores)
    }

    /// Above the points, on every store page (Wes, 2026-12-14: "pinning a
    /// store to the iOS icon is important for store widgets… more pronounced
    /// than just the pin at the top"). Not pinned: a solid bar that pins.
    /// Pinned: a quiet one that shows how the hold works.
    private var pinBar: some View {
        let pinned = pinnedToIcon
        return Button {
            if pinned {
                showsHoldDemo = true
                context.track("store_pinbar_demo")
            } else {
                context.track("store_pinbar_tapped")
                context.host.pinToAppIcon(widgetId: context.descriptor.id, title: storeName) { done in
                    pinnedToIcon = done || isPinnedToIcon
                    if done { coach.pinned = true }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: pinned ? "checkmark.circle.fill" : "pin.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(pinned ? context.accent : .white)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(pinned ? "On your Home Screen" : "Pin to Home Screen")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(pinned ? theme.label : .white)
                    Text(pinned ? "Hold the FavCircles icon, then tap \(storeName)"
                                : "Hold the FavCircles icon to jump straight to \(storeName)")
                        .font(.system(size: 13))
                        .foregroundStyle(pinned ? theme.secondaryLabel : .white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: pinned ? "hand.tap" : "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(pinned ? theme.secondaryLabel : .white.opacity(0.9))
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous)
                .fill(pinned ? theme.secondaryBackground : context.accent))
        }
        .buttonStyle(.plain)
        .accessibilityHint(pinned ? "Shows how to open this store from the app icon" : "Adds this store to the FavCircles icon's hold menu")
        // The pin at the top, Manage and Settings pin through the app; it
        // posts this (the app's Notification.Name.widgetIconPinsChanged)
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("widgetIconPinsChanged"))) { _ in
            pinnedToIcon = isPinnedToIcon
            coach.pinned = pinnedToIcon
        }
    }

    // MARK: - Coach (install → widget → pin → hold)

    private func loadCoach() {
        let id = context.descriptor.id
        var state = StoreCoachState(pinned: context.host.isPinnedToAppIcon(widgetId: id)
                                        || context.host.isPinnedToAppIcon(widgetId: StoreWidgetIds.myStores),
                                    triedHold: context.hasSeenHint(coachHeldKey))
        // Before 2026-12-14 Not now and "I tried it" both wrote coachKey:
        // read it as one Not now, starting now
        if context.hasSeenHint(coachKey) && !state.triedHold && context.hintSnooze(coachKey) == nil {
            context.snoozeHint(coachKey)
        }
        if context.launchedFromAppIcon {
            // They just did it: the hold landed them here
            context.launchedFromAppIcon = false
            state.pinned = true
            state.triedHold = true
            context.markHintSeen(coachHeldKey)
            context.track("store_coach_completed", ["via": "app_icon"])
        }
        coach = state
        pinnedToIcon = state.pinned
        coachSnoozed = context.hintSnooze(coachKey)?.hides(at: Date()) ?? false
    }

    private var coachCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Get to \(storeName) in one tap")
                .font(.system(size: 17, weight: .bold)).foregroundStyle(theme.label)
            ForEach(StoreCoachStep.allCases, id: \.rawValue) { step in
                coachRow(step)
            }
            HStack {
                Spacer()
                Button("Not now") {
                    context.snoozeHint(coachKey)
                    withAnimation(.easeInOut(duration: 0.2)) { coachSnoozed = true }
                    context.track("store_coach_dismissed", ["times": String(context.hintSnooze(coachKey)?.count ?? 1)])
                }
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous)
            .fill(context.accent.opacity(0.10)))
    }

    private func coachRow(_ step: StoreCoachStep) -> some View {
        let done = coach.isDone(step)
        let isCurrent = coach.current == step
        return HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle().fill(done ? theme.success : (isCurrent ? context.accent : theme.tertiaryBackground))
                if done {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(step.rawValue + 1)").font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isCurrent ? .white : theme.secondaryLabel)
                }
            }
            .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(step.title).font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(done ? theme.secondaryLabel : theme.label)
                if !done {
                    Text(step.detail(store: storeName)).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isCurrent { coachAction(step) }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func coachAction(_ step: StoreCoachStep) -> some View {
        switch step {
        case .pinToIcon:
            Button {
                context.track("store_coach_pin_tapped")
                context.host.pinToAppIcon(widgetId: context.descriptor.id, title: storeName) { pinned in
                    coach.pinned = pinned
                }
            } label: {
                Label("Pin \(storeName)", systemImage: "pin.fill")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(height: 34)
                    .background(Capsule().fill(context.accent))
            }
            .buttonStyle(.plain)
        case .holdIcon:
            HStack(spacing: 10) {
                Button {
                    showsHoldDemo = true
                    context.track("store_coach_demo_opened")
                } label: {
                    Label("Show me", systemImage: "hand.tap.fill")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 34)
                        .background(Capsule().fill(context.accent))
                }
                .buttonStyle(.plain)
                Button("I tried it") {
                    context.markHintSeen(coachHeldKey)
                    coach.triedHold = true
                    context.track("store_coach_completed", ["via": "tapped"])
                }
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
            }
        case .installApp, .addWidget:
            EmptyView()
        }
    }

    // MARK: - Sections

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                .textCase(.uppercase)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous).fill(theme.secondaryBackground))
    }

    private func pointsCard(_ payload: StoreWidgetPayload) -> some View {
        section("Your points") {
            HStack(alignment: .firstTextBaseline) {
                Text("\(payload.me.points)").font(.system(size: 34, weight: .bold)).foregroundStyle(theme.label)
                Text(payload.me.points == 1 ? "point" : "points").font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                Spacer()
            }
            if let line = StoreWidgetCopy.nextReward(payload.me) {
                ProgressView(value: StoreWidgetCopy.progress(payload.me)).tint(context.accent)
                Text(line).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
            } else if payload.me.points == 0 {
                Text("Scan the code at \(storeName) or redeem one below to start earning.")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
            }
        }
    }

    private func specialsSection(_ specials: [StoreWidgetPayload.Special]) -> some View {
        section("Specials") {
            ForEach(specials) { special in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: special.kind == "offer" ? "tag.fill" : "megaphone.fill")
                            .font(.system(size: 12)).foregroundStyle(context.accent)
                        Text(special.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                    }
                    if let body = special.body, !body.isEmpty {
                        Text(body).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func eventsSection(_ events: [StoreWidgetPayload.Event]) -> some View {
        section("Find us at") {
            ForEach(events) { event in
                Button {
                    if let placeId = event.globalPlaceId {
                        context.host.openPlace(WidgetPlaceRef(id: placeId, name: event.title))
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "mappin.circle.fill").font(.system(size: 20)).foregroundStyle(context.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                            if let subtitle = [event.date, event.subtitle].compactMap({ $0 }).filter({ !$0.isEmpty }).first {
                                Text(subtitle).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                            }
                        }
                        Spacer()
                        if event.globalPlaceId != nil {
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(event.globalPlaceId == nil)
            }
        }
    }

    /// Shop links plus Call / Email / Directions / Store page.
    @ViewBuilder
    private func quickActions(_ payload: StoreWidgetPayload) -> some View {
        let actions = StoreQuickActions.build(payload)
        if !actions.isEmpty {
            section(payload.sections.shop ? "Shop & contact" : "Contact") {
                ForEach(actions, id: \.title) { action in
                    Button {
                        context.track("store_action", ["kind": action.kind])
                        if action.kind == "store_page", let placeId = payload.store.globalPlaceId {
                            context.host.openPlace(WidgetPlaceRef(id: placeId, name: payload.store.title))
                        } else if let url = action.url {
                            context.host.openURL(url)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: action.symbol).font(.system(size: 16)).foregroundStyle(context.accent).frame(width: 24)
                            Text(action.title).font(.system(size: 15, weight: .medium)).foregroundStyle(theme.label)
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var redeemCard: some View {
        section("Have a code?") {
            HStack(spacing: 8) {
                WidgetUI.textField("Enter code", text: $code, theme: theme, fill: theme.background, capitalizeAll: true)
                Button {
                    Task { await redeem() }
                } label: {
                    Group {
                        if isRedeeming { ProgressView().tint(.white) } else { Text("Redeem").font(.system(size: 14, weight: .semibold)) }
                    }
                    .foregroundStyle(.white).padding(.horizontal, 14).frame(height: 38)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(context.accent))
                }
                .buttonStyle(.plain)
                .disabled(StoreWidgetCopy.normalizedCode(code).count < 4 || isRedeeming)
            }
            if let redeemLine {
                Text(redeemLine).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.success)
            }
            if let redeemError {
                Text(redeemError).font(.system(size: 13)).foregroundStyle(theme.danger)
            }
        }
    }

    private func redeem() async {
        isRedeeming = true
        redeemError = nil
        redeemLine = nil
        do {
            redeemLine = try await page.redeem(StoreWidgetCopy.normalizedCode(code))
            code = ""
            context.track("store_code_redeemed")
        } catch {
            redeemError = WidgetErrorText.message(for: error) ?? "Couldn't redeem that code"
        }
        isRedeeming = false
    }

    private func followCard(_ me: StoreWidgetPayload.Me) -> some View {
        section("Stay in the loop") {
            Toggle(isOn: Binding(get: { me.following }, set: { setFollow(following: $0, alerts: $0 ? me.alerts : false) })) {
                Text("Follow \(storeName)").font(.system(size: 15)).foregroundStyle(theme.label)
            }
            .tint(context.accent)
            Toggle(isOn: Binding(get: { me.alerts }, set: { setFollow(following: $0 ? true : me.following, alerts: $0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Store alerts").font(.system(size: 15)).foregroundStyle(theme.label)
                    Text("A notification when they post a special").font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
            }
            .tint(context.accent)
        }
        .disabled(followBusy)
    }

    private func setFollow(following: Bool, alerts: Bool) {
        followBusy = true
        Task {
            do {
                try await page.setFollow(following: following, alerts: alerts)
                context.host.haptic(.selection)
            } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't update", message: WidgetErrorText.message(for: error) ?? "Try again."))
            }
            followBusy = false
        }
    }

    // MARK: - Footer: share, own card, remove

    private var footer: some View {
        VStack(spacing: 10) {
            if let directory = context.stores, directory.stores.count >= 2 {
                StorePromoteRow(context: context)
            }
            Button(role: .destructive) {
                Task {
                    do {
                        try await context.stores?.remove(context.descriptor.id)
                        context.closeFullView()
                    } catch {
                        context.host.presentAlert(WidgetAlert(title: "Couldn't remove", message: WidgetErrorText.message(for: error) ?? "Try again."))
                    }
                }
            } label: {
                Text("Remove \(storeName) from my widgets").font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.danger)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
    }
}

/// "Show as its own card" / "Keep in My Stores" (only with 2+ stores).
private struct StorePromoteRow: View {
    let context: WidgetContext
    @State private var promoted = false

    var body: some View {
        Toggle(isOn: Binding(get: { promoted }, set: { value in
            promoted = value
            context.stores?.setPromoted(context.descriptor.id, value)
        })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Its own card on the Widgets tab").font(.system(size: 15)).foregroundStyle(context.theme.label)
                Text("Off: it sits in My Stores with your other stores").font(.system(size: 12)).foregroundStyle(context.theme.secondaryLabel)
            }
        }
        .tint(context.accent)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: context.theme.cardCornerRadius, style: .continuous).fill(context.theme.secondaryBackground))
        .onAppear { promoted = context.stores?.isPromoted(context.descriptor.id) ?? false }
    }
}

/// The contact and shop rows a store page offers, from what the store filled in.
enum StoreQuickActions {
    struct Action: Equatable {
        let kind: String
        let title: String
        let symbol: String
        let url: URL?
    }

    static func build(_ payload: StoreWidgetPayload) -> [Action] {
        var result: [Action] = []
        if payload.sections.shop {
            for link in payload.shop {
                guard let url = URL(string: link.url), url.scheme == "https" || url.scheme == "http" else { continue }
                result.append(Action(kind: "shop", title: link.title, symbol: "bag.fill", url: url))
            }
            if let site = payload.store.website, let url = URL(string: site),
               !payload.shop.contains(where: { $0.url == site }) {
                result.append(Action(kind: "website", title: "Website", symbol: "globe", url: url))
            }
        }
        if let phone = payload.store.phone?.filter({ $0.isNumber || $0 == "+" }), !phone.isEmpty,
           let url = URL(string: "tel:\(phone)") {
            result.append(Action(kind: "call", title: "Call", symbol: "phone.fill", url: url))
        }
        if let email = payload.store.email, email.contains("@"), let url = URL(string: "mailto:\(email)") {
            result.append(Action(kind: "email", title: "Email", symbol: "envelope.fill", url: url))
        }
        if payload.store.isVirtual != true, let lat = payload.store.lat, let lng = payload.store.lng,
           let url = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lng)") {
            result.append(Action(kind: "directions", title: "Directions", symbol: "car.fill", url: url))
        }
        if payload.store.globalPlaceId != nil {
            result.append(Action(kind: "store_page", title: "Store page", symbol: "storefront", url: nil))
        }
        return result
    }
}
