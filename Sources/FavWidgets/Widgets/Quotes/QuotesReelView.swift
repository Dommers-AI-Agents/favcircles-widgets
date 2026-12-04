import SwiftUI
import FavWidgetsCore

/// The quote reel: one line per screen, swiped vertically, opening on
/// whichever quote you tapped in the notification and continuing into the
/// ones most like it.
///
/// Vertical paging on iOS 16 has no first-class API — `scrollTargetBehavior`
/// is 17+. The standard answer, used here, is a horizontal paging `TabView`
/// turned on its side: the container is rotated -90°, each page rotated back.
/// It is a trick, but it is the trick, and it behaves correctly with
/// VoiceOver and the page indicator hidden.
struct QuotesReelView: View {
    let context: WidgetContext
    /// The quote to open on — from the tapped push, or the card.
    let startId: String?
    let onClose: () -> Void

    @State private var quotes: [QuoteReelItem]
    @State private var selection: Int
    @State private var isLoading: Bool
    @State private var loadError: String?
    @State private var categories: [String: String]

    /// `preview` is the tapped push's own quote. With it, or with the last
    /// feed this device loaded, the reel opens on the quote at once and the
    /// fresh feed fills in behind it.
    init(context: WidgetContext, startId: String?, preview: QuoteReelItem? = nil, onClose: @escaping () -> Void) {
        self.context = context
        self.startId = startId ?? preview?.id
        self.onClose = onClose
        let cache = QuoteReelCacheStore.load()
        let seeded = QuoteReelSeed.initial(startId: startId, preview: preview, cached: cache?.quotes ?? [])
        _quotes = State(initialValue: seeded)
        _selection = State(initialValue: QuoteReelSeed.selection(in: seeded, keeping: nil, fallback: startId ?? preview?.id))
        _isLoading = State(initialValue: seeded.isEmpty)
        _categories = State(initialValue: Dictionary((cache?.categories ?? []).map { ($0.id, $0.label) }, uniquingKeysWith: { a, _ in a }))
    }

    var body: some View {
        ZStack {
            context.theme.background.ignoresSafeArea()
            if isLoading {
                ProgressView().tint(context.accent)
            } else if let loadError {
                failure(loadError)
            } else if quotes.isEmpty {
                Text("No quotes yet.")
                    .font(.system(size: 15))
                    .foregroundStyle(context.theme.secondaryLabel)
            } else {
                reel
            }
            closeButton
        }
        .task { await load() }
    }

    // MARK: - The reel

