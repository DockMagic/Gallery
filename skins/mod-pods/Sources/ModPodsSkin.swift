import DockMagicKit
import SwiftUI

private func paint(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct ModPodsSkin: DockSkin {
    let id = "mod-pods"
    let name = "Mod Pods"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0, shadow: false) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: paint(0xff952b).opacity(0.12),
                   text: paint(0x321508), secondaryText: paint(0x59301f), separator: paint(0x8e310c))
    }
    func background(_ c: SkinContext) -> some View { Wall(c: c) }
}

private struct Wall: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let thickness = side ? c.size.width : c.size.height
        let corner = thickness * 0.37
        let shape = RoundedRectangle(cornerRadius: corner, style: .circular)
        let length = side ? c.size.height : c.size.width
        let mirror = c.edge == .right
        let moving = c.dockVisible && !reduce
        ZStack(alignment: .topLeading) {
            shape.fill(LinearGradient(stops: [
                .init(color: paint(0xff9131), location: 0),
                .init(color: paint(0xffc464), location: 0.055),
                .init(color: paint(0xff8721), location: 0.15),
                .init(color: paint(0xff6704), location: 0.48),
                .init(color: paint(0xff8111), location: 0.83),
                .init(color: paint(0xe84800), location: 0.96),
                .init(color: paint(0xac2907), location: 1)
            ], startPoint: side ? .leading : .top, endPoint: side ? .trailing : .bottom))
            shape.strokeBorder(LinearGradient(colors: [paint(0xffefad), paint(0xff9325), paint(0xb33103)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            Canvas { g, _ in
                let u = thickness / 50
                let edge = 2.35*u
                let outer = CGRect(origin: .zero, size: c.size).insetBy(dx: edge, dy: edge)
                let outline = Path(roundedRect: outer, cornerRadius: corner-edge, style: .circular)
                let first = c.tiles.first.map { side ? $0.minY : $0.minX } ?? length
                let last = c.tiles.last.map { side ? $0.maxY : $0.maxX } ?? length
                let start = max(corner, first)
                let end = min(length-corner, last)
                let cut = side
                    ? CGRect(x: mirror ? 0 : thickness/2, y: start, width: thickness/2, height: max(0,end-start))
                    : CGRect(x: start, y: thickness/2, width: max(0,end-start), height: thickness/2)
                g.clip(to: Path(cut), options: .inverse)
                inlay(&g, outline, u)
            }
            ForEach(0..<2, id: \.self) { index in
                if let button = index == 0 ? c.addButton : c.settingsButton {
                    Canvas { g, _ in
                        let r = min(thickness*0.192, 9.5)
                        let disc = CGRect(x: button.midX-r, y: button.midY-r, width: 2*r, height: 2*r)
                        func ring(_ inset: CGFloat, _ colors: [Int]) {
                            let rect = disc.insetBy(dx: inset, dy: inset)
                            g.fill(Path(ellipseIn: rect), with: .linearGradient(Gradient(colors: colors.map(paint)),
                                startPoint: CGPoint(x: rect.midX,y: rect.minY), endPoint: CGPoint(x: rect.midX,y: rect.maxY)))
                        }
                        ring(-1,[0xa33208,0xffba51])
                        ring(0,[0xffffff,0xffe5c7,0xe48645])
                        ring(1.4,[0xc26329,0xffd7ad,0xffffff])
                        ring(2.2,[0xffead4,0xffffff])
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let frame = c.tiles[i]
                let hover = c.hoveredIndex == i || c.pressedIndex == i
                let press = c.pressedIndex == i
                let start = side ? frame.minY : frame.minX
                let end = side ? frame.maxY : frame.maxX
                let prev = c.tiles[max(0,i-1)]
                let next = c.tiles[min(c.tiles.count-1,i+1)]
                let low = i == 0 ? start : (start + (side ? prev.maxY : prev.maxX))/2
                let high = i+1 == c.tiles.count ? end : (end + (side ? next.minY : next.minX))/2
                let wide = !side && frame.width > frame.height*1.35
                let extra = wide ? min(2.6, i == 0 ? 3 : start-low-1, i+1 == c.tiles.count ? 3 : high-end-1) : 0
                Pod(frame: frame.insetBy(dx: -max(0,extra), dy: 0), low: max(corner,low), high: min(length-corner,high), side: side, mirror: mirror, thickness: thickness,
                    focus: hover ? 1 : 0, pressure: press ? 1 : 0)
                    .animation(moving ? .linear(duration: 0.82) : nil, value: hover)
                    .animation(moving ? .easeInOut(duration: 0.16) : nil, value: press)
                    .id(moving)
            }
        }.frame(width: c.size.width, height: c.size.height).clipShape(shape)
    }
}

struct Pod: View, Animatable {
    let frame: CGRect
    let low, high: CGFloat
    let side: Bool
    let mirror: Bool
    let thickness: CGFloat
    var focus: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(focus, pressure) }
        set { focus = newValue.first; pressure = newValue.second }
    }

    // Compress on entry, rebound past the resting depth, then settle.
    var depth: CGFloat {
        let x = min(1, max(0, focus))
        let keys: [CGFloat] = [0, 1.48, -0.32, 1.17, 1]
        let k = min(3, Int(x*4))
        let t = x*4 - CGFloat(k)
        return keys[k] + (keys[k+1]-keys[k])*t*t*(3-2*t) + 0.44*pressure
    }
    var wide: Bool { !side && frame.width > frame.height*1.35 }
    var plate: CGRect {
        let cross = thickness * 0.052
        let along = wide ? 0 : thickness * 0.017
        // Limit the extra travel when a press coincides with peak compression.
        let travel = depth > 1 ? 1 + (depth-1)*0.48 : depth
        let dx = (side ? cross : along) + 3*travel
        let dy = (side ? along : cross) + 4*travel
        return frame.insetBy(dx: max(0,dx), dy: max(0,dy))
    }

    var cornerRadius: CGFloat {
        min(min(plate.height,plate.width)*0.46, thickness*0.26) * (1-0.13*max(0,depth))
    }

    // Work in distance along the stripe and distance inward from the wall edge.
    var stripe: Path {
        var path = Path()
        guard high > low else { return path }
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            side ? CGPoint(x: mirror ? y : thickness-y, y: x) : CGPoint(x: x, y: thickness-y)
        }
        let box = plate
        let baseline = 2.35*thickness/50
        let lip = side ? (mirror ? box.minX : thickness-box.maxX) : thickness-box.maxY
        let level = baseline + min(1,max(0,depth))*max(0,lip-1.5-baseline)
        let radius = cornerRadius
        let middle = (low+high)/2
        let minimum = min((high-low)*0.4,radius)
        let left = min(middle,max(low+minimum,(side ? box.minY : box.minX)+radius))
        let right = max(middle,min(high-minimum,(side ? box.maxY : box.maxX)-radius))
        // Horizontal tangents at both ends. Ordered control heights keep
        // each S monotone, including during the rebound.
        let run = min(radius+1.5,left-low,high-right)
        path.move(to: point(low,baseline))
        path.addLine(to: point(left-run,baseline))
        path.addCurve(to: point(left,level),
                      control1: point(left-0.56*run,baseline),
                      control2: point(left-0.52*run,level))
        path.addLine(to: point(right,level))
        path.addCurve(to: point(right+run,baseline),
                      control1: point(right+0.52*run,level),
                      control2: point(right+0.56*run,baseline))
        path.addLine(to: point(high,baseline))
        return path
    }

    var body: some View {
        Canvas { g, size in
            let box = plate
            let d = depth
            let u = thickness / 50
            let radius = cornerRadius
            func coat(_ rect: CGRect, _ r: CGFloat, _ colors: [Int]) {
                let p = Path(roundedRect: rect, cornerRadius: r)
                let a = CGPoint(x: rect.midX, y: rect.minY)
                let b = CGPoint(x: rect.midX, y: rect.maxY)
                g.fill(p, with: .linearGradient(Gradient(colors: colors.map(paint)), startPoint: a, endPoint: b))
            }
            coat(box.insetBy(dx: -0.8*u, dy: -1.5*u), radius+u, [0xa72d00,0xe54a00,0xffad3a])
            coat(box.offsetBy(dx: 0, dy: u), radius, [0xdb7437,0x9d3009])
            coat(box, radius, [0xffffff,0xfff8e8,0xffefe0,0xe59760])
            let rim = (2.2 - 0.32*d)*u
            let well = box.insetBy(dx: wide ? 0.95 : rim, dy: rim)
            coat(well, radius-rim, [0xd9854c,0xffd4ac,0xfff5e7,0xffffff])
            let shade = min(1,max(0,d))
            g.fill(Path(roundedRect: well, cornerRadius: radius-rim), with: .linearGradient(
                Gradient(colors: [paint(0x8f2f00).opacity(0.98*shade), paint(0xff6700).opacity(0.79*shade), paint(0xffb144).opacity(0.5*shade)]),
                startPoint: CGPoint(x: well.midX,y: well.minY), endPoint: CGPoint(x: well.midX,y: well.maxY)))
            let bevel = well.insetBy(dx: wide ? 0.35 : u, dy: (1.25+0.72*shade)*u).offsetBy(dx: 0, dy: 0.4*u)
            coat(bevel, radius-3*u, [0xefad79,0xffe1c4,0xffffff])
            let floor = well.insetBy(dx: wide ? 0.65 : 2*u, dy: 2.55*u).offsetBy(dx: 0, dy: 0.7*u)
            coat(floor, radius-4*u, [0xffe0c5,0xfffaf3,0xffffff,0xfffdfa])
            g.fill(Path(roundedRect: well, cornerRadius: radius-rim), with: .color(paint(0xff8521).opacity(0.12*shade)))

            if shade > 0 {
                let glow = Gradient(stops: [
                    .init(color: paint(0xffb238).opacity(0), location: 0),
                    .init(color: paint(0xffab32).opacity(0.36*shade), location: 0.48),
                    .init(color: paint(0xff7200).opacity(0.89*shade), location: 0.84),
                    .init(color: paint(0xffab41).opacity(0.85*shade), location: 1)
                ])
                g.fill(Path(roundedRect: well, cornerRadius: radius-rim), with: .linearGradient(glow,
                    startPoint: CGPoint(x: well.midX,y: well.maxY-min(6*u,well.height*0.28)),
                    endPoint: CGPoint(x: well.midX,y: well.maxY)))
            }
            inlay(&g,stripe,u)
        }
    }
}

private func inlay(_ g: inout GraphicsContext, _ path: Path, _ u: CGFloat) {
    g.stroke(path, with: .color(paint(0xbc3435)), lineWidth: 2.25*u)
    g.stroke(path, with: .color(paint(0xff007c)), lineWidth: 1.75*u)
}
