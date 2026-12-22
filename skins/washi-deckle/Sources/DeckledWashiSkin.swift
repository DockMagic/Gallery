import DockMagicKit
import SwiftUI

struct DeckledWashiSkin: DockSkin {
    let id = "deckled-washi"
    let name = "Deckled Washi"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Wash.ink.opacity(0.13),
                   text: .black, secondaryText: .black, separator: .black.opacity(0.34))
    }
    func background(_ c: SkinContext) -> some View {
        Sheet(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
              obstacles: c.occupied + [c.separator].compactMap { $0 },
              buttons: [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 },
              active: c.pressedIndex ?? c.hoveredIndex,
              control: control(c), down: c.pressedIndex != nil || c.pressedControl != nil)
    }
    func control(_ c: SkinContext) -> CGRect? {
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
}

struct Grain {
    var seed: UInt64 = 639
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 32) / 4294967296
    }
}

struct Wash: View {
    static let ink = Color(red: 0.105, green: 0.185, blue: 0.49)
    static let bloom = 0.38
    static let dry = 0.82
    let down: Bool
    var body: some View {
        Canvas { g, s in
            // Interleaved pigment pools share a wavy shoreline.
            for layer in 0..<12 {
                let k = CGFloat(layer)
                var p = Path()
                for i in 0..<144 {
                    let a = CGFloat(i) * .pi / 72
                    let ripples = 0.085*sin(5*a+k*0.18) + 0.052*cos(9*a-k*0.24)
                    let edge = 0.97 - 0.024*k + ripples + 0.016*sin(21*a+k)
                    let x = cos(a)*edge + 0.04*sin(k)
                    let y = sin(a)*edge + 0.06*cos(k)
                    let q = CGPoint(x:s.width*(0.5+0.46*x), y:s.height*(0.5+0.45*y))
                    if i == 0 { p.move(to:q) } else { p.addLine(to:q) }
                }
                p.closeSubpath()
                g.fill(p, with:.color(Self.ink.opacity(layer < 5 ? 0.055 : 0.027)))
                if layer == 2 || layer == 5 {
                    g.stroke(p, with:.color(Self.ink.opacity(0.105)), lineWidth:0.85)
                }
            }
        }.opacity(down ? 1 : 0.86)
    }
}

