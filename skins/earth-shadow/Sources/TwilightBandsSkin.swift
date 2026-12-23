import DockMagicKit
import SwiftUI

private func tint(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct TwilightBandsSkin: DockSkin {
    let id = "twilight-bands"
    let name = "Twilight Bands"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: tint(0xbaaaff).opacity(0.09), text: tint(0xfff9fa),
                   secondaryText: tint(0xdddff6), separator: tint(0xffecff).opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, size in
                let side = c.edge != .bottom
                let depth = side ? size.width : size.height
                let length = side ? size.height : size.width
                let left = c.edge == .left
                let outline = transformedOutline(horizon(length, depth), side: side, left: left, depth: depth)
                let from = CGPoint(x: side && !left ? depth : 0, y: 0)
                let to = CGPoint(x: side && left ? depth : 0, y: side ? 0 : depth)
                let stops: [(CGFloat,Int)] = [
                    (0,0xffd2cc),(0.038,0xffafb8),(0.13,0xda7f99),
                    (0.19,0x855d87),(0.35,0x413863),(0.58,0x262651),
                    (0.76,0x3c4672),(0.90,0x91a3bf),(0.95,0x7586a4),(1,0x242957)]
                g.fill(outline, with: .linearGradient(Gradient(stops: stops.map {
                    .init(color: tint($0.1), location: $0.0)
                }), startPoint: from, endPoint: to))
                g.stroke(outline, with: .color(.white.opacity(0.36)), lineWidth: 0.8)
                g.clip(to: outline)
                for (i, tile) in c.tiles.enumerated() {
                    let pane = Pane(tile, depth, side)
                    pane.draw(&g, pressed: c.pressedIndex == i)
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let side = c.edge != .bottom
                let pane = Pane(c.tiles[i], side ? c.size.width : c.size.height, side)
                TwilightRise(c: c, pane: pane).id(i)
            }
        }
    }
}

private func transformedOutline(_ path: Path, side: Bool, left: Bool, depth: CGFloat) -> Path {
    guard side else { return path }
    return path.applying(CGAffineTransform(a: 0,b: 1,c: left ? 1 : -1,d: 0,tx: left ? 0 : depth,ty: 0))
}

func horizon(_ w: CGFloat, _ h: CGFloat) -> Path {
    let d = min(w * 0.18, h * 0.42)
    var p = Path()
    p.move(to: CGPoint(x: d,y: 0))
    p.addLine(to: CGPoint(x: w-d,y: 0))
    for right in [true,false] {
        func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            CGPoint(x: right ? w-x*d : x*d,y: h*(right ? y : 1-y))
        }
        p.addCurve(to: point(0,0.5),control1: point(0.32,0),control2: point(0,0.44))
        p.addCurve(to: point(1,1),control1: point(0,0.56),control2: point(0.32,1))
        if right { p.addLine(to: CGPoint(x:d,y:h)) }
    }
    p.closeSubpath()
    return p
}

struct Pane {
    let r: CGRect
    let unit: CGFloat
    let radius: CGFloat
    init(_ tile: CGRect, _ depth: CGFloat, _ side: Bool) {
        unit = min(depth/50,min(tile.width,tile.height)/36)
        r = tile.insetBy(dx: (side ? 2.8 : 1.65)*unit,dy: (side ? 1.6 : 3.25)*unit)
        radius = 9*unit
    }
    func path(_ offset: CGFloat = 0) -> Path {
        Path(roundedRect: r.insetBy(dx: offset*unit, dy: offset*unit),
             cornerRadius: radius-offset*unit,style: .continuous)
    }
    func draw(_ g: inout GraphicsContext, pressed: Bool) {
        let top = CGPoint(x:r.midX,y:r.minY)
        let bottom = CGPoint(x:r.midX,y:r.maxY)
        func wash(_ values: [Int]) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: values.map(tint)),startPoint: top,endPoint: bottom)
        }
        g.fill(path(-1.15).offsetBy(dx:0,dy:unit),with:.color(tint(0x100e34).opacity(0.62)))
        g.fill(path(),with:wash([0x54446e,0x302e58,0x201f45,0x16183b,0x292e56]))
        g.stroke(path(),with:wash([0xffdfed,0xa39cc6,0x676e9c,0xbacded]),lineWidth: 0.9*unit)
        g.stroke(path(1.25),with:wash([0x79658a,0x38345c,0x131531,0x10122e]),lineWidth: 1.35*unit)
        if pressed {
            g.fill(path(),with:.color(.black.opacity(0.32)))
            g.stroke(path(),with:.color(tint(0xffc1cd)),lineWidth: 2.5*unit)
        }
    }

    func light(_ g: inout GraphicsContext, _ elapsed: Double) {
        let phase = rise(elapsed)
        g.opacity = phase.alpha
        let line = r.maxY - phase.height * r.height
        let gradient = Gradient(colors:[.clear,tint(0xff98b5),tint(0xffe4d8),tint(0xff94b2),tint(0xe65690).opacity(0.42)])
        let glow = GraphicsContext.Shading.linearGradient(gradient,startPoint: CGPoint(x:0,y:line-8*unit),
                                                          endPoint: CGPoint(x:0,y:line+10*unit))
        for (width, strength) in [(6.0,0.16),(3.6,0.36),(1.6,1.0)] {
            var layer = g
            layer.opacity *= strength
            layer.stroke(path(),with:glow,lineWidth: width*unit)
        }
        let x = r.maxX - 6*unit
        let y = r.minY
        let s = 5*unit
        g.opacity *= min(1,max(0,(elapsed-1.05)/0.65))
        var halo = g
        halo.clip(to: path(2), options: .inverse)
        halo.fill(Path(ellipseIn:CGRect(x:x-2*s,y:y-2*s,width:4*s,height:4*s)),
               with:.radialGradient(Gradient(colors:[tint(0xffb3c9),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:2*s))
        var star = Path()
        star.move(to:CGPoint(x:x,y:y-s))
        for (a,b) in [(1.0,0.0),(0,1),(-1,0),(0,-1)] {
            star.addQuadCurve(to:CGPoint(x:x+a*s,y:y+b*s),control:CGPoint(x:x,y:y))
        }
        g.fill(star,with:.color(tint(0xfff8e9)))
    }
}

func rise(_ t: Double) -> (height: Double, alpha: Double) {
    func ease(_ input: Double) -> Double {
        let x = min(1,max(0,input))
        return x*x*(3-2*x)
    }
    return (ease(t/1.9),ease(t/0.36)*(1-ease((t-2)/1.25)))
}

private struct TwilightRise: View {
    let c: SkinContext
    let pane: Pane
    @State private var start: Date?
    @State private var done = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        Group {
            if reduced || c.isPreview {
                Canvas { g,_ in pane.light(&g,1.9) }
            } else if !done {
                DMAnimation(c, fps: 12) { _ in
                    let age = start.map { -$0.timeIntervalSinceNow } ?? 0
                    Canvas { g,_ in pane.light(&g,age) }
                }
            }
        }
        .task(id: reduced) {
            done = false
            guard !reduced, !c.isPreview else { return }
            start = Date()
            do {
                try await Task.sleep(for: .milliseconds(3300))
                done = true
            } catch { return }
        }
    }
}
