import SwiftUI
import DockMagicKit

struct DerDieDas: DockWidget {
    let id = "der-die-das"
    let name = "Der Die Das"
    let symbol = "shippingbox"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool {true}
    var popupSizing:PopupSizing {
        let s = CGSize(width:480,height:460)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] {["Miss","Scores","My nouns"]}
    func model(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Market {
        guard preview else {return .shared}
        switch state {
        case .empty: return Market(example:"Add")
        case .loading: return Market(example:"Loading")
        case .failed: return Market(example:"Read error")
        default: return Market(example:example ?? "")
        }
    }
    func tile(_ c:TileContext) -> some View { Stall(c:c,m:model(c.isPreview,c.previewState,c.previewExample)) }
    func popup(_ c:PopupContext) -> some View { Shop(m:model(c.isPreview,c.previewState,c.previewExample)) }
}

struct Stall: View {
    let c:TileContext
    @ObservedObject var m:Market
    var body:some View {
        let s = c.size
        let title = m.missedSave ? "Unsaved" : ["Loading","Read error","Add"].contains(m.state) ? m.state : m.deck.current?.word ?? "Add"
        Crates(size:CGSize(width:s.width-4,height:s.height-4),tag:title,target:m.choice,flying:m.travel,highlight:m.busy ? m.deck.current?.gender ?? -1:-1)
            .padding(2)
            .background(Color(rgb:c.isPressed ? 0x462917:c.isHovered ? 0x35746b:0x163e39),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPopupOpen ? gold:.clear,lineWidth:2))
            .tileValue(title)
    }
}
