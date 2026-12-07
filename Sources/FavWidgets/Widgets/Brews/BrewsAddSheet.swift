import SwiftUI
import PhotosUI
import FavWidgetsCore

/// Rate a beer: find it (scan the barcode, snap the label, or type it), then
/// rate it. Barcode → our catalog → Open Food Facts on the server; the paid
/// label read only when the person asks for it after that missed.
struct BrewsAddSheet: View {
    let context: WidgetContext
    @ObservedObject var state: WidgetStateController<BrewsSettings>
    let journal: BrewsJournal
    /// Rate this beer straight away (from a beer page or a friend's rating).
    var prefill: BrewBeer?
    /// Edit an existing entry.
    var editing: BrewEntry?

    private enum Phase { case find, rate(BrewBeer) }

    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .find
    @State private var busy: String?
    @State private var message: String?
    // Finding
    @State private var name = ""
    @State private var brewery = ""
    @State private var style = ""
    @State private var abvText = ""
    @State private var upc: String?
    @State private var suggestions: [BrewBeer] = []
    @State private var showScanner = false
    @State private var showCamera = false
    @State private var cameraPhoto: PostcardPlatformImage?
    @State private var picked: PhotosPickerItem?
    // Rating
    @State private var overall: Double = 4
    @State private var detailed = false
    @State private var look: Double = 4
    @State private var aroma: Double = 4
    @State private var taste: Double = 4
    @State private var feel: Double = 4
    @State private var notes = ""
    @State private var place: WidgetPlaceRef?
    @State private var audience: BrewAudience = .followers
    @State private var pickingPlace = false

