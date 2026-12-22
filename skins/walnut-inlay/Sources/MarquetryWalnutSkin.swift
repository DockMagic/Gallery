import DockMagicKit
import SwiftUI

func wood(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct MarquetryWalnutSkin: DockSkin {
    let id = "marquetry-walnut"
    let name = "Marquetry Walnut"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: wood(0xffce84).opacity(0.09),
                   text: wood(0xfff4da), secondaryText: wood(0xf6dcba), separator: wood(0xe5b880))
    }
    func background(_ c: SkinContext) -> some View {
        Lid(side: c.edge != .bottom, size: c.size)
        .overlay {
            DMAnimation(c, fps: 10) { t in
                Canvas { g, size in
                    guard let u = Inlay.reflection(t) else { return }
                    let side = c.edge != .bottom
                    let length = side ? size.height : size.width
                    let span = length * 0.17 + 36
                    let x = (length + 2 * span) * u - span
                    func point(_ s: CGFloat) -> CGPoint {
                        side ? CGPoint(x: 0, y: s) : CGPoint(x: s, y: 0)
                    }
                    let start = point(x - span)
                    var end = point(x + span)
                    if side { end.x = span * 0.55 } else { end.y = span * 0.55 }
                    let light = wood(0xffebc8)
                    g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                        Gradient(colors: [.clear, light.opacity(0.05), light.opacity(0.16), light.opacity(0.04), .clear]),
                        startPoint: start, endPoint: end))
                }
            }
        }
        .overlay { Inlay(c: c) }
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }
}

private struct Lid: View {
    let side: Bool
    let size: CGSize
    var body: some View {
        Canvas { g, _ in
            let length = side ? size.height : size.width
            let depth = side ? size.width : size.height
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
            }
            let rect = CGRect(origin: .zero, size: size)
            func wash(_ colors: [Color]) {
                g.fill(Path(rect), with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: p(0, depth)))
            }
            wash([0x2a100b,0x945132,0x64311d,0x522515,0x784027,0x39150f].map(wood))
            // Follow the same growth contours for broad bands and fine fibres.
            for i in -40...Int(depth * 2 + 40) {
                let y = CGFloat(i) * 0.5
                let seed = sin(y * 37.81)
                var line = Path()
                for j in 0...Int(length / 3 + 1) {
                    let x = CGFloat(j) * 3
                    let drift = 3.4 * sin(x/61 + y/12) + 1.5 * sin(x/23 - y/17)
                    let heart = sin(x/83 + 0.9)
                    let bend = 10 * pow(heart, 8) * sin((y-18)/12)
                    let fibre = 0.34 * sin(x/8 + y) + 0.17 * sin(3*x + y*11)
                    let pt = p(x, y + drift + bend + fibre + seed * 0.24)
                    if j == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
                }
                let dark = i % 9 == 0 || seed < 0
                let tint = dark ? wood(0x210907) : wood(0xffab63)
                let width = i % 9 == 0 ? 1.45 : 0.42 + abs(seed)*0.37
                g.stroke(line, with: .color(tint.opacity(dark ? 0.32 : 0.16)), lineWidth: width)
            }
            wash([.black.opacity(0.42), .white.opacity(0.14), .clear, .clear, .black.opacity(0.14), .black.opacity(0.42)])
            for (d, w, n) in [(0.6,1.2,0x32110a),(1.6,1.0,0xf0c991),(2.8,1.5,0x772719),(3.7,0.65,0xe2a869),(4.4,0.8,0x36120b)] {
                let rim = Path(roundedRect: rect.insetBy(dx: d, dy: d), cornerRadius: 13-d)
                g.stroke(rim, with: .color(wood(n)), lineWidth: w)
            }
        }.frame(width: size.width, height: size.height)
    }
}

