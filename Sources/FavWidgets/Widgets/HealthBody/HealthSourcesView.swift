import SwiftUI
import FavWidgetsCore

/// Health & Body's Today header: where the numbers come from (Oura ring,
/// Apple Health) and whether you want notes about them.
struct HealthSourcesView: View {
    let context: WidgetContext
    @ObservedObject var store: HealthBodyStore
    let parts: HealthBodyParts
    let changed: () -> Void

    @State private var busy: String?
    @State private var appleOn = CareHealthReader.isEnabled
    @Environment(\.scenePhase) private var scenePhase

    private var oura: CareHealthConnections.Oura? { store.status?.connections.oura }

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header("Your sources", theme: theme)
            row(title: "Oura ring", symbol: "circle.circle", line: ouraLine, connected: oura?.connected == true,
                disabled: oura?.connected != true && oura?.available == false) {
                if oura?.connected == true {
                    run("oura-off") { try await CareHealthAPI.disconnectOura(context: context) }
                } else {
                    run("oura-on") { if let url = try await CareHealthAPI.connectOura(context: context) { context.host.openURL(url) } }
                }
            }
            if CareHealthReader.isAvailable {
                row(title: "Apple Health", symbol: "heart.text.square", line: appleLine, connected: appleOn, disabled: false) {
                    if appleOn {
                        CareHealthReader.isEnabled = false
                        appleOn = false
                    } else {
                        run("apple-on") {
                            _ = await CareHealthReader.requestAccess()
                            CareHealthReader.isEnabled = true
                            appleOn = true
                            // The Sleep tab reads the same Health sleep
                            parts.sleepSettings.update { $0.healthConnected = true }
                            await CareHealthReader.syncIfDue(context: context, force: true)
                        }
                    }
                }
            }
            if store.isConnected || appleOn {
                Toggle(isOn: Binding(get: { store.status?.prefs?.notify == true }, set: { on in
                    run("notes") { try await CareHealthAPI.setNotes(context: context, enabled: on) }
                })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Notify me when something's off").font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                        Text("A rough night, low readiness, resting heart rate up — at most one a day, compared with your own usual.")
                            .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(context.accent)
                .disabled(busy != nil)
            }
            Text("Private to you. Share a card of last night with the Share button if you want to.")
                .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            // Loaded and nothing from a night yet: how it works + an example
            if let dashboard = store.dashboard, dashboard.lastNight == nil {
                HealthBodyExamples(context: context)
                    .padding(.top, 10)
            }
        }
        // Back from Oura's sign-in page in Safari
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await store.load(context: context); changed() } }
        }
    }

    private var ouraLine: String {
        guard let o = oura else { return "Sleep, readiness, heart rate, activity" }
        if o.needsReconnect == true { return "Sign in to Oura again to keep it syncing" }
        if o.connected { return CareHealthFormat.synced(o.lastSyncAt) ?? "Connected · first sync on its way" }
        if o.available == false { return "Coming soon" }
        return "Sleep, readiness, heart rate, activity"
    }

    private var appleLine: String {
        guard appleOn else { return "Sleep, heart rate and steps from this iPhone and Watch" }
        return CareHealthFormat.synced(store.status?.connections.appleHealth.lastUploadAt) ?? "Connected"
    }

    private func row(title: String, symbol: String, line: String, connected: Bool, disabled: Bool, action: @escaping () -> Void) -> some View {
        let theme = context.theme
        return HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(context.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                Text(line).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button(connected ? "Disconnect" : "Connect", action: action)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(connected ? theme.secondaryLabel : context.accent)
                .disabled(busy != nil || disabled)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
    }

    private func run(_ key: String, _ op: @escaping () async throws -> Void) {
        busy = key
        Task { @MainActor in
            defer { busy = nil }
            do { try await op() } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't do that", message: WidgetErrorText.message(for: error) ?? "Try again."))
            }
            await store.load(context: context)
            changed()
        }
    }
}