struct Sheet: View {
    let size: CGSize
    let side: Bool
    let tiles, obstacles, buttons: [CGRect]
    let active: Int?
    let control: CGRect?
    let down: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let outline = deckle(size)
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                g.fill(outline, with:.linearGradient(Gradient(colors:[
                    Color(red:1,green:0.978,blue:0.916),
                    Color(red:0.964,green:0.92,blue:0.825)]),
                    startPoint:.zero,endPoint:CGPoint(x:s.width*0.32,y:s.height)))
                g.clip(to:outline)
                pulp(&g,s)
                for r in tiles + buttons {
                    g.fill(Path(roundedRect:r,cornerRadius:6),with:.color(.white.opacity(0.17)))
                }
                flowers(&g,s)
            }
            ZStack(alignment:.topLeading) {
                ForEach(Array((tiles + buttons).enumerated()), id: \.offset) { i,r in
                    if i < tiles.count ? active == i : control == r {
                        Wash(down:down)
                            .frame(width:r.width+6,height:r.height+6)
                            .transition(reduce ? .identity : .asymmetric(
                                insertion:.scale(scale:0.52).combined(with:.opacity).animation(.easeOut(duration:Wash.bloom)),
                                removal:.scale(scale:1.08).combined(with:.opacity).animation(.easeOut(duration:Wash.dry))))
                            .position(x:r.midX,y:r.midY)
                    }
                }
            }
            .frame(width:size.width,height:size.height,alignment:.topLeading)
            .animation(reduce ? nil : .easeOut(duration:Wash.bloom),value:active)
            .animation(reduce ? nil : .easeOut(duration:Wash.bloom),value:control)
            .clipShape(outline)
            outline.stroke(.white.opacity(0.68),lineWidth:0.9)
        }.frame(width:size.width,height:size.height)
    }

    func deckle(_ s:CGSize) -> Path {
        var rng = Grain()
        var path = Path()
        let w = s.width, h = s.height
        for side in 0..<4 {
            let length = side % 2 == 0 ? w : h
            let count = max(1,Int(length*1.6))
            var wander: CGFloat = 0
            for i in 0...count {
                wander = 0.87*wander + (rng.next()-0.5)*1.18
                let t = 3 + (length-6)*CGFloat(i)/CGFloat(count)
                let d = i == 0 || i == count ? 3 : min(5.4,max(0.7,2.9+wander+1.55*(rng.next()-0.5)))
                let q:CGPoint
                switch side {
                case 0: q = CGPoint(x:t,y:d)
                case 1: q = CGPoint(x:w-d,y:t)
                case 2: q = CGPoint(x:w-t,y:h-d)
                default: q = CGPoint(x:d,y:h-t)
                }
                if side == 0 && i == 0 { path.move(to:q) } else { path.addLine(to:q) }
            }
        }
        path.closeSubpath()
        return path
    }

    func pulp(_ g:inout GraphicsContext,_ s:CGSize) {
        var rng = Grain()
        let bark = Color(red:0.47,green:0.31,blue:0.13)
        for layer in 0..<6 {
            var p = Path()
            let long = layer >= 4
            for _ in 0..<Int(s.width*s.height/(long ? 365 : 19)) {
                let x = rng.next()*s.width, y = rng.next()*s.height
                let a = rng.next()*6.28
                let length = long ? 10+24*rng.next() : 1+5*rng.next()
                let dx = length*cos(a), dy = length*sin(a)
                let bend = (rng.next()-0.5)*0.65
                p.move(to:CGPoint(x:x,y:y))
                p.addQuadCurve(to:CGPoint(x:x+dx,y:y+dy),
                    control:CGPoint(x:x+dx*0.48-dy*bend,y:y+dy*0.48+dx*bend))
            }
            let pigment = layer%2 == 0 ? bark.opacity(long ? 0.21 : 0.085) : Color.white.opacity(long ? 0.85 : 0.58)
            g.stroke(p,with:.color(pigment),lineWidth:long ? 0.74 : 0.52)
        }
    }

    func flowers(_ g:inout GraphicsContext,_ s:CGSize) {
        for (i,box) in flowerSites().enumerated() {
            var flower = g
            flower.translateBy(x:box.midX,y:box.midY)
            let d = box.width
            flower.rotate(by:.degrees(Double(i)*43-14))
            let rose = Color(red:0.72,green:0.31,blue:0.28)
            let violet = Color(red:0.38,green:0.34,blue:0.59)
            for j in 0..<5 {
                flower.rotate(by:.degrees(j == 2 ? 78 : 71))
                let length = d * (j == 3 ? 0.42 : 0.49)
                var petal = Path()
                petal.move(to:.zero)
                petal.addCurve(to:CGPoint(x:0,y:-length),
                    control1:CGPoint(x:-0.09*d,y:-0.08*d),
                    control2:CGPoint(x:-0.31*d,y:-length))
                petal.addCurve(to:.zero,
                    control1:CGPoint(x:0.26*d,y:-length),
                    control2:CGPoint(x:0.15*d,y:-0.18*d))
                flower.fill(petal,with:.color((i%2 == 0 ? rose : violet).opacity(j%2 == 0 ? 0.74 : 0.6)))
            }
            flower.fill(Path(ellipseIn:CGRect(x:-0.125*d,y:-0.125*d,width:d*0.25,height:d*0.25)),
                        with:.color(Color(red:0.72,green:0.46,blue:0.12)))
        }
    }

    func flowerSites() -> [CGRect] {
        let length = side ? size.height : size.width
        let breadth = side ? size.width : size.height
        let safe = CGRect(origin:.zero,size:size).insetBy(dx:5.5,dy:5.5)
        var sites = [CGRect]()
        let targets: [CGFloat] = side ? [0,1] : [0.93,0.21,0.64]
        for (i,t) in targets.enumerated() {
            let along = length*t
            let across = breadth * (i == 0 ? 0.26 : 0.73)
            var best: CGRect?
            var score = CGFloat.infinity
            // Try the margins of each occupied frame, including the control ends.
            let oriented = obstacles.map { side ? CGRect(x:$0.minY,y:$0.minX,width:$0.height,height:$0.width) : $0 }
            for d in stride(from:CGFloat(12),through:7.5,by:-0.5) {
                let pad = d/2+0.25
                var xs = [along, 5.5+d/2,length-5.5-d/2]
                for r in oriented { xs += [r.minX-pad,r.maxX+pad] }
                for x in xs {
                    let cost = abs(x-along) + (12-d)*7
                    if cost >= score || sites.contains(where:{ abs((side ? $0.midY : $0.midX)-x) < min(110,length*0.26) }) { continue }
                    for y in [across,breadth/2,5.5+d/2,breadth-5.5-d/2] {
                        let box = CGRect(x:(side ? y : x)-d/2,y:(side ? x : y)-d/2,width:d,height:d)
                        let rank = cost + abs(y-across)*0.45
                        if rank < score && safe.contains(box) && !obstacles.contains(where:{ $0.intersects(box) }) {
                            best = box
                            score = rank
                        }
                    }
                }
            }
            if let best { sites.append(best) }
        }
        if side, let first = sites.first, first.midY < 24 {
            let other = CGRect(x:size.width-first.maxX,y:first.minY,width:first.width,height:first.height)
            if safe.contains(other) && !(obstacles+sites).contains(where:{ $0.intersects(other.insetBy(dx:-1,dy:-1)) }) {
                sites.insert(other,at:1)
            }
        }
        return sites
    }
}
