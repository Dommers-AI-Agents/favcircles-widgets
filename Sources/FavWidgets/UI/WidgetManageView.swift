import SwiftUI
import FavWidgetsCore

/// Reorder and enable/disable widgets. Presented by the app as a sheet.
public struct WidgetManageView: View {
    @ObservedObject var model: WidgetsTabModel
    @ObservedObject private var prefs: WidgetStateController<WidgetPreferences>

    public init(model: WidgetsTabModel) {
        self.model = model
        self.prefs = model.prefs
    }

    public var body: some View {
        let theme = model.theme
        let groups = FavWidgetCategory.grouped(model.ordered)
        List {
            Section {
                Toggle("Group widgets on the tab", isOn: Binding(
                    get: { prefs.model.showsGroups },
                    set: { model.setShowsGroups($0) }
                ))
                .tint(theme.primary)
            } footer: {
                Text("Off shows them in one list, in your order.")
            }
            // Grouped (Wes, 2026-12-07): one section per FavWidgetCategory, in
            // its order; drag reorders inside a group
            ForEach(groups, id: \.category) { group in
                Section {
                    ForEach(group.descriptors) { descriptor in
                        row(descriptor, theme: theme)
                    }
                    .onMove { source, destination in model.moveInGroup(group.category, from: source, to: destination) }
                } header: {
                    Label(group.category.title, systemImage: group.category.symbolName)
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    if group.category == groups.last?.category {
                        Text("Drag to reorder within a group. Your layout syncs to every device you use.")
                    }
                }
            }
        }
        #if os(iOS)
        .environment(\.editMode, .constant(.active))
        .listStyle(.insetGrouped)
        #endif
    }

    private func row(_ descriptor: FavWidgetDescriptor, theme: WidgetTheme) -> some View {
        HStack(spacing: 12) {
            Image(systemName: descriptor.symbolName)
                .foregroundStyle(Color(hex: descriptor.accentHex))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(descriptor.title).font(.system(size: 16, weight: .medium)).foregroundStyle(theme.label)
                Text(descriptor.subtitle).font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { prefs.model.isEnabled(descriptor) },
                set: { model.setEnabled($0, id: descriptor.id) }
            ))
            .labelsHidden()
            .tint(theme.primary)
        }
    }
}