    private var theme: WidgetTheme { context.theme }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch phase {
                    case .find: findView
                    case .rate(let beer): rateView(beer)
                    }
                    if let message {
                        Text(message).font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
                    }
                }
                .padding(16)
            }
            .background(theme.background.ignoresSafeArea())
            .widgetInlineNavigationTitle(editing == nil ? "Rate a beer" : "Edit rating")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if case .rate(let beer) = phase {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save(beer) }.disabled(busy != nil)
                    }
                }
            }
        }
        .onAppear(perform: start)
        #if os(iOS)
        .fullScreenCover(isPresented: $showScanner) { scannerCover }
        .widgetCameraCover(isPresented: $showCamera) { PostcardCameraPicker(image: $cameraPhoto).ignoresSafeArea() }
        #endif
        .onChange(of: cameraPhoto) { photo in
            if let photo { readLabel(photo) }
            cameraPhoto = nil
        }
        .onChange(of: picked) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = PostcardPlatformImage(data: data) { readLabel(image) }
                picked = nil
            }
        }
        .sheet(isPresented: $pickingPlace) {
            BrewsPlacePicker(context: context) { place = $0 }
        }
    }

    private func start() {
        audience = state.model.lastAudience ?? .followers
        if let editing {
            overall = editing.aspects.overall
            if !editing.aspects.isQuick {
                detailed = true
                look = editing.aspects.look ?? 4
                aroma = editing.aspects.aroma ?? 4
                taste = editing.aspects.taste ?? 4
                feel = editing.aspects.feel ?? 4
            }
            notes = editing.notes ?? ""
            place = editing.place
            audience = editing.audience
            phase = .rate(BrewBeer(id: editing.beerId, name: editing.name, brewery: editing.brewery, style: editing.style, abv: editing.abv))
        } else if let prefill {
            phase = .rate(prefill)
        }
    }

    // MARK: - Find

    private var findView: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                if BeerBarcodeScanner.isAvailable {
                    bigButton("Scan barcode", "barcode.viewfinder") { showScanner = true }
                }
                #if os(iOS)
                if PostcardCameraPicker.isAvailable {
                    bigButton("Snap the label", "camera.fill") { showCamera = true }
                }
                #endif
            }
            PhotosPicker(selection: $picked, matching: .images) {
                Label("Use a photo of the label", systemImage: "photo.on.rectangle")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(context.accent)
            }
            if busy != nil {
                HStack(spacing: 8) { ProgressView(); Text(busy ?? "").foregroundStyle(theme.secondaryLabel) }
            }

            WidgetUI.header(upc == nil ? "Or type it" : "Tell us about this one", theme: theme)
            WidgetUI.textField("Beer name", text: $name, theme: theme, height: 44)
                .onChange(of: name) { _ in searchCatalog() }
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(suggestions.prefix(6)) { beer in
                        Button {
                            context.host.haptic(.selection)
                            phase = .rate(beer)
                        } label: {
                            HStack(spacing: 10) {
                                BrewGlass(style: beer.styleInfo, size: 32)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(beer.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.label)
                                    Text([beer.brewery, beer.styleInfo?.name ?? beer.style, BrewText.abv(beer.abv)].compactMap { $0 }.joined(separator: " · "))
                                        .font(.system(size: 13)).foregroundStyle(theme.secondaryLabel).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            WidgetUI.textField("Brewery", text: $brewery, theme: theme, height: 44)
            HStack(spacing: 10) {
                Menu {
                    ForEach(BeerFamily.allCases, id: \.self) { family in
                        Menu(family.label) {
                            ForEach(BeerStyleLibrary.styles(in: family)) { s in Button(s.name) { style = s.name } }
                        }
                    }
                } label: {
                    HStack {
                        Text(style.isEmpty ? "Style" : style).foregroundStyle(style.isEmpty ? theme.secondaryLabel : theme.label)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down").foregroundStyle(theme.secondaryLabel)
                    }
                    .font(.system(size: 15))
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
                }
                WidgetUI.textField("ABV %", text: $abvText, theme: theme, numeric: true, height: 44)
                    .frame(width: 96)
            }
            WidgetUI.primaryButton("Next", color: context.accent) { resolveTyped() }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || busy != nil)
                .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
        }
    }

    private func bigButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 26, weight: .semibold))
                Text(title).font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(context.accent)
            .frame(maxWidth: .infinity, minHeight: 90)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(context.accent.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .disabled(busy != nil)
    }

    #if os(iOS)
    private var scannerCover: some View {
        ZStack(alignment: .topLeading) {
            BeerBarcodeScanner { code in
                showScanner = false
                lookup(code)
            }
            .ignoresSafeArea()
            Button { showScanner = false } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: 32)).foregroundStyle(.white, .black.opacity(0.5))
            }
            .padding(20)
            .accessibilityLabel("Close")
            Text("Point at the barcode on the can or bottle")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .padding(10).background(Capsule().fill(.black.opacity(0.55)))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 40)
        }
    }
    #endif

    private func lookup(_ code: String) {
        busy = "Looking it up…"
        message = nil
        context.track("brews_scan_barcode")
        Task { @MainActor in
            defer { busy = nil }
            do {
                let found = try await BrewsAPI.upc(context: context, code: code)
                if let beer = found.beer {
                    context.host.haptic(.success)
                    phase = .rate(beer)
                } else {
                    upc = code
                    message = "We don't know this barcode yet. Snap the label or type it in, and the next person's scan will find it."
                }
            } catch {
                message = WidgetErrorText.message(for: error)
            }
        }
    }

    private func readLabel(_ image: PostcardPlatformImage) {
        guard let jpeg = Self.upload(image) else { return }
        busy = "Reading the label…"
        message = nil
        context.track("brews_scan_label")
        Task { @MainActor in
            defer { busy = nil }
            do {
                let draft = try await BrewsAPI.scanLabel(context: context, jpegBase64: jpeg)
                name = draft.name ?? name
                brewery = draft.brewery ?? brewery
                style = draft.style ?? style
                if let abv = draft.abv { abvText = BeerStyle.fmt(abv) }
                message = draft.unsure == true ? "Check these: the label was hard to read." : "Check it looks right, then tap Next."
            } catch {
                message = WidgetErrorText.message(for: error)
            }
        }
    }

    private func searchCatalog() {
        let query = name
        guard query.trimmingCharacters(in: .whitespaces).count >= 2 else { suggestions = []; return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard query == name else { return }   // still typing
            suggestions = (try? await BrewsAPI.search(context: context, query: query)) ?? []
        }
    }

    private func resolveTyped() {
        busy = "One moment…"
        Task { @MainActor in
            defer { busy = nil }
            do {
                let abv = Double(abvText.replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." })
                let beer = try await BrewsAPI.resolve(context: context, name: name, brewery: brewery, style: style, abv: abv, upc: upc)
                phase = .rate(beer)
            } catch {
                message = WidgetErrorText.message(for: error)
            }
        }
    }

    /// JPEG at about 1600 px, base64.
    private static func upload(_ image: PostcardPlatformImage) -> String? {
        #if os(iOS)
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 1600 / max(longest, 1))
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        return resized.jpegData(compressionQuality: 0.8)?.base64EncodedString()
        #else
        return nil
        #endif
    }

    // MARK: - Rate

    private var aspects: BeerAspects {
        detailed ? BeerAspects(look: look, aroma: aroma, taste: taste, feel: feel, overall: overall) : BeerAspects(overall: overall)
    }

    private func rateView(_ beer: BrewBeer) -> some View {
        let score = BeerScore.score(aspects)
        let band = BeerScore.band(score)
        return VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                BrewGlass(style: beer.styleInfo, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(beer.name).font(.system(size: 20, weight: .bold)).foregroundStyle(theme.label)
                    Text([beer.brewery, beer.styleInfo?.name ?? beer.style, BrewText.abv(beer.abv)].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 14)).foregroundStyle(theme.secondaryLabel)
                }
                Spacer(minLength: 0)
                if editing == nil && prefill == nil {
                    Button("Change") { phase = .find }.font(.system(size: 14, weight: .semibold)).foregroundStyle(context.accent)
                }
            }

            VStack(spacing: 4) {
                Text("\(score)").font(.system(size: 48, weight: .heavy, design: .rounded)).foregroundStyle(Color(hex: band.colorHex))
                Text("\(band.emoji) \(band.label)").font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.secondaryLabel)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)

            starRow("Overall", value: $overall, big: true)
            Toggle("Rate look, aroma, taste and feel", isOn: $detailed.animation())
                .font(.system(size: 15)).tint(context.accent)
            if detailed {
                starRow("Look", value: $look)
                starRow("Aroma", value: $aroma)
                starRow("Taste", value: $taste)
                starRow("Feel", value: $feel)
            }

            VStack(alignment: .leading, spacing: 6) {
                WidgetUI.header("Notes", theme: theme)
                TextField("What did you think?", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
                    .foregroundStyle(theme.label)
            }

            Button { pickingPlace = true } label: {
                HStack {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(context.accent)
                    Text(place?.name ?? "Where did you have it?").foregroundStyle(place == nil ? theme.secondaryLabel : theme.label)
                    Spacer()
                    if place != nil {
                        Button { place = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(theme.secondaryLabel) }
                            .buttonStyle(.plain).accessibilityLabel("Remove place")
                    }
                }
                .font(.system(size: 15))
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.secondaryBackground))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                WidgetUI.header("Who sees it", theme: theme)
                Picker("Who sees it", selection: $audience) {
                    ForEach(BrewAudience.allCases, id: \.self) { a in Label(a.label, systemImage: a.symbol).tag(a) }
                }
                .pickerStyle(.menu)
                .tint(context.accent)
                Text("Ratings show only inside Brew Journal, never on your home feed.")
                    .font(.system(size: 12)).foregroundStyle(theme.secondaryLabel)
            }

            WidgetUI.primaryButton(busy ?? "Save rating", color: context.accent) { save(beer) }
                .disabled(busy != nil)
            if let editing {
                Button(role: .destructive) {
                    context.host.haptic(.warning)
                    Task { @MainActor in
                        await journal.delete(editing, settings: state)
                        dismiss()
                    }
                } label: {
                    Text("Delete this rating").font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity)
                }
                .padding(.top, 4)
            }
        }
    }

    private func starRow(_ label: String, value: Binding<Double>, big: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(label).font(.system(size: big ? 16 : 15, weight: big ? .semibold : .regular)).foregroundStyle(theme.label)
                .frame(width: 70, alignment: .leading)
            HalfStars(value: value, size: big ? 30 : 24, color: context.accent) { context.host.haptic(.selection) }
            Spacer(minLength: 0)
        }
    }

    private func save(_ beer: BrewBeer) {
        let note = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = BrewEntry(
            id: editing?.id ?? UUID().uuidString,
            beerId: beer.id, name: beer.name, brewery: beer.brewery, style: beer.style, abv: beer.abv,
            aspects: aspects, notes: note.isEmpty ? nil : note, audience: audience, place: place,
            createdAt: editing?.createdAt ?? Date(), syncedAt: nil)
        busy = "Saving…"
        context.track(editing == nil ? "brews_rated" : "brews_rating_edited", ["detailed": detailed ? "1" : "0"])
        Task { @MainActor in
            await journal.save(entry, settings: state)
            context.host.haptic(.success)
            busy = nil
            dismiss()
        }
    }
}

