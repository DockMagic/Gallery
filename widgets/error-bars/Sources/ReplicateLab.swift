import SwiftUI
import DockMagicKit

struct ReplicateLab: DockWidget {
    let id = "replicate-lab"
    let name = "Replicate Lab"
    let symbol = "chart.dots.scatter"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 660, height: 640)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["SEM", "95% CI", "Large range", "Small values"] }
    func tile(_ c: TileContext) -> some View { LabTile(c: c) }
    func popup(_ c: PopupContext) -> some View { LabPopup(c: c) }
}
