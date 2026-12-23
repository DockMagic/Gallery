import DockMagicKit
import SwiftUI

let pine = Color(red:0.07,green:0.19,blue:0.16)
let leaf = Color(red:0.78,green:0.94,blue:0.65)
let fog = Color(red:0.77,green:0.85,blue:0.79)
let honey = Color(red:1,green:0.80,blue:0.49)

struct SproutTest: DockWidget {
    let id = "sprout-test"
    let name = "Sprout Test"
    let symbol = "leaf"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Waiting","Results","Several ready"]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:420,height:610)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View {Face(c:c)}
    func popup(_ c:PopupContext) -> some View {Panel(c:c)}
}
func sampleBook(_ state:PreviewState?,_ example:String?) -> Journal {
    if state == .empty || state == .loading || state == .failed {return Journal()}
    var j = Journal.example(example == "Results")
    if example == "Waiting" {j.trials.removeAll{$0.left(Date()) == 0}}
    if example == "Several ready" { j.trials.append(Trial(name:"Dill",tested:8,due:Date())) }
    return j
}
struct Face:View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    var body:some View {
        let j = c.isPreview ? sampleBook(c.previewState,c.previewExample) : book.journal
        let active = j.active
        let next = active.first
        let featured = next ?? j.latest
        let ready = j.readyCount(book.today)
        let failed = c.isPreview ? c.previewState == .failed : book.failed || book.unsaved
        let loading = c.isPreview ? c.previewState == .loading : !book.loaded
        let side = c.edge != .bottom
        let h = c.size.height
        let full = c.tier == .full
        let tiny = side && h < 38
        let value = failed ? "Retry" : loading ? "Loading" : ready > 1 ? "\(ready) ready" : next?.status(book.today) ?? (j.trials.isEmpty ? "Start" : "Done")
        let packet = featured?.name ?? "Sprout Test"
        let short = packet.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? packet
        let label = full ? packet : String(short.prefix(8))
        let days = next?.left(book.today) ?? 0
        let split = side && h < 45 && (days > 0 || ready > 1) && !failed && !loading
        let wrap = full && label.count > 16
        let photo = Sill(trial:featured,roots:c.isPreview ? 1 : book.growth).frame(height:side ? h*(tiny ? 0.40 : full ? (wrap ? 0.30 : 0.39) : 0.44) : min(h*0.80,c.size.width*(value.count > 6 ? 0.19 : 0.28))).fixedSize()
        let main = Text(tiny && loading && !failed ? "Wait" : value)
            .font(.system(size:failed || loading ? (full ? 13 : 10) : max(11,min(36,h*(side ? (wrap ? 0.26 : 0.31) : (wrap ? 0.38 : 0.43)))),weight:.bold,design:.rounded))
            .foregroundStyle(next?.left(book.today) == 0 ? honey : leaf)
            .minimumScaleFactor(0.62)
        let title = Text(label).font(.system(size:side ? max(10,h*0.14) : max(10,min(15,h*0.18)),weight:.semibold).width(.condensed)).lineLimit(wrap ? 2 : 1).multilineTextAlignment(side ? .center : .leading).foregroundStyle(fog)
        Group {
            if split {
                VStack(spacing:0) {
                    Text(String(ready > 1 ? ready : days)).font(.system(size:max(11,h*0.46),weight:.bold,design:.rounded)).foregroundStyle(leaf).minimumScaleFactor(0.73)
                    HStack(spacing:1) {
                        Sill(trial:featured).frame(width:max(9,min(21,c.size.width-26)))
                        Text(ready > 1 ? "ready" : days == 1 ? "day" : "days").font(.system(size:10,weight:.medium).width(.condensed)).foregroundStyle(fog)
                    }
                }
            } else if side {
                VStack(spacing:0) {
                    photo
                    if full {title}
                    main
                }
            } else {
                HStack(spacing:h*0.10) {
                    photo
                    VStack(alignment:.leading,spacing:0) {
                        if full || c.tier == .compact {title}
                        main
                    }
                }
            }
        }.lineLimit(1).padding(.horizontal,side && h < 38 ? 1 : 4)
        .frame(width:c.size.width,height:h)
        .background(c.isPressed ? Color.black : c.isPopupOpen ? Color(red:0.20,green:0.34,blue:0.21) : c.isHovered ? pine.opacity(0.82) : pine)
        .clipShape(RoundedRectangle(cornerRadius:h*0.19))
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(c.isPopupOpen ? leaf : .white.opacity(c.isHovered ? 0.8 : 0.14),lineWidth:1))
        .tileValue(packet+", "+value)
        .task {if !c.isPreview {await book.load()}}
    }
}
