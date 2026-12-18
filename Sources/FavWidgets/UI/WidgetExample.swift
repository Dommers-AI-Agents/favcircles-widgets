import SwiftUI

/// What a widget's page shows before the person has anything in it (Wes,
/// 2026-12-18: "No page should ever be empty. Especially for a new user").
/// Two pieces, used together on an empty page:
///   - `WidgetHowItWorks`: three short numbered steps;
///   - `WidgetExampleSection`: a filled-in example of the page, drawn with the
///     widget's own rows, badged "Example" and not tappable, so nobody
///     mistakes it for their data.
/// Both go away as soon as the person adds their first real item.
public struct WidgetHowItWorks: View {
    public struct Step: Identifiable {
        public let id = UUID()
        public let symbol: String
        public let text: String
        public init(_ symbol: String, _ text: String) {
            self.symbol = symbol
            self.text = text
        }
    }

    let steps: [Step]
    let accent: Color
    let theme: WidgetTheme

    public init(_ steps: [Step], accent: Color, theme: WidgetTheme) {
        self.steps = steps
        self.accent = accent
        self.theme = theme
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            WidgetUI.header("How it works", theme: theme)
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle().fill(accent.opacity(0.15)).frame(width: 34, height: 34)
                        Image(systemName: step.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Step \(index + 1)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.secondaryLabel)
                        Text(step.text)
                            .font(.system(size: 15))
                            .foregroundStyle(theme.label)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
        .accessibilityElement(children: .combine)
    }
}

public struct WidgetExampleSection<Content: View>: View {
    let title: String
    let note: String
    let theme: WidgetTheme
    let content: Content

    /// `title`: "What it looks like" by default. `note`: one line saying the
    /// person's own items replace the example.
    public init(_ title: String = "What it looks like", note: String, theme: WidgetTheme,
                @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.theme = theme
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                WidgetUI.header(title, theme: theme)
                    .fixedSize()
                Text("EXAMPLE")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.secondaryLabel)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().stroke(theme.separator, lineWidth: 1))
                Spacer(minLength: 0)
            }
            content
                .allowsHitTesting(false)
                .opacity(0.85)
            Text(note)
                .font(.system(size: 12))
                .foregroundStyle(theme.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Example")
    }
}
