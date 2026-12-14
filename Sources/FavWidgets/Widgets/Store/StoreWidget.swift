import SwiftUI
import FavWidgetsCore

/// A store's own widget (2026-11-30): the store's app, inside FavCircles.
/// One template; the server fills it in per store. Built at runtime from the
/// customer's store list, never in `FavWidgetRegistry` (a store shows only
/// for the people who added it).
public struct StoreWidget: FavWidget {
    public let summary: StoreWidgetSummary

    public init(summary: StoreWidgetSummary) {
        self.summary = summary
    }

    public var descriptor: FavWidgetDescriptor { summary.descriptor }

    public func makeCardView(context: WidgetContext) -> AnyView {
        AnyView(StoreCardView(context: context, page: StorePageStore.shared(in: context)))
    }

    public func makeFullView(context: WidgetContext) -> AnyView {
        AnyView(StoreFullView(context: context, page: StorePageStore.shared(in: context), garage: RiderGarageStore.shared(in: context)))
    }

    public func refresh(context: WidgetContext) async {
        await StorePageStore.shared(in: context).refresh(force: true)
    }

    /// The store's card, linking to its install page: never the customer's
    /// own points (a share is about the store, not their account).
    public func shareCard(context: WidgetContext) async -> WidgetShareCardContent? {
        let page = StorePageStore.shared(in: context)
        await page.refresh()
        return StoreWidget.shareCardContent(summary: summary, payload: page.payload)
    }

    static func shareCardContent(summary: StoreWidgetSummary, payload: StoreWidgetPayload?) -> WidgetShareCardContent {
        let url = payload?.installURL ?? URL(string: "https://api.favcircles.com/app/widget/\(summary.widgetId)")
        return WidgetShareCardContent(
            kicker: "On FavCircles",
            headline: summary.title,
            detail: payload?.store.subtitle ?? summary.subtitle,
            linkTitle: "Add \(summary.title) to FavCircles",
            url: url
        )
    }
}

/// One store's page data, shared by the card and the full view.
@MainActor
final class StorePageStore: RemoteStore {
    @Published var payload: StoreWidgetPayload?
    let context: WidgetContext

    init(context: WidgetContext) {
        self.context = context
    }

    static func shared(in context: WidgetContext) -> StorePageStore {
        context.transient("store-page") { StorePageStore(context: context) }
    }

    func refresh(force: Bool = false) async {
        let fetch: @MainActor () async throws -> Void = { [weak self] in
            guard let self else { return }
            let payload: StoreWidgetPayload = try await self.context.api(.get, "widgets/stores/\(self.context.descriptor.id)")
            self.payload = payload
            self.context.stores?.update(from: payload)
        }
        if force { await load(fetch) } else { await loadIfNeeded(staleAfter: 300, fetch) }
    }

    private struct RedeemResponse: Decodable { let points: Int?; let balance: Int?; let message: String? }

    /// Redeems a booth/receipt code at this store; returns the line to show.
    func redeem(_ code: String) async throws -> String {
        let response: RedeemResponse = try await context.api(.post, "widgets/stores/\(context.descriptor.id)/redeem", body: ["code": code])
        if let balance = response.balance { payload?.me.points = balance }
        context.host.haptic(.success)
        if let message = response.message, !message.isEmpty { return message }
        if let points = response.points { return "+\(StoreWidgetCopy.points(points))" }
        return "Redeemed"
    }

    private struct FollowResponse: Decodable { let following: Bool; let alerts: Bool }

    func setFollow(following: Bool, alerts: Bool) async throws {
        let response: FollowResponse = try await context.api(.post, "widgets/stores/\(context.descriptor.id)/follow",
                                                             body: ["follow": following, "alerts": alerts])
        payload?.me.following = response.following
        payload?.me.alerts = response.alerts
    }
}

/// Card: the store's name, then points and the top special.
struct StoreCardView: View {
    let context: WidgetContext
    @ObservedObject var page: StorePageStore

    var body: some View {
        let theme = context.theme
        // Enter, like walking into the store (Wes, 2026-12-14: "Entering a
        // code isn't the point of the store widget"); every store, whatever
        // sections it turned on
        let action = WidgetQuickAction("Enter", symbolName: "door.left.hand.open") {
            context.track("widget_opened", ["from": "enter"])
            context.openFullView()
        }
        WidgetCard(context: context, action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(StoreWidgetCopy.cardLine(page.payload, fallback: context.descriptor.subtitle))
                    .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(2)
                if let payload = page.payload, payload.sections.points, payload.me.nextReward != nil {
                    ProgressView(value: StoreWidgetCopy.progress(payload.me))
                        .tint(context.accent)
                }
            }
        }
        .task { await page.refresh() }
    }
}
