import DockMagicKit
import SwiftUI

private func paint(_ hex: Int, _ to: Int? = nil, _ t: CGFloat = 0) -> Color {
    func channel(_ shift: Int) -> Double {
        let a = Double((hex >> shift) & 255)
        let b = Double(((to ?? hex) >> shift) & 255)
        return (a + (b - a) * t) / 255
    }
    return Color(red: channel(16), green: channel(8), blue: channel(0))
}

struct CubistFacetsSkin: DockSkin {
    let id = "cubist-facets"
    let name = "Cubist Facets"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: paint(0x9C602D).opacity(0.08),
                   text: paint(0x301C12), secondaryText: paint(0x553721), separator: paint(0x523723))
    }
    func background(_ c: SkinContext) -> some View { Studio(c: c) }
}

private func plane(_ points: [CGPoint]) -> Path {
    Path { p in
        p.addLines(points)
        p.closeSubpath()
    }
}

private struct Studio: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack(alignment: .topLeading) {
            Ground(side: c.edge != .bottom,
                   controls: [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 })
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let over = c.hoveredIndex == i || down
                Panel(side: c.edge != .bottom, turn: over ? 1 : 0, depth: down ? 1 : 0)
                    .frame(width: r.width, height: r.height)
                    .animation(reduced ? nil : .easeInOut(duration: 0.55), value: over)
                    .animation(reduced ? nil : .easeOut(duration: 0.14), value: down)
                    .overlay { DryPaint(side: c.edge != .bottom, seed: UInt64(i+1)) }
                    .offset(x: r.minX, y: r.minY)
            }
        }
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }
}

// Seeded locally so the pigment stays put during resizing and hover.
private struct Bristle {
    var seed: UInt64
    mutating func sample(_ low: CGFloat, _ high: CGFloat) -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return low + (high-low)*CGFloat(seed >> 40)/16777216
    }
}

private struct Ground: View {
    let side: Bool
    let controls: [CGRect]
    var body: some View {
        Canvas { g, size in
            let d = side ? size.width : size.height
            let length = side ? size.height : size.width
            guard d > 0 else { return }
            func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                side ? CGPoint(x: v, y: u) : CGPoint(x: u, y: v)
            }
            let k = min(d, length)
            let rim = plane([point(0,k*0.23),point(k*0.14,0),point(length-k*0.29,0),
                             point(length,k*0.12),point(length,d-k*0.27),point(length-k*0.1,d),
                             point(k*0.24,d),point(0,d-k*0.13)])
            g.clip(to: rim)
            g.fill(rim, with: .color(paint(0x936344)))
            let inks = [0x505B61,0xD2AB71,0x71412B,0xB88148,0x889295,0x47332A,0xE5C999,0x946544,0x39444B]
            // Independent runs along the two edges, with skewed planes
            // extending across the middle and a second translucent pass.
            for pass in 0..<4 {
                var brush = Bristle(seed: UInt64(513 + 79*pass))
                var x = -d
                let glaze = pass >= 2
                let origin = pass % 2 == 0 ? 0 : d
                let direction: CGFloat = origin == 0 ? 1 : -1
                while x < length+d {
                    let width = d * brush.sample(0.18, glaze ? 0.94 : 0.7)
                    let skew = d * brush.sample(-0.84,0.84)
                    let reach = d * direction * brush.sample(0.42,1.1)
                    let tip = x+skew
                    let shape = plane([point(x-width*0.35,origin),point(x+width,origin),
                                       point(tip+width*brush.sample(0,1.3),origin+reach),
                                       point(tip,origin+reach*brush.sample(0.38,0.92))])
                    let hue = inks[Int(brush.sample(0,CGFloat(inks.count)))]
                    g.fill(shape, with: .color(paint(hue).opacity(glaze ? brush.sample(0.22,0.55) : 1)))
                    x += width * (glaze ? 1.45 : 0.87)
                }
            }
            for edge in 0...1 {
                var brush = Bristle(seed: UInt64(921+edge))
                var x: CGFloat = 0
                let origin = edge == 0 ? 0 : d
                let sign: CGFloat = edge == 0 ? 1 : -1
                while x < length {
                    let slope = brush.sample(-1.9,1.9)
                    let ink = brush.sample(0,1) < 0.5 ? 0x271B15 : 0xFFF1CA
                    var path = Path()
                    let count = Int(brush.sample(4,12))
                    for _ in 0..<count {
                        let y = brush.sample(-0.11,0.09)*d
                        let run = d*brush.sample(0.1,0.48)
                        let end = x+run*(slope+brush.sample(-0.12,0.12))
                        let thick = brush.sample(0.012,0.031)*d
                        let mid = (x+end)/2 + brush.sample(-0.012,0.012)*d
                        let level = origin+sign*(y+run/2)
                        path.addPath(plane([point(x,origin+sign*y),point(mid+thick,level),
                                            point(end,origin+sign*(y+run)),point(mid,level)]))
                        x += d*brush.sample(0.012,0.059)
                    }
                    g.fill(path, with: .color(paint(ink).opacity(brush.sample(0.53,0.88))))
                    x += d*brush.sample(0.09,0.49)
                }
            }
            // Glaze the two ends, keeping the underlying planes continuous.
            for start in [true,false] {
                let group = controls.filter { ((side ? $0.midY : $0.midX) < length/2) == start }
                guard !group.isEmpty else { continue }
                let span = group.reduce(CGRect.null) { $0.union($1) }
                let edge = start ? 0 : length
                let stop = start ? (side ? span.maxY : span.maxX) : (side ? span.minY : span.minX)
                let delta = (start ? 1 : -1)*d*0.16
                let wash = plane([point(edge,0),point(stop+delta,0),point(stop,d),point(edge,d)])
                g.fill(wash, with: .color(paint(0xFFE6B9).opacity(0.69)))
            }
        }
    }
}

