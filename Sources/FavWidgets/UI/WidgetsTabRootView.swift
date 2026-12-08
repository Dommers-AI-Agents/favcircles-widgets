import SwiftUI
import FavWidgetsCore

/// The scrolling list of widget cards the app hosts in the home tab.
public struct WidgetsTabRootView: View {
    @ObservedObject var model: WidgetsTabModel
    /// Filters the cards by name (Wes, 2026-10-08)
    @State private var query = ""
    /// The tile being dragged to a new spot (tile view reordering)
    @State private var draggingTile: String?

    public init(model: WidgetsTabModel) {
        self.model = model
    }

    public var body: some View {
        let theme = model.theme
        ZStack {
            theme.background.ignoresSafeArea()
            // A List (not a ScrollView) so the cards can be reordered in
            // place: press and hold a card, then drag. Rows are styled flat
            // so it still reads as the card stack it was.
            List {
                Group {
                    header
                        .moveDisabled(true)
                    searchField
                        .moveDisabled(true)
                    if isFiltering {
                        filteredRows
                    } else {
                        if model.hasLoaded && model.visible.isEmpty {
                            WidgetStatusView(theme: theme, isLoading: false,
                                             message: "All widgets are off — tap Manage to turn some on")
                                .frame(height: 160)
                                .moveDisabled(true)
                        }
                        if model.layout == .tiles && model.showsGroups {
                            // Grouped tiles (Wes, 2026-12-08): a header, then
                            // that group's grid; drag stays inside the group
                            ForEach(model.visibleGroups, id: \.category) { group in
                                groupHeader(group.category)
                                    .moveDisabled(true)
                                tileGrid(group.descriptors)
                                    .moveDisabled(true)
                            }
                        } else if model.layout == .tiles {
                            // Tiles (Wes, 2026-11-20): a grid so more widgets fit
                            // on one screen. Press, hold and drag a tile to move
                            // it (2026-12-01); the List's own reordering can't
                            // reach inside one row, so the grid does its own.
                            tileGrid(model.visible)
                                .moveDisabled(true)
                        } else if model.showsGroups {
                            // Grouped cards: press, hold and drag inside a group
                            ForEach(model.visibleGroups, id: \.category) { group in
                                groupHeader(group.category)
                                    .moveDisabled(true)
                                ForEach(group.descriptors) { descriptor in
                                    if let widget = model.widget(for: descriptor) {
                                        widget.makeCardView(context: model.context(for: descriptor))
                                            .id(descriptor.id)
                                    }
                                }
                                .onMove { source, destination in
                                    model.moveVisibleInGroup(group.category, from: source, to: destination)
                                    model.host.haptic(.light)
                                }
                            }
                        } else {
                            ForEach(model.visible) { descriptor in
                                if let widget = model.widget(for: descriptor) {
                                    widget.makeCardView(context: model.context(for: descriptor))
                                        .id(descriptor.id)
                                }
                            }
                            .onMove { source, destination in
                                model.moveVisible(from: source, to: destination)
                                model.host.haptic(.light)
                            }
                        }
                    }
                    if let error = model.loadError {
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundStyle(theme.secondaryLabel)
                            .padding(.top, 4)
                            .moveDisabled(true)
                    }
                    Color.clear.frame(height: 24)
                        .moveDisabled(true)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 1)
            .scrollDismissesKeyboard(.immediately)
            if model.showsLoadingSpinner {
                WidgetStatusView(theme: theme, isLoading: true, message: nil)
            }
        }
        .task { await model.loadIfNeeded() }
    }

    private var isFiltering: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private var searchField: some View {
        let theme = model.theme
        return HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(theme.secondaryLabel)
            TextField("Search widgets", text: $query)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .foregroundStyle(theme.label)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.secondaryLabel)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.system(size: 16))
        .padding(.horizontal, 12).frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
    }

    /// Matching cards that are on; a widget that's off still shows, as a row
    /// that opens it, so search finds everything the app has.
    @ViewBuilder
    private var filteredRows: some View {
        let theme = model.theme
        let matches = WidgetSearchMatcher.matches(query, in: model.descriptors)
        if matches.isEmpty {
            Text("No widgets match \u{201C}\(query.trimmingCharacters(in: .whitespaces))\u{201D}")
                .font(.system(size: 15)).foregroundStyle(theme.secondaryLabel)
                .frame(maxWidth: .infinity).padding(.vertical, 24)
                .moveDisabled(true)
        }
        ForEach(matches) { descriptor in
            if model.visible.contains(where: { $0.id == descriptor.id }), let widget = model.widget(for: descriptor) {
                widget.makeCardView(context: model.context(for: descriptor))
                    .id(descriptor.id)
                    .moveDisabled(true)
            } else {
                Button {
                    model.context(for: descriptor).openFullView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: descriptor.symbolName)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Color(hex: descriptor.accentHex))
                            .frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: descriptor.accentHex).opacity(0.15)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(descriptor.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.label)
                            Text(descriptor.subtitle).font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                        }
                        Spacer()
                        Text("Open").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.primary)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous).fill(theme.secondaryBackground))
                }
                .buttonStyle(.plain)
                .moveDisabled(true)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text("Your widgets")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(model.theme.secondaryLabel)
            Spacer()
            Button {
                model.toggleLayout()
                model.host.haptic(.selection)
            } label: {
                Image(systemName: model.layout.toggleSymbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(model.theme.primary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show as \(model.layout.toggleTitle.lowercased())")
            Button("Manage") { model.onManage() }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(model.theme.primary)
        }
        .padding(.top, 4)
    }

    /// A group's name over its widgets on the tab.
    private func groupHeader(_ category: FavWidgetCategory) -> some View {
        HStack(spacing: 6) {
            Image(systemName: category.symbolName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(model.theme.primary)
            Text(category.title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(model.theme.label)
            Spacer()
        }
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Two tiles across: the widget's symbol, name and what it does. Tap opens it.
    private func tileGrid(_ descriptors: [FavWidgetDescriptor]) -> some View {
        let theme = model.theme
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(descriptors) { descriptor in
                Button {
                    draggingTile = nil
                    let context = model.context(for: descriptor)
                    context.track("widget_opened", ["from": "tile"])
                    context.openFullView()
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: descriptor.symbolName)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Color(hex: descriptor.accentHex))
                            .frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: descriptor.accentHex).opacity(0.18)))
                        Text(descriptor.title)
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label).lineLimit(1)
                        Text(descriptor.subtitle)
                            .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel).lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                    .background(
                        RoundedRectangle(cornerRadius: theme.cardCornerRadius, style: .continuous)
                            .fill(theme.secondaryBackground)
                            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                    )
                }
                .buttonStyle(.plain)
                .opacity(draggingTile == descriptor.id ? 0.35 : 1)
                .onDrag {
                    draggingTile = descriptor.id
                    model.host.haptic(.light)
                    return NSItemProvider(object: descriptor.id as NSString)
                }
                .onDrop(of: [.text], delegate: WidgetTileDropDelegate(targetId: descriptor.id, dragging: $draggingTile, model: model))
                .accessibilityLabel(descriptor.title)
                .accessibilityHint("Opens the widget. Press and hold, then drag to move it.")
                .accessibilityActions {
                    Button("Move earlier") { moveTile(descriptor.id, by: -1) }
                    Button("Move later") { moveTile(descriptor.id, by: 1) }
                }
            }
        }
        // A tile dropped between tiles or on the grid's edge still ends the drag
        .onDrop(of: [.text], delegate: WidgetTileDropDelegate(targetId: nil, dragging: $draggingTile, model: model))
        // A drag let go outside the grid never drops: don't leave its tile dimmed
        .onAppear { draggingTile = nil }
        .onChange(of: draggingTile) { id in
            guard let id else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
                if draggingTile == id { draggingTile = nil }
            }
        }
    }

    /// VoiceOver: "Move earlier" / "Move later" on a tile.
    private func moveTile(_ id: String, by step: Int) {
        // Grouped, the neighbours are the tile's own group
        let category = model.visible.first(where: { $0.id == id })?.category
        let row = model.showsGroups ? model.visible.filter { $0.category == category } : model.visible
        guard let i = row.firstIndex(where: { $0.id == id }) else { return }
        let j = i + step
        guard row.indices.contains(j) else { return }
        model.moveVisible(id: id, over: row[j].id)
        model.finishTileReorder()
    }
}

/// Moves the dragged tile into the spot of the tile it's over, live, so the
/// grid makes room as the finger moves. Dropping saves (the order is
/// already saved step by step) and counts one reorder.
struct WidgetTileDropDelegate: DropDelegate {
    let targetId: String?
    @Binding var dragging: String?
    let model: WidgetsTabModel

    func dropEntered(info: DropInfo) {
        guard let targetId, let dragging, dragging != targetId else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            model.moveVisible(id: dragging, over: targetId)
        }
        model.host.haptic(.light)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        guard dragging != nil else { return false }
        dragging = nil
        model.finishTileReorder()
        return true
    }
}

/// Loading card / empty message, matching the UIKit `HomeTabStatusView`.
public struct WidgetStatusView: View {
    let theme: WidgetTheme
    let isLoading: Bool
    let message: String?

    public init(theme: WidgetTheme, isLoading: Bool, message: String?) {
        self.theme = theme
        self.isLoading = isLoading
        self.message = message
    }

    public var body: some View {
        ZStack {
            if isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(theme.primary)
                    .frame(width: 80, height: 80)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.background.opacity(0.95))
                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    )
            } else if let message {
                Text(message)
                    .font(.system(size: 16))
                    .foregroundStyle(theme.secondaryLabel)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}
