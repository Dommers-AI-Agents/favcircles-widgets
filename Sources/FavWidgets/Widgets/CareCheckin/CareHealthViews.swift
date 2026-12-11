import SwiftUI
import Charts
import FavWidgetsCore

// How Are You health (Wes, 2026-12-11): the parent connects their Oura ring
// and/or Apple Health and chooses who sees it; the family gets a "Last night"
// card, a dashboard, and a heads-up only when something's off.

/// The parent's own section: connect sources, choose who sees it.
struct CareHealthSharingView: View {
    let context: WidgetContext
    let plan: CarePlan

    @State private var status: CareHealthStatus?
    @State private var busy: String?
    @State private var showMine = false
    @State private var appleOn = CareHealthReader.isEnabled
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 12) {
            WidgetUI.header("Share my health", theme: theme)
            Text("Connect your Oura ring or Apple Health and \(plan.ownerName) can see how you slept and how your day went — and only hears from FavCircles when something looks off. Only the people on your check-ins, and only if you switch it on below.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)

            sourceRow(title: "Oura ring", symbol: "circle.circle",
                      line: ouraLine, connected: status?.connections.oura.connected == true) {
                if status?.connections.oura.connected == true {
                    run("oura-off") { try await CareHealthAPI.disconnectOura(context: context) }
                } else {
                    run("oura-on") {
                        if let url = try await CareHealthAPI.connectOura(context: context) { context.host.openURL(url) }
                    }
                }
            }
            if CareHealthReader.isAvailable {
                sourceRow(title: "Apple Health", symbol: "heart.text.square",
                          line: appleLine, connected: appleOn) {
                    if appleOn {
                        CareHealthReader.isEnabled = false
                        appleOn = false
                    } else {
                        run("apple-on") {
                            _ = await CareHealthReader.requestAccess()
                            CareHealthReader.isEnabled = true
                            appleOn = true
                            await CareHealthReader.syncIfDue(context: context, force: true)
                        }
                    }
                }
            }

            if let sharing = status?.plans.first(where: { $0.planId == plan.planId }) {
                Toggle(isOn: Binding(get: { sharing.sharing }, set: { on in
                    run("share") { try await CareHealthAPI.setSharing(context: context, planId: plan.planId, enabled: on) }
                })) {
                    Text("Share with \(plan.ownerName)\(plan.activeWatchers.isEmpty ? "" : " and family")")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                }
                .tint(context.accent)
                .disabled(busy != nil)
            }
            if status?.connections.oura.connected == true || appleOn {
                Button { showMine = true } label: {
                    Label("See my health", systemImage: "chart.xyaxis.line").font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .task { await load() }
        // Back from Oura's sign-in page in Safari
        .onChange(of: scenePhase) { phase in if phase == .active { Task { await load() } } }
        .sheet(isPresented: $showMine) {
            NavigationStack {
                CareHealthDashboardView(context: context, source: .mine)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showMine = false } } }
            }
        }
    }

    private var ouraLine: String {
        guard let o = status?.connections.oura else { return "Loading…" }
        if o.needsReconnect == true { return "Sign in to Oura again to keep it syncing" }
        if o.connected { return CareHealthFormat.synced(o.lastSyncAt) ?? "Connected · first sync on its way" }
        if o.available == false { return "Coming soon" }
        return "Sleep, readiness, heart rate, activity"
    }

    private var appleLine: String {
        guard appleOn else { return "Sleep, heart rate and steps from this iPhone" }
        return CareHealthFormat.synced(status?.connections.appleHealth.lastUploadAt) ?? "Connected"
    }

    private func sourceRow(title: String, symbol: String, line: String, connected: Bool, action: @escaping () -> Void) -> some View {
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
                .disabled(busy != nil || (!connected && title == "Oura ring" && status?.connections.oura.available == false))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.tertiaryBackground))
    }

    private func load() async {
        status = try? await CareHealthAPI.status(context: context)
        await CareHealthReader.syncIfDue(context: context)
    }

    private func run(_ key: String, _ op: @escaping () async throws -> Void) {
        busy = key
        Task { @MainActor in
            defer { busy = nil }
            do { try await op() } catch {
                context.host.presentAlert(WidgetAlert(title: "Couldn't do that", message: WidgetErrorText.message(for: error) ?? "Try again."))
            }
            await load()
        }
    }
}

/// The family's "Last night" card on the plan page; tap → dashboard.
struct CareHealthCard: View {
    let context: WidgetContext
    let plan: CarePlan
    @State private var dashboard: CareHealthDashboard?
    @State private var open = false

