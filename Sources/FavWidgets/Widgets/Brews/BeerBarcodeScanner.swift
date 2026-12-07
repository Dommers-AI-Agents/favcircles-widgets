import SwiftUI
import FavWidgetsCore
#if canImport(VisionKit) && os(iOS)
import VisionKit

/// Reads the barcode on a can or bottle (UPC/EAN, 8–14 digits).
struct BeerBarcodeScanner: UIViewControllerRepresentable {
    let onFound: (String) -> Void

    static var isAvailable: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .itf14])],
                                                qualityLevel: .balanced, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (String) -> Void
        private var done = false
        init(onFound: @escaping (String) -> Void) { self.onFound = onFound }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            consider(addedItems)
        }
        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) { consider([item]) }

        private func consider(_ items: [RecognizedItem]) {
            guard !done else { return }
            for item in items {
                guard case .barcode(let code) = item, let raw = code.payloadStringValue else { continue }
                let digits = raw.filter(\.isNumber)
                guard (8...14).contains(digits.count) else { continue }
                done = true
                onFound(digits)
                return
            }
        }
    }
}
#else
struct BeerBarcodeScanner: View {
    let onFound: (String) -> Void
    static var isAvailable: Bool { false }
    var body: some View { EmptyView() }
}
#endif
