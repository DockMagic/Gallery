import DockMagicKit
import SwiftUI

enum Sonar {
    static let mint = Color(red: 0.29, green: 1, blue: 0.81)
    static let ink = Color(red: 0.005, green: 0.048, blue: 0.063)
    static let primary = Color(red: 0.9, green: 1, blue: 0.97)
    static let secondary = Color(red: 0.71, green: 0.9, blue: 0.85)
    static func ranges(_ length: CGFloat, _ depth: CGFloat) -> Int {
        max(3, Int(length / max(24, depth * 0.58)))
    }
    static func turn(_ t: Double) -> Double { t / 10 - floor(t / 10) }
    static func echo(_ phase: Double, _ bearing: Double) -> Double {
        let age = phase - bearing
        return pow(max(0, 1 - (age - floor(age)) / 0.36), 2)
    }
    static func pulse(_ seconds: Double) -> Double {
        min(1, max(0, seconds / 1.55))
    }
}

struct SonarSweepSkin: DockSkin {
    let id = "sonar-sweep"
    let name = "Sonar Sweep"
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: Sonar.mint.opacity(0.09),
                   pressed: Sonar.mint.opacity(0.16), selected: Sonar.mint.opacity(0.07),
                   text: Sonar.primary, secondaryText: Sonar.secondary,
                   separator: Sonar.mint.opacity(0.4))
    }
    func background(_ c: SkinContext) -> some View { Scope(c: c) }
}

struct Scope: View {
    let c: SkinContext
    @State private var ping: (CGRect, Date)?
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var target: CGRect? {
        if let i = c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        ZStack {
            Canvas { g, size in
                let box = CGRect(origin: .zero, size: size)
                let mid = CGPoint(x: box.midX, y: box.midY)
                let depth = min(size.width, size.height)
                let length = max(size.width, size.height)
                let horizontal = size.width >= size.height
                let sea = Color(red: 0.025, green: 0.245, blue: 0.245)
                g.fill(Path(box), with: .radialGradient(Gradient(colors: [sea, Sonar.ink]),
                    center: mid, startRadius: 0, endRadius: length * 0.78))
                // Keep the inner ranges circular, opening into wider arcs at the ends.
                let count = Sonar.ranges(length, depth)
                for i in 1...count {
                    let r = length * CGFloat(i) / CGFloat(2 * count)
                    let h = min(r, depth * (0.54 + 0.34 * r / length))
                    let x = horizontal ? r : h
                    let y = horizontal ? h : r
                    let oval = CGRect(x: mid.x-x, y: mid.y-y, width: 2*x, height: 2*y)
                    g.stroke(Path(ellipseIn: oval), with: .color(Sonar.mint.opacity(i.isMultiple(of: 3) ? 0.39 : 0.23)), lineWidth: 0.8)
                }
                g.stroke(Path(roundedRect: box.insetBy(dx: 1, dy: 1), cornerRadius: min(15, depth/4)),
                         with: .color(Sonar.mint.opacity(0.32)), lineWidth: 0.8)
                for i in 0...max(0, Int((length/2 - 17)/6)) {
                    let major = i.isMultiple(of: 5)
                    for sign in (i == 0 ? [1] : [-1,1]) {
                        let u = length/2 + CGFloat(i * sign * 6)
                        let d: CGFloat = major ? 5 : 2.25
                        for v in [CGFloat(2), depth-2-d] {
                            let tick = horizontal ? CGRect(x:u-0.5,y:v,width:1,height:d)
                                                  : CGRect(x:v,y:u-0.5,width:d,height:1)
                            g.fill(Path(tick), with: .color(Sonar.mint.opacity(major ? 0.78 : 0.39)))
                        }
                    }
                }
            }
            DMAnimation(c, fps: 12) { t in
                Canvas { g, size in
                    let a = size.width/2, b = size.height/2
                    let phase = Sonar.turn(t)
                    let angle = phase * 2 * Double.pi
                    // Project the sweep into the bar so it spends time at both ends.
                    g.drawLayer { beam in
                        beam.translateBy(x: a, y: b)
                        beam.scaleBy(x: a, y: b)
                        let stops: [Gradient.Stop] = [
                            .init(color: .clear, location: 0),
                            .init(color: .clear, location: 0.74),
                            .init(color: Sonar.mint.opacity(0.11), location: 0.89),
                            .init(color: Sonar.mint.opacity(0.38), location: 0.992),
                            .init(color: Sonar.mint.opacity(0.7), location: 0.998),
                            .init(color: .clear, location: 1)
                        ]
                        beam.fill(Path(CGRect(x:-1,y:-1,width:2,height:2)),
                            with: .conicGradient(Gradient(stops: stops), center: .zero, angle: .radians(angle)))
                    }
                    for (u,v) in [(-0.84,-0.78),(-0.39,-0.89),(0.12,-0.83),(0.65,-0.87),(0.88,0.57),(0.46,0.85),(-0.16,0.87),(-0.71,0.85)] {
                        let (x,y) = a >= b ? (u,v) : (-v,u)
                        let glow = Sonar.echo(phase, atan2(y,x)/(2 * .pi))
                        guard glow > 0.01 else { continue }
                        let p = CGPoint(x:a+x*a,y:b+y*b)
                        let dot = CGRect(x:p.x-1.65,y:p.y-1.65,width:3.3,height:3.3)
                        g.fill(Path(ellipseIn: dot.insetBy(dx:-5,dy:-5)), with: .radialGradient(
                            Gradient(colors:[Sonar.mint.opacity(glow),.clear]), center:p,startRadius:0,endRadius:6.5))
                        g.fill(Path(ellipseIn: dot), with: .color(Sonar.primary.opacity(glow)))
                    }
                    if let (frame, start) = ping, !reduce {
                        let f = Sonar.pulse(Date().timeIntervalSince(start))
                        if f < 1 {
                            let r = min(a,b) * (0.55 + 2.8*f)
                            let ring = CGRect(x:frame.midX-r,y:frame.midY-r,width:2*r,height:2*r)
                            g.stroke(Path(ellipseIn:ring),with:.color(Sonar.mint.opacity(0.85*(1-f))),lineWidth:1.4)
                        }
                    }
                }
            }
            Canvas { g, _ in
                for rect in c.occupied {
                    let r = min(10, min(rect.width, rect.height)*0.23)
                    let panel = Path(roundedRect:rect,cornerRadius:r)
                    g.fill(panel,with:.color(Sonar.ink.opacity(0.85)))
                    g.stroke(panel,with:.color(Sonar.mint.opacity(0.15)),lineWidth:0.7)
                    if rect == target {
                        for i in 0..<4 {
                            let x = (i == 0 || i == 3) ? rect.maxX-r : rect.minX+r
                            let y = i < 2 ? rect.maxY-r : rect.minY+r
                            var arc = Path()
                            arc.addArc(center:CGPoint(x:x,y:y),radius:r,startAngle:.degrees(Double(i*90)),
                                       endAngle:.degrees(Double(i*90+90)),clockwise:false)
                            g.stroke(arc,with:.color(Sonar.mint),style:StrokeStyle(lineWidth:1.5,lineCap:.round))
                        }
                    }
                }
            }
        }
        .clipped()
        .onChange(of: c.hoveredIndex) {
            if c.hoveredIndex != nil, let frame = target { ping = (frame, Date()) }
        }
    }
}
