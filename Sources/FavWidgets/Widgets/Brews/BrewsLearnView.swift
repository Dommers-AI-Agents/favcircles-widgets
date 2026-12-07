import SwiftUI
import FavWidgetsCore

/// Learn: the style guide by family, and Beer 101.
struct BrewsLearnView: View {
    let context: WidgetContext
    @State private var query = ""

    var body: some View {
        let theme = context.theme
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                WidgetUI.header("Beer 101", theme: theme)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(Beer101View.Section.allCases, id: \.self) { section in
                        NavigationLink {
                            Beer101View(context: context, section: section)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: section.symbol).font(.system(size: 20, weight: .semibold)).foregroundStyle(context.accent)
                                Text(section.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                            }
                            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                WidgetUI.header("Beer styles", theme: theme)
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(theme.secondaryLabel)
                    TextField("Find a style", text: $query)
                        .autocorrectionDisabled()
                        .foregroundStyle(theme.label)
                }
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))

                ForEach(BeerFamily.allCases, id: \.self) { family in
                    let styles = BeerStyleLibrary.styles(in: family).filter(matches)
                    if !styles.isEmpty {
                        Text("\(family.emoji) \(family.label)")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(theme.label)
                            .padding(.top, 6)
                        ForEach(styles) { style in
                            NavigationLink {
                                BrewsStyleView(context: context, style: style)
                            } label: {
                                HStack(spacing: 12) {
                                    BrewGlass(style: style, size: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(style.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                                        Text(style.abvText).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func matches(_ style: BeerStyle) -> Bool {
        let q = BeerStyleMapper.fold(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return true }
        return BeerStyleMapper.fold("\(style.name) \(style.flavor) \(style.family.label)").contains(q)
    }
}

/// One style: the flavor, numbers, glass, food, and similar styles to try.
struct BrewsStyleView: View {
    let context: WidgetContext
    let style: BeerStyle

    var body: some View {
        let theme = context.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    BrewGlass(style: style, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(style.name).font(.system(size: 24, weight: .bold)).foregroundStyle(theme.label)
                        Text("\(style.family.emoji) \(style.family.label)").font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                    }
                }
                Text(style.flavor).font(.system(size: 17)).foregroundStyle(theme.label)
                VStack(spacing: 0) {
                    fact("Strength", style.abvText)
                    if style.ibu.upperBound > 0 { fact("Bitterness", style.ibuText) }
                    fact("Glass", style.glass)
                    fact("Try it with", style.pairing)
                }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
                let similar = style.similar.compactMap(BeerStyleLibrary.style(id:))
                if !similar.isEmpty {
                    WidgetUI.header("If you like this, try", theme: theme)
                    ForEach(similar) { other in
                        NavigationLink {
                            BrewsStyleView(context: context, style: other)
                        } label: {
                            HStack(spacing: 12) {
                                BrewGlass(style: other, size: 36)
                                Text(other.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .background(theme.background)
        .widgetInlineNavigationTitle(style.name)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        let theme = context.theme
        return HStack(alignment: .top) {
            Text(label).font(.system(size: 15, weight: .medium)).foregroundStyle(theme.secondaryLabel).frame(width: 96, alignment: .leading)
            Text(value).font(.system(size: 15)).foregroundStyle(theme.label)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }
}

/// Beer 101's sections.
struct Beer101View: View {
    enum Section: CaseIterable {
        case glossary, glassware, temps, tasting, pairing

        var title: String {
            switch self {
            case .glossary: return "Beer words"
            case .glassware: return "Glassware"
            case .temps: return "Serving temps"
            case .tasting: return "How to taste"
            case .pairing: return "Food pairing"
            }
        }

        var symbol: String {
            switch self {
            case .glossary: return "character.book.closed"
            case .glassware: return "wineglass"
            case .temps: return "thermometer.medium"
            case .tasting: return "nose"
            case .pairing: return "fork.knife"
            }
        }
    }

    let context: WidgetContext
    let section: Section

    var body: some View {
        let theme = context.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch section {
                case .glossary:
                    ForEach(Beer101.glossary) { item($0.term, $0.meaning) }
                case .glassware:
                    ForEach(Beer101.glassware) { glass in
                        item(glass.name, "\(glass.why)\nFor: \(glass.forStyles)", symbol: glass.symbol)
                    }
                case .temps:
                    Text("Too cold hides flavor; stronger, richer beers open up a little warmer.")
                        .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                    ForEach(Beer101.servingTemps) { item($0.range, $0.styles) }
                case .tasting:
                    ForEach(Array(Beer101.howToTaste.enumerated()), id: \.offset) { index, step in
                        item("\(index + 1). \(step.title)", step.detail)
                    }
                case .pairing:
                    ForEach(Beer101.pairings) { item("\($0.emoji) \($0.food)", "\($0.beers)\n\($0.why)") }
                }
            }
            .padding(16)
        }
        .background(theme.background)
        .widgetInlineNavigationTitle(section.title)
    }

    private func item(_ title: String, _ body: String, symbol: String? = nil) -> some View {
        let theme = context.theme
        return HStack(alignment: .top, spacing: 12) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(context.accent).frame(width: 28)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                Text(body).font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.secondaryBackground))
    }
}
