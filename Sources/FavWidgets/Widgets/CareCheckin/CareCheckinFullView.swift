import SwiftUI
import UserNotifications
import FavWidgetsCore

/// Both roles on one screen: invitations and today's question for the
/// person being asked at the top, then the people this person checks on.
struct CareCheckinFullView: View {
    let context: WidgetContext
    @ObservedObject var store: CareStore

    @State private var busy: String?
    @State private var note = ""
    @State private var showPicker = false
    @State private var detailPlan: CarePlan?
    @State private var profilePlan: CarePlan?
    /// An answer opened from its push (or the answers list)
    @State private var openAnswer: CareAnswerRef?
    /// A health heads-up tapped: that plan's health dashboard
    @State private var healthPlan: CareAnswerRef?
    @State private var bannerStyle: CareBannerTip.BannerStyle = .unknown
    @AppStorage("care.bannerTip.dismissed") private var bannerTipDismissed = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let theme = context.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let plans = store.plans {
                    let asked = plans.asParent.filter { !$0.isInvited && $0.status != "declined" }
                    // A question waiting comes first: tapping its push lands
                    // on the question itself, not below the explainer (Sal, 2026-10-01)
                    ForEach(asked.filter { $0.openAsk != nil }) { askedSection(plan: $0) }
                    if CareBannerTip.shouldShow(style: bannerStyle, isAskedSomething: !asked.isEmpty, dismissed: bannerTipDismissed) {
                        bannerTip
                    }
                    // Then the page explains itself, set up or not
                    // (a screenshot of it should tell a stranger what it is)
                    // On an empty page the steps below the button explain it instead
                    if !isEmptyPage { explainer }
                    ForEach(plans.invitations) { invitation(plan: $0) }
                    // "Wes invited you to take part in checking on Mom" — mine to answer.
                    ForEach(plans.familyInvitations(for: me)) { familyInvitation(plan: $0) }
                    // Family asking this parent to let them in.
                    ForEach(plans.asParent.flatMap { plan in plan.requestsForParent.map { (plan, $0) } }, id: \.1.id) {
                        watcherRequest(plan: $0.0, watcher: $0.1)
                    }
                    ForEach(plans.waitingOnParent(for: me)) { waitingRow(plan: $0) }
                    ForEach(asked.filter { $0.openAsk == nil }) { askedSection(plan: $0) }
                    ownedSection(plans.following)
                } else if let error = store.loadError {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(error).font(.system(size: 14)).foregroundStyle(theme.danger)
                        Button("Try again") { Task { await store.load(context: context) } }
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
                    }
                } else {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Loading…").font(.system(size: 14)).foregroundStyle(theme.secondaryLabel) }
                }
            }
            .padding(16)
        }
        .background(theme.background.ignoresSafeArea())
        .widgetInlineNavigationTitle(context.descriptor.title)
        .task { await store.loadIfNeeded(context: context) }
        .task { await openLaunchedAnswer() }
        .task { await openLaunchedHealth() }
        .task { bannerStyle = await Self.readBannerStyle() }
        // Back from Settings: the tip goes once banners are Persistent
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { bannerStyle = await Self.readBannerStyle() } }
        }
        .refreshable { await store.load(context: context) }
        // Right after "check on Mom": the questionnaire that decides which
        // questions she gets, before the invitation is even answered. Opened
        // from the picker's onDismiss — a sheet presented while another is
        // still going away is dropped by SwiftUI.
        .sheet(isPresented: $showPicker, onDismiss: offerProfileIfJustCreated) { CareInvitePicker(context: context, store: store) }
        .sheet(item: $detailPlan) { plan in CarePlanDetailView(context: context, store: store, planId: plan.planId) }
        .sheet(item: $profilePlan) { plan in CareProfileSheet(context: context, store: store, plan: plan) }
        .sheet(item: $openAnswer) { ref in CareAnswerDetailView(context: context, store: store, askId: ref.id) }
        .sheet(item: $healthPlan) { ref in
            NavigationStack {
                CareHealthDashboardView(context: context, source: .plan(ref.id, store.plans?.following.first { $0.planId == ref.id }?.parentName ?? "Their"))
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { healthPlan = nil } } }
            }
        }
    }

    /// A health heads-up push ("Heads up · Dad: Rough night…") was tapped: the dashboard, at once
    private func openLaunchedHealth() async {
        guard let planId = context.launchCareHealthPlanId else { return }
        context.launchCareHealthPlanId = nil
        await context.presentLaunched { healthPlan = CareAnswerRef(id: planId) }
    }

    /// "Sal: Sleep 6/10" (or a reaction/comment on it) was tapped: open that
    /// answer, not this page (Wes, 2026-10-08)
    private func openLaunchedAnswer() async {
        guard let askId = context.launchCareAskId else { return }
        context.launchCareAskId = nil
        await context.presentLaunched { openAnswer = CareAnswerRef(id: askId) }
    }

    private var me: String { context.host.currentUserId ?? "" }

    private func offerProfileIfJustCreated() {
        guard let planId = store.profilePromptPlanId else { return }
        store.profilePromptPlanId = nil
        guard let plan = store.plans?.asOwner.first(where: { $0.planId == planId }) else { return }
        profilePlan = plan
    }

    // MARK: - Keep questions on screen

    private var bannerTip: some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            Label(CareBannerTip.title, systemImage: "pin.fill")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(context.accent)
            Text(CareBannerTip.body)
                .font(.system(size: 14)).foregroundStyle(theme.label).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Button("Open Settings") {
                    context.track("care_banner_tip_settings")
                    context.host.openURL(CareBannerTip.settingsURL)
                }
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
                Button("Not now") { bannerTipDismissed = true }
                    .font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(context.accent.opacity(0.10)))
    }

    private static func readBannerStyle() async -> CareBannerTip.BannerStyle {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return .none }
        switch settings.alertStyle {
        case .alert: return .persistent
        case .banner: return .temporary
        case .none: return .none
        @unknown default: return .unknown
        }
    }

    // MARK: - Explainer

    private var explainer: some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            Label("How it works", systemImage: "heart.text.square.fill")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(context.accent)
            Text("A short \"how are you?\" lands on your parent's phone a few times a day. They answer with one tap, without unlocking. You see every answer, and you hear about it when there's silence.")
                .font(.system(size: 15)).foregroundStyle(theme.label).fixedSize(horizontal: false, vertical: true)
            Text("Invite brothers, sisters or anyone close to watch with you — your parent knows who's in, and can take anyone off.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            Text("They need Circles on their phone with notifications on, and you need to be connected.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(context.accent.opacity(0.10)))
    }

    // MARK: - Parent side

    private func invitation(plan: CarePlan) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header("Invitation", theme: theme)
            Text("\(plan.ownerName) would like to check in on you")
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.label)
            Text("You'd get a short question at \(CareCopy.timesLine(plan.times)). Answer with one tap from the Lock Screen. \(plan.ownerName) sees your answers, and hears if you haven't answered for a few hours.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                WidgetUI.primaryButton(busy == "accept" ? "…" : "Yes, please", color: context.accent) {
                    run("accept") { try await CareAPI.respond(context: context, planId: plan.planId, accept: true) }
                }
                Button("No thanks") {
                    run("decline") { try await CareAPI.respond(context: context, planId: plan.planId, accept: false) }
                }
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                .frame(width: 100)
            }
            .disabled(busy != nil)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
    }

    /// An invitation from the owner to take part — the invited person answers.
    private func familyInvitation(plan: CarePlan) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header("Invitation", theme: theme)
            Text("\(plan.ownerName) invited you to take part in checking in on \(plan.parentName)")
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.label).fixedSize(horizontal: false, vertical: true)
            Text("\(plan.parentName) gets a short question at \(CareCopy.timesLine(plan.times)). You'd see the answers and hear about it when one goes unanswered. \(plan.parentName) will know you've joined, and can take anyone off.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                WidgetUI.primaryButton(busy == "f-yes-\(plan.planId)" ? "…" : "Count me in", color: context.accent) {
                    run("f-yes-\(plan.planId)") {
                        try await CareAPI.respondToWatcher(context: context, planId: plan.planId, watcherId: me, accept: true)
                    }
                }
                Button("No thanks") {
                    run("f-no-\(plan.planId)") {
                        try await CareAPI.respondToWatcher(context: context, planId: plan.planId, watcherId: me, accept: false)
                    }
                }
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                .frame(width: 100)
            }
            .disabled(busy != nil)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
    }

    /// A request of mine the parent has not answered yet.
    private func waitingRow(plan: CarePlan) -> some View {
        let theme = context.theme
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: "hourglass").font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
            VStack(alignment: .leading, spacing: 3) {
                Text("You asked to join \(plan.parentName)'s check-ins").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.label)
                Text("\(plan.parentName) decides who sees their answers. You'll hear once they do.")
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Withdraw") {
                run("leave-\(plan.planId)") {
                    _ = try await CareAPI.removeWatcher(context: context, planId: plan.planId, watcherId: me)
                    store.remove(planId: plan.planId)
                    return nil
                }
            }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
    }

    /// The parent decides who joins on their own request. Agreeing to one child
    /// seeing how you are is not agreeing to the whole family, so this is asked
    /// each time rather than left to whoever set the check-in up.
    private func watcherRequest(plan: CarePlan, watcher: CareWatcher) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header("Someone else wants to join", theme: theme)
            Text("\(watcher.name) would like to see your check-ins too")
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.label)
            Text("They'd see the same answers as \(plan.ownerName), and hear if you haven't answered. You won't get any extra questions.")
                .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                WidgetUI.primaryButton(busy == "w-yes-\(watcher.userId)" ? "…" : "Yes, that's fine", color: context.accent) {
                    run("w-yes-\(watcher.userId)") {
                        try await CareAPI.respondToWatcher(context: context, planId: plan.planId, watcherId: watcher.userId, accept: true)
                    }
                }
                Button("No thanks") {
                    run("w-no-\(watcher.userId)") {
                        try await CareAPI.respondToWatcher(context: context, planId: plan.planId, watcherId: watcher.userId, accept: false)
                    }
                }
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                .frame(width: 100)
            }
            .disabled(busy != nil)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
    }

    /// Who else is on this check-in, shown on the child's side so it is obvious
    /// the parent is asked once and the family shares one arrangement.
    @ViewBuilder
    private func familyRow(plan: CarePlan) -> some View {
        let theme = context.theme
        if !plan.watchers.isEmpty || plan.isOwner {
            VStack(alignment: .leading, spacing: 6) {
                if !plan.activeWatchers.isEmpty {
                    Text("Also watching: " + plan.activeWatchers.map(\.name).joined(separator: ", "))
                        .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
                ForEach(plan.pendingWatchers) { w in
                    Text("\(w.name) · \(CareCopy.watcherLine(w, parentName: plan.parentName).lowercased())")
                        .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
                if plan.isWatcher {
                    Text("\(plan.ownerName) set this up. You see the answers; they choose the times.")
                        .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func askedSection(plan: CarePlan) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 12) {
            WidgetUI.header("From \(plan.ownerName)", theme: theme)
            if let ask = plan.openAsk {
                Text(ask.questionText)
                    .font(.system(size: 22, weight: .semibold)).foregroundStyle(theme.label)
                    .fixedSize(horizontal: false, vertical: true)
                // A question the family was already told went unanswered is still
                // theirs to answer until the next one (Sal tapped a morning question at
                // noon and found "Nothing waiting", 2026-11-20)
                Text(ask.isMissed ? "Asked at \(CareCopy.friendlyTime(ask.slot)) · still waiting for you. It counts whenever you answer." : "Asked at \(CareCopy.friendlyTime(ask.slot))")
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
                CareAnswerControls(context: context, ask: ask, disabled: busy != nil) { payload in
                    answerAsk(ask, payload: payload, plan: plan)
                }
                .id(ask.askId)
                TextField("Add a note (optional)", text: $note)
                    .font(.system(size: 15))
                    .padding(.horizontal, 12).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.tertiaryBackground))
                Text("You can also comment after you answer, below.")
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
            } else {
                Text(plan.isPaused ? "\(plan.ownerName) paused the questions for now." : "Nothing waiting. \(plan.ownerName) checks in at \(CareCopy.timesLine(plan.times)).")
                    .font(.system(size: 14)).foregroundStyle(theme.label).fixedSize(horizontal: false, vertical: true)
            }
            // Every answer can still get a comment afterwards (Sal: the note
            // box went away with the question, and with it the chance to say more)
            recentAnswers(plan: plan)
            // Their own answers looked back on — the week, the trends, the habits
            Divider().padding(.vertical, 4)
            CareMyWeekView(context: context, history: store.histories[plan.planId] ?? [])
            CareReactionPushesToggle(context: context, plan: plan)
            Divider().padding(.vertical, 4)
            whoSeesMyAnswers(plan: plan)
            // Their Oura ring / Apple Health, shared by their choice (Wes, 2026-12-11)
            Divider().padding(.vertical, 4)
            CareHealthSharingView(context: context, plan: plan)
            Button("Stop these check-ins") {
                run("end-\(plan.planId)") {
                    try await CareAPI.endPlan(context: context, planId: plan.planId)
                    store.remove(planId: plan.planId)
                    return nil
                }
            }
            .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
        .task(id: plan.planId) { _ = await store.history(context: context, planId: plan.planId, refresh: true) }
    }

    @ViewBuilder
    private func recentAnswers(plan: CarePlan) -> some View {
        let theme = context.theme
        let recent = CareReflection.recentAnswers(store.histories[plan.planId] ?? [])
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Divider().padding(.vertical, 4)
                WidgetUI.header("Your recent answers", theme: theme)
                Text("Tap one to add a comment. \(plan.ownerName) gets a notification.")
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                ForEach(recent, id: \.askId) { ask in
                    Button { openAnswer = CareAnswerRef(id: ask.askId) } label: {
                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ask.questionText)
                                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                                Text(ask.answerText ?? "Answered")
                                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
                                if let at = ask.answeredAt {
                                    Text(CareCopy.relative(at, calendar: context.calendar))
                                        .font(.system(size: 11)).foregroundStyle(theme.secondaryLabel)
                                }
                            }
                            Spacer(minLength: 8)
                            Label(ask.comments.isEmpty ? "Comment" : "\(ask.comments.count)",
                                  systemImage: ask.comments.isEmpty ? "plus.bubble" : "bubble.left.fill")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(context.accent)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.tertiaryBackground))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// The parent's view of the family on their check-in: who sees the
    /// answers, and a way to take anyone off (the owner may invite; the
    /// parent always has the last word).
    @ViewBuilder
    private func whoSeesMyAnswers(plan: CarePlan) -> some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.activeWatchers.isEmpty
                 ? "\(plan.ownerName) sees your answers."
                 : "\(plan.ownerName) and " + plan.activeWatchers.map(\.name).joined(separator: ", ") + " see your answers.")
                .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).fixedSize(horizontal: false, vertical: true)
            ForEach(plan.activeWatchers) { w in
                HStack(spacing: 8) {
                    Text(w.name).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                    Button("Remove") {
                        run("rm-\(w.userId)") { try await CareAPI.removeWatcher(context: context, planId: plan.planId, watcherId: w.userId) }
                    }
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.danger)
                }
            }
        }
    }

    // MARK: - Owner side

    private func ownedSection(_ plans: [CarePlan]) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 10) {
            WidgetUI.header(plans.isEmpty ? "Check on someone" : "People I check on", theme: theme)
            ForEach(plans) { plan in
                Button { detailPlan = plan } label: {
                    CarePersonRow(name: plan.parentName, chip: CareCopy.statusChip(plan), active: plan.isActive,
                                  line: CareCopy.ownerLine(plan, calendar: context.calendar),
                                  lineIsWarning: plan.openAsk.flatMap(\.dueBy).map { $0 <= Date() } == true,
                                  accent: context.accent, theme: theme) {
                        familyRow(plan: plan)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Button { showPicker = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                    Text(plans.isEmpty ? "Check on Mom or Dad" : "Check on someone else").font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(context.accent)
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(context.accent.opacity(0.12)))
            }
            .buttonStyle(.plain)
            // Never a bare page (Wes, 2026-12-18): steps and an example until
            // there's someone on this page
            if isEmptyPage {
                CareEmptyExample(accent: context.accent, theme: theme, calendar: context.calendar)
                    .padding(.top, 12)
            }
        }
    }

    /// Nobody to check on, nobody checking on this person, nothing waiting.
    private var isEmptyPage: Bool {
        guard let plans = store.plans else { return false }
        return plans.isEmpty
    }

    // MARK: - Actions

    private func run(_ key: String, _ op: @escaping () async throws -> CarePlan?) {
        guard busy == nil else { return }
        busy = key
        Task {
            defer { busy = nil }
            do {
                if let plan = try await op() { store.apply(plan) }
                context.host.haptic(.success)
            } catch {
                context.host.presentAlert(WidgetAlert(title: "How Are You?", message: error.localizedDescription))
            }
        }
    }

    private func answerAsk(_ ask: CareAsk, payload: CareAnswerPayload, plan: CarePlan) {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        context.track("care_answer", ["kind": ask.kind.rawValue, "answer": payload.trackingValue])
        run("answer") {
            let answered = try await CareAPI.answer(context: context, askId: ask.askId, payload: payload, note: text)
            note = ""
            var updated = plan
            updated.openAsk = nil
            updated.lastAnswer = answered
            updated.lastAnsweredAt = answered.answeredAt
            // The week, trends and list below the question include this answer
            _ = await store.history(context: context, planId: plan.planId, refresh: true)
            return updated
        }
    }
}


struct CareAnswerRef: Identifiable, Hashable { let id: String }

/// One person on "People I check on" (also drawn by the empty page's example).
struct CarePersonRow<Family: View>: View {
    let name: String
    let chip: String
    let active: Bool
    let line: String
    let lineIsWarning: Bool
    let accent: Color
    let theme: WidgetTheme
    @ViewBuilder let family: () -> Family

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(accent.opacity(0.15))
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: 16, weight: .bold)).foregroundStyle(accent)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name).font(.system(size: 15, weight: .medium)).foregroundStyle(theme.label).lineLimit(1)
                    Text(chip).font(.system(size: 10, weight: .bold))
                        .foregroundStyle(active ? .white : theme.secondaryLabel)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(active ? accent : theme.tertiaryBackground))
                }
                family()
                Text(line)
                    .font(.system(size: 12))
                    .foregroundStyle(lineIsWarning ? theme.warning : theme.secondaryLabel)
                    .lineLimit(2)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
    }
}