struct Panel: View, Animatable {
    let side: Bool
    var turn: CGFloat
    var depth: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(turn,depth) }
        set { turn = newValue.first; depth = newValue.second }
    }

    func rings(_ size: CGSize) -> ([CGPoint],[CGPoint]) {
        let w = size.width, h = size.height
        let u = min(w,h,60)/10
        let margin = side ? u * 0.42 : 0
        let a = 0.35 + turn*0.65
        let b = 1.35-a
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: x < 0 ? w+x*u-margin : x*u+margin, y: y < 0 ? h+y*u : y*u)
        }
        let outside = [p(0.23,1.22+turn),p(1.9-turn,0.16+0.36*turn),p(-0.91-turn,0.48-0.38*turn),p(-0.08,1.89-0.83*turn),
                       p(-0.36,-0.84-turn),p(-2.17+turn,-0.13-0.36*turn),p(0.93+turn,-0.46+0.36*turn),p(0.09,-2.1+turn)]
        let inside = [p(1.0,1.32),p(1.44+a,1.02),p(-1.09,1.12),p(-0.89,1.4+b),
                      p(-1.01,-1.32),p(-1.44-b,-1.04),p(1.09,-1.12),p(0.9,-1.4-a)]
        if !side && w > 1.22*h {
            // Keep the fold at the tile boundary through the label band.
            var rim = outside
            var face = inside
            for i in [0,3,4,7] {
                let left = i == 0 || i == 7
                let top = i == 0 || i == 3
                let cut = u * (top ? 1.75-turn*0.53 : 1.22+turn*0.53)
                rim[i] = CGPoint(x: left ? -0.85 : w+0.85, y: top ? cut : h-cut)
                face[i] = CGPoint(x: left ? 0.35 : w-0.35, y: top ? 1.68*u : h-1.68*u)
            }
            return (rim,face)
        }
        var rim = outside
        // Open the end folds on portrait and compact tiles.
        for i in (side ? [1,2,5,6] : [0,3,4,7]) {
            if side {
                rim[i].y += (i < 4 ? -1 : 1)*u*0.26
            } else {
                rim[i].x += (i == 0 || i == 7 ? -1 : 1)*u*0.2
            }
        }
        return (rim,inside)
    }
    var body: some View {
        Canvas { g, size in
            let (outer,inner) = rings(size)
            g.fill(plane(outer), with: .color(paint(0x503A2D)))
            let light = [0xDCAD68,0xFFEDBF,0xC7945C,0x566069,0x34251C,0x493329,0x9C703F,0xF7D599]
            let half = [0xFFEFCC,0xBA874D,0x786045,0x303D44,0x976944,0xA67A51,0x4F3928,0xCA9758]
            for i in 0..<8 {
                let j = (i+1)%8
                let opposite = (i+4)%8
                let t = (i == 1 || i == 7) ? 0.24+0.5*turn : 0.76-0.5*turn
                let v = CGPoint(x: outer[i].x*(1-t)+outer[j].x*t, y: outer[i].y*(1-t)+outer[j].y*t)
                let corner = i == 1 || i == 7 ? inner[i] : inner[j]
                let q = turn*(1-depth)
                g.fill(plane([outer[i],outer[j],inner[j],inner[i]]), with: .color(paint(light[i],light[opposite],q)))
                g.fill(plane([v,corner,i == 1 || i == 7 ? outer[j] : outer[i]]),
                       with: .color(paint(half[i],half[opposite],q)))
            }
            g.fill(plane(inner), with: .color(paint(0xF3E1BC,0xFFF0CF,turn)))
            if depth > 0 {
                g.fill(plane(outer), with: .color(paint(0x70401A).opacity(0.19*depth)))
            }
        }
    }
}

// Static, low-contrast scumbling stays inside the common area of both poses.
private struct DryPaint: View {
    let side: Bool
    let seed: UInt64
    var body: some View {
        Canvas { g, size in
            var brush = Bristle(seed: seed)
            let u = min(size.width,size.height,60)/10
            let area = CGRect(origin: .zero, size: size).insetBy(dx: side ? 1.53*u : 1.12*u, dy: 1.35*u)
            g.clip(to: Path(area))
            for light in [true,false] {
                var marks = Path()
                for _ in 0..<Int(area.width*area.height/14) {
                    let x = brush.sample(area.minX-u*2,area.maxX)
                    let y = brush.sample(area.minY,area.maxY)
                    let len = brush.sample(0.4,3.8)*u
                    let dy = brush.sample(-0.21,0.04)*len
                    let width = brush.sample(0.25,1.1)
                    marks.move(to: CGPoint(x:x,y:y))
                    marks.addLine(to: CGPoint(x:x+len,y:y+dy))
                    marks.addLine(to: CGPoint(x:x+len*0.28,y:y+dy*0.28+width))
                    marks.closeSubpath()
                }
                g.fill(marks, with: .color(light ? Color.white.opacity(0.19) : paint(0x794B26).opacity(0.059)))
            }
        }
    }
}
