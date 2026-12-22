import SwiftUI
import DockMagicKit

struct Drink: View {
    let r:Reading
    var phase:Double = 0
    var wave:Double = 0
    var hero = false
    var body: some View {
        GeometryReader { box in
            let w = box.size.width
            let h = box.size.height
            let plate = TileGeometry.plate(level:r.level, height:h)
            let label = r.level.map { "\($0)%" }
            ZStack {
                Canvas { g, size in
                    guard size.width > 0, size.height > 0 else { return }
                    g.scaleBy(x:size.width/100,y:size.height/100)
                    func p(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
                    func oval(_ x:Double,_ y:Double,_ a:Double,_ b:Double)->Path {
                        Path(ellipseIn:CGRect(x:x-a,y:y-b,width:2*a,height:2*b))
                    }
                    func line(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ width:Double,_ color:Color) {
                        var path = Path()
                        path.move(to:p(x,y))
                        path.addLine(to:p(a,b))
                        g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
                    }
                    var glass = Path()
                    glass.move(to:p(4,19))
                    glass.addCurve(to:p(96,19),control1:p(4,10),control2:p(96,10))
                    glass.addLine(to:p(86,89))
                    glass.addCurve(to:p(14,89),control1:p(86,99),control2:p(14,99))
                    glass.closeSubpath()
                    g.fill(glass,with:.linearGradient(Gradient(colors:[.white,(r.level ?? 101) <= 20 ? Color(hex:0xe4f979) : Color(hex:0x7ec9dc),Color(hex:0x336184),Color(hex:0x9ce6f4),.white]),startPoint:p(4,0),endPoint:p(96,0)))
                    g.fill(oval(50,19,45,6),with:.color(Color(hex:0x356384)))
                    if r.charging && label != nil {
                        line(64,46,83,6,8,.white)
                        for i in 0..<5 {
                            let a = Double(i)*8
                            line(83-a*0.45,6+a,81.4-a*0.45,9.5+a,7,Color(hex:0xf23868))
                        }
                    }
                    if let level = r.level {
                        var inner = Path()
                        inner.move(to:p(8,19))
                        inner.addLine(to:p(92,19))
                        inner.addLine(to:p(82,86))
                        inner.addCurve(to:p(18,86),control1:p(81,93),control2:p(19,93))
                        inner.closeSubpath()
                        var liquid = g
                        liquid.clip(to:inner)
                        let y = 88-Double(level)*0.65
                        if level > 20 {
                            var fill = Path()
                            fill.move(to:p(0,y-wave))
                            fill.addCurve(to:p(100,y+wave),control1:p(40,y+wave-5),control2:p(60,y-wave-5))
                            fill.addLine(to:p(100,100))
                            fill.addLine(to:p(0,100))
                            fill.closeSubpath()
                            liquid.fill(fill,with:.linearGradient(Gradient(colors:r.colours),startPoint:p(45,y),endPoint:p(55,91)))
                            liquid.stroke(fill,with:.color(cream),lineWidth:2)
                        } else {
                            var drop = Path()
                            drop.move(to:p(50+wave,68))
                            drop.addCurve(to:p(50,89),control1:p(48+wave,73),control2:p(31,88))
                            drop.addCurve(to:p(50+wave,68),control1:p(69,88),control2:p(52+wave,73))
                            g.fill(drop,with:.color(r.colours[0]))
                            g.fill(oval(46,83,2,3),with:.color(.white))
                        }
                    }
                    g.stroke(glass,with:.color(.white),lineWidth:2.6)
                    g.stroke(oval(50,19,46,6.5),with:.color(.white.opacity(0.88)),lineWidth:2)
                    if r.charging, let level = r.level {
                        let surface = level > 20 ? TileGeometry.surface(level) : 69
                        let impact = level > 20 ? 44.0 : 50 + wave
                        let palette = r.colours
                        // The arc narrows as it accelerates. Ripples travel down both edges.
                        func jet(_ u:Double, _ side:Double) -> CGPoint {
                            let ripple = sin(10*u - phase*7)
                            let center = impact - (impact-16)*pow(1-u,3) + 2.2*ripple*u
                            let radius = 7-4*u + 1.1*sin(14*u-phase*8)
                            return p(center + side*radius,2+(surface-1)*u)
                        }
                        var stream = Path()
                        stream.move(to:jet(0,-1))
                        for i in 1...32 { stream.addLine(to:jet(Double(i)/32,-1)) }
                        for i in (0...32).reversed() { stream.addLine(to:jet(Double(i)/32,1)) }
                        stream.closeSubpath()
                        g.fill(stream,with:.linearGradient(Gradient(colors:[palette[1],palette[0],palette[1]]),startPoint:p(20,2),endPoint:p(impact,surface)))
                        let contact = jet(1,0).x
                        for i in 0...1 {
                            let t = (phase*1.3+Double(i)*0.5).truncatingRemainder(dividingBy:1)
                            let spot = jet(t,-0.25)
                            g.fill(oval(spot.x,spot.y,1.6,2),with:.color(cream))
                            let side = i == 0 ? -1.0 : 1.0
                            let x = contact + side*(5+14*t)
                            let y = surface-1-11*4*t*(1-t)
                            g.fill(oval(x,y,2.5,3),with:.color(palette[0]))
                            g.stroke(oval(contact,surface+1,5+14*t,1+2*t),with:.color(cream.opacity(1-t)),lineWidth:2)
                        }
                        var crown = Path()
                        crown.move(to:p(contact-12,surface-6))
                        crown.addQuadCurve(to:p(contact+12,surface-7),control:p(contact,surface+7))
                        g.stroke(crown,with:.color(palette[0]),style:StrokeStyle(lineWidth:5,lineCap:.round))
                        g.stroke(crown,with:.color(cream),lineWidth:1.5)
                    }
                    line(11,27,18,80,3,.white.opacity(0.65))
                    line(89,28,82,79,2,.white.opacity(0.52))
                    let beads: [(Double,Double,Double)] = [
                        (24,33+TileGeometry.slide(phase,19)*40,3.1),(29,29,1.6),
                        (72,45+TileGeometry.slide(phase+9,23)*32,3.6),(67,81,2),
                        (29,58+TileGeometry.slide(phase+4,15)*23,2.6),(78,34,2.4),(34,74,1.4)]
                    for (x,y,a) in beads {
                        g.fill(oval(x,y,a,a),with:.color(ink.opacity(0.22)))
                        g.stroke(oval(x,y,a,a),with:.color(.white.opacity(0.55)),lineWidth:0.75)
                        g.fill(oval(x-0.3*a,y-0.3*a,a*0.45,a*0.45),with:.color(.white))
                    }
                }
                if !hero {
                    Group {
                        if let label {
                            Text(label).font(.system(size:max(10,min(w*0.267,h*0.26)),weight:.black,design:.rounded))
                                .fixedSize().scaleEffect(x:r.level == 100 ? min(0.83,w/41) : min(1,w/33),y:1)
                        } else {
                            Image(systemName:r.message == "Checking battery" ? "battery.50" : "battery.0").font(.system(size:max(10,w*0.26),weight:.bold))
                        }
                    }
                    .foregroundStyle(ink)
                    .frame(width:w*(h < 39 ? 0.84 : 0.76),height:plate.height)
                    .background(cream,in:RoundedRectangle(cornerRadius:plate.height*0.4))
                    .position(x:w/2,y:plate.center)
                }
            }
        }
    }
}
enum TileGeometry {
    static func surface(_ level:Int) -> Double { 84.25-Double(level)*0.65 }
    static func plate(level:Int?, height:Double) -> (center:Double,height:Double) {
        let thickness = max(10,height*0.25)
        guard let level else { return (height/2,max(12,height*0.32)) }
        let bottom = surface(level) <= 50
        let margin = min(height*0.12,max(0,height*0.245-thickness/2))
        let offset = thickness/2 + margin
        return (bottom ? height-offset : offset,thickness)
    }
    static func slide(_ seconds:Double, _ period:Double) -> Double {
        let t = seconds.truncatingRemainder(dividingBy:period)/period
        return t*t*(3-2*t)
    }

