import DockMagicKit
import SwiftUI

struct SquiggleClubSkin: DockSkin {
    let id = "squiggle-club"
    let name = "Squiggle Club"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: Club.lemon.opacity(0.25), selected: Club.coral.opacity(0.12),
                   text: .black, secondaryText: .black, separator: .black)
    }
    func background(_ c: SkinContext) -> some View { ClubBar(c: c) }
}

enum Club {
    static let mint = Color(red: 0.73, green: 0.97, blue: 0.88)
    static let coral = Color(red: 1, green: 0.28, blue: 0.32)
    static let lemon = Color(red: 1, green: 0.86, blue: 0.04)
    static let cobalt = Color(red: 0.08, green: 0.22, blue: 0.92)

    static func wobble(_ t: Double, _ i: Int) -> Double {
        sin(t * (2 * .pi / Double(9 + i % 5)) + Double(i) * 2.4)
    }

    struct Accent {
        let kind: Int
        let box: CGRect
        let scale: CGFloat
    }

    static func sidePlate(_ r: CGRect) -> CGRect {
        r.insetBy(dx: min(2.4, r.width * 0.04), dy: 0).offsetBy(dx: -0.4, dy: 0)
    }

    // Test the empty space at rounded corners as well as the straight margins.
    static func touchesPlate(_ box: CGRect, tile: CGRect) -> Bool {
        let p = sidePlate(tile)
        let radius = min(9, min(p.width, p.height) * 0.21)
        let core = p.insetBy(dx: radius, dy: radius)
        func near(_ r: CGRect, _ extra: CGFloat) -> Bool {
            let dx = max(0, r.minX-box.maxX, box.minX-r.maxX)
            let dy = max(0, r.minY-box.maxY, box.minY-r.maxY)
            return hypot(dx, dy) <= radius + extra + 0.45
        }
        return tile.intersects(box) || near(core.union(core.offsetBy(dx: 0, dy: -2.5)), 1.4)
            || near(core.offsetBy(dx: 2, dy: 2), 0)
    }

    static func sideAccents(_ size: CGSize, tiles: [CGRect], pin: CGRect?,
                            buttons: [CGRect], separator: CGRect?) -> [Accent] {
        let bounds = CGRect(origin: .zero, size: size)
        let obstacles = tiles + (buttons + [pin].compactMap { $0 }).map {
            $0.insetBy(dx: -1.5, dy: -2)
        } + [separator].compactMap { $0?.insetBy(dx: -1, dy: -1) }
        var result = [Accent]()
        func place(_ kind: Int, in slot: CGRect) {
            // Envelopes include strokes, translation and both extremes of rotation.
            let footprint: CGSize
            switch kind {
            case 0, 1: footprint = CGSize(width: 6.3, height: 27)
            case 2: footprint = CGSize(width: 6.3, height: 21)
            case 3, 6: footprint = CGSize(width: 11.4, height: 11.4)
            default: footprint = CGSize(width: 19, height: 19)
            }
            let scale = min(1, slot.width / footprint.width, slot.height / footprint.height)
            guard scale >= 0.52 else { return }
            let w = footprint.width * scale, h = footprint.height * scale
            let box = CGRect(x: slot.midX-w/2, y: slot.midY-h/2, width: w, height: h)
            guard bounds.contains(box), !obstacles.contains(where: { $0.intersects(box) }),
                  !result.contains(where: { $0.box.insetBy(dx: -8, dy: -8).intersects(box) }) else { return }
            result.append(Accent(kind: kind, box: box, scale: scale))
        }

        // Keep large coloured pieces in the open pockets beside the controls.
        func pockets(_ row: CGRect, _ left: Int, _ right: Int) {
            let margin = max(3, 25 - min(row.midY, size.height-row.midY))
            let h = min(row.height, 2 * (min(row.midY, size.height-row.midY) - 2))
            guard h > 0 else { return }
            place(left, in: CGRect(x: margin, y: row.midY-h/2, width: max(0,row.minX-margin-4), height: h))
            place(right, in: CGRect(x: row.maxX+4, y: row.midY-h/2,
                                    width: max(0,size.width-row.maxX-margin-4), height: h))
        }
        if let pin { pockets(pin, 5, 3) }
        // Small solid shapes in the corner pockets, alternating with slim ink marks.
        func mini(_ kind: Int, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            let box = CGRect(x: x-width/2, y: y-height/2, width: width, height: height)
            guard bounds.insetBy(dx: 0.4, dy: 0.4).contains(box),
                  y > 28, y < size.height-28,
                  !obstacles.contains(where: { $0.intersects(box) }),
                  !tiles.contains(where: { touchesPlate(box, tile: $0) }),
                  !result.contains(where: { $0.box.insetBy(dx: -10, dy: -10).intersects(box) }) else { return }
            result.append(Accent(kind: kind, box: box, scale: 1))
        }
        for (i, tile) in tiles.enumerated() {
            let left = i.isMultiple(of: 2)
            if i > 0 {
                let above = tiles[i-1]
                let gap = tile.minY - above.maxY
                let y = above.maxY + gap/2
                let before = result.count
                for d: CGFloat in [5.6, 4.7, 3.8, 3.1] where gap >= d + 0.2 {
                    let x = 0.85 + d/2
                    mini([7,8,9,10][(i-1)%4], left ? x : size.width-x, y, d, d)
                    if result.count > before { break }
                }
            }
            if i % 3 != 2 {
                let d = min(3.6, (left ? tile.minX : size.width-tile.maxX) - 0.85)
                if d >= 2.1 {
                    let x = 0.41 + d/2
                    mini(i % 3 == 0 ? 11 : 12, left ? x : size.width-x, tile.midY, d, 13)
                }
            }
        }
        return result
    }

