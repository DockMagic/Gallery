import DockMagicKit
import SwiftUI

struct FeeMagnifier: DockWidget {
    let id = "fee-magnifier"
    let name = "Fee Magnifier"
    let symbol = "magnifyingglass"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 86400 }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Check direction", "Offline", "Refreshing", "Cached", "Large amount", "Small rate"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 704, height: 624)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { RateTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Desk(c: c) }
}
