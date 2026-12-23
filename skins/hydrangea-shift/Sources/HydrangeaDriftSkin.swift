import DockMagicKit
import SwiftUI

struct HydrangeaDriftSkin: DockSkin {
    let id = "hydrangea-drift"
    let name = "Hydrangea Drift"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Pigment(0x0c193d).color, secondaryText: Pigment(0x293760).color,
                   separator: Pigment(0x262052).color)
    }

    func background(_ c: SkinContext) -> some View {
        Drift(c: c)
    }
}

private struct Drift: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let buttons = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }
        let garden = Garden(size: c.size, side: c.edge != .bottom, tiles: c.tiles, controls: buttons)
        let still = reduceMotion || c.isPreview || !c.dockVisible
        ZStack {
            Bed(garden: garden).equatable()
            ForEach(garden.plots.indices, id: \.self) { i in
                patch(garden.rim(i), i...i, still)
            }
            ForEach(0...garden.plots.count, id: \.self) { i in
                patch(garden.join(i), (i-1)...i, still)
            }
            ForEach(buttons.indices, id: \.self) { i in
                let rect = buttons[i]
                let over = (rect == c.addButton && c.hoveredControl == .add) ||
                    (rect == c.settingsButton && c.hoveredControl == .settings) ||
                    (rect == c.pinButton && c.hoveredControl == .pin)
                let down = (rect == c.addButton && c.pressedControl == .add) ||
                    (rect == c.settingsButton && c.pressedControl == .settings) ||
                    (rect == c.pinButton && c.pressedControl == .pin)
                ControlSeat(rect: rect, over: over, down: down)
                    .animation(still ? nil : .easeInOut(duration: 0.2), value: over)
                    .animation(still ? nil : .easeInOut(duration: 0.2), value: down)
            }
        }
    }

    private func patch(_ flowers: [Floret], _ indices: ClosedRange<Int>, _ still: Bool) -> some View {
        let pressed = c.pressedIndex.map(indices.contains) ?? false
        let active = pressed || (c.hoveredIndex.map(indices.contains) ?? false)
        let wave = active ? (c.isPreview ? 0.59 : 1.0) : 0
        let cup = pressed ? 1.0 : 0
        let bounds = flowers.reduce(CGRect.null) { rect, f in
            let d = ceil(f.radius*1.2) + 1
            return rect.union(CGRect(x: f.point.x-d, y: f.point.y-d, width: 2*d, height: 2*d))
        }
        let area = bounds.isNull ? CGRect.zero : bounds.integral
        return FlowerStrip(flowers: flowers, origin: area.origin, wave: wave, cup: cup)
            .frame(width: area.width, height: area.height)
            .position(x: area.midX, y: area.midY)
            .animation(still ? nil : .linear(duration: 1.6), value: wave)
            .animation(still ? nil : .easeInOut(duration: 0.2), value: cup)
            .id(still)
    }
}

private struct FlowerStrip: View, Animatable {
    let flowers: [Floret]
    let origin: CGPoint
    var wave: Double
    var cup: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { AnimatablePair(wave,cup) }
        set { wave = newValue.first; cup = newValue.second }
    }
    var body: some View {
        Canvas { ctx, _ in
            ctx.translateBy(x: -origin.x, y: -origin.y)
            for flower in flowers { flower.draw(in: ctx, wave: wave, cup: cup) }
        }
    }
}

private struct ControlSeat: View {
    let rect: CGRect
    let over: Bool
    let down: Bool
    var body: some View {
        let face = down ? 0xffb8d9 : (over ? 0xffd8ed : 0xf3f5ff)
        let size = min(rect.width, rect.height)
        Calyx()
            .fill(LinearGradient(colors: [.white, Pigment(face).color], startPoint: .topLeading, endPoint: .bottom))
            .background(Calyx().fill(Pigment(over ? 0xe663a3 : 0xadbffc).color).scaleEffect(1.11))
            .frame(width: size, height: size)
            .shadow(color: Pigment(0x292560).color.opacity(0.45), radius: 1, y: 1)
            .position(x: rect.midX, y: rect.midY)
    }
}

