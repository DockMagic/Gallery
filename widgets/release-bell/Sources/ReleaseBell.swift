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
        let size = CGSize(width:424,height:528)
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
            let spacing = min(83, s.width * 0.29)
            let steps = max(24, Int(s.height / 2))
            for i in 0...Int((s.width+s.height*0.82)/spacing)+1 {
                let phase = Double(i)*9.32
                var vein = Path()
                var branch = Path()
                for j in 0...steps {
                    let t = Double(j)/Double(steps)
                    let y = t*s.height
                    let u = y/spacing
                    let ripple = sin(6*u+phase)*0.15 + sin(26*u+phase)*0.045 + sin(121*u+phase)*0.023
                    let x = spacing*(Double(i)-0.35+ripple) - y*0.82
                    let point = CGPoint(x:x,y:y)
                    if j == 0 { vein.move(to:point) } else { vein.addLine(to:point) }
                    let fork = CGPoint(x:x+spacing*0.21*(1+sin(7*u+phase)),y:y)
                    if j == 0 { branch.move(to:fork) } else { branch.addLine(to:fork) }
                }
                g.stroke(vein,with:.color(.white.opacity(0.065)),lineWidth:spacing*0.13)
                g.stroke(vein,with:.color(gold.opacity(i.isMultiple(of:2) ? 0.64 : 0.32)),lineWidth:0.9)
                g.stroke(branch,with:.color(ivory.opacity(0.29)),lineWidth:0.55)
            }
        }
    }
}

struct BrassPlate: View {
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            func outline(_ inset: CGFloat) -> Path {
                let d = min(w,h)*0.11
                let x = w-inset, y = h-inset
                var p = Path()
                p.addLines([CGPoint(x:d+inset,y:inset),CGPoint(x:x-d,y:inset),
                    CGPoint(x:x,y:d+inset),CGPoint(x:x,y:y-d),
                    CGPoint(x:x-d,y:y),CGPoint(x:d+inset,y:y),
                    CGPoint(x:inset,y:y-d),CGPoint(x:inset,y:d+inset)])
                p.closeSubpath()
                return p
            }
            let bronze = Color(red:0.73,green:0.48,blue:0.2)
            g.fill(outline(0),with:.linearGradient(Gradient(colors:[bronze,gold,ivory,gold,bronze,gold]),startPoint:.zero,endPoint:CGPoint(x:w,y:h*0.35)))
            if min(w,h) >= 22 {
                g.stroke(outline(2),with:.color(ink.opacity(0.68)),lineWidth:0.7)
            }
        }
    }
}

struct DecoFan: View {
    var body: some View {
        Canvas { g,s in
            g.translateBy(x:s.width/2,y:s.height-2)
            for i in -5...5 {
                var ray = g
                ray.rotate(by:.degrees(Double(i)*13))
                let length = (s.height-3)*(1-Double(abs(i))*0.061)
                var blade = Path()
                blade.addLines([.zero,CGPoint(x:-length*0.084,y:-length*0.93),
                                CGPoint(x:0,y:-length),CGPoint(x:length*0.084,y:-length*0.93)])
                blade.closeSubpath()
                ray.fill(blade,with:.linearGradient(Gradient(colors:[gold.opacity(0.18),gold]),startPoint:.zero,endPoint:CGPoint(x:0,y:-length)))
            }
        }.frame(width:56,height:36)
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
        let large = w >= 94 && h >= 52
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
                Text(String(count)).font(.system(size:min(h*(large ? 0.41 : 0.54),w*(count > 9 ? (large ? 0.33 : 0.285) : (large ? 0.37 : 0.38))),weight:.bold,design:.serif))
                if large {
                    Text(label).font(.system(size:10,weight:.semibold))
                }
            }
            .foregroundStyle(ink).lineLimit(1)
            .frame(width:w*(large ? 0.56 : count > 9 ? 0.46 : 0.35))
            .frame(height:h*(large ? 0.84 : 0.76))
            .background(BrassPlate())
            .padding(.trailing,tiny ? 3 : large ? 7 : 5)
        }
        .frame(width:w,height:h)
        .background(Marble())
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
