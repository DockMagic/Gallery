import DockMagicKit
import SwiftUI

struct NightMarketSkin: DockSkin {
    let id = "night-market"
    let name = "Night Market"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: gold.opacity(0.08), text: .white,
                   secondaryText: ink(0xE0EDFF), separator: ink(0xA3B8DA))
    }

    func background(_ c: SkinContext) -> some View {
        let street = Street(c)
        return ZStack {
            Canvas { g, _ in street.drawStill(&g) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in street.drawMoving(&g, time: t) }
            }
        }
    }
}

func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
}
let gold = ink(0xFFBB54)
let cream = ink(0xFFF1B7)
let coal = ink(0x080F28)

extension GraphicsContext {
    mutating func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        fill(Path(CGRect(x:x, y:y, width:w, height:h)), with: .color(color))
    }
    mutating func wash(_ rect: CGRect, _ colors: [Color], across: Bool = false) {
        let start = CGPoint(x:rect.minX, y:rect.minY)
        let end = across ? CGPoint(x:rect.maxX, y:rect.minY) : CGPoint(x:rect.minX, y:rect.maxY)
        fill(Path(rect), with: .linearGradient(Gradient(colors:colors), startPoint:start, endPoint:end))
    }
    mutating func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ w: CGFloat) {
        var p = Path()
        p.move(to:a)
        p.addLine(to:b)
        stroke(p, with:.color(color), style: StrokeStyle(lineWidth:w, lineCap:.round))
    }
    mutating func light(_ center: CGPoint, _ r: CGFloat, _ color: Color) {
        let rect = CGRect(x:center.x-r, y:center.y-r, width:2*r, height:2*r)
        fill(Path(rect), with:.radialGradient(Gradient(colors:[color, color.opacity(0.36),color.opacity(0)]),
                                            center:center, startRadius:0, endRadius:r))
    }
}

struct Stall {
    let frame: CGRect
    let side: Bool
    let index: Int
    let hot: Bool
    let down: Bool
    let clearance: CGFloat

    var paint: Color { [ink(0xF04D52), ink(0x13ABA7), ink(0xFA8641), ink(0xDB3C6A), ink(0x2EBBAB)][index % 5] }
    var scale: CGFloat { min(1, frame.height / 52, frame.width / 54) }
    var top: CGFloat { frame.minY - min(clearance, 5.6) + 0.52 }
    var depth: CGFloat { frame.minY - top + scale * (side ? 3.0 : 4.2) }
    var panels: Int { max(3, Int(frame.width / max(8, 12 * scale)) / 2 * 2 + 1) }
    var lights: Int { max(2, Int((frame.width / max(18, 29 * scale)).rounded())) }
    func flap(_ fraction: CGFloat, _ time: Double) -> CGFloat {
        hot ? scale * (down ? -0.65 : 1.45 * sin(time * 4.5 - fraction * 7.2)) : 0
    }

    func awning(_ g: inout GraphicsContext, _ time: Double) {
        let n = panels
        let hem = top + depth
        let tint = hot ? ink(0xFF6230) : paint
        let pale = hot ? cream : ink(0xFFDFAB)
        let inset = min(3.5, frame.width * 0.05)
        var cloth = [Path(),Path()]
        var edge = Path()
        func corner(_ j: Int, _ high: Bool) -> CGPoint {
            let u = CGFloat(j) / CGFloat(n)
            let dx = high ? inset : 0
            return CGPoint(x:frame.minX + dx + u * (frame.width - 2*dx),
                           y:high ? top : hem + flap(u,time))
        }
        edge.move(to:corner(0,false))
        for j in 0..<n {
            let l = corner(j,false), r = corner(j+1,false)
            let curve = CGPoint(x:(l.x+r.x)/2, y:(l.y+r.y)/2 + min(5.8,depth * 0.62))
            var panel = Path()
            panel.move(to:corner(j,true))
            panel.addLine(to:l)
            panel.addQuadCurve(to:r, control:curve)
            panel.addLine(to:corner(j+1,true))
            panel.closeSubpath()
            cloth[j % 2].addPath(panel)
            edge.addQuadCurve(to:r,control:curve)
        }
        g.stroke(edge, with:.color(coal), lineWidth:3)
        for (i,color) in [tint,pale].enumerated() {
            var layer = g
            layer.clip(to:cloth[i])
            let shade = hot ? 0.12 : 0.24
            layer.fill(cloth[i], with:.color(color))
            layer.wash(CGRect(x:frame.minX,y:top,width:frame.width,height:depth*1.75),
                       [.white.opacity(0.26), .clear, coal.opacity(shade + 0.18), coal.opacity(shade)])
        }
        g.stroke(edge, with:.color((hot ? cream : tint).opacity(0.85)), lineWidth:1)
        g.line(corner(0,true),corner(n,true),pale.opacity(0.65),0.85)
    }