    static func glass(in size:CGSize) -> CGSize {
        guard size.width.isFinite, size.height.isFinite, size.width > 2, size.height > 2 else { return .zero }
        let width = min(size.width-2,size.height*(size.height < 30 ? 1.44 : 1.1))
        return CGSize(width:width,height:min(size.height-2,width*1.23))
    }
    static func wave(_ elapsed:TimeInterval) -> Double {
        guard (0..<1.8).contains(elapsed) else { return 0 }
        return 22*sin(11*elapsed)*exp(-2.5*elapsed)
    }
}

struct JuiceTile: View {
    let c:TileContext
    @ObservedObject var meter = Meter.shared
    @State private var start:Date?
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let r = c.isPreview ? Reading.sample(c.previewState,c.previewExample) : meter.reading
        let size = TileGeometry.glass(in:c.size)
        let w = size.width
        let h = size.height
        Group {
            if size == .zero { Color.clear }
            else if r.level != nil && !reduced {
                DMAnimation(c,fps:start != nil ? 18 : (r.charging ? 12 : 2)) { seconds in
                    let elapsed = start.map { Date().timeIntervalSince($0) } ?? 0
                    Drink(r:r,phase:seconds,wave:TileGeometry.wave(elapsed))
                }
            } else { Drink(r:r) }
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.88 : (c.isPopupOpen ? 0.94 : 1))
        .brightness(c.isHovered ? 0.09 : 0)
        .frame(width:w > 0 ? c.size.width : 0,height:h > 0 ? c.size.height : 0)
        .background((c.isPopupOpen ? r.colours[1].opacity(0.48) : Color.white.opacity(c.isHovered ? 0.18 : 0)),in:RoundedRectangle(cornerRadius:w*0.22))
        .tileValue((r.level.map { "\($0)% · " } ?? "") + r.status)
        .onChange(of:c.isHovered) { _, over in
            if over && !reduced { start = Date() }
        }
        .task(id:start) {
            if start != nil {
                try? await Task.sleep(for:.seconds(1.8))
                if !Task.isCancelled { start = nil }
            }
        }
        .task { if !c.isPreview { await meter.loadIfNeeded() } }
    }
}
