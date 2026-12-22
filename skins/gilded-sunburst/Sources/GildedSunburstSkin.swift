import DockMagicKit
import SwiftUI

struct GildedSunburstSkin: DockSkin {
    let id = "gilded-sunburst"
    let name = "Gilded Sunburst"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 1, green: 0.97, blue: 0.88),
                   secondaryText: Color(red: 0.88, green: 0.81, blue: 0.68), separator: brass)
    }

    func background(_ c: SkinContext) -> some View {
        Marquee(c: c)
    }
}

private struct Marquee: View {
    let c: SkinContext
    var body: some View {
        let bar = CGRect(origin: .zero, size: c.size)
        let bottom = c.edge == .bottom
        let rim = steps(bar.insetBy(dx: 0.65, dy: 0.65), 6)
        let plates = c.tiles.map { Plate(rect: frameRect($0, bottom: bottom), small: false) }
        let buttons = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }.map { Plate(rect: $0, small: true) }
        let all = plates + buttons
        let order = plates.map(\.rect).sorted { bottom ? $0.midX < $1.midX : $0.midY < $1.midY }
        let control = c.pressedControl ?? c.hoveredControl
        let active = control == .add ? c.addButton : control == .settings ? c.settingsButton : control == .pin ? c.pinButton : nil
        let occupied = all.map(\.rect)
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let metal = GraphicsContext.Shading.linearGradient(Gradient(colors: [lightGold, gold, brass, gold, lightGold]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
                g.fill(rim, with: .linearGradient(Gradient(colors: [.black, Color(white: 0.18), Color(white: 0.025), .black, Color(white: 0.11), .black]), startPoint: .zero, endPoint: CGPoint(x: bottom ? 0 : size.width, y: bottom ? size.height : 0)))
                g.stroke(rim, with: metal, lineWidth: 1)
                for p in all {
                    g.fill(p.outer, with: .color(.black))
                    g.stroke(p.outer, with: .color(gold), lineWidth: 0.85)
                    g.stroke(p.inner, with: .color(brass), lineWidth: 0.55)
                }
                for (a,b) in zip(order, order.dropFirst()) {
                    let gap = gapFan(a, b, bottom: bottom)
                    if gap.width > 2 && gap.height > 1 {
                        sunburst(&g, gap, rays: gap.width < 11 ? 5 : 7)
                    }
                }
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, size in
                    let length = bottom ? size.width : size.height
                    let radius = min(110, length * 0.24)
                    guard let x = sweep(time, length, radius) else { return }
                    let shine = GraphicsContext.Shading.linearGradient(Gradient(colors: [.clear, lightGold.opacity(0.32), .white, lightGold.opacity(0.32), .clear]),
                        startPoint: bottom ? CGPoint(x:x-radius,y:0) : CGPoint(x:0,y:x-radius),
                        endPoint: bottom ? CGPoint(x:x+radius,y:0) : CGPoint(x:0,y:x+radius))
                    g.stroke(rim, with: shine, lineWidth: 1)
                    for p in all where abs((bottom ? p.rect.midX : p.rect.midY) - x) < radius + (bottom ? p.rect.width : p.rect.height)/2 {
                        g.stroke(p.outer, with: shine, lineWidth: 0.95)
                        g.stroke(p.inner, with: shine, lineWidth: 0.65)
                    }
                }
            }
            ForEach(all.indices, id: \.self) { i in
                let p = all[i]
                let lit = p.small ? active == p.rect : (c.pressedIndex ?? c.hoveredIndex) == i
                let above = occupied.lazy.filter { $0.maxY <= p.rect.minY && $0.minX < p.rect.maxX && $0.maxX > p.rect.minX }.map(\.maxY).max() ?? 0
                Crown(plate: p, above: above, amount: lit ? 1 : 0, pressed: c.pressedIndex != nil || c.pressedControl != nil)
                    .animation(reduce ? nil : .easeInOut(duration: lit ? 0.32 : 0.25), value: lit)
            }
        }
    }
    @Environment(\.accessibilityReduceMotion) var reduce
}

private let lightGold = Color(red: 1, green: 0.95, blue: 0.75)
private let gold = Color(red: 0.91, green: 0.77, blue: 0.52)
private let brass = Color(red: 0.69, green: 0.51, blue: 0.28)

func sweep(_ time: Double, _ length: CGFloat, _ radius: CGFloat) -> CGFloat? {
    let phase = time.truncatingRemainder(dividingBy: 6.5)
    guard phase < 3.6 else { return nil }
    return (length + 2 * radius) * phase / 3.6 - radius
}

func steps(_ r: CGRect, _ depth: CGFloat) -> Path {
    let d = min(depth, min(r.width, r.height)/4)
    var path = Path()
    for (x,y,s,t): (CGFloat,CGFloat,CGFloat,CGFloat) in [
        (r.minX,r.minY,1,1),(r.maxX,r.minY,-1,1),
        (r.maxX,r.maxY,-1,-1),(r.minX,r.maxY,1,-1)] {
        let offsets: [(CGFloat,CGFloat)] = [(0,d),(d/2,d),(d/2,d/2),(d,d/2),(d,0)]
        for (u,v) in offsets {
            let point = CGPoint(x:x+s*(s == t ? u : v), y:y+t*(s == t ? v : u))
            if path.isEmpty { path.move(to: point) } else { path.addLine(to: point) }
        }
    }
    path.closeSubpath()
    return path
}

