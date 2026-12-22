import DockMagicKit
import SwiftUI

struct FeltDiceTray: DockWidget {
    let id = "felt-dice-tray"
    let name = "Felt Dice Tray"
    let symbol = "dice.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:556,height:538)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Sets","History","Full tray","Clear tray","Mixed dice"] }
    func tile(_ c: TileContext) -> some View { RollTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TrayPopup(c:c) }
}

struct RollTile: View {
    let c: TileContext
    @ObservedObject private var store = TrayStore.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let short = min(w,h)
        let full = h >= 52 && w >= 68
        let glyph = c.tier == .glyph
        let loading = c.isPreview ? c.previewState == .loading : (!store.ready && !store.failed)
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let previous = store.playback == nil ? store.game.last : store.game.history.dropFirst().first?.total
        let sample = c.previewExample == "Full tray" ? 300 : c.previewExample == "Mixed dice" ? 60 : 41
        let value = c.isPreview ? (c.previewState == .empty || loading || failed ? nil : sample) : previous
        let word = failed ? "Retry" : loading ? "Loading" : "Roll"
        let label = value.map(String.init) ?? word
        let room = w - max(12,short*0.27)
        let showCaption = full && value != nil
        let required = max(showCaption ? max(11,h*0.16)*2.55 : 0,Double(label.count)*0.62*min(h*0.39,26))
        let icon = !glyph && room-required >= short*0.56 && w >= 60 && (full || label.count <= 2)
        let maxWidth = room - (icon ? short*0.56 : 0)
        let font = min(h * (full ? 0.40 : 0.52),maxWidth / (Double(label.count)*0.64))
        let rim = max(2,short*0.088)
        let border = RoundedRectangle(cornerRadius:short*0.24)
        ZStack {
            border.fill(LinearGradient(colors:[Color(ink:0xa24649),Color.wine,Color(ink:0x752439)],startPoint:.topLeading,endPoint:.bottomTrailing))
            border.strokeBorder(Color.brass.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.9 : 0.45),lineWidth:c.isPopupOpen ? 2.5 : 1)
            RoundedRectangle(cornerRadius:short*0.165)
                .fill(LinearGradient(colors:[Color(ink:0x0b3227),Color(ink:c.isHovered ? 0x328761 : 0x18573f)],startPoint:.top,endPoint:.bottom))
                .overlay(RoundedRectangle(cornerRadius:short*0.165).strokeBorder(.black.opacity(0.68),lineWidth:1))
                .padding(rim)
            if value == nil && (glyph || font < 11) {
                if failed || loading {
                    Image(systemName:failed ? "exclamationmark.triangle.fill" : "hourglass").font(.system(size:short*0.47)).foregroundStyle(Color.brass)
                } else { Gem(sides:20).frame(width:short*0.73,height:short*0.73) }
            } else {
                HStack(spacing:short*0.06) {
                    if icon { Gem(sides:20).frame(width:short*0.50,height:short*0.50) }
                    VStack(spacing:0) {
                        if showCaption {
                            Text("Total").font(.system(size:max(11,h*0.16),weight:.semibold)).foregroundStyle(Color.brass)
                        }
                        Text(label).font(.system(size:max(glyph || value == nil ? 11 : 13,font),weight:.bold,design:.rounded)).monospacedDigit()
                            .foregroundStyle(Color.cream).fixedSize()
                    }
                }
            }
        }
        .frame(width:w-2,height:h-2)
        .brightness(c.isPressed ? -0.15 : c.isPopupOpen ? 0.06 : 0)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .tileValue(value.map { "Last total \($0)" } ?? word)
    }
}
