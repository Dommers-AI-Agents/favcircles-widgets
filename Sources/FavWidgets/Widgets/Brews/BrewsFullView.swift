import SwiftUI
import FavWidgetsCore

struct BrewsFullView: View {
    enum Tab: String, CaseIterable { case discover = "Discover", learn = "Learn" }

    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    @ObservedObject var store: BrewsStore
    @State private var tab: Tab = .discover
    @State private var sheet: BrewsSheet?

    var body: some View {
        let theme = context.theme
        Group {
            if state.model.ageConfirmed {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Picker("Section", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        switch tab {
                        case .discover: BrewsDiscoverView(context: context, state: state, store: store, open: { sheet = $0 })
                        case .learn: BrewsLearnView(context: context, open: { sheet = $0 })
                        }
                    }
                    .padding(16)
                }
                .refreshable { await store.load(context: context) }
            } else {
                ageGate
            }
        }
        .background(theme.background)
        .sheet(item: $sheet) { sheet in BrewsSheetHost(context: context, state: state, sheet: sheet) }
        .task {
            await state.loadIfNeeded()
            await store.loadIfNeeded(context: context)
            state.pickBeerOfTheDay(context: context, store: store)
        }
    }

    /// Asked once, before anything about beer is shown.
    private var ageGate: some View {
        let theme = context.theme
        return VStack(spacing: 16) {
            Spacer()
            Text("🍺").font(.system(size: 64))
            Text("Brew Journal")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(theme.label)
            Text("What's on tap near you, a guide to every beer style, and the beers your friends love. This part of FavCircles is about beer, so it's for people of legal drinking age.")
                .font(.system(size: 16))
                .foregroundStyle(theme.secondaryLabel)
                .multilineTextAlignment(.center)
            WidgetUI.primaryButton("I'm of legal drinking age", color: context.accent) {
                context.track("brews_age_confirmed")
                context.host.haptic(.success)
                state.update { $0.ageConfirmed = true }
            }
            Text("Please drink responsibly.")
                .font(.system(size: 13))
                .foregroundStyle(theme.secondaryLabel)
            Spacer()
        }
        .padding(24)
    }
}

/// What the main screen opens. The full view sits in the app's UIKit
/// navigation (no SwiftUI stack), so deeper pages open in a sheet that
/// carries its own stack; links inside it (beer → style → similar) push there.
enum BrewsSheet: Identifiable {
    case beer(id: String, name: String, tap: BrewTap?)
    case style(BeerStyle)
    case beer101(Beer101View.Section)

    var id: String {
        switch self {
        case .beer(let id, _, _): return "beer-\(id)"
        case .style(let style): return "style-\(style.id)"
        case .beer101(let section): return "101-\(section)"
        }
    }
}

struct BrewsSheetHost: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    let sheet: BrewsSheet
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch sheet {
                case .beer(let id, let name, let tap): BrewsBeerView(context: context, state: state, beerId: id, fallbackName: name, tap: tap)
                case .style(let style): BrewsStyleView(context: context, style: style)
                case .beer101(let section): Beer101View(context: context, section: section)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

/// A glass tinted for the beer's style: our stand-in for a label photo.
struct BrewGlass: View {
    let style: BeerStyle?
    var size: CGFloat = 44

    var body: some View {
        let tint = Color(hex: style?.family.colorHex ?? "#E3A33B")
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(tint.opacity(0.18))
            Image(systemName: "mug.fill")
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// One beer in a list: glass, name, brewery, style · ABV.
struct BrewTapRow: View {
    let context: WidgetContext
    let tap: BrewTap

    var body: some View {
        let theme = context.theme
        HStack(spacing: 12) {
            BrewGlass(style: tap.styleInfo)
            VStack(alignment: .leading, spacing: 2) {
                Text(tap.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.label)
                    .lineLimit(2)
                if let brewery = tap.brewery {
                    Text(brewery).font(.system(size: 14)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                }
                Text(BrewText.subtitle(style: tap.styleInfo?.name ?? tap.style, abv: tap.abv, place: nil))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(context.accent)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if tap.local {
                Text("Local")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(context.accent)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(context.accent.opacity(0.15)))
            }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
