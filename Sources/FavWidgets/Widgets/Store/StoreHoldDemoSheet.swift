import SwiftUI
import FavWidgetsCore

/// "Show me": a looping picture of the press-and-hold on the Home Screen
/// (most people don't know the menu exists — Wes, 2026-11-28). A finger
/// holds the FavCircles icon, the menu opens with this store in it, the
/// store's row lights up. Drawn, not filmed, so it never goes stale.
struct StoreHoldDemoSheet: View {
    let storeName: String
    let accent: Color
    let theme: WidgetTheme
    let onDone: () -> Void

    @State private var phase = 0
    private let timer = Timer.publish(every: 1.1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 20) {
            Text("Press and hold the FavCircles icon")
                .font(.system(size: 20, weight: .bold)).foregroundStyle(theme.label)
                .multilineTextAlignment(.center)
                .padding(.top, 28)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: "#2A5298"), Color(hex: "#1E3C72")], startPoint: .top, endPoint: .bottom))
                    .frame(width: 260, height: 300)
                appIcon
                    .offset(x: 34, y: 34)
                    .scaleEffect(phase == 1 ? 0.92 : 1, anchor: .topLeading)
                if phase >= 2 { menu.offset(x: 34, y: 112).transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .topLeading))) }
                Image(systemName: "hand.point.up.fill")
                    .font(.system(size: 34)).foregroundStyle(.white)
                    .shadow(radius: 3)
                    .offset(x: phase >= 3 ? 70 : 62, y: phase >= 3 ? 150 : 74)
                    .opacity(phase == 0 ? 0 : 1)
            }
            .frame(width: 260, height: 300)
            .animation(.easeInOut(duration: 0.45), value: phase)
            VStack(alignment: .leading, spacing: 8) {
                stepLine(1, "Go to your Home Screen.")
                stepLine(2, "Press and hold the FavCircles icon until the menu opens.")
                stepLine(3, "Tap \(storeName). You land on its page.")
            }
            .padding(.horizontal, 28)
            Spacer()
            Button(action: onDone) {
                Text("Got it").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
        .onReceive(timer) { _ in phase = (phase + 1) % 5 }
        #if os(iOS)
        .presentationDetents([.large])
        #endif
    }

    private var appIcon: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white)
                .frame(width: 60, height: 60)
                .overlay(Image(systemName: "circle.circle.fill").font(.system(size: 30)).foregroundStyle(Color(hex: "#3182CE")))
            Text("FavCircles").font(.system(size: 11)).foregroundStyle(.white)
        }
    }

    private var menu: some View {
        VStack(spacing: 0) {
            menuRow(storeName, symbol: "storefront.fill", highlighted: phase >= 3)
            Divider()
            menuRow("Check In", symbol: "mappin.and.ellipse", highlighted: false)
            Divider()
            menuRow("Add a Place", symbol: "plus.circle", highlighted: false)
        }
        .frame(width: 190)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.ultraThinMaterial))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func menuRow(_ title: String, symbol: String, highlighted: Bool) -> some View {
        HStack {
            Text(title).font(.system(size: 14, weight: highlighted ? .semibold : .regular)).lineLimit(1)
            Spacer()
            Image(systemName: symbol).font(.system(size: 14))
        }
        .foregroundStyle(highlighted ? .white : .primary)
        .padding(.horizontal, 12).frame(height: 38)
        .background(highlighted ? accent : Color.clear)
    }

    private func stepLine(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                .frame(width: 22, height: 22).background(Circle().fill(accent))
            Text(text).font(.system(size: 15)).foregroundStyle(theme.label).fixedSize(horizontal: false, vertical: true)
        }
    }
}
