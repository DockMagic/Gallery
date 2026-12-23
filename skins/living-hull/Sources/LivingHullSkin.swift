import DockMagicKit
import SwiftUI

struct LivingHullSkin: DockSkin {
    let id = "living-hull"
    let name = "Living Hull"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: .clear,
                   text: nacre(0xfff3d9), secondaryText: nacre(0xdecfbd), separator: nacre(0x92c2b9))
    }

    func background(_ c: SkinContext) -> some View { LivingHull(c: c) }
}

func nacre(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255)
}

struct HullLayout {
    let side: Bool
    let span: CGFloat
    let length: CGFloat
    let cells: [CGRect]

    func throat(_ i: Int) -> CGFloat {
        let r = cells[i]
        let short = side ? r.height < span * 0.84 : r.width < span * 1.12
        guard short else { return 0 }
        let t = tiles[i]
        return min(min(t.width, t.height) * 0.38 + 8.5, min(r.width * 0.5, r.height * 0.5 + 3))
    }
    let tiles: [CGRect]

    init(_ c: SkinContext) {
        tiles = c.tiles
        let vertical = c.edge != .bottom
        side = vertical
        let width = vertical ? c.size.width : c.size.height
        let run = vertical ? c.size.height : c.size.width
        span = width
        length = run
        var areas = [CGRect]()
        for (i, r) in c.tiles.enumerated() {
            let low = vertical ? r.minY : r.minX
            let high = vertical ? r.maxY : r.maxX
            let before = i > 0 ? c.tiles[i - 1] : nil
            let after = i + 1 < c.tiles.count ? c.tiles[i + 1] : nil
            let gapA = before.map { (low - (vertical ? $0.maxY : $0.maxX)) / 2 }
            let gapB = after.map { ((vertical ? $0.minY : $0.minX) - high) / 2 }
            let start = max(0, low - max(0, gapA ?? min(low, vertical ? 2 : 4)))
            let end = min(run, high + max(0, gapB ?? (vertical ? 2 : 4)))
            let extent = max(0, end - start)
            areas.append(vertical ? CGRect(x: 0, y: start, width: width, height: extent)
                                  : CGRect(x: start, y: 0, width: extent, height: width))
        }
        cells = areas
    }

    // Both sides of the mantle pass through the same joints as the chambers.
    var contour: Path {
        let cap = min(span * 0.31, length * 0.34)
        let r = min(cap, side ? 12 : 16)
        var stops: [CGFloat] = [r]
        for rect in cells {
            let x = side ? rect.maxY : rect.maxX
            if let prev = stops.last, x > prev + 6, x < length - r - 6 { stops.append(x) }
        }
        stops.append(length - r)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
        }
        var path = Path()
        for face in 0...1 {
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                point(x, face == 0 ? y : span - y)
            }
            let order = face == 0 ? stops : stops.reversed().map { $0 }
            let sign: CGFloat = face == 0 ? 1 : -1
            let outer = face == 0 ? CGFloat(0.35) : length - 0.35
            let inner = face == 0 ? r : length - r
            if face == 0 { path.move(to: p(outer, span / 2)) }
            path.addCurve(to: p(inner, 2.5), control1: p(outer, r * 0.67), control2: p(outer + sign * 3, 3.7))
            for (i, pair) in zip(order, order.dropFirst()).enumerated() {
                let (x, y) = pair
                let d = y - x
                let lip = CGFloat(3.9) + (i % 3 == 1 && i < order.count - 2 ? 0.55 : 0)
                path.addCurve(to: p(y, lip), control1: p(x + d * 0.16, -0.22), control2: p(x + d * 0.82, -0.05))
            }
            let end = length - outer
            path.addCurve(to: p(end, span / 2), control1: p(end - sign * 3, 3.7), control2: p(end, r * 0.67))
        }
        path.closeSubpath()
        return path
    }
}

struct LivingHull: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var moving: Bool { !reduce && c.dockVisible && !c.isPreview }

    var body: some View {
        let plan = HullLayout(c)
        let art = mantle(plan)
        if moving {
            DMAnimation(c, fps: 6) { t in
                let breath = 1 + 0.94 * sin(t * .pi / 8) / max(plan.span, 1)
                art.scaleEffect(x: plan.side ? breath : 1, y: plan.side ? 1 : breath)
            }
        } else { art }
    }

    func mantle(_ plan: HullLayout) -> some View {
        let contour = plan.contour
        return ZStack(alignment: .topLeading) {
            Canvas { g, size in
                Shell.paint(&g, layout: plan, context: c)
            }
            ForEach(plan.cells.indices, id: \.self) { i in
                let area = plan.cells[i]
                let down = c.pressedIndex == i
                let open = c.hoveredIndex == i || down
                let throat = plan.throat(i)
                Chamber(side: plan.side, index: i, throat: throat,
                        phase: open ? (c.isPreview ? 0.60 : 1) : 0,
                        pressure: down ? 1 : 0)
                    .frame(width: area.width, height: area.height + 12)
                    .position(x: area.midX, y: area.midY)
                    .zIndex(throat > 0 ? 1 : 0)
                    .animation(moving ? .easeInOut(duration: open ? 0.8 : 0.65) : nil, value: open)
                    .animation(moving ? .easeOut(duration: down ? 0.2 : 0.32) : nil, value: down)
            }
            contour.stroke(nacre(0x07141c), lineWidth: 1.1).zIndex(2)
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(contour)
    }
}
