import DockMagicKit
import SwiftUI

struct ReleaseBell: DockWidget {
    let id = "release-bell"
    let name = "Release Bell"
    let symbol = "bell.fill"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var refreshInterval: TimeInterval? { 3600 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:408,height:438)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BellTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Lobby(c:c) }
}

let gold = Color(red:0.95,green:0.78,blue:0.45)
let ink = Color(red:0.045,green:0.048,blue:0.055)
let ivory = Color(red:1,green:0.95,blue:0.83)
struct Marble: View {
    var body: some View {
        Canvas { g,s in
            let box = CGRect(origin:.zero,size:s)
            g.fill(Path(box),with:.linearGradient(Gradient(colors:[Color(white:0.16),ink,Color(white:0.11),ink]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            for i in 0..<12 {
                var vein = Path()
                for j in 0...50 {
                    let t = Double(j)/50
                    let a = Double(i)*13
                    let x = Double(i)/8 - t*0.54 + 0.04*sin(14*t+a) + 0.009*sin(83*t+a)
                    let p = CGPoint(x:x*s.width,y:t*s.height)
                    if j == 0 { vein.move(to:p) } else { vein.addLine(to:p) }
                }
                g.stroke(vein,with:.color(.white.opacity(0.07)),lineWidth:0.7)
            }
        }
    }
}

struct CounterBell: View {
    var angle = 0.0
    var wave = 0.0
    var body: some View {
        Canvas { g,s in
            let k = min(s.width/100,s.height/80)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:k,y:k)
            g.rotate(by:.degrees(angle))
            g.translateBy(x:-50,y:-40)
            let metal = GraphicsContext.Shading.linearGradient(Gradient(colors:[.brown,gold,ivory,gold,Color(red:0.69,green:0.4,blue:0.11),gold,.brown]),startPoint:CGPoint(x:8,y:0),endPoint:CGPoint(x:92,y:0))
            func bar(_ x:Double,_ y:Double,_ w:Double,_ h:Double) {
                g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:h/2),with:metal)
            }
            bar(46,10,8,14)
            bar(38,5,24,8)
            var dome = Path()
            dome.move(to:CGPoint(x:13,y:55))
            dome.addCurve(to:CGPoint(x:87,y:55),control1:CGPoint(x:14,y:6),control2:CGPoint(x:86,y:6))
            dome.closeSubpath()
            g.fill(dome,with:metal)
            bar(9,53,82,6)
            bar(5,63,90,10)
            for side in [-1.0,1.0] {
                for n in 0...1 {
                    var arc = Path()
                    let x = 50+side*(29+Double(n)*10+wave*4)
                    arc.move(to:CGPoint(x:x-5*side,y:6))
                    arc.addQuadCurve(to:CGPoint(x:x+3*side,y:24),control:CGPoint(x:x+3*side,y:13))
                    g.stroke(arc,with:.color(gold.opacity(wave)),style:StrokeStyle(lineWidth:4,lineCap:.round))
                }
            }
        }.aspectRatio(1.25,contentMode:.fit)
    }
}

struct BellTile: View {
    let c: TileContext
    @ObservedObject var desk = Desk.shared
    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let w = c.size.width, h = c.size.height
        let tiny = h < 34
        let count = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? 0 : 2) : desk.book.count
        let busy = c.isPreview ? c.previewState == .loading : !desk.loaded || desk.active != nil
        let failed = c.isPreview ? c.previewState == .failed : desk.book.projects.contains { $0.error != nil }
        let empty = c.isPreview ? c.previewState == .empty : desk.book.projects.isEmpty
        let label = failed ? "Stale" : busy ? "Loading" : empty ? "Watch" : "Unseen"
        let large = w >= 94 && h >= 48
        let radius = min(w,h)*0.23
        HStack(spacing:0) {
            Group {
                if let start, !reduce, c.dockVisible {
                    DMAnimation(c,fps:24) { _ in
                        let t = max(0,Date().timeIntervalSince(start))
                        CounterBell(angle:sin(t*17)*12*exp(-2.3*t),wave:min(1,1.6-t)*(0.62+0.38*cos(t*12)))
                    }
                } else { CounterBell(wave:count > 0 ? 0.95 : 0) }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .padding(.leading,tiny ? 2 : 4)
            .padding(.vertical,tiny ? 2 : 4)
            VStack(spacing:0) {
                Text(String(count)).font(.system(size:min(h*(large ? 0.48 : 0.59),w*(count > 9 ? 0.315 : 0.43)),weight:.bold,design:.serif))
                if large {
                    Text(label).font(.system(size:11,weight:.medium)).foregroundStyle(gold)
                }
            }
            .foregroundStyle(ivory)
            .frame(width:w*(large ? 0.53 : count > 9 ? 0.46 : 0.35))
            .background(ink)
            .padding(.trailing,tiny ? 3 : 5)
        }
        .frame(width:w,height:h)
        .background(Marble().mask(LinearGradient(stops:[.init(color:.white,location:0.24),.init(color:.clear,location:0.42)],startPoint:.leading,endPoint:.trailing)).background(ink))
        .overlay(ink.opacity(c.isPressed ? 0.45 : 0))
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPopupOpen ? ivory : gold.opacity(c.isHovered ? 1 : 0.62),lineWidth:c.isPopupOpen ? 2.5 : c.isHovered ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.91 : 0.98)
        .tileValue("\(count) unseen releases")
        .task { if !c.isPreview { await desk.refresh() } }
        .onChange(of:desk.strike) { _, _ in
            guard desk.strike > 0, !c.isPreview, !reduce else { return }
            start = Date()
        }
        .task(id:start) {
            guard start != nil else { return }
            try? await Task.sleep(for:.milliseconds(1550))
            if !Task.isCancelled { start = nil }
        }
    }
}
