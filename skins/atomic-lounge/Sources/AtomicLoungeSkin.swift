import DockMagicKit
import SwiftUI

let ivory = Color(red: 1, green: 0.94, blue: 0.79)
let honey = Color(red: 1, green: 0.74, blue: 0.19)
let tomato = Color(red: 1, green: 0.34, blue: 0.23)
let mint = Color(red: 0.19, green: 0.8, blue: 0.72)

struct AtomicLoungeSkin: DockSkin {
    let id = "atomic-lounge"
    let name = "Atomic Lounge"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 2) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: ivory.opacity(0.07), pressed: honey.opacity(0.14),
                   selected: mint.opacity(0.12), text: ivory, secondaryText: ivory.opacity(0.86),
                   separator: ivory.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View {
        let room = Room(c)
        return ZStack {
            Canvas { g, _ in room.paint(&g) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in room.move(&g, t) }
            }
        }
    }
}

struct Ornament {
    let box: CGRect
    let star: Bool
    let ink: Color

    func draw(_ context: GraphicsContext, _ time: Double) {
        var g = context
        g.translateBy(x: box.midX, y: box.midY)
        g.scaleBy(x: box.width / 20, y: box.height / 20)
        if star {
            g.rotate(by: .radians(Room.phase(time, 96)))
            var rays = Path()
            for i in 0..<4 {
                let a = Double(i) * .pi / 4
                let r = i.isMultiple(of: 2) ? 9.35 : 6.8
                rays.move(to: CGPoint(x: -cos(a)*r, y: -sin(a)*r))
                rays.addLine(to: CGPoint(x: cos(a)*r, y: sin(a)*r))
            }
            g.stroke(rays, with: .color(ink), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
            g.fill(Path(ellipseIn: CGRect(x:-2.5,y:-2.5,width:5,height:5)), with:.color(ink))
        } else {
            // A bent, round-ended ribbon with a deep inner scoop.
            if box.width > box.height { g.rotate(by: .degrees(-90)) }
            var p = Path()
            p.move(to: CGPoint(x:-9,y:-8))
            p.addCurve(to:CGPoint(x:7,y:-5),control1:CGPoint(x:-10,y:-12),control2:CGPoint(x:3,y:-7))
            p.addCurve(to:CGPoint(x:3,y:9),control1:CGPoint(x:11,y:-3),control2:CGPoint(x:6,y:6))
            p.addCurve(to:CGPoint(x:0,y:7),control1:CGPoint(x:1,y:10),control2:CGPoint(x:-1,y:10))
            p.addCurve(to:CGPoint(x:-2,y:-3),control1:CGPoint(x:2,y:1),control2:CGPoint(x:2,y:-1))
            p.addCurve(to:CGPoint(x:-9,y:-8),control1:CGPoint(x:-5,y:-5),control2:CGPoint(x:-9,y:-6))
            p.closeSubpath()
            g.fill(p, with: .color(ink))
        }
    }
}

extension Path {
    mutating func addLineOrMove(_ point: CGPoint) {
        if isEmpty { move(to: point) } else { addLine(to: point) }
    }
}

struct Room {
    let bounds: CGRect
    let tiles: [CGRect]
    let focus: CGRect?
    let foot: CGFloat
    let rail: CGFloat
    let margin: CGFloat
    var tracks: [Track] = []
    var art: [Ornament] = []

