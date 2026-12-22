import DockMagicKit
import SwiftUI

struct InkCircleSkin: DockSkin {
    let id = "ink-circle"
    let name = "Ink Circle"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .black.opacity(0.09), selected: .black.opacity(0.05),
                   text: .black, secondaryText: .black.opacity(0.78), separator: .black.opacity(0.38))
    }
    func background(_ c: SkinContext) -> some View { Paper(c: c) }
}

enum Brush {
    static let drawTime = 0.48
    static let fadeTime = 0.76
    static func progress(_ t: Double) -> Double {
        t*t*(3-2*t) + 0.024*sin(4*Double.pi*t)*sin(Double.pi*t)
    }
    static func drift(_ t: Double) -> Double { 6 * sin(t * 0.22) }
    static func noise(_ n: Int) -> Double {
        let v = sin(Double(n) * 78.233) * 43758.5453
        return v - floor(v)
    }
    static func point(_ u: Double, _ r: CGRect, _ offset: Double) -> CGPoint {
        let angle = -0.96 + u * 5.91
        let ratio = max(r.width,r.height) / max(1,min(r.width,r.height))
        let power = max(0.49, 1.08 - 0.15 * ratio)
        func curve(_ v: Double) -> Double { (v < 0 ? -1 : 1) * pow(abs(v),power) }
        let wobble = 0.48 * sin(angle * 3) + 0.27 * cos(angle * 7)
        let dx = (r.width / 2 + offset + wobble) * curve(cos(angle))
        let dy = (r.height / 2 + offset + wobble) * curve(sin(angle))
        return CGPoint(x:r.midX + dx,y:r.midY + dy)
    }
}

struct CircleInk: View, Animatable {
    let rect: CGRect
    var progress: Double
    var soak: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(progress,soak) }
        set { progress = newValue.first; soak = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            let count = 192
            let end = min(count,Int(Double(count) * progress))
            guard soak < 1, end > 0 else { return }
            let scale = min(1,min(rect.width,rect.height)/38)
            for k in 0..<10 {
                let strand = Double(k) / 9 - 0.5
                var path = Path()
                for j in 0...end {
                    let u = Double(j)/Double(count)
                    let pressure = (1 - u * 0.83) * (3.6 + 0.65 * sin(13*u))
                    let fiber = 0.32 * (Brush.noise(k*221+j)-0.5)
                    let offset = scale * (strand * (pressure + soak*1.5) + fiber)
                    let p = Brush.point(u,rect,offset)
                    if j == 0 { path.move(to:p) } else { path.addLine(to:p) }
                }
                let density = k == 0 || k == 9 ? 0.32 : 0.73
                g.stroke(path,with:.color(.black.opacity(density * pow(1-soak,2))),
                         style:StrokeStyle(lineWidth:scale * (0.65+soak*0.5),lineCap:.round,lineJoin:.round))
            }
        }
    }
}

struct TileMark: View {
    let rect: CGRect
    let active: Bool
    let reduced: Bool
    @State private var amount: Double
    @State private var drying: Double

    init(rect: CGRect, active: Bool, reduced: Bool) {
        self.rect = rect
        self.active = active
        self.reduced = reduced
        _amount = State(initialValue: active ? 1 : 0)
        _drying = State(initialValue: active ? 0 : 1)
    }

    var body: some View {
        ZStack {
            if drying < 1 {
                CircleInk(rect:rect,progress:amount,soak:drying)
            }
        }
        .task(id:active) {
            if active && amount == 1 && drying == 0 { return }
            if !active && drying == 1 { return }
            if reduced {
                amount = active ? 1 : 0
                drying = active ? 0 : 1
                return
            }
            let start = ProcessInfo.processInfo.systemUptime
            let duration = active ? Brush.drawTime : Brush.fadeTime
            while !Task.isCancelled {
                let t = min(1,max(0,(ProcessInfo.processInfo.systemUptime-start)/duration))
                if active {
                    amount = Brush.progress(t)
                    drying = 0
                } else {
                    drying = t
                }
                if t == 1 { break }
                try? await Task.sleep(for:.milliseconds(25))
            }
        }
    }
}

