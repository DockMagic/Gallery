import DockMagicKit
import SwiftUI

struct RateLock: DockWidget {
    let id = "rate-lock"
    let name = "Rate Lock"
    let symbol = "banknote"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 3600 }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 552, height: 576)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Paid", "Offline", "Pending rate", "Before publication", "Payment", "Large loss", "New invoice", "Calendar"] }
    func tile(_ c: TileContext) -> some View { DraftTile(c:c) }
    func popup(_ c: PopupContext) -> some View { DraftPopup(c:c) }
}