    var body: some View {
        let theme = context.theme
        Group {
            if let dashboard, dashboard.sharing == false {
                Label("\(plan.parentName) can share their Oura ring or Apple Health with you from How Are You.", systemImage: "heart.text.square")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            } else if let dashboard, let night = dashboard.lastNight {
                Button { open = true } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            WidgetUI.header(night.day == dashboard.today ? "Last night" : CareHealthFormat.dayLabel(night.day), theme: theme)
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                        HStack(spacing: 8) {
                            ForEach([CareHealthMetric.sleepScore, .sleepTime, .readiness, .restingHeartRate].filter { night[$0] != nil }) { m in
                                CareHealthTile(context: context, metric: m, value: night[m]!, usual: dashboard.usual(m), compact: true)
                            }
                        }
                        if let alert = dashboard.headsUps.first, alert.dayKey == dashboard.today {
                            Label(alert.texts.joined(separator: " · "), systemImage: "exclamationmark.circle.fill")
                                .font(.system(size: 13, weight: .medium)).foregroundStyle(theme.warning).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .buttonStyle(.plain)
            } else if dashboard != nil {
                Label("Waiting for \(plan.parentName)'s first night of data.", systemImage: "moon.zzz")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
            }
        }
        .task(id: plan.planId) { dashboard = try? await CareHealthAPI.planDashboard(context: context, planId: plan.planId) }
        .sheet(isPresented: $open) {
            NavigationStack {
                CareHealthDashboardView(context: context, source: .plan(plan.planId, plan.parentName))
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { open = false } } }
            }
        }
    }
}

/// One number against their usual.
struct CareHealthTile: View {
    let context: WidgetContext
    let metric: CareHealthMetric
    let value: Double
    let usual: Double?
    var compact = false

    var body: some View {
        let theme = context.theme
        let tone = CareHealthFormat.tone(metric, value: value, usual: usual)
        let color: Color = tone == .low ? theme.warning : (tone == .good ? theme.success : theme.label)
        VStack(alignment: .leading, spacing: 3) {
            Label(metric.title, systemImage: metric.symbol)
                .font(.system(size: compact ? 10 : 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
            Text(metric.format(value)).font(.system(size: compact ? 17 : 22, weight: .bold, design: .rounded)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7)
            if !compact, let line = CareHealthFormat.usualLine(metric, usual: usual) {
                Text(line).font(.system(size: 11)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(compact ? 8 : 12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.tertiaryBackground))
        .accessibilityElement(children: .combine)
    }
}

/// The dashboard: last night, each number against their usual, 30-day trends,
/// recent heads-ups. Where a heads-up push lands.
struct CareHealthDashboardView: View {
    enum Source: Equatable { case mine, plan(String, String) }

    let context: WidgetContext
    let source: Source
    /// Shown above everything (Health & Body puts its sources and notes here)
    var header: AnyView? = nil
    /// Bumped by the header when a connection changes, to reload
    var reloadKey: Int = 0
    @State private var dashboard: CareHealthDashboard?
    @State private var error: String?
    @State private var chart: CareHealthMetric = .sleepScore

    private var title: String {
        if case .plan(_, let name) = source { return "\(name)'s health" }
        return "My health"
    }

    var body: some View {
        let theme = context.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let header { header }
                if let dashboard {
                    if dashboard.sharing == false {
                        Text("\(dashboard.parentName ?? "They") hasn't shared their health on this check-in yet.")
                            .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                    } else if let night = dashboard.lastNight {
                        headsUps(dashboard)
                        lastNight(night, dashboard)
                        trends(dashboard)
                        sources(dashboard)
                    } else {
                        Text("No data yet. It shows up after the first night with the ring on, or once Apple Health has sleep, heart rate or steps.")
                            .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
                    }
                } else if let error {
                    Text(error).font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                }
                Text("Not a medical device. For noticing changes and checking in — call a doctor about anything that worries you.")
                    .font(.system(size: 11)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
        }
        .background(theme.background.ignoresSafeArea())
        .widgetInlineNavigationTitle(title)
        .task(id: reloadKey) { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            switch source {
            case .mine:
                await CareHealthReader.syncIfDue(context: context, force: true)
                dashboard = try await CareHealthAPI.mine(context: context)
            case .plan(let id, _):
                dashboard = try await CareHealthAPI.planDashboard(context: context, planId: id)
            }
            if let d = dashboard, d.lastNight?[chart] == nil,
               let first = CareHealthMetric.allCases.first(where: { d.lastNight?[$0] != nil }) { chart = first }
        } catch {
            if let text = WidgetErrorText.message(for: error) { self.error = text }
        }
    }

    @ViewBuilder private func headsUps(_ d: CareHealthDashboard) -> some View {
        let theme = context.theme
        if !d.headsUps.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                WidgetUI.header("Heads-ups", theme: theme)
                ForEach(d.headsUps.prefix(5)) { alert in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(alert.dayKey == d.today ? "Today" : CareHealthFormat.dayLabel(alert.dayKey))
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        ForEach(alert.texts, id: \.self) { text in
                            Label(text, systemImage: "exclamationmark.circle.fill")
                                .font(.system(size: 14)).foregroundStyle(theme.label).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.warning.opacity(0.12)))
                }
            }
        }
    }

    private func lastNight(_ night: CareHealthDay, _ d: CareHealthDashboard) -> some View {
        let theme = context.theme
        let metrics = CareHealthMetric.allCases.filter { night[$0] != nil }
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header(night.day == d.today ? "Last night" : CareHealthFormat.dayLabel(night.day), theme: theme)
            if let start = night.bedtimeStart.flatMap(CareHealthFormat.parse), let end = night.bedtimeEnd.flatMap(CareHealthFormat.parse) {
                Text("In bed \(start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(metrics) { m in
                    Button { chart = m } label: { CareHealthTile(context: context, metric: m, value: night[m]!, usual: d.usual(m)) }
                        .buttonStyle(.plain)
                }
            }
            if let deep = night.deepMinutes, let rem = night.remMinutes, let total = night.sleepMinutes, total > 0 {
                stages(deep: deep, rem: rem, light: night.lightMinutes ?? max(0, total - deep - rem), awake: night.awakeMinutes ?? 0)
            }
        }
    }

