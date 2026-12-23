import DockMagicKit
import SwiftUI

private let ink = Color(red: 0.055, green: 0.076, blue: 0.1)
private let paints = [
    Color(red: 0.98, green: 0.30, blue: 0.23),
    Color(red: 0, green: 0.61, blue: 0.56),
    Color(red: 0.94, green: 0.64, blue: 0.04),
    Color(red: 0.51, green: 0.32, blue: 0.85)
]

struct ElementCardsSkin: DockSkin {
    let id = "element-cards"
    let name = "Element Cards"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: ink.opacity(0.08), selected: ink.opacity(0.05),
                   text: ink, secondaryText: Color(white: 0.29), separator: Color(white: 0.32))
    }
    func background(_ c: SkinContext) -> some View { Chart(c: c) }
}

struct CellMetrics {
    let band: CGFloat
    let groove: CGFloat
    let cut: CGFloat
    init(_ size: CGSize, side: Bool) {
        let scale = min(size.width, size.height)
        band = min(scale * 0.17, min(side ? 10 : 8, max(4.5, scale * (side ? 0.16 : 0.155))))
        groove = band * 0.61 + 0.65
        cut = min(scale * 0.14, band * 0.9)
    }
}

private struct Chart: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let bar = CGRect(origin: .zero, size: size)
                let thickness = side ? size.width : size.height
                let length = side ? size.height : size.width
                let unit = thickness / 2
                guard unit > 0 else { return }
                var surface = g
                if side {
                    surface.translateBy(x: thickness, y: 0)
                    surface.rotate(by: .degrees(90))
                }
                let field = Path(CGRect(x: 0, y: 0, width: length, height: thickness))
                let end = CGPoint(x: 0, y: thickness)
                let pearl = Color(red: 0.87, green: 0.90, blue: 0.92)
                surface.fill(field, with: .linearGradient(Gradient(colors: [pearl,.white,.white,pearl]),
                                                           startPoint: .zero, endPoint: end))
                var rules = Path()
                rules.move(to: CGPoint(x: 0, y: unit))
                rules.addLine(to: CGPoint(x: length, y: unit))
                for (i,x) in stride(from: CGFloat.zero, to: length, by: unit).enumerated() {
                    rules.move(to: CGPoint(x: x, y: 0))
                    rules.addLine(to: CGPoint(x: x, y: thickness))
                    if i % 3 != 1 {
                        let tile = CGRect(x: x, y: i.isMultiple(of: 2) ? 0 : unit, width: unit, height: unit)
                        surface.fill(Path(tile), with: .color(paints[i % paints.count].opacity(0.17)))
                    }
                }
                surface.stroke(rules, with: .color(ink.opacity(0.52)), lineWidth: 0.85)
                let gloss = Gradient(stops: [
                    .init(color: .clear, location: 0), .init(color: .white.opacity(0.72), location: 0.38),
                    .init(color: .white.opacity(0.18), location: 0.4), .init(color: .clear, location: 1)
                ])
                surface.clip(to: field)
                for x in stride(from: -thickness, to: length, by: thickness * 2.7) {
                    surface.fill(Path(CGRect(x: x - thickness, y: 0, width: thickness * 2.5, height: thickness)),
                                 with: .linearGradient(gloss, startPoint: CGPoint(x: x, y: 0),
                        endPoint: CGPoint(x: x + thickness, y: thickness * 0.52)))
                }
                let rim = Path(bar.insetBy(dx: 1.3, dy: 1.3))
                g.stroke(rim, with: .linearGradient(Gradient(colors: [.white,ink.opacity(0.32)]),
                    startPoint: .zero, endPoint: side ? CGPoint(x: thickness, y: 0) : end), lineWidth: 2)
                g.stroke(Path(bar), with: .color(ink.opacity(0.72)), lineWidth: 1.4)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i].insetBy(dx: side ? -0.6 : 0.65, dy: side ? 1.3 : -0.55)
                let down = c.pressedIndex == i
                let active = down || c.hoveredIndex == i
                let animate = c.dockVisible && !reduced && !c.isPreview
                Plate(paint: paints[i % paints.count], side: side, right: c.edge == .right,
                      preview: c.isPreview, flood: active ? 1 : 0, lift: down ? -0.4 : (active ? 1 : 0))
                    .frame(width: r.width + 16, height: r.height + 16)
                    .zIndex(active ? 1 : 0)
                    .animation(animate ? .easeInOut(duration: 0.66) : nil, value: active)
                    .animation(animate ? .easeOut(duration: 0.12) : nil, value: down)
                    .id(animate)
                    .position(x: r.midX, y: r.midY)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipped()
    }
}