/// Five stars in half steps; tap a star's left half for .5.
struct HalfStars: View {
    @Binding var value: Double
    var size: CGFloat = 26
    var color: Color
    var onChange: () -> Void = {}

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { i in
                let symbol = value >= Double(i) ? "star.fill" : (value >= Double(i) - 0.5 ? "star.leadinghalf.filled" : "star")
                Image(systemName: symbol)
                    .font(.system(size: size))
                    .foregroundStyle(color)
                    .overlay {
                        HStack(spacing: 0) {
                            Color.clear.contentShape(Rectangle()).onTapGesture { set(Double(i) - 0.5) }
                            Color.clear.contentShape(Rectangle()).onTapGesture { set(Double(i)) }
                        }
                    }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(BeerStyle.fmt(value)) of 5 stars")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: set(min(5, value + 0.5))
            case .decrement: set(max(1, value - 0.5))
            @unknown default: break
            }
        }
    }

    private func set(_ v: Double) {
        value = BeerScore.clampStep(v)
        onChange()
    }
}

/// Where the beer was had: beer spots you and your network saved nearby,
/// tap-list venues, or any place by name.
struct BrewsPlacePicker: View {
    let context: WidgetContext
    let onPick: (WidgetPlaceRef) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var nearby: [WidgetPlaceCandidate] = []
    @State private var results: [WidgetPlaceCandidate] = []
    @State private var query = ""
    @State private var here: WidgetCoordinate?