    static func lift(_ r: CGRect, active: Bool, down: Bool, small: Bool) -> CGFloat {
        guard active && !down else { return 0 }
        return min(small ? 1 : 2.5, r.height * 0.07, max(0, r.minY - 1))
    }
}

struct ClubBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let accents = c.edge == .bottom ? [] : Club.sideAccents(c.size, tiles: c.tiles, pin: c.pinButton,
            buttons: [c.addButton, c.settingsButton].compactMap { $0 }, separator: c.separator)
        return ZStack(alignment: .topLeading) {
            Club.mint
            DMAnimation(c, fps: 6) { t in
                Canvas { g, size in
                    if c.edge != .bottom {
                        for (i, a) in accents.enumerated() {
                            var local = g
                            local.translateBy(x: a.box.midX, y: a.box.midY)
                            if a.kind >= 7 {
                                miniature(local, a, Club.wobble(t, i))
                                continue
                            }
                            local.scaleBy(x: a.scale, y: a.scale)
                            stamp(local, 0, 0, a.kind, Club.wobble(t, i), true)
                        }
                        return
                    }
                    var blocked = Path()
                    for rect in c.occupied { blocked.addRect(rect) }
                    if let line = c.separator { blocked.addRect(line.insetBy(dx: -1, dy: -1)) }
                    g.clip(to: blocked, options: .inverse)
                    confetti(&g, size, t)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                plate(c.tiles[i], c.hoveredIndex == i, c.pressedIndex == i)
            }
            if let r = c.pinButton { plate(r, c.hoveredControl == .pin, c.pressedControl == .pin, true) }
            if let r = c.addButton { plate(r, c.hoveredControl == .add, c.pressedControl == .add, true) }
            if let r = c.settingsButton { plate(r, c.hoveredControl == .settings, c.pressedControl == .settings, true) }
        }.frame(width: c.size.width, height: c.size.height)
    }

    func plate(_ frame: CGRect, _ hot: Bool, _ down: Bool, _ small: Bool = false) -> some View {
        let side = c.edge != .bottom
        let inset = small ? 0 : min(1.5, min(frame.width, frame.height) * 0.035)
        let r = small ? frame : side ? Club.sidePlate(frame) : frame.insetBy(dx: 0, dy: inset).offsetBy(dx: 0, dy: -0.75)
        let active = hot || down
        let hop = Club.lift(r, active: active, down: down, small: small)
        let shape = RoundedRectangle(cornerRadius: min(small ? 5 : 9, min(r.width, r.height) * 0.21), style: .circular)
        let depth: CGFloat = small ? 1.25 : 2
        return ZStack {
            shape.fill(active ? Club.coral : .black)
                .offset(x: depth, y: depth)
            shape.fill(.white)
                .overlay(shape.stroke(active ? Club.coral : .black, lineWidth: active ? (small ? 1.5 : 2.8) : 1.15))
                .offset(y: -hop)
        }
        .frame(width: r.width, height: r.height)
        .position(x: r.midX, y: r.midY)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hop)
    }

    func confetti(_ g: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let length = size.width
        let width = size.height
        let count = max(3, Int(length / 43))
        let rhythm = [0, 3, 2, 4, 1, 5, 3, 0, 6, 2, 5, 1]
        for i in 0..<(count * 2) {
            let far = i >= count
            let f = (Double(i % count) + (far ? 0.76 : 0.31)) / Double(count)
            let across = far ? width - 1.9 : 2.3
            let kind = rhythm[(i % count + (far ? 4 : 0)) % rhythm.count]
            stamp(g, length * f, across,
                  kind, Club.wobble(t, i), false)
        }
        if let line = c.separator {
            stamp(g, line.maxX + 9, width * 0.32, 5, Club.wobble(t, 3), false)
            stamp(g, line.maxX + 11, width * 0.71, 6, Club.wobble(t, 5), false)
        }
        for (i,r) in c.tiles.enumerated() {
            let p = CGPoint(x: r.minX - 3, y: i.isMultiple(of: 2) ? 7 : width - 7)
            stamp(g, p.x, p.y, [3,5,4,6][i % 4], Club.wobble(t, i+17), false)
        }
    }

    func miniature(_ base: GraphicsContext, _ a: Club.Accent, _ wave: Double) {
        var g = base
        let d = a.box.width
        var p = Path()
        if a.kind == 11 || a.kind == 12 {
            g.translateBy(x: 0, y: 0.45 * wave)
            if a.kind == 11 {
                for j in 0...4 {
                    let point = CGPoint(x: (d/2-0.55) * (j.isMultiple(of: 2) ? 1 : -1), y: Double(j)*2.6-5.2)
                    if j == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
                g.stroke(p, with: .color(.black), style: StrokeStyle(lineWidth: 1.05, lineCap: .round, lineJoin: .round))
            } else {
                for j in -1...1 {
                    p.addEllipse(in: CGRect(x: -1, y: Double(j)*4-1, width: 2, height: 2))
                }
                g.fill(p, with: .color(.black))
            }
            return
        }
        g.rotate(by: .degrees(wave * 6))
        if a.kind == 7 || a.kind == 9 {
            p.addEllipse(in: CGRect(x: -d/2, y: -d/2, width: d, height: d))
            g.fill(p, with: .color(a.kind == 7 ? Club.cobalt : Club.coral))
        } else {
            p.move(to: CGPoint(x: -0.12*d, y: -0.46*d))
            p.addLine(to: CGPoint(x: 0.45*d, y: 0.34*d))
            p.addLine(to: CGPoint(x: -0.44*d, y: 0.42*d))
            p.closeSubpath()
            g.fill(p, with: .color(a.kind == 8 ? Club.coral : Club.cobalt))
        }
    }

    func stamp(_ base: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ kind: Int, _ wave: Double, _ side: Bool) {
        var g = base
        let narrow = side && kind < 3
        g.translateBy(x: x + (narrow ? 0.12 : 0.6) * wave, y: y + 0.45 * wave)
        g.rotate(by: .degrees(narrow ? 90 + wave * 2 : wave * 7))
        var p = Path()
        switch kind {
        case 0, 1:
            p.move(to: CGPoint(x: -12, y: 1.6))
            for j in 0..<6 {
                let a = CGFloat(j * 4 - 12)
                let s: CGFloat = j.isMultiple(of: 2) ? 1 : -1
                let end = CGPoint(x: a + 4, y: -1.6 * s)
                if kind == 0 {
                    p.addCurve(to: end, control1: CGPoint(x: a + 2, y: 1.6*s),
                               control2: CGPoint(x: a + 2, y: -1.6*s))
                } else { p.addLine(to: end) }
            }
            g.stroke(p, with: .color(.black), style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
        case 2:
            for j in 0..<10 {
                p.addEllipse(in: CGRect(x: CGFloat(j%5)*4-9, y: CGFloat(j/5)*3-2.5, width: 2, height: 2))
            }
            g.fill(p, with: .color(.black))
        case 3, 6:
            p.addEllipse(in: CGRect(x: -5, y: -5, width: 10, height: 10))
            g.fill(p, with: .color(kind == 3 ? Club.coral : Club.cobalt))
        default:
            p.move(to: CGPoint(x: -3, y: -6))
            p.addLine(to: CGPoint(x: 7, y: 3))
            p.addLine(to: CGPoint(x: -6, y: 5))
            p.closeSubpath()
            g.fill(p, with: .color(kind == 4 ? Club.cobalt : Club.lemon))
            g.stroke(p, with: .color(.black), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
        }
    }
}