private struct Plate: View, Animatable {
    let paint: Color
    let side: Bool
    let right: Bool
    let preview: Bool
    var flood: CGFloat
    var lift: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(flood, lift) }
        set { flood = newValue.first; lift = newValue.second }
    }

    var body: some View {
        Canvas { g, size in
            // Leave space in the canvas for the cast shadow.
            let w = (side ? size.height : size.width) - 16 + flood * 3.4
            let h = (side ? size.width : size.height) - 16
            let m = CellMetrics(CGSize(width: w, height: h), side: side)
            let d = m.cut
            let b = m.band
            g.translateBy(x: size.width / 2, y: size.height / 2 - lift * (preview ? 1.9 : 1.35))
            if side { g.rotate(by: .degrees(right ? 90 : -90)) }
            g.translateBy(x: -w/2, y: -h/2)
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            var cell = Path()
            cell.addLines([point(d,0), point(w-d,0), point(w,d), point(w,h-d),
                           point(w-d,h), point(d,h), point(0,h-d), point(0,d)])
            cell.closeSubpath()
            var shadow = g
            shadow.addFilter(.shadow(color: ink.opacity(0.34 + lift * (preview ? 0.46 : 0.25)),
                radius: 0.75 + lift * 1.2, x: 0, y: 1.1 + lift * (preview ? 2.4 : 1.65)))
            shadow.fill(cell, with: .color(.white))
            g.clip(to: cell)
            g.fill(cell, with: .linearGradient(Gradient(colors: [.white,.white,Color(white: 0.97)]),
                                               startPoint: .zero, endPoint: point(0,h)))
            let depth = m.groove
            g.stroke(cell, with: .color(ink.opacity(0.20)), lineWidth: 2 * (depth + 0.35))
            g.stroke(cell, with: .color(Color(white: 0.94)), lineWidth: 2 * depth)
            g.stroke(cell, with: .color(ink.opacity(0.17)), lineWidth: 3.8)
            let band = Path(CGRect(x: 0, y: 0, width: w, height: b))
            g.fill(band, with: .color(paint))
            g.fill(Path(CGRect(x: 0, y: b * 0.30, width: w, height: 0.85)),
                   with: .color(.white.opacity(0.42)))
            // Move the centreline inward so the round cap is visible in full.
            for direction in [CGFloat(1), -1] where flood > 0 {
                func track(_ inset: CGFloat) -> Path {
                    let x = direction > 0 ? inset : w - inset
                    let corner = d - inset * (2 - CGFloat(2).squareRoot())
                    var path = Path()
                    path.addLines([point(x,b - depth/2), point(x,h-inset-corner),
                                   point(x + direction*corner,h-inset), point(w/2,h-inset)])
                    return path.trimmedPath(from: 0, to: flood)
                }
                let wet = track(depth/2)
                g.stroke(wet, with: .color(paint), style: StrokeStyle(lineWidth: depth, lineCap: .round))
                if flood < 1, let tip = wet.currentPoint {
                    let shine = CGRect(x: tip.x - direction * depth * 0.12 - 0.7,
                                       y: tip.y - 0.8, width: 1.4, height: 1.1)
                    g.fill(Path(ellipseIn: shine), with: .color(.white.opacity(0.7)))
                }
                g.stroke(track(depth*0.89), with: .color(ink.opacity(0.25)),
                         style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
                g.stroke(track(depth*0.4), with: .color(.white.opacity(0.54)),
                         style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
            }
            g.fill(band, with: .linearGradient(Gradient(colors: [.black.opacity(0.16),.white.opacity(0.32),
                .white.opacity(0.02),.black.opacity(0.16)]), startPoint: .zero, endPoint: point(0,b)))
            g.stroke(cell, with: .color(.black), lineWidth: 1.6)
        }
    }
}