    func cord(_ u: CGFloat, _ time: Double) -> CGPoint {
        let phase = time * 1.42 + Double(index) * 0.85
        let bow = u * (1-u) * 4
        let sag = (side ? 2.2 : 3.6) + 0.98 * sin(phase)
        return CGPoint(x:frame.minX + u*frame.width + bow * 1.9 * cos(phase),
                       y:frame.minY + scale * (2.2 + bow * sag))
    }

    func garland(_ g: inout GraphicsContext, _ time: Double) {
        let a = cord(0,time), b = cord(1,time), m = cord(0.5,time)
        var rope = Path()
        rope.move(to:a)
        rope.addQuadCurve(to:b,control:CGPoint(x:2*m.x-frame.midX,y:2*m.y-a.y))
        g.stroke(rope, with:.color(coal.opacity(0.95)),lineWidth:2.15)
        g.stroke(rope, with:.color(gold.opacity(hot ? 1 : 0.62)),lineWidth:0.95)
        let count = lights
        let r = max(1.7,scale * (hot ? 3.45 : 2.6))
        for j in 0..<count {
            let u = (CGFloat(j) + 0.5) / CGFloat(count)
            let base = cord(u,time)
            let p = CGPoint(x:base.x + 0.85 * sin(time*1.42 + u*2 + Double(index)*0.85), y:base.y + r + 0.45)
            g.line(base,p,coal,2.6)
            g.light(p, r * (hot ? 4.4 : 3.5), ink(0xFF8222).opacity(hot ? 0.95 : 0.65))
            let globe = CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2.25*r)
            g.fill(Path(ellipseIn:globe), with:.color(hot ? ink(0xFFFFEA) : gold))
            g.fill(Path(ellipseIn:globe.insetBy(dx:r*0.36,dy:r*0.4)),with:.color(hot ? .white : cream))
        }
    }
}

extension Stall {
    func counter(_ g: inout GraphicsContext) {
        let f = frame
        let w = f.width, h = f.height
        let accent = down ? ink(0xFF8630) : gold
        let base = hot ? ink(0x27142C) : coal
        g.wash(f,[base.opacity(0.55),base.opacity(0.37),base.opacity(0.46)])
        if hot {
            g.wash(f,[accent.opacity(0.42),.clear,.clear,accent.opacity(0.36)], across:true)
            g.wash(f,[ink(0xFF7D26).opacity(0.35),.clear,.clear,.clear,accent.opacity(0.18)])
        }
        // The uprights, braces and counter belong to the same stall as its fabric.
        for direction: CGFloat in [1,-1] {
            var post = g
            post.translateBy(x:direction > 0 ? f.minX : f.maxX,y:f.minY)
            post.scaleBy(x:direction,y:1)
            let beam = hot ? accent : ink(0x79505B)
            post.box(0,1,hot ? 3 : 2,h-2,beam)
            post.box(0.6,2,1,h-3,hot ? cream : paint.opacity(0.55))
            post.line(CGPoint(x:1.5,y:17*scale),CGPoint(x:12*scale,y:4*scale),beam,hot ? 2.7 : 1.7)
            if hot {
                post.light(CGPoint(x:0,y:h-4),14*scale,gold.opacity(0.5))
                post.line(CGPoint(x:1.5,y:h-12*scale), CGPoint(x:10*scale,y:h-2),accent,2)
                post.box(0,h-7,5,6,accent)
                post.box(0,h-7,5,1.7,cream)
            } else {
                post.box(0,h-6,4,5,beam)
            }
        }
        g.box(f.minX,f.maxY-2.7,w,2.7,hot ? accent : paint.opacity(0.58))
        g.box(f.minX,f.maxY-2.7,w,1,hot ? cream : gold.opacity(0.47))
    }

