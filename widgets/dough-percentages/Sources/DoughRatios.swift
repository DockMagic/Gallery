import DockMagicKit
import SwiftUI

struct DoughRatios: DockWidget {
    let id = "dough-ratios"
    let name = "Dough Ratios"
    let symbol = "scalemass"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Compare","Formulas","Finished","Draft row","Incomplete","Wet dough"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:484,height:600)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Page(c:c) }
}
extension Book {
    func display(_ preview:Bool,_ status:PreviewState?,_ example:String?) -> (Ledger,String) {
        if !preview { return (data,state) }
        if status == .loading { return (Ledger(),"Opening") }
        if status == .failed { return (Ledger(),"Read error") }
        if status == .empty { return (Ledger(),"") }
        var b = Ledger.demo
        if example == "Finished" { b.current = nil }
        if var r = b.active {
            if example == "Draft row" { r.extras = [Extra()] }
            if example == "Incomplete" { r.weight = ""; r.count = "" }
            if example == "Wet dough" { r.water = "150"; r.name = "Very wet country loaf" }
            b.put(r)
        }
        return (b,"")
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let (b,status) = book.display(c.isPreview,c.previewState,c.previewExample)
        TileBody(c:c,r:b.active,status:status,invitation:b.invitation)
    }
}
struct TileBody:View {
    let c:TileContext, r:Recipe?, status:String, invitation:String
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let m = r?.mix
        let title = r?.title ?? "Dough"
        let message = !status.isEmpty ? status : r == nil ? invitation:"Edit mix"
        let h = c.size.height, w = c.size.width
        let side = c.edge != .bottom
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let size:CGFloat = m == nil ? (full ? 14:10):max(12,min(h*0.35,w*0.25))
        let reading = ScaleReading(r)
        let art = Balance(reading:reading)
        let compactMessage = status == "Opening" ? "Wait":status.isEmpty ? (r == nil ? (invitation == "Pick loaf" ? "Pick":"Add"):"Edit"):"Error"
        let invite = status.isEmpty && r == nil
        let smallLabel = invite ? "loaf":compactMessage
        let value = Text(m?.label ?? (side && !full ? smallLabel:message)).font(.system(size:size,weight:.bold,design:.serif)).foregroundStyle(gold).minimumScaleFactor(0.62)
        let name = Text(title).font(.system(size:full && !side ? 13:10,weight:.semibold)).truncationMode(.tail).minimumScaleFactor(0.9)
        let flour = Text(m.map{number($0.flour)+" g flour"} ?? "Dough Ratios").font(.system(size:side ? 10:12,weight:.medium)).minimumScaleFactor(0.8)
        let contents = Group {
            if side && tiny {
                VStack(spacing:0) {
                    HStack(spacing:1){
                        MiniJug(level:reading.jug).frame(width:10,height:10)
                        Text(invite ? compactMessage:"Mix").font(.system(size:10,weight:.medium)).minimumScaleFactor(0.82)
                    }.frame(height:10)
                    Text(m?.label ?? smallLabel)
                        .font(.system(size:11,weight:.bold,design:.rounded)).foregroundStyle(gold).minimumScaleFactor(0.7).frame(height:12)
                }
            } else if side {
                VStack(spacing:0) {
                    if full { HStack(spacing:1){ art.frame(width:w*0.45,height:h*0.37); name } }
                    else if invite { Text(compactMessage).font(.system(size:10,weight:.semibold)) }
                    else { name }
                    HStack(spacing:1) {
                        if !full {
                            if w < 60 {
                                MiniJug(level:reading.jug).scaleEffect(1.25).frame(width:12,height:13)
                            } else { art.frame(width:w*0.34,height:h*0.48) }
                        }
                        value
                    }
                    if full { flour }
                    
                }
            } else {
                HStack(spacing:3) {
                    art.frame(width:min(w*(tiny ? 0.40:0.48),h*1.5),height:h-4)
                    VStack(spacing:0) {
                        name
                        value
                        if full && h >= 82 && m != nil {
                            Text("True hydration").font(.system(size:12,weight:.medium)).foregroundStyle(gold)
                            Spacer().frame(height:4)
                        }
                        if full { flour }
                    }.frame(maxWidth:.infinity)
                }
            }
        }
        let speech = m.map { "\($0.label) true hydration, \(number($0.flour)) grams total flour" } ?? message
        let border = RoundedRectangle(cornerRadius:7).strokeBorder(c.isHovered || c.isPopupOpen ? gold:gold.opacity(0.45),lineWidth:c.isPopupOpen ? 2:1)
        let face = contents.lineLimit(1).foregroundStyle(paper).padding(.horizontal,side ? (tiny ? 1:3):4)
        .frame(width:w,height:h).background(Linen())
        .overlay(border)
        .clipShape(RoundedRectangle(cornerRadius:7))
        return face.scaleEffect(c.isPressed ? 0.92:1).animation(reduce ? nil:.easeOut(duration:0.14),value:c.isPressed)
        .tileValue(title+" "+speech)
    }
}