struct Paper: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var target: Int? { c.pressedIndex ?? c.hoveredIndex }
    var controls: [CGRect] { [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap{$0} }
    func ring(_ tile: CGRect) -> CGRect {
        var bounds = CGRect(origin:.zero,size:c.size).insetBy(dx:3,dy:3)
        if side {
            bounds.size.width -= 4
            if c.edge == .left { bounds.origin.x += 4 }
        } else { bounds.size.height -= 4 }
        var r = tile.insetBy(dx:side ? -2 : 1.5,dy:side ? 1 : -2).intersection(bounds)
        for b in controls {
            let safe = b.insetBy(dx:-3,dy:-3)
            if r.intersects(safe) {
                if side {
                    let y = safe.midY < r.midY ? safe.maxY : r.minY
                    r = CGRect(x:r.minX,y:y,width:r.width,height:(safe.midY < r.midY ? r.maxY : safe.minY)-y)
                } else {
                    let x = safe.midX < r.midX ? safe.maxX : r.minX
                    r = CGRect(x:x,y:r.minY,width:(safe.midX < r.midX ? r.maxX : safe.minX)-x,height:r.height)
                }
            }
        }
        return r
    }
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:1,green:0.986,blue:0.944),Color(red:0.958,green:0.933,blue:0.867)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                var fibers = Path()
                for i in 0..<Int(s.width*s.height/16) {
                    let x = Brush.noise(i*4)*s.width
                    let y = Brush.noise(i*4+1)*s.height
                    fibers.move(to:CGPoint(x:x,y:y))
                    fibers.addLine(to:CGPoint(x:x+Brush.noise(i*4+2)*6-3,y:y+Brush.noise(i*4+3)*4-2))
                }
                g.stroke(fibers,with:.color(.brown.opacity(0.105)),lineWidth:0.55)
                edge(&g,s,0,false)
            }
            DMAnimation(c,fps:6) { t in
                Canvas { g,s in edge(&g,s,Brush.drift(t),true) }
            }
            ZStack {
                ForEach(c.tiles.indices,id:\.self) { i in
                    TileMark(rect:ring(c.tiles[i]),active:target == i,reduced:reduced)
                }
            }
        }
    }

    func edge(_ g: inout GraphicsContext,_ s: CGSize,_ drift: Double,_ shadow: Bool) {
        let length = side ? s.height : s.width
        var start = 9.0
        var stop = length-9
        for b in controls {
            let lo = side ? b.minY : b.minX
            let hi = side ? b.maxY : b.maxX
            if b == c.pinButton && lo < length/2 { start = max(start,hi+5) }
            else { stop = min(stop,lo-6) }
        }
        guard stop-start > 15 else { return }
        func pt(_ a: Double,_ d: Double) -> CGPoint {
            if !side { return CGPoint(x:a,y:s.height-d) }
            return CGPoint(x:c.edge == .left ? d : s.width-d,y:a)
        }
        func drop(_ a: Double,_ d: Double,_ diameter: Double,_ color: Color) {
            let p = pt(a,d)
            g.fill(Path(ellipseIn:CGRect(x:p.x-diameter/2,y:p.y-diameter/2,width:diameter,height:diameter)),with:.color(color))
        }
        if !shadow {
            drop(start,4,6.6,Color(red:0.83,green:0.18,blue:0.08))
            if stop-start > 50 {
                drop(start+8,2,2.7,.black)
                drop(start+13,4,3.4,.black.opacity(0.8))
                drop(stop,3,3.9,.black)
                drop(stop-6,1.7,2.4,.black.opacity(0.7))
            }
        }
        let a = start + (stop-start > 50 ? 18 : 6)
        let span = stop-a-(stop-start > 50 ? 10 : 0)
        guard span > 0 else { return }
        for k in 0..<(shadow ? 5 : 17) {
            let seed = Brush.noise(k+73)
            let begin = seed * min(span*0.1,12)
            let finish = span * (1-0.16*Brush.noise(k+20))
            var path = Path()
            for j in 0...80 {
                let u = Double(j)/80
                let x = begin + (finish-begin)*u
                let wave = 0.45*sin(8*u+seed)+0.16*Brush.noise(j+k*90)
                var depth = 2.3 + wave + (Double(k)/16-0.5)*(3.2-2*u)
                if shadow { depth = 4 + seed*4 + sin(u*11+seed+drift*0.17)*1.4 }
                let p = pt(a+x+drift*min(1,span/40),depth)
                if j == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
            let alpha = shadow ? 0.033 : (k%4 == 0 ? 0.18 : 0.66)
            g.stroke(path,with:.color(.black.opacity(alpha)),lineWidth:shadow ? 1.8 : 0.53)
        }
    }
}