    init(_ c: SkinContext) {
        let w = c.size.width, h = c.size.height
        bounds = CGRect(origin: .zero, size: c.size)
        tiles = c.tiles
        let index = c.pressedIndex ?? c.hoveredIndex
        focus = index.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let blocks = c.occupied + [c.separator].compactMap { $0 }
        let space = max(0, h - (blocks.map(\.maxY).max() ?? 0))
        rail = min(7, space)
        foot = min(8, h * 0.16)
        let lower = blocks.filter { $0.maxY > h-space-min(8,h*0.16) }
        margin = max(0,min(8, w/5,lower.map { min($0.minX,w-$0.maxX) }.min() ?? 8))
        let wall = CGRect(x: 0, y: 0, width: w, height: h-rail)
        func fit(_ area: CGRect, _ star: Bool, _ color: Color) -> Ornament? {
            let r = area.intersection(wall).insetBy(dx:0.25,dy:0.6)
            guard !r.isNull, min(r.width,r.height) >= 5.4 else { return nil }
            let width = min(r.width, 30)
            let height = min(r.height, 30, width * (star ? 3.6 : 3.8))
            let box = CGRect(x:r.midX-width/2,y:r.midY-height/2,width:width,height:height)
            guard !blocks.contains(where: { $0.intersects(box) }) else { return nil }
            return Ornament(box:box, star:star, ink:color)
        }
        if c.edge == .bottom {
            var start: CGFloat = 0
            let end = min(c.addButton?.minX ?? w,c.settingsButton?.minX ?? w)
            let slots = c.tiles + [c.separator].compactMap { $0 } + [CGRect(x:end,y:0,width:0,height:0)]
            for (i,r) in slots.enumerated() {
                let gap = r.minX-start
                if gap >= 7 || i % 2 == 0 {
                    let star = i == slots.count-1 || (i > 0 && i.isMultiple(of:4) && i < tiles.count)
                    let color = star ? (i < tiles.count ? tomato : honey) : [tomato,mint,tomato][(i/2)%3]
                    let area = CGRect(x:start,y:0,width:max(0,gap),height:i == 0 ? h-foot-rail : h-rail)
                    if let mark = fit(area,star,color) { art.append(mark) }
                }
                start = r.maxX
            }
            if let x = [c.settingsButton,c.addButton].compactMap({$0?.maxX}).max(),
               let mark = fit(CGRect(x:x,y:0,width:w-x,height:h-foot-rail),false,mint) {
                art.append(mark)
            }
        } else {
            let top = c.tiles.first?.minY ?? c.separator?.minY ?? 18
            let pin = c.pinButton ?? CGRect(x:w/2,y:0,width:0,height:0)
            art = [
                fit(CGRect(x:0,y:0,width:pin.minX,height:top),true,honey),
                fit(CGRect(x:pin.maxX,y:0,width:w-pin.maxX,height:top),false,tomato)
            ].compactMap { $0 }
            if let a = c.addButton, let b = c.settingsButton {
                let x = min(a.minX,b.minX), z = max(a.maxX,b.maxX)
                let y = c.tiles.last?.maxY ?? a.minY
                art += [fit(CGRect(x:0,y:y,width:x,height:h-foot-rail-y),false,mint),
                        fit(CGRect(x:z,y:y,width:w-z,height:h-foot-rail-y),true,tomato)].compactMap { $0 }
            }
        }
        if let f = focus {
            tracks = [-1.0,1.0].map { Track(f,$0) }
            let exclusion = f.insetBy(dx:-3,dy:-3)
            art = art.compactMap { mark in
                var box = mark.box
                guard box.intersects(exclusion) else { return mark }
                if box.maxX <= f.minX { box.size.width = exclusion.minX-box.minX }
                else if box.minX >= f.maxX {
                    box.size.width = box.maxX-exclusion.maxX
                    box.origin.x = exclusion.maxX
                } else if box.maxY <= f.minY { box.size.height = exclusion.minY-box.minY }
                else { return nil }
                guard min(box.width,box.height) >= 5 else { return nil }
                if box.height > box.width * 3.8 {
                    box = box.insetBy(dx:0,dy:(box.height-box.width*3.8)/2)
                }
                return Ornament(box:box,star:mark.star,ink:mark.ink)
            }
        }
    }