    func reflection(_ g: inout GraphicsContext, limit: CGFloat) {
        let y = frame.maxY
        let depth = min(6,limit-y)
        guard depth > 1.5 else { return }
        for i in 0..<panels {
            let step = frame.width / CGFloat(panels)
            let x = frame.minX + step * CGFloat(i)
            let color = i % 2 == 0 ? (hot ? gold : paint) : cream
            g.box(x+0.6,y+0.5,step*0.85,depth*0.25,color.opacity(0.34))
            g.box(x+step*0.23,y+depth*0.55,step*0.62,depth*0.23,color.opacity(0.22))
        }
    }
}

struct Steam {
    let area: CGRect
    func progress(_ t: Double, trail: Int) -> CGFloat {
        let phase = t / 4.8 + area.midX * 0.051 + area.midY * 0.024
        return (phase + Double(trail)*0.5).truncatingRemainder(dividingBy:1)
    }

    func draw(_ g: inout GraphicsContext, _ t: Double) {
        guard area.width >= 3, area.height > 14 else { return }
        for i in 0..<2 {
            let u = progress(t,trail:i)
            let y = area.maxY - area.height * (0.04 + 0.5 * u)
            let h = area.height * 0.42
            let a = min(4.2,area.width * 0.37)
            let x = area.midX + (i == 0 ? -1 : 1) * area.width * 0.08
            let drift = a * sin(6.28*u + CGFloat(i))
            var p = Path()
            p.move(to:CGPoint(x:x,y:y))
            p.addCurve(to:CGPoint(x:x+drift*0.6,y:y-h),control1:CGPoint(x:x-a*2,y:y-h*0.38),
                       control2:CGPoint(x:x+a*2,y:y-h*0.66))
            let strength = sin(.pi*u)
            for width in [1.55,0.72] {
                let alpha = (width > 1 ? 0.22 : 0.59) * strength
                let mist = ink(0xFFE8D6)
                let fade = Gradient(colors:[mist.opacity(0),mist.opacity(alpha),mist.opacity(alpha*0.8),mist.opacity(0)])
                g.stroke(p,with:.linearGradient(fade,startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y-h)),
                         lineWidth:a * width)
            }
        }
    }
}

// A blank scroll hangs by a triangular loop. Its full swing fits the spare end space.
struct PaperSign {
    let space: CGRect
    var width: CGFloat { min(22, space.width * 0.8) }
    var height: CGFloat { max(0, min(space.height - 2.6, width * 2.1, 30)) }
    var maxSwing: Double { min(0.09, 0.11 * width / max(1,height)) }
    func angle(_ time: Double) -> Double { sin(time * 1.21 + Double(space.midX)) * maxSwing }

    func draw(_ g: inout GraphicsContext, _ t: Double) {
        let w = width, h = height
        guard w >= 6, h >= 10 else { return }
        g.translateBy(x:space.midX,y:space.minY+1)
        g.rotate(by:.radians(angle(t)))
        let d = h * 0.28
        for s: CGFloat in [-1,1] {
            g.line(.zero,CGPoint(x:s*w*0.41,y:d),gold,1)
        }
        g.wash(CGRect(x:-w*0.44,y:d,width:w*0.88,height:h-d),
               [ink(0xF19B59),cream,ink(0xFFCE83)])
        for y in [d-0.6,h-1.8] {
            g.box(-w*0.5,y,w,1.8,ink(0xDA453B))
        }
    }
}
