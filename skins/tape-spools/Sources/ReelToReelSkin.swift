import DockMagicKit
import SwiftUI

struct ReelToReelSkin: DockSkin {
    let id = "reel-to-reel"
    let name = "Reel to Reel"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.65))
    }

    func background(_ c: SkinContext) -> some View {
        let deck = Deck(c)
        return ZStack {
            Canvas { g, _ in deck.panel(&g) }
            Canvas { g, _ in deck.plates(&g) }
            DMAnimation(c,fps:8) { t in
                Canvas { g,_ in deck.hardware.draw(&g,Double(t)) }
            }
        }
    }
}

let steel = [Color(white: 0.52), Color.white, Color(white: 0.63), Color(white: 0.91), Color(white: 0.42)]
let oxide = Color(red: 0.72, green: 0.34, blue: 0.17)
let hot = Color(red: 1, green: 0.21, blue: 0.12)

func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x:x-w/2, y:y-h/2, width:w, height:h)
}
func metal(_ r: CGRect) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:steel), startPoint: r.origin, endPoint: CGPoint(x:r.maxX,y:r.maxY))
}
func angle(_ t: Double, _ takeUp: Bool) -> Double {
    -t * (takeUp ? 0.39 : 0.33) + (takeUp ? 0.52 : 0)
}
func needle(_ t: Double) -> Double {
    0.12 + 0.32*sin(2.4*t) + 0.14*sin(4.1*t)
}

struct Deck {
    let c: SkinContext
    let side: Bool
    let bounds: CGRect
    let hardware: Hardware
    let active: CGRect?
    init(_ context: SkinContext) {
        hardware = Hardware(context)
        c = context
        let vertical = context.edge != .bottom
        side = vertical
        let b = CGRect(origin:.zero,size:context.size)
        bounds = b
        let index = context.pressedIndex ?? context.hoveredIndex
        active = index.flatMap { context.tiles.indices.contains($0) ? context.tiles[$0] : nil }
    }