    func paint(_ g: inout GraphicsContext) {
        let w = bounds.width, h = bounds.height
        let y = h-rail

        var wall = Path(CGRect(x:0,y:0,width:w,height:h-foot))
        wall.addRect(CGRect(x:margin,y:h-foot,width:w-margin*2,height:foot))
        g.fill(wall, with:.linearGradient(Gradient(colors:[
            Color(red:0.025,green:0.31,blue:0.32),Color(red:0.015,green:0.18,blue:0.22),
            Color(red:0.045,green:0.34,blue:0.33)]),startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
        for r in tiles {
            g.fill(Path(roundedRect:r.insetBy(dx:2.5,dy:2),cornerRadius:8),with:.color(Color.black.opacity(0.16)))
        }
        func walnut(_ rect: CGRect) {
            let top = rect.minY, depth = rect.height
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[
                Color(red:0.99,green:0.74,blue:0.44),Color(red:0.76,green:0.41,blue:0.2),
                Color(red:0.56,green:0.25,blue:0.1),Color(red:0.31,green:0.12,blue:0.06)]),
                startPoint:CGPoint(x:0,y:top),endPoint:CGPoint(x:0,y:rect.maxY)))
            for i in 0...Int(rect.width/42) {
                let x = rect.minX + Double(i)*42
                let length = min(42,rect.maxX-x)
                var grain = Path()
                grain.move(to:CGPoint(x:x,y:top+depth*0.53))
                grain.addCurve(to:CGPoint(x:x+length,y:top+depth*0.53),
                    control1:CGPoint(x:x+length*0.36,y:top+depth*0.04),
                    control2:CGPoint(x:x+length*0.48,y:top+depth*0.95))
                g.stroke(grain,with:.color(Color.black.opacity(0.42)),lineWidth:0.75)
                g.stroke(grain.offsetBy(dx:0,dy:0.8),with:.color(ivory.opacity(0.48)),lineWidth:0.6)
            }
        }
        walnut(CGRect(x:margin,y:y,width:w-2*margin,height:rail))
        for right in [false,true] {
            let x = right ? w-margin : 0
            guard margin >= 4 else { continue }
            let post = right ? x : x+margin-1.8
            g.fill(Path(CGRect(x:post,y:y-foot,width:1.8,height:foot+rail)),with:.color(Color(red:0.66,green:0.34,blue:0.16)))
            walnut(CGRect(x:x,y:y-foot,width:margin,height:rail))
            let tip = x + margin*(right ? 0.76 : 0.24)
            var leg = Path()
            leg.move(to:CGPoint(x:x+0.4,y:h-foot))
            leg.addLine(to:CGPoint(x:x+margin-0.4,y:h-foot))
            leg.addLine(to:CGPoint(x:tip+1.4,y:h))
            leg.addLine(to:CGPoint(x:tip-1.4,y:h))
            leg.closeSubpath()
            g.fill(leg,with:.linearGradient(Gradient(colors:[Color(red:0.53,green:0.21,blue:0.09),
                Color(red:0.95,green:0.61,blue:0.31)]),startPoint:CGPoint(x:x,y:h-foot),endPoint:CGPoint(x:x,y:h)))
        }
        for item in art where !item.star { item.draw(g,0) }
    }

    static func phase(_ time: Double, _ period: Double) -> Double {
        let remainder = time.truncatingRemainder(dividingBy:period)
        return (remainder < 0 ? remainder + period : remainder) * 2 * .pi / period
    }

    // Slightly squared ellipses keep the return arcs out of the text corners.
    static func orbit(_ r: CGRect, _ a: Double, _ direction: Double) -> CGPoint {
        func curve(_ v: Double) -> Double { copysign(pow(abs(v),0.48),v) }
        let x = curve(cos(a)), y = curve(sin(a))
        return CGPoint(x:r.midX + x*(r.width/2 + 0.35) + direction*y*1.18,
                       y:r.midY + y*(r.height/2 + 0.35) - direction*x*1.18)
    }

    func move(_ g: inout GraphicsContext, _ time: Double) {
        for item in art where item.star { item.draw(g,time) }
        
        guard let tile = focus else { return }
        for track in tracks {
            let s = track.sign
            g.stroke(track.path,with:.color(s < 0 ? mint : honey),lineWidth:1.05)
            let p = track.point(time)
            let x = min(bounds.width-3.5,max(3.5,min(tile.maxX-0.65,max(tile.minX+0.65,p.x))))
            let y = min(bounds.height-rail-3.5,max(3.5,min(tile.maxY-0.65,max(tile.minY+0.65,p.y))))
            let bead = Path(ellipseIn:CGRect(x:x-3,y:y-3,width:6,height:6))
            g.fill(bead,with:.color(s < 0 ? tomato : honey))
            g.stroke(bead,with:.color(ivory),lineWidth:1)
        }
    }
}

struct Track {
    let sign: Double
    var path = Path()
    var points: [CGPoint] = []
    var lengths: [Double] = [0]

    init(_ tile: CGRect, _ direction: Double) {
        sign = direction
        for i in 0...128 {
            let p = Room.orbit(tile,Double(i) * .pi / 64,direction)
            if let q = points.last {
                lengths.append(lengths[i-1] + hypot(p.x-q.x,p.y-q.y))
            }
            points.append(p)
            path.addLineOrMove(p)
        }
        path.closeSubpath()
    }

    func point(_ time: Double) -> CGPoint {
        let fraction = Room.phase(time + (sign < 0 ? 10 : 2), 16) / (2 * .pi)
        let distance = fraction * lengths[128]
        let i = lengths.firstIndex { $0 > distance } ?? 128
        let u = (distance-lengths[i-1]) / (lengths[i]-lengths[i-1])
        let a = points[i-1], b = points[i]
        return CGPoint(x:a.x+(b.x-a.x)*u,y:a.y+(b.y-a.y)*u)
    }
}
