import DockMagicKit
import SwiftUI

struct ElementShelf: DockWidget {
    let id = "element-shelf"
    let name = "Element Shelf"
    let symbol = "atom"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:720,height:664)
        return PopupSizing(preferred:size, min:size, max:size)
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Long name", "Symbol quiz", "Position quiz", "Answer", "Results"] }
    // The collection is compiled in. Even a cold start has a specimen.
    func specimen(_ state: PreviewState?, _ example: String?) -> Element {
        if state == .empty { return Element.all[117] }
        if state == .loading { return Element.all[34] }
        return Element.all[example == "Long name" ? 103 : 78]
    }
    func tile(_ c: TileContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            ShelfTile(c:c, e: c.isPreview ? specimen(c.previewState,c.previewExample) : Element.daily(clock.date))
        }
    }
    func popup(_ c: PopupContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            ShelfPopup(c:c, daily: c.isPreview ? specimen(c.previewState,c.previewExample) : Element.daily(clock.date))
        }
    }
}

struct ShelfTile: View {
    let c: TileContext
    let e: Element

    var body: some View {
        let w = c.size.width, h = c.size.height
        let accent = c.isPopupOpen ? Color.brass : e.tint
        let radius = min(w,h) * 0.21
        let art = w >= 64 && h >= 34
        let vertical = h >= 34 && w >= 33
        let side = min(h * 0.84, w * 0.48)
        let available = w - (art ? side + 2 : 0) - 9
        let point = min(h * 0.48,available * 0.62)
        ZStack {
            RoundedRectangle(cornerRadius:radius)
                .fill(LinearGradient(colors:[Color(rgb:0x352536),.velvet,Color(rgb:0x201927)], startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius:radius).fill(accent.opacity(c.isPressed ? 0.36 : c.isHovered ? 0.22 : c.isPopupOpen ? 0.13 : 0.04)))
                .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPressed ? .white : c.isHovered ? e.tint : c.isPopupOpen ? .brass : .brass.opacity(0.56),lineWidth:c.isPopupOpen || c.isHovered ? 1.8 : 0.9))
            HStack(spacing:2) {
                if art {
                    DMAnimation(c,fps:6) { time in
                        Cloche(element:e,time:time)
                    }.frame(width:side,height:side)
                }
                if vertical {
                    VStack(spacing:0) {
                        Text(String(e.id)).font(.system(size:max(10,min(15,h*0.2)),weight:.semibold)).monospacedDigit().foregroundStyle(Color.brass)
                        Text(e.symbol).font(.system(size:max(13,point),weight:.bold,design:.serif))
                            .minimumScaleFactor(0.87)
                    }.frame(width:available)
                } else if w >= 34 && w < 47 {
                    HStack(spacing:1) {
                        Text(String(e.id)).font(.system(size:10,weight:.medium).width(.compressed)).foregroundStyle(Color.brass)
                        Text(e.symbol).font(.system(size:e.id > 99 ? 11 : 12,weight:.bold).width(e.id > 99 ? .compressed : .condensed))
                    }.fixedSize()
                } else {
                    if w >= 47 {
                        Text(String(e.id)).font(.system(size:10,weight:.semibold).width(.condensed)).foregroundStyle(Color.brass)
                    }
                    Text(e.symbol).font(.system(size:min(w < 54 ? 14 : 17,h*0.57),weight:.bold,design:.serif)).minimumScaleFactor(0.93)
                }
            }.foregroundStyle(Color.ivory).padding(.horizontal,4)
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("Element of the day, \(e.name), \(e.symbol), atomic number \(e.id)")
    }
}