struct Inlay: View {
    let c: SkinContext
    static func reflection(_ t: Double) -> Double? {
        let phase = t.truncatingRemainder(dividingBy: 26)
        return phase < 7 ? phase / 7 : nil
    }
    static func diamond(_ a: CGRect, _ b: CGRect, side: Bool) -> CGRect? {
        let lo = side ? a.maxY : a.maxX
        let hi = side ? b.minY : b.minX
        let half = min(4.5, (hi-lo)/2)
        guard half >= 2 else { return nil }
        let m = (lo+hi)/2
        let r = min(7, half*2.7)
        return side ? CGRect(x:a.midX-r,y:m-half,width:r*2,height:half*2)
                    : CGRect(x:m-half,y:a.midY-r,width:half*2,height:r*2)
    }
    var body: some View {
        Canvas { g, size in
            let side = c.edge != .bottom
            let brass = Gradient(colors: [0xffdc76,0xfff7ce,0xd58728,0xffdf75,0xfff8c5,0xcb7921].map(wood))
            func plate(_ tile: CGRect, _ lit: Bool, _ down: Bool, button: Bool = false) {
                let pad = button ? 1.0 : 0.9
                let cross = side ? size.width : size.height
                let margin = min(5.7, cross * 0.12)
                let limits = CGRect(origin: .zero, size: size).insetBy(dx: side ? margin : 0, dy: side ? 0 : margin)
                let box = button ? tile.insetBy(dx: pad, dy: pad) : tile.insetBy(dx: pad, dy: pad).intersection(limits)
                guard box.width > 3, box.height > 3 else { return }
                let radius = min(9, min(box.width, box.height)*0.28)
                let edge = Path(roundedRect: box, cornerRadius: radius)
                g.fill(edge, with: .color(wood(0x180809).opacity(down ? 0.66 : (button ? 0.51 : 0.42))))
                let glint = GraphicsContext.Shading.linearGradient(brass, startPoint: box.origin, endPoint: CGPoint(x: box.maxX,y: box.maxY))
                if lit {
                    g.fill(edge, with: .color(wood(0xffac32).opacity(down ? 0.04 : 0.09)))
                    g.stroke(edge, with: .color(wood(0xffae39).opacity(0.28)), lineWidth: 4)
                    g.stroke(edge, with: glint, lineWidth: button ? 1.4 : 2.1)
                    if !button {
                        // A second wire turns into a concave quarter-circle at each corner.
                        let inner = box.insetBy(dx: 2.7,dy: 2.7)
                        let r = max(0, radius - 3.5)
                        let l = inner.minX, h = inner.maxX, t = inner.minY, b = inner.maxY
                        var wire = Path()
                        wire.move(to: CGPoint(x:l+r,y:t))
                        wire.addLine(to: CGPoint(x:h-r,y:t))
                        wire.addQuadCurve(to: CGPoint(x:h,y:t+r), control: CGPoint(x:h-r,y:t+r))
                        wire.addLine(to: CGPoint(x:h,y:b-r))
                        wire.addQuadCurve(to: CGPoint(x:h-r,y:b), control: CGPoint(x:h-r,y:b-r))
                        wire.addLine(to: CGPoint(x:l+r,y:b))
                        wire.addQuadCurve(to: CGPoint(x:l,y:b-r), control: CGPoint(x:l+r,y:b-r))
                        wire.addLine(to: CGPoint(x:l,y:t+r))
                        wire.addQuadCurve(to: CGPoint(x:l+r,y:t), control: CGPoint(x:l+r,y:t+r))
                        g.stroke(wire, with: glint, lineWidth: 0.85)
                    }
                } else if !button {
                    g.stroke(edge, with: .color(wood(0xe9ab72).opacity(0.38)), lineWidth: 0.75)
                }
            }
            for (i, tile) in c.tiles.enumerated() {
                plate(tile, c.hoveredIndex == i || c.pressedIndex == i, c.pressedIndex == i)
            }
            if let b = c.addButton { plate(b,c.hoveredControl == .add || c.pressedControl == .add,c.pressedControl == .add,button:true) }
            if let b = c.settingsButton { plate(b,c.hoveredControl == .settings || c.pressedControl == .settings,c.pressedControl == .settings,button:true) }
            if let b = c.pinButton { plate(b,c.hoveredControl == .pin || c.pressedControl == .pin,c.pressedControl == .pin,button:true) }
            for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
                guard let d = Self.diamond(a,b,side:side),
                      !c.occupied.contains(where: { $0.intersects(d) }),
                      c.separator?.intersects(d) != true else { continue }
                let top = CGPoint(x:d.midX,y:d.minY)
                let base = CGPoint(x:d.midX,y:d.maxY)
                var gem = Path()
                gem.addLines([top,CGPoint(x:d.maxX,y:d.midY),base,CGPoint(x:d.minX,y:d.midY)])
                gem.closeSubpath()
                g.fill(gem,with:.linearGradient(Gradient(colors:[wood(0xffebbb),wood(0xe7b16e),wood(0xe4a061)]),startPoint:top,endPoint:base))
            }
        }
    }
}