    var body: some View {
        WidgetSheet(title: "Where?", theme: context.theme) {
            List {
                Section {
                    TextField("Search any place", text: $query)
                        .autocorrectionDisabled()
                        .onSubmit(search)
                }
                if !results.isEmpty {
                    Section("Results") { ForEach(results) { row($0) } }
                }
                if !nearby.isEmpty {
                    Section("Beer spots near you") { ForEach(nearby) { row($0) } }
                }
            }
        }
        .task {
            here = await context.host.currentLocation()
            let saved = (try? await context.host.fetchPlaces(WidgetPlaceQuery(near: here, radiusMeters: 40_000))) ?? []
            nearby = BeerSpotRanker.rank(saved, near: here, limit: 20)
        }
        .onChange(of: query) { _ in search() }
    }

    private func row(_ place: WidgetPlaceCandidate) -> some View {
        Button {
            onPick(place.placeRef)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).foregroundStyle(context.theme.label)
                if let address = place.address { Text(address).font(.system(size: 13)).foregroundStyle(context.theme.secondaryLabel) }
            }
        }
    }

    private func search() {
        let text = query
        guard text.trimmingCharacters(in: .whitespaces).count >= 2 else { results = []; return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard text == query else { return }
            results = (try? await context.host.searchPlaces(text, near: here)) ?? []
        }
    }
}
