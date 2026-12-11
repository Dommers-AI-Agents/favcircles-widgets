import SwiftUI
import FavWidgetsCore

/// Health & Body (Wes, 2026-12-11: "Rather than separate widgets for heart,
/// sleep score, and this new integration with the ring. Just make one
/// integrated health & body widget"). Three tabs:
/// - Today: your Oura ring and Apple Health — last night against your usual,
///   30-day trends, and notes (pushes only if you switch them on).
/// - Sleep: the Sleep Score screen (its documents keep the id "sleep").
/// - Heart: the Heartbeat screen (documents keep the id "heartbeat").
/// Private: nothing is shared except a share card you choose to send (and,
/// separately, what a parent chooses to share on a How Are You check-in).
public struct HealthBodyWidget: FavWidget {
    public init() {}

    public let descriptor = FavWidgetDescriptor(
        id: "health",
        title: "Health & Body",
        subtitle: "Your ring, sleep and heart in one place",
        symbolName: "heart.text.square.fill",
        accentHex: "#E8547A",
        category: .health,
        storage: .none,
        shareBlurb: "Sleep, readiness and heart rate from your Oura ring and Apple Health, all in one place."
    )

    public func makeCardView(context: WidgetContext) -> AnyView {
        AnyView(HealthBodyCardView(context: context, store: HealthBodyStore.shared(context), parts: HealthBodyParts(context)))
    }

    public func makeFullView(context: WidgetContext) -> AnyView {
        AnyView(HealthBodyFullView(context: context, store: HealthBodyStore.shared(context), parts: HealthBodyParts(context)))
    }

    public func refresh(context: WidgetContext) async {
        await HealthBodyStore.shared(context).load(context: context)
    }
}

/// The Sleep Score and Heartbeat screens, each on its own documents (their
/// old widget ids), so nights and readings from before the merge are all there.
@MainActor
struct HealthBodyParts {
    let sleep: WidgetContext
    let heart: WidgetContext

    init(_ context: WidgetContext) {
        sleep = context.transient("health.sleepContext") {
            WidgetContext(host: context.host, theme: context.theme, descriptor: SleepWidget().descriptor, cache: context.cache, calendar: context.calendar)
        }
        heart = context.transient("health.heartContext") {
            WidgetContext(host: context.host, theme: context.theme, descriptor: HeartbeatWidget().descriptor, cache: context.cache, calendar: context.calendar)
        }
        // A section opening "its" full view or closing means the Health & Body page
        sleep.openFullView = context.openFullView
        sleep.closeFullView = context.closeFullView
        heart.openFullView = context.openFullView
        heart.closeFullView = context.closeFullView
    }

    var sleepSettings: WidgetStateController<SleepSettings> { sleep.state(SleepSettings.self) }
    var sleepMonth: WidgetStateController<SleepMonth> { sleep.month(SleepMonth.self, sleep.currentMonth) }
    var sleepPrevious: WidgetStateController<SleepMonth> { sleep.month(SleepMonth.self, sleep.currentMonth.previous) }
    var heartSettings: WidgetStateController<HeartbeatSettings> { heart.state(HeartbeatSettings.self) }
    var heartMonth: WidgetStateController<HeartbeatMonth> { heart.month(HeartbeatMonth.self, heart.currentMonth) }
    var heartPrevious: WidgetStateController<HeartbeatMonth> { heart.month(HeartbeatMonth.self, heart.currentMonth.previous) }
}

/// Your own health from the server: connections, notes setting, dashboard.
@MainActor
final class HealthBodyStore: RemoteStore {
    @Published var status: CareHealthStatus?
    @Published var dashboard: CareHealthDashboard?

    static func shared(_ context: WidgetContext) -> HealthBodyStore {
        context.transient("health.store") { HealthBodyStore() }
    }

    var isConnected: Bool {
        status?.connections.oura.connected == true || status?.connections.appleHealth.connected == true || CareHealthReader.isEnabled
    }

    func loadIfNeeded(context: WidgetContext) async {
        await loadIfNeeded(staleAfter: 15 * 60) { try await self.fetch(context: context) }
    }

    func load(context: WidgetContext) async {
        await load { try await self.fetch(context: context) }
    }

    private func fetch(context: WidgetContext) async throws {
        await CareHealthReader.syncIfDue(context: context)
        async let s = CareHealthAPI.status(context: context)
        async let d = CareHealthAPI.mine(context: context)
        status = try await s
        dashboard = try await d
    }
}