    private func stages(deep: Double, rem: Double, light: Double, awake: Double) -> some View {
        let theme = context.theme
        let parts: [(String, Double, Color)] = [("Deep", deep, .indigo), ("REM", rem, .teal), ("Light", light, .blue.opacity(0.5)), ("Awake", awake, .orange)]
        let total = max(1, parts.map(\.1).reduce(0, +))
        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(parts, id: \.0) { part in
                        RoundedRectangle(cornerRadius: 3).fill(part.2).frame(width: max(2, geo.size.width * part.1 / total))
                    }
                }
            }
            .frame(height: 12)
            HStack(spacing: 12) {
                ForEach(parts, id: \.0) { part in
                    Text("\(part.0) \(CareHealthFormat.duration(minutes: part.1))").font(.system(size: 11)).foregroundStyle(theme.secondaryLabel)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func trends(_ d: CareHealthDashboard) -> some View {
        let theme = context.theme
        let available = CareHealthMetric.allCases.filter { !CareHealthFormat.series(d.days, $0).isEmpty }
        let points = CareHealthFormat.series(d.days, chart)
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header("Last 30 days", theme: theme)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(available) { m in
                        Button { chart = m } label: {
                            Text(m.title).font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(chart == m ? .white : theme.label)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Capsule().fill(chart == m ? context.accent : theme.secondaryBackground))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Chart {
                if let usual = d.usual(chart) {
                    RuleMark(y: .value("Usual", usual))
                        .foregroundStyle(theme.secondaryLabel.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("usual").font(.system(size: 10)).foregroundStyle(theme.secondaryLabel)
                        }
                }
                ForEach(points, id: \.day) { p in
                    BarMark(x: .value("Day", CareHealthFormat.parse("\(p.day)T12:00:00Z") ?? Date(), unit: .day),
                            y: .value(chart.title, chart == .sleepTime ? p.value / 60 : p.value))
                        .foregroundStyle(context.accent.gradient)
                }
            }
            .chartYAxisLabel(chart == .sleepTime ? "hours" : "")
            .frame(height: 180)
            if let last = points.last {
                Text("\(CareHealthFormat.dayLabel(last.day)): \(chart.format(last.value))\(CareHealthFormat.usualLine(chart, usual: d.usual(chart)).map { " · \($0)" } ?? "")")
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
            }
        }
    }

    private func sources(_ d: CareHealthDashboard) -> some View {
        let theme = context.theme
        var lines: [String] = []
        if let o = d.connections?.oura, o.connected { lines.append("Oura ring\(CareHealthFormat.synced(o.lastSyncAt).map { " · \($0)" } ?? "")") }
        if let a = d.connections?.appleHealth, a.connected { lines.append("Apple Health\(CareHealthFormat.synced(a.lastUploadAt).map { " · \($0)" } ?? "")") }
        return Text(lines.isEmpty ? "" : "From " + lines.joined(separator: " and "))
            .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
    }
}
