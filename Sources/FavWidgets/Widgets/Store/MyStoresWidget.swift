import SwiftUI
import FavWidgetsCore

/// "My Stores" (2026-11-30): with two or more store widgets, one card on the
/// tab holds them (each store a row) and one app-icon shortcut reaches them
/// all. Exists only while the customer has two or more stores.
public struct MyStoresWidget: FavWidget {
    public init() {}

    public static let descriptorValue = FavWidgetDescriptor(
        id: StoreWidgetIds.myStores,
        title: "My Stores",
        subtitle: "Your stores' points and specials in one place",
        symbolName: "storefront.fill",
        accentHex: "#1F6FEB",
        category: .stores,
        storage: .none,
        defaultEnabled: true,
        shareBlurb: "Stores you love, in one place on FavCircles: your points, their specials and where to find them."
    )

    public var descriptor: FavWidgetDescriptor { Self.descriptorValue }

    public func makeCardView(context: WidgetContext) -> AnyView {
        AnyView(MyStoresCardView(context: context))
    }

    public func makeFullView(context: WidgetContext) -> AnyView {
        AnyView(MyStoresFullView(context: context))
    }

    public func refresh(context: WidgetContext) async {
        await context.stores?.refresh()
    }
}

/// Card: up to four stores as tappable rows; the rest open the full list.
struct MyStoresCardView: View {
    let context: WidgetContext

    var body: some View {
        if let directory = context.stores {
            MyStoresRows(context: context, directory: directory, limit: 4, compact: true)
        }
    }
}

struct MyStoresFullView: View {
    let context: WidgetContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let directory = context.stores {
                    MyStoresRows(context: context, directory: directory, limit: nil, compact: false)
                }
                Text("Pin My Stores to the app icon to reach every store with one press and hold.")
                    .font(.system(size: 13)).foregroundStyle(context.theme.secondaryLabel)
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .background(context.theme.background.ignoresSafeArea())
        .refreshable { await context.stores?.refresh() }
    }
}

private struct MyStoresRows: View {
    let context: WidgetContext
    @ObservedObject var directory: StoreWidgetDirectory
    let limit: Int?
    let compact: Bool

    var body: some View {
        let theme = context.theme
        let stores = limit.map { Array(directory.stores.prefix($0)) } ?? directory.stores
        WidgetCard(context: context) {
            VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                ForEach(stores) { store in
                    Button {
                        context.track("mystores_opened_store", ["widget_id": store.widgetId])
                        context.openWidget(store.widgetId)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: store.symbolName)
                                .font(.system(size: compact ? 13 : 16, weight: .semibold))
                                .foregroundStyle(Color(hex: store.accentHex))
                                .frame(width: compact ? 26 : 34, height: compact ? 26 : 34)
                                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(hex: store.accentHex).opacity(0.16)))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(store.title).font(.system(size: compact ? 14 : 16, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
                                if !compact {
                                    Text(store.subtitle).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                        }
                    }
                    .buttonStyle(.plain)
                }
                if let limit, directory.stores.count > limit {
                    Text("+\(directory.stores.count - limit) more").font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
                }
            }
        }
    }
}
