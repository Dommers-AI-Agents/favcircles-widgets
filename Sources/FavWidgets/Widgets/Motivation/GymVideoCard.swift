import SwiftUI
#if os(iOS)
import WebKit
#endif
import FavWidgetsCore

/// The "go to the gym" reminder on the Motivation widget's main screen
/// (Wes, 2026-10-21): a tile that plays Papa Swolio's clip right here, in
/// YouTube's player (the one Reels for You uses). TikTok's embedded player
/// stopped playing inside other apps (2026-12-18), so the clip comes from his
/// YouTube channel now (Wes: "Let's just stick with YouTube"). Share sends our
/// own link (`/app/widget/motivation?video=gym`), which opens this player
/// straight away (Wes, 2026-11-27).
struct GymVideoCard: View {
    let context: WidgetContext
    let theme: WidgetTheme
    @State private var playing = false

    var body: some View {
        Button {
            context.track("motivation_gym_video", ["from": "tile"])
            context.host.haptic(.light)
            playing = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: [.black, context.accent], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "play.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                }
                .frame(width: 64, height: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(MotivationShareText.gymVideoCaption).font(.system(size: 16, weight: .bold)).foregroundStyle(theme.label)
                    Text("Watch this whenever you need the push.").font(.system(size: 13)).foregroundStyle(theme.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.secondaryBackground))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Watch the go to the gym video")
        .sheet(isPresented: $playing) { player }
        .task { await openLaunchedVideo() }
    }

    /// A shared video link: the page opens with the player already up.
    private func openLaunchedVideo() async {
        guard context.launchMotivationVideoId != nil else { return }
        context.launchMotivationVideoId = nil   // contexts are reused
        context.track("motivation_gym_video", ["from": "link"])
        await context.presentLaunched { playing = true }
    }

    /// One tappable bubble: the video's card and our link, which opens the
    /// video in FavCircles (or the App Store for someone without it).
    private func share() {
        guard let url = MotivationShareText.gymVideoShareURL else { return }
        context.track("motivation_gym_video_shared")
        context.host.haptic(.light)
        context.host.share([.link(url, title: MotivationShareText.gymVideoShareTitle,
                                  imageJPEG: GymVideoShareCard.jpeg(accent: context.accent))])
    }

    private func watchOnYouTube() {
        guard let url = URL(string: MotivationShareText.gymVideoURL) else { return }
        context.track("motivation_gym_video_opened_youtube")
        context.host.haptic(.light)
        context.host.openURL(url)
    }

    private var player: some View {
        VStack(spacing: 14) {
            #if os(iOS)
            GymYouTubePlayer(videoId: MotivationShareText.gymVideoYouTubeID)
                .aspectRatio(9 / 16, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            #endif
            HStack(spacing: 10) {
                Button { share() } label: {
                    Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
                .tint(context.accent)
                Button { watchOnYouTube() } label: {
                    Label("Open in YouTube", systemImage: "arrow.up.right.square").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
                .tint(context.accent)
            }
        }
        .padding(16)
        .background(theme.background.ignoresSafeArea())
        .presentationDetents([.large])
    }
}

/// Coach Mane's poster for the gym video: a big play button and the caption,
/// in the widget's colors. Ours, not a frame of the TikTok. The share card
/// draws the same poster.
private struct GymVideoPoster: View {
    let accent: Color
    var subtitle = "Coach Mane · FavCircles"

    var body: some View {
        ZStack {
            LinearGradient(colors: [.black, accent], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 16) {
                ZStack {
                    Circle().fill(.white.opacity(0.18)).frame(width: 120, height: 120)
                    Image(systemName: "play.fill")
                        .font(.system(size: 50, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: 4)
                }
                Text("Go to the gym")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(32)
        }
    }
}

/// The picture a shared video link shows in Messages: a play button and the
/// caption, in Coach Mane's colors. Ours, not a frame of the TikTok.
private struct GymVideoShareCard: View {
    let accent: Color

    var body: some View {
        GymVideoPoster(accent: accent).frame(width: 400, height: 400)
    }

    @MainActor
    static func jpeg(accent: Color) -> Data? {
        #if os(iOS)
        let renderer = ImageRenderer(content: GymVideoShareCard(accent: accent))
        renderer.scale = 3
        return renderer.uiImage?.jpegData(compressionQuality: 0.9)
        #else
        return nil
        #endif
    }
}

#if os(iOS)
/// YouTube's own IFrame player for one clip (the only way YouTube's terms
/// allow; nothing passes through our servers). The page loads with a real
/// origin and sends a referrer: YouTube refuses an embed without them
/// (errors 152/153), the same as the Reels player.
private struct GymYouTubePlayer: UIViewRepresentable {
    let videoId: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .black
        view.scrollView.isScrollEnabled = false
        view.loadHTMLString(Self.html(videoId), baseURL: URL(string: "https://favcircles.com"))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func html(_ id: String) -> String {
        let safe = id.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
        <style>html,body{margin:0;height:100%;background:#000;overflow:hidden}iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style>
        </head><body>
        <iframe src="https://www.youtube.com/embed/\(safe)?playsinline=1&autoplay=1&rel=0&modestbranding=1&origin=https%3A%2F%2Ffavcircles.com"
          allow="autoplay; encrypted-media; picture-in-picture" referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe>
        </body></html>
        """
    }
}
#endif
