import DockMagicKit
import SwiftUI

struct MathSprint: DockWidget {
    let id = "math-sprint"
    let name = "Math Sprint"
    let symbol = "star.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Playing","Results"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:400,height:464)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { SprintTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SprintPopup(c:c) }
}

let honey = Color(red:1,green:0.83,blue:0.39)
let chalk = Color(red:0.99,green:0.98,blue:0.89)
let mintInk = Color(red:0.56,green:0.93,blue:0.81)
let slate = Color(red:0.08,green:0.16,blue:0.16)
func script(_ size: CGFloat) -> Font { .custom("ChalkboardSE-Bold",size:size) }

struct Blackboard: View {
    let rim: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin:.zero,size:size)
            let outer = Path(roundedRect:rect,cornerRadius:rim*1.55)
            ctx.clip(to:outer)
            let wood = Gradient(colors:[Color(red:0.98,green:0.73,blue:0.42),Color(red:0.62,green:0.31,blue:0.14),Color(red:0.88,green:0.54,blue:0.26),Color(red:0.49,green:0.24,blue:0.11)])
            ctx.fill(outer,with:.linearGradient(wood,startPoint:.zero,endPoint:CGPoint(x:size.width*0.4,y:size.height)))
            var seed: UInt64 = 234
            func random() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat(seed % 10000)/10000
            }
            for i in 0..<Int(rim*16) {
                let side = i%4
                let offset = random()*rim
                let vertical = side > 1
                let coord = side%2 == 0 ? offset : (vertical ? size.width : size.height)-offset
                let length = vertical ? size.height : size.width
                var grain = Path()
                grain.move(to:vertical ? CGPoint(x:coord,y:0) : CGPoint(x:0,y:coord))
                grain.addQuadCurve(to: vertical ? CGPoint(x:coord,y:length) : CGPoint(x:length,y:coord),control:vertical ? CGPoint(x:coord+2,y:length*random()) : CGPoint(x:length*random(),y:coord+2))
                ctx.stroke(grain,with:.color((random()>0.5 ? Color.black : Color.white).opacity(0.14)),lineWidth:0.45)
            }
            let inside = Path(roundedRect:rect.insetBy(dx:rim,dy:rim),cornerRadius:rim*0.66)
            ctx.stroke(inside,with:.color(.black.opacity(0.6)),lineWidth:rim*0.42)
            ctx.clip(to:inside)
            ctx.fill(inside,with:.radialGradient(Gradient(colors:[Color(red:0.19,green:0.29,blue:0.28),slate]),center:CGPoint(x:size.width*0.36,y:size.height*0.3),startRadius:0,endRadius:size.height*0.78))
            var dust = Path()
            for _ in 0..<Int(size.width*size.height/27) {
                dust.addEllipse(in:CGRect(x:random()*size.width,y:random()*size.height,width:1,height:0.65))
            }
            ctx.fill(dust,with:.color(.white.opacity(0.085)))
        }.drawingGroup()
    }
}

struct Stars: View {
    let count: Int
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        HStack(spacing:size*0.13) {
            ForEach(0..<count,id:\.self) { i in
                Image(systemName:"star.fill").font(.system(size:size,weight:.bold))
                    .foregroundStyle(LinearGradient(colors:[.white,honey,.orange,honey],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .shadow(color:.black.opacity(0.6),radius:1,y:1)
                    .rotationEffect(.degrees(i == 1 ? 6 : -9))
                    .transition(.scale(scale:0.2).combined(with:.opacity))
            }
        }.animation(reduce ? nil : .spring(response:0.4,dampingFraction:0.59),value:count)
    }
}

struct SprintTile: View {
    let c: TileContext
    @ObservedObject var book = Notebook.shared
    var body: some View {
        let h = c.size.height
        let w = c.size.width
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let rim = min(w,h)*0.075
        let s = c.isPreview ? (c.previewState == .empty ? Sprint() : Sprint.sample(nil)) : book.game
        let failed = c.isPreview ? c.previewState == .failed : book.error
        let waiting = c.isPreview ? c.previewState == .loading : !book.ready
        let title = failed ? "Retry" : waiting ? "Math" : "Best"
        ZStack {
            Blackboard(rim:rim)
            if tiny && (waiting || failed) {
                Image(systemName:failed ? "arrow.clockwise" : "function").font(.system(size:h*0.48))
            } else {
                VStack(spacing:0) {
                    if !tiny || w > 48 {
                        Text(title).font(.system(size:max(10,h*0.18),weight:.bold)).foregroundStyle(honey)
                    }
                    Text(failed ? "!" : waiting ? "Sprint" : String(s.best))
                        .font(script(h*(waiting ? 0.33 : tiny && w <= 48 ? 0.55 : full ? 0.41 : 0.46)))
                        .minimumScaleFactor(0.55).lineLimit(1)
                        .frame(height:h*(tiny && w <= 48 ? 0.68 : full ? 0.39 : 0.45))
                    if full && !waiting && !failed {
                        TimelineView(.periodic(from:.now,by:60)) { t in
                            Text("Streak \(s.today(t.date))").font(.system(size:max(10,h*0.17),weight:.semibold)).foregroundStyle(mintInk)
                        }
                    }
                }.padding(.horizontal,rim+2)
            }
        }
        .foregroundStyle(chalk)
        .overlay(alignment:.topTrailing) {
            if !tiny && !waiting && !failed && s.best > 0 {
                Stars(count:1,size:min(w,h)*0.21).padding(1)
            }
        }
        .overlay(RoundedRectangle(cornerRadius:rim*1.55).strokeBorder(honey,lineWidth:c.isPopupOpen ? 2 : 0))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.1 : 0)
        .scaleEffect(c.isPressed ? 0.92 : 0.97)
        .tileValue(failed ? "Retry" : waiting ? "Math Sprint" : "Best \(s.best), today’s streak \(s.today())")
        .task { if !c.isPreview { await book.load() } }
    }
}