    #if os(iOS)
    private var reel: some View {
        GeometryReader { geo in
            TabView(selection: $selection) {
                ForEach(Array(quotes.enumerated()), id: \.element.id) { index, quote in
                    page(quote)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .rotationEffect(.degrees(90))
                        .tag(index)
                }
            }
            .frame(width: geo.size.height, height: geo.size.width)
            .tabViewStyle(.page(indexDisplayMode: .never))
            .rotationEffect(.degrees(-90))
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .ignoresSafeArea(edges: .bottom)
        .onChange(of: selection) { index in
            guard let quote = quotes[safe: index] else { return }
            context.track("quote_reel_viewed", ["quote_id": quote.id])
        }
    }
    #else
    // Nothing reads quotes on a Mac; this only has to compile so the package
    // keeps building for the platform FavWidgetsCore is tested on.
    private var reel: some View {
        ScrollView { VStack(spacing: 24) { ForEach(quotes) { page($0) } } }
    }
    #endif

    private func page(_ quote: QuoteReelItem) -> some View {
        let theme = context.theme
        return VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            Text(quote.text)
                // Long quotes shrink rather than truncate — a clipped quote is
                // worse than a small one.
                .font(.system(size: 30, weight: .semibold, design: .serif))
                .foregroundStyle(theme.label)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
            if let attribution = quote.attribution {
                Text(attribution)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(context.accent)
                    .padding(.top, 16)
            }
            if let note = quote.context, !note.isEmpty {
                Text(note)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 18)
            }
            if !quote.categories.isEmpty {
                HStack(spacing: 6) {
                    ForEach(quote.categories, id: \.self) { id in
                        Text(categories[id] ?? id.capitalized)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(context.accent)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Capsule().fill(context.accent.opacity(0.15)))
                    }
                }
                .padding(.top, 18)
            }
            Spacer(minLength: 0)
            HStack(spacing: 18) {
                Button { share(quote) } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(context.accent)
                }
                .buttonStyle(.plain)
                Spacer()
                if quotes.count > 1 {
                    Text("Swipe for more")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.secondaryLabel)
                }
            }
            .padding(.bottom, 28)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var closeButton: some View {
        VStack {
            HStack {
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(context.theme.secondaryLabel)
                        .padding(10)
                        .background(Circle().fill(context.theme.secondaryBackground))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: 12) {
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(context.theme.secondaryLabel)
                .multilineTextAlignment(.center)
            Button("Try again") { Task { await load() } }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(context.accent)
        }
        .padding(28)
    }

    // MARK: - Data

    private func load() async {
        // Already showing the seeded quote: refresh quietly behind it
        let seeded = !quotes.isEmpty
        if !seeded { isLoading = true }
        if seeded, let first = quotes[safe: selection] {
            context.track("quote_reel_opened", ["quote_id": first.id])
        }
        loadError = nil
        do {
            let response = try await QuotesAPI.feed(context: context, start: startId)
            // Stay on the page the person is reading, found by id
            let showing = seeded ? quotes[safe: selection]?.id : nil
            quotes = response.quotes
            categories = Dictionary(response.categories.map { ($0.id, $0.label) }, uniquingKeysWith: { a, _ in a })
            selection = QuoteReelSeed.selection(in: quotes, keeping: showing, fallback: startId)
            QuoteReelCacheStore.save(QuoteReelCache(quotes: response.quotes, categories: response.categories))
            if !seeded, let first = quotes[safe: selection] {
                context.track("quote_reel_opened", ["quote_id": first.id])
            }
        } catch {
            // A seeded reel keeps what it shows; only an empty one says so
            if !seeded { loadError = "Couldn't load quotes. Check your connection." }
        }
        isLoading = false
    }

    /// A tappable link card rather than plain text; see `QuoteShareLink`.
    private func share(_ quote: QuoteReelItem) {
        context.track("quote_shared", ["quote_id": quote.id])
        context.host.share(QuoteShareLink.items(for: quote))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension View {
    /// Full screen on iOS, a sheet on macOS — `fullScreenCover` doesn't exist
    /// there. The reel wants the whole screen: one quote, nothing else.
    @ViewBuilder
    internal func quoteReelCover<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}

/// The quote reel on its own, for a shared quote link: the host shows it
/// straight over whatever is on screen, instead of switching to the Widgets
/// tab and opening the Quotes page first, which flashed by on the way
/// (Wes, 2026-10-18). `context` is the Quotes widget's context.
public enum QuoteReelScreen {
    public static func view(context: WidgetContext, startId: String?, onClose: @escaping () -> Void) -> AnyView {
        AnyView(QuotesReelView(context: context, startId: startId, onClose: onClose))
    }

    /// From a tapped quote push: `text` and `author` are the push's own, so
    /// the quote shows before the feed request comes back.
    public static func view(context: WidgetContext, startId: String, text: String?, author: String?,
                            onClose: @escaping () -> Void) -> AnyView {
        let preview = text.flatMap { $0.isEmpty ? nil : QuoteReelItem(id: startId, text: $0, author: author) }
        return AnyView(QuotesReelView(context: context, startId: startId, preview: preview, onClose: onClose))
    }
}

/// The last quote feed, on this device. Quotes are the same for everyone,
/// so one copy serves every account.
enum QuoteReelCacheStore {
    private static let key = "favwidgets.quotes.reelCache.v1"

    static func load(_ defaults: UserDefaults = .standard) -> QuoteReelCache? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(QuoteReelCache.self, from: data)
    }

    static func save(_ cache: QuoteReelCache, _ defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(cache) else { return }
        defaults.set(data, forKey: key)
    }
}
