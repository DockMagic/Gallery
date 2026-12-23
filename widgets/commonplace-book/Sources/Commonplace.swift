import DockMagicKit
import SwiftUI

struct Commonplace: DockWidget {
    let id = "commonplace"
    let name = "Commonplace"
    let symbol = "book"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Writing","Index","Long passage","Lift","Settle"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:688,height:414)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { CommonplaceTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Reader(c:c) }
}
func face(_ state: PreviewState?) -> String {
    switch state {
    case .failed: return "Retry"
    case .loading: return "Opening"
    case .empty: return "Add"
    default: return ""
    }
}
struct CommonplaceTile: View {
    let c: TileContext
    @ObservedObject var model = Shelf.shared
    var body: some View {
        let s = c.size, bottom = c.edge == .bottom
        let full = c.tier == .full
        let status = c.isPreview ? face(c.previewState) : (model.issue.isEmpty ? model.state : "Retry")
        let phase = Passage.phase(c.previewExample)
        let p = c.isPreview ? (status.isEmpty ? (phase == nil ? Passage.sample : Passage.next) : nil) : model.book.current
        TurningBook(passage:p,phase:phase) { item,printed in
            tilePage(item,status,s,bottom,full,printed)
        }
        .brightness(c.isHovered ? 0.07 : 0)
        .overlay { if c.isPopupOpen { RoundedRectangle(cornerRadius:5).strokeBorder(gold,lineWidth:2) } }
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .tileValue(status.isEmpty ? String((p?.quote ?? "Add quote").prefix(80)) : status)
        .onAppear { if !c.isPreview { model.load() } }
    }
    func tilePage(_ p:Passage?,_ status:String,_ s:CGSize,_ bottom:Bool,_ full:Bool,_ printed:Bool) -> some View {
        let parts = (p?.quote ?? "Add quote").split(maxSplits:4,whereSeparator:{$0.isWhitespace})
        let words = parts.prefix(4).map { String($0.prefix(80)) }.joined(separator:" ")
        let label = status == "Add" ? "Add quote" : (status.isEmpty ? words : status)
        let font: CGFloat = min(20,s.height*0.27)
        return ZStack {
            if !full { Pocket(text:p?.quote ?? label,size:s) }
            else if bottom {
                Spread(bookmark:!printed)
                VStack(spacing:1) {
                    if p != nil { Text("TODAY").tracking(1).font(.system(size:10,weight:.bold)).foregroundStyle(wine) }
                    Text(label).font(.custom("Georgia-Bold",size:p == nil ? min(font,12) : font)).lineLimit(2).minimumScaleFactor(10/font)
                }.foregroundStyle(ink).frame(width:s.width*0.39).offset(x:-s.width*0.224)
                Leaves().frame(width:s.height*0.59,height:s.height*0.59).offset(x:s.width*0.23)
            } else {
                RoundedRectangle(cornerRadius:5).fill(wine)
                VStack(spacing:0) {
                    ZStack {
                        Spread(bookmark:!printed)
                        Leaves().frame(width:s.height*0.37,height:s.height*0.37).offset(x:s.height*0.19)
                        Text("“").font(.custom("Georgia-Bold",size:s.height*0.4)).foregroundStyle(wine).offset(x:-s.height*0.19,y:s.height*0.08)
                    }.frame(width:min(s.width,s.height*0.91),height:s.height*0.49)
                    Text(label).font(.custom("Georgia-Bold",size:p == nil ? 11 : font)).foregroundStyle(cream).lineLimit(2).minimumScaleFactor(10/font).padding(.horizontal,3).padding(.bottom,3)
                }
            }
        }.frame(width:s.width,height:s.height).multilineTextAlignment(.center)
    }
}
struct Pocket:View {
    let text:String
    let size:CGSize
    var body: some View {
        let tiny = size.width < 55
        let words = text.split(maxSplits:2,whereSeparator:{$0.isWhitespace})
        let first = String(words.first?.prefix(40) ?? "")
        let last = words.count > 1 ? String(words[1].prefix(40)) + (words.count > 2 ? "…" : "") : ""
        let font = min(tiny ? 12 : 15,max(10,size.height*0.39))
        ZStack {
            RoundedRectangle(cornerRadius:4).fill(wine)
            RoundedRectangle(cornerRadius:2).fill(cream).padding(tiny ? 1 : 2)
            VStack(spacing:0) {
                ForEach([first,last].indices,id:\.self) { i in
                    if i == 0 || !last.isEmpty {
                        Text(i == 0 ? first : last).font(.custom(tiny ? "HelveticaNeue-CondensedBold" : "Georgia-Bold",size:font))
                            .foregroundStyle(i == 0 ? wine : ink).lineLimit(1).minimumScaleFactor(10/font)
                            .frame(width:size.width < 40 ? 39 : size.width-(tiny ? 4 : 8),height:font*1.02)
                            .scaleEffect(x:size.width < 40 ? 0.76 : 1,y:1)
                    }
                }
            }.frame(width:size.width)
        }
    }
}
