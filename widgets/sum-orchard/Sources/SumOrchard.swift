import SwiftUI
import DockMagicKit
import Combine

struct SumOrchard: DockWidget {
    let id = "sum-orchard"
    let name = "Sum Orchard"
    let symbol = "basket.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 428, height: 464)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Complete"] }
    func tile(_ c: TileContext) -> some View { LabelTile(c: c) }
    func popup(_ c: PopupContext) -> some View { OrchardPopup(c: c) }
}

let ink = Color(red:0.045,green:0.215,blue:0.155)
let paper = Color(red:1,green:0.966,blue:0.813)
let orange = Color(red:1,green:0.55,blue:0.09)
let lime = Color(red:0.68,green:0.86,blue:0.27)
let green = Color(red:0.19,green:0.61,blue:0.26)
func heavy(_ size: CGFloat) -> Font { .system(size:size,weight:.heavy,design:.rounded) }

struct Apples: View {
    let count: Int
    let width: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let u = width/5
            for i in 0..<5 {
                let x = CGFloat(i)*u
                func p(_ a: CGFloat,_ b: CGFloat) -> CGPoint { CGPoint(x:x+a*u,y:b*u) }
                var apple = Path()
                apple.move(to:p(0.5,0.29))
                apple.addCurve(to:p(0.5,0.89),control1:p(-0.13,0.05),control2:p(0.13,1.13))
                apple.addCurve(to:p(0.5,0.29),control1:p(0.87,1.13),control2:p(1.13,0.05))
                ctx.fill(apple,with:.color(i < count ? orange : paper))
                ctx.stroke(apple,with:.color(ink),lineWidth:max(0.85,u*0.085))
                var leaf = Path()
                leaf.move(to:p(0.47,0.22))
                leaf.addQuadCurve(to:p(0.76,0.01),control:p(0.48,-0.01))
                leaf.addQuadCurve(to:p(0.47,0.22),control:p(0.76,0.22))
                ctx.fill(leaf,with:.color(ink))
            }
        }.frame(width:width,height:width/5)
    }
}

func sampleGame(_ count: Int) -> Harvest {
    var h = Harvest(day:20260715)
    for r in 0..<count {
        let b = h.board
        for mask in 1..<(1 << b.values.count) {
            let ids = b.values.indices.filter { mask & (1 << $0) != 0 }
            if ids.map({ b.values[$0] }).reduce(0,+) == b.target {
                for i in ids { _ = h.pick(i) }
                break
            }
        }
        if r < 4 { h.won = false; h.picks = [] }
    }
    if count == 2 { _ = h.pick(1) }
    return h
}

struct LabelTile: View {
    let c: TileContext
    @ObservedObject var store = OrchardStore.shared
    var body: some View {
        let n = c.isPreview ? (c.previewExample == "Complete" ? 5 : (c.previewState == .empty || c.previewState == .loading ? 0 : 2)) : store.game.scores.count
        let w = c.size.width, h = c.size.height
        let small = h < 30
        let width = min(w-14,h*1.18)
        let shape = RoundedRectangle(cornerRadius:min(12,h*0.24))
        VStack(spacing:0) {
            Text("\(n)/5").font(heavy(min(w*0.39,h*(small ? 0.51 : 0.415)))).fixedSize()
            if h >= 90 { Text("TODAY").font(heavy(10)).padding(.bottom,2) }
            if !small { Apples(count:n,width:width) }
        }
        .foregroundStyle(ink)
        .frame(width:w-3,height:h-3)
        .background(shape.fill(c.isPressed ? orange : c.isPopupOpen ? lime : c.isHovered ? Color.white : paper))
        .overlay(shape.strokeBorder(c.isHovered ? lime : orange,lineWidth:small ? 1.5 : 2.5))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .frame(width:w,height:h)
        .tileValue("\(n) of 5 solved today")
        .task { if !c.isPreview { await store.start(); store.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in store.refresh() }
    }
}