    func panel(_ g: inout GraphicsContext) {
        let b = bounds
        g.fill(Path(b),with:.linearGradient(Gradient(colors:[Color(white:0.21),Color(white:0.065),Color(white:0.15)]),startPoint:.zero,endPoint:CGPoint(x:0,y:b.height)))
        // Irregular short fractures in the enamel.
        var seed: UInt64 = 157
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 48)/65536
        }
        for column in 0..<Int(ceil(b.width/32)) {
            for row in 0..<Int(ceil(b.height/32)) {
                var cracks = Path()
                for _ in 0..<64 {
                    let x = CGFloat(column)*32+random()*32, y = CGFloat(row)*32+random()*32
                    cracks.move(to:CGPoint(x:x-2*random(),y:y-2))
                    cracks.addLine(to:CGPoint(x:x,y:y))
                    cracks.addLine(to:CGPoint(x:x+3*random(),y:y+random()))
                    cracks.move(to:CGPoint(x:x,y:y))
                    cracks.addLine(to:CGPoint(x:x-random(),y:y+2*random()))
                }
                g.stroke(cracks,with:.color(.black.opacity(0.64)),lineWidth:0.65)
                g.translateBy(x:0,y:0.6)
                g.stroke(cracks,with:.color(.white.opacity(0.14)),lineWidth:0.45)
                g.translateBy(x:0,y:-0.6)
            }
        }
        g.stroke(Path(roundedRect:b.insetBy(dx:0.8,dy:0.8),cornerRadius:5.3),with:metal(b),lineWidth:1.6)
        tape(&g)
        hardware.thread(&g)
    }

    func tape(_ g: inout GraphicsContext) {
        let reverse = c.edge == .right
        let edge = side ? (reverse ? 3.5 : bounds.width-3.5) : bounds.height-3.5
        func point(_ u: CGFloat, _ offset: CGFloat) -> CGPoint {
            let v = edge + (reverse ? offset : -offset)
            return side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
        }
        let lo = c.tiles.first.map { side ? $0.minY + 5 : $0.minX + 5 } ?? 6
        let hi = (side ? bounds.height : bounds.width)-6
        guard hi>lo else { return }
        var stops = [lo]
        for (i,tile) in c.tiles.enumerated() {
            let end = side ? tile.maxY : tile.maxX
            let next = c.tiles.dropFirst(i+1).first
            let start = next.map { side ? $0.minY : $0.minX } ?? (end+4)
            let u = (end+start)/2
            if u-stops.last! > 14 && hi-u>12 { stops.append(u) }
        }
        stops.append(hi)
        for (l,r) in zip(stops,stops.dropFirst()) {
            let lit = active.map { side ? ($0.maxY > l && $0.minY < r-3) : ($0.maxX > l && $0.minX < r-3) } ?? false
            var band = Path()
            band.move(to:point(l,0))
            band.addQuadCurve(to:point(r,0),control:point((l+r)/2,lit ? 0 : 4.2))
            g.stroke(band,with:.color(.black),lineWidth:4)
            g.stroke(band,with:.color(lit ? .orange : oxide),lineWidth:lit ? 3.8 : 3.2)
            g.stroke(band,with:.color(.white.opacity(lit ? 0.9 : 0.24)),lineWidth:lit ? 1.55 : 0.85)
        }
        for u in stops {
            let p = point(u,2.7)
            let r = box(p.x,p.y,8,8)
            if (hardware.frames + [c.addButton,c.settingsButton,c.separator,c.pinButton].compactMap({$0})).contains(where:{$0.intersects(r)}) { continue }
            g.fill(Path(ellipseIn:r),with:metal(r))
            g.fill(Path(ellipseIn:r.insetBy(dx:2,dy:2)),with:.color(.black))
        }
    }

    func lampCenter(_ tile: CGRect) -> CGPoint {
        let y = max(5.5,tile.minY)
        let parts = [c.pinButton,c.separator,c.settingsButton,c.addButton].compactMap { $0 } + hardware.frames
        for x in [tile.midX,tile.maxX-9,tile.minX+9] {
            if !parts.contains(where: { $0.intersects(box(x,y,12,12)) }) {
                return CGPoint(x:x,y:y)
            }
        }
        return CGPoint(x:tile.midX,y:tile.minY+6)
    }

    func plates(_ g: inout GraphicsContext) {
        for tile in c.tiles {
            let on = tile == active
            let path = Path(roundedRect:tile,cornerRadius:6)
            g.fill(path,with:.color(.black.opacity(0.52)))
            if on {
                g.fill(path,with:.color(hot.opacity(c.pressedIndex == nil ? 0.16 : 0.26)))
                g.stroke(path,with:.color(hot.opacity(0.38)),lineWidth:4)
                g.stroke(path,with:.color(hot),lineWidth:1.8)
                let center = lampCenter(tile)
                let x = center.x, y = center.y
                let lamp = box(x,y,11,11)
                g.fill(Path(ellipseIn:lamp),with:metal(lamp))
                g.fill(Path(ellipseIn:box(x,y,9,9)),with:.color(.black))
                g.fill(Path(ellipseIn:box(x,y,8,8)),with:.radialGradient(Gradient(colors:[.white,hot,.red,Color(red:0.6,green:0,blue:0)]),center:CGPoint(x:x-1,y:y-1),startRadius:0,endRadius:5))
            } else {
                g.stroke(path,with:.color(.white.opacity(0.19)),lineWidth:0.75)
            }
        }
        if side {
            var strip = g
            let x: CGFloat = c.edge == .right ? 1.6 : bounds.width-5.6
            strip.clip(to:Path(CGRect(x:x,y:0,width:4,height:bounds.height)))
            tape(&strip)
        }
        for (r,on) in [(c.addButton,c.hoveredControl == .add),(c.settingsButton,c.hoveredControl == .settings),(c.pinButton,c.hoveredControl == .pin)] {
            if let r {
                let p = Path(roundedRect:r,cornerRadius:4)
                g.fill(p,with:.color(on ? hot.opacity(0.36) : .black.opacity(0.56)))
                g.stroke(p,with:.color(on ? hot : .white.opacity(0.25)),lineWidth:1)
            }
        }
    }
}

struct Hardware {
    let side, right: Bool
    let bounds: CGRect
    var reels: [CGRect] = []
    var meter: CGRect?
    var frames: [CGRect] { reels + [meter].compactMap { $0 } }
    let blocked: [CGRect]