private struct Plate {
    let rect: CGRect
    let small: Bool
    var outer: Path
    var inner: Path
    init(rect: CGRect, small: Bool) {
        self.rect = rect
        self.small = small
        let d = small ? 2.5 : min(5, rect.height/7)
        outer = steps(rect, d)
        let inset: CGFloat = small ? 1.15 : 1.7
        inner = steps(rect.insetBy(dx: inset, dy: inset), d * 0.72)
    }
}

func frameRect(_ tile: CGRect, bottom: Bool) -> CGRect {
    let dx = min(bottom ? 1.6 : 0.75, tile.width * 0.04)
    let top = min(2.7, tile.height * 0.065)
    return CGRect(x: tile.minX + dx, y: tile.minY + top,
                  width: tile.width - 2 * dx, height: tile.height - top - (bottom ? 0 : 1.4))
}

func gapFan(_ a: CGRect, _ b: CGRect, bottom: Bool) -> CGRect {
    if bottom {
        let w = max(0, b.minX - a.maxX - 1.6)
        let h = min(a.height * 0.45, w * 0.97)
        return CGRect(x: a.maxX + 0.8, y: a.midY - h/2, width: w, height: h)
    }
    let h = max(0, b.minY - a.maxY - 1.6)
    let w = min(a.width * 0.75, h * 3)
    return CGRect(x: a.midX - w/2, y: a.maxY + 0.8, width: w, height: h)
}

func crownRect(_ r: CGRect, above: CGFloat, amount: CGFloat, small: Bool) -> CGRect {
    let w = r.width * (small ? 0.7 : 0.98) * amount
    let base = r.minY + (small ? 1 : 1.7)
    let h = min(max(0, base - above - 0.85), small ? 4 : 15) * sqrt(amount)
    return CGRect(x:r.midX-w/2, y:base-h, width:w, height:h)
}

// All blades share a hub and follow the same elliptical rim.
private func sunburst(_ g: inout GraphicsContext, _ box: CGRect, rays: Int, opening: CGFloat = 1) {
    let x = box.midX, y = box.maxY
    let rx = box.width/2, ry = box.height
    let hub = CGPoint(x:x, y:y)
    let span = CGFloat.pi * 0.5 * opening
    func point(_ angle: CGFloat, _ scale: CGFloat = 1) -> CGPoint {
        CGPoint(x:x + rx * sin(angle) * scale, y:y - ry * cos(angle) * scale)
    }
    var arc = Path()
    for i in 0...48 {
        let p = point(span * (CGFloat(i)/24 - 1))
        if i == 0 { arc.move(to:p) } else { arc.addLine(to:p) }
    }
    var field = arc
    field.addLine(to:hub)
    field.closeSubpath()
    g.fill(field, with:.color(.black))
    let step = 2 * span / CGFloat(rays)
    for i in 0..<rays {
        let angle = CGFloat(i - rays/2) * step
        let half = step * (rays <= 7 ? 0.33 : (i % 2 == 0 ? 0.31 : 0.22))
        var ray = Path()
        ray.move(to:hub)
        ray.addLine(to:point(angle-half,0.8))
        ray.addLine(to:point(angle,0.96))
        ray.addLine(to:point(angle+half,0.8))
        ray.closeSubpath()
        g.fill(ray, with:.color(i % 2 == 0 ? lightGold : gold))
    }
    g.stroke(arc, with:.color(gold), lineWidth:0.7)
    let radius = min(ry * 0.26, rx * 0.22)
    var sun = Path()
    sun.addArc(center:hub, radius:radius, startAngle:.degrees(180), endAngle:.degrees(360), clockwise:false)
    g.fill(sun, with:.color(lightGold))
}

private struct Crown: View, Animatable {
    let plate: Plate
    let above: CGFloat
    var amount: CGFloat
    let pressed: Bool
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        Canvas { g, size in
            guard amount > 0 else { return }
            let r = plate.rect
            g.opacity = amount
            g.stroke(plate.outer, with: .color(gold.opacity(0.32)), lineWidth: 3)
            g.stroke(plate.outer, with: .color(pressed ? .white : lightGold), lineWidth: 1.65)
            g.stroke(plate.inner, with: .color(gold), lineWidth: 1)
            let box = crownRect(r, above: above, amount: amount, small: plate.small)
            guard box.height > 0 else { return }
            if !plate.small {
                // Continue the two outer folds down the shoulders of the frame.
                for side: CGFloat in [-1,1] {
                    let x = r.midX + side * r.width/2
                    let foot = CGPoint(x:x-side*0.8, y:r.minY+r.height*0.76)
                    for offset: CGFloat in [-1, 1.6] {
                        let tip = x + side * offset * amount
                        var fold = Path()
                        fold.move(to:foot)
                        fold.addLine(to:CGPoint(x:tip-0.85*amount,y:r.minY+4))
                        fold.addLine(to:CGPoint(x:tip,y:r.minY+1))
                        fold.addLine(to:CGPoint(x:tip+0.85*amount,y:r.minY+4))
                        fold.closeSubpath()
                        g.fill(fold,with:.color(offset < 0 ? gold : lightGold))
                    }
                }
            }
            if !plate.small {
                // Clear the smaller ornament and the top rail behind the unfolding blades.
                let band = CGRect(x:box.minX, y:box.minY, width:box.width, height:max(0, r.minY-box.minY))
                g.fill(Path(band), with:.color(.black))
            }
            let count = plate.small ? 5 : (r.width > 90 ? 17 : 9)
            sunburst(&g, box, rays:count, opening:amount)
        }
    }
}