struct HealthBodyCardView: View {
    let context: WidgetContext
    @ObservedObject var store: HealthBodyStore
    let parts: HealthBodyParts

    var body: some View {
        WidgetCard(context: context) {
            if let d = store.dashboard, let night = d.lastNight {
                HStack(spacing: 8) {
                    ForEach([CareHealthMetric.sleepScore, .sleepTime, .readiness, .restingHeartRate].filter { night[$0] != nil }.prefix(3)) { m in
                        CareHealthTile(context: context, metric: m, value: night[m]!, usual: d.usual(m), compact: true)
                    }
                }
            } else {
                HealthBodyFallbackSummary(context: context, parts: parts)
            }
        }
        .task { await store.loadIfNeeded(context: context) }
    }
}

/// No ring or Health data yet: last night's Sleep Score, or the last pulse reading.
private struct HealthBodyFallbackSummary: View {
    let context: WidgetContext
    let parts: HealthBodyParts
    @ObservedObject var sleepMonth: WidgetStateController<SleepMonth>
    @ObservedObject var sleepPrevious: WidgetStateController<SleepMonth>
    @ObservedObject var heartMonth: WidgetStateController<HeartbeatMonth>

    init(context: WidgetContext, parts: HealthBodyParts) {
        self.context = context
        self.parts = parts
        sleepMonth = parts.sleepMonth
        sleepPrevious = parts.sleepPrevious
        heartMonth = parts.heartMonth
    }

    var body: some View {
        let nights = SleepData.nights(sleepMonth, sleepPrevious)
        Group {
            if let last = nights.last {
                WidgetUI.summary("Last night \(SleepScore.durationText(last.asleepMinutes)) asleep", theme: context.theme)
            } else if let reading = heartMonth.model.latest {
                WidgetUI.summary("Last pulse \(reading.bpm) bpm", theme: context.theme)
            } else {
                WidgetUI.summary("Connect your Oura ring or Apple Health", theme: context.theme)
            }
        }
        .task { await sleepMonth.loadIfNeeded(); await sleepPrevious.loadIfNeeded(); await heartMonth.loadIfNeeded() }
    }
}

struct HealthBodyFullView: View {
    enum Tab: String, CaseIterable { case today = "Today", sleep = "Sleep", heart = "Heart" }

    let context: WidgetContext
    @ObservedObject var store: HealthBodyStore
    let parts: HealthBodyParts
    @State private var tab: Tab = .today
    @State private var reloadKey = 0

    var body: some View {
        let theme = context.theme
        VStack(spacing: 0) {
            Picker("Section", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16).padding(.vertical, 10)
            switch tab {
            case .today:
                CareHealthDashboardView(context: context, source: .mine,
                                        header: AnyView(HealthSourcesView(context: context, store: store, parts: parts) { reloadKey += 1 }),
                                        reloadKey: reloadKey)
            case .sleep:
                SleepFullView(context: parts.sleep, settings: parts.sleepSettings, month: parts.sleepMonth, previous: parts.sleepPrevious)
            case .heart:
                HeartbeatFullView(context: parts.heart, settings: parts.heartSettings, month: parts.heartMonth, previousMonth: parts.heartPrevious)
            }
        }
        .background(theme.background.ignoresSafeArea())
        .widgetInlineNavigationTitle(context.descriptor.title)
        .task { await store.loadIfNeeded(context: context) }
    }
}

extension HealthBodyWidget {
    /// Only what you choose to send, and only last night's headline numbers.
    @MainActor
    public func shareCard(context: WidgetContext) async -> WidgetShareCardContent? {
        let store = HealthBodyStore.shared(context)
        await store.loadIfNeeded(context: context)
        guard let d = store.dashboard, let night = d.lastNight, let minutes = night.sleepMinutes else { return nil }
        var stats: [WidgetShareCardContent.Stat] = []
        if let s = night.sleepScore { stats.append(.init("\(Int(s.rounded()))", "Sleep score")) }
        if let r = night.readinessScore { stats.append(.init("\(Int(r.rounded()))", "Readiness")) }
        if let hr = night[.restingHeartRate] { stats.append(.init("\(Int(hr.rounded()))", "Resting bpm")) }
        if let steps = night.steps { stats.append(.init(CareHealthFormat.thousands(steps), "Steps")) }
        return WidgetShareCardContent(kicker: "💤 Last night", headline: "Slept \(CareHealthFormat.duration(minutes: minutes))",
                                      stats: Array(stats.prefix(4)), linkTitle: "Last night: \(CareHealthFormat.duration(minutes: minutes)) of sleep")
    }
}