private struct Calyx: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Four broad, joined lobes support the control with a clear centre.
        for k in 0..<4 {
            let a = CGFloat(k) * .pi / 2
            let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .rotated(by: a).scaledBy(x: rect.width/2, y: rect.height/2)
            func point(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: x, y: y).applying(transform)
            }
            if k == 0 { path.move(to: point(0,-0.85)) }
            path.addCurve(to: point(0.84,-0.84), control1: point(0.26,-1.09), control2: point(0.64,-1.04))
            path.addCurve(to: point(0.85,0), control1: point(1.04,-0.64), control2: point(1.09,-0.26))
        }
        path.closeSubpath()
        return path
    }
}

private struct Bed: View, Equatable {
    let garden: Garden
    var body: some View {
        Canvas { ctx, _ in
            garden.drawBed(in: ctx)
        }
    }
}

extension Garden {
    func drawBed(in ctx: GraphicsContext) {
        let s = scale
        let fill = Gradient(colors: [Pigment(0x7379bd).color, Pigment(0x5559a6).color, Pigment(0x6859a3).color])
        // Each shallow arc joins the neighbouring head behind the petals.
        var backing = Path()
        let cap = min(22*s, length*0.25, breadth*0.4)
        let heads = max(1,Int((length/(77*s)).rounded()))
        let span = (length-2*cap)/Double(heads)
        for edge in 0...1 {
            func point(_ x: Double, _ y: Double) -> CGPoint {
                edge == 0 ? screen(x,y) : screen(length-x,breadth-y)
            }
            if edge == 0 { backing.move(to: point(cap,9*s)) }
            for h in 0..<heads {
                let start = cap+span*Double(h)
                let depth = (Self.noise(Double(h+edge*71))*3-1)*s
                backing.addQuadCurve(to: point(start+span,9*s),control: point(start+span*0.5,depth))
            }
            backing.addCurve(to: point(length-cap,breadth-9*s),
                             control1: point(length+2*s,9*s),control2: point(length+2*s,breadth-9*s))
        }
        backing.closeSubpath()
        ctx.fill(backing,
                 with: .linearGradient(fill,startPoint: screen(0,0),endPoint:screen(0,breadth)))

        // Staggered outer blooms follow the domes of adjacent flower heads.
        let rows = max(2, Int((breadth/(12*s)).rounded()))
        for k in 0..<rows {
            let f = Double(k)/Double(rows-1)
            let edge = k == 0 || k == rows-1
            let inset = (10 + 7*pow(2*f-1,4))*s
            let cols = max(2,Int(((length-inset*2)/(13*s)).rounded())+1)
            for i in 0..<cols {
                let n = Double(i)*7.63+Double(k)*341.13
                let x = inset+(length-2*inset)*Double(i)/Double(cols-1)+(Self.noise(n+1)-0.5)*6*s
                let scallop = 3.9*cos(x/(13*s)+f*2.8)+sin(x/(23*s))
                let margin = (12.4+scallop)*s
                let y = margin+(breadth-2*margin)*f+(Self.noise(n+2)-0.5)*(edge ? 3 : 7)*s
                if plots.contains(where: { $0.clearance(x,y) < -9*s }) { continue }
                let r = min((10.7+4.5*Self.noise(n))*s,x-0.6,length-x-0.6,y-0.6,breadth-y-0.6)/1.08
                if r > 2 { flower(x:x,y:y,radius:r,seed:n,bed:true).draw(in:ctx) }
            }
        }
        for plot in plots {
            let face = screen(plot.face)
            let plate = Path(roundedRect: face,cornerRadius: plot.corner)
            ctx.stroke(plate.offsetBy(dx: 0,dy: 1.2),with: .color(Pigment(0x31245d).color.opacity(0.56)),lineWidth: 4)
            ctx.stroke(plate,with: .color(Pigment(0x9fafe4).color),lineWidth: 3)
            ctx.fill(plate, with: .linearGradient(Gradient(colors: [.white,Pigment(0xfffcfd).color,Pigment(0xf1f4ff).color]),
                                                   startPoint: CGPoint(x: face.midX,y: face.minY),
                                                   endPoint: CGPoint(x: face.midX,y: face.maxY)))
        }
    }
}