    init(_ c: SkinContext) {
        side = c.edge != .bottom
        right = c.edge == .right
        bounds = CGRect(origin:.zero,size:c.size)
        blocked = c.occupied + [c.separator].compactMap { $0 }
        let area = bounds.insetBy(dx:1.8,dy:1.8)
        // Subtract all occupied frames, retaining maximal empty rectangles.
        func gaps(_ obstacles:[CGRect]) -> [CGRect] {
            var spaces = [area]
            for obstacle in obstacles {
                let cut = obstacle.insetBy(dx:-0.45,dy:-0.45)
                var next: [CGRect] = []
                for s in spaces {
                    if !s.intersects(cut) { next.append(s); continue }
                    let hit = s.intersection(cut)
                    let pieces = [
                        s.divided(atDistance:hit.minX-s.minX,from:.minXEdge).slice,
                        s.divided(atDistance:s.maxX-hit.maxX,from:.maxXEdge).slice,
                        s.divided(atDistance:hit.minY-s.minY,from:.minYEdge).slice,
                        s.divided(atDistance:s.maxY-hit.maxY,from:.maxYEdge).slice
                    ]
                    for p in pieces where p.width >= 9 && p.height >= 8 {
                        if !next.contains(where:{$0.contains(p)}) { next.append(p) }
                    }
                }
                spaces = next
            }
            return spaces
        }
        let vertical = side
        let length = vertical ? area.height : area.width
        func along(_ r:CGRect) -> CGFloat { vertical ? r.midY : r.midX }
        for end in [false,true] {
            let options = gaps(blocked+reels).compactMap { s -> CGRect? in
                let d = min(68,s.width,s.height)
                guard d >= 10 else { return nil }
                let x = vertical ? s.maxX-d/2 : (end ? s.maxX-d/2 : s.minX+d/2)
                let y = vertical ? (end ? s.maxY-d/2 : s.minY+d/2) : s.minY+d/2
                return box(x,y,d,d)
            }
            func score(_ r:CGRect) -> CGFloat {
                let u = along(r)/max(1,length)
                return r.width + (end && !vertical ? min(5,abs(r.midX - (reels.first?.midX ?? r.midX)) * 0.2) : 0) + (end ? u : 1-u)*18
            }
            if let best = options.max(by:{score($0)<score($1)}) { reels.append(best) }
        }
        meter = gaps(blocked+reels).compactMap { s -> CGRect? in
            let w = min(s.width,s.height*1.46,64)
            return w >= 12 ? box(s.midX,s.midY,w,w/1.46) : nil
        }.max { $0.width < $1.width }
    }

    func thread(_ g: inout GraphicsContext) {
        var mask = Path(bounds)
        for r in blocked + [meter].compactMap({$0}) { mask.addRect(r) }
        var tape = g
        tape.clip(to:mask,style:FillStyle(eoFill:true))
        for reel in reels {
            let x = reel.midX, y = reel.midY
            var path = Path()
            path.move(to:CGPoint(x:x,y:y))
            if side {
                let edge = right ? 3.5 : bounds.maxX-3.5
                path.addLine(to:CGPoint(x:edge,y:y))
                path.addLine(to:CGPoint(x:edge,y:y < bounds.midY ? min(y+22,bounds.midY) : y))
            } else {
                path.addLine(to:CGPoint(x:x,y:bounds.maxY-3.5))
            }
            tape.stroke(path,with:.color(oxide),style:StrokeStyle(lineWidth:2.6,lineJoin:.round))
            tape.stroke(path,with:.color(.orange.opacity(0.6)),lineWidth:0.65)
        }
    }

    func draw(_ g: inout GraphicsContext,_ t:Double) {
        for (i,r) in frames.enumerated() {
            var part = g
            part.translateBy(x:r.minX-2,y:r.minY-2.5)
            let size = CGSize(width:r.width+4,height:r.height+5)
            let m = Mechanism(size:size,side:side,right:right)
            if i < reels.count { m.reel(&part,t,i==1) }
            else {
                part.translateBy(x:m.center.x,y:m.center.y)
                part.scaleBy(x:r.width/m.dialWidth,y:r.width/m.dialWidth)
                part.translateBy(x:-m.center.x,y:-m.center.y)
                m.dial(&part,t)
            }
        }
    }
}
