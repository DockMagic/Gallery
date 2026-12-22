import DockMagicKit
import SwiftUI

struct PrimaryBlocksSkin: DockSkin {
    let id = "primary-blocks"
    let name = "Primary Blocks"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Paint.yellow.opacity(0.12),
                   text: .black, secondaryText: .black, separator: .black)
    }
    func background(_ c: SkinContext) -> some View { Composition(c: c) }
}

enum Paint {
    static let paper = Color(red: 0.977, green: 0.967, blue: 0.927)
    static let red = Color(red: 0.91, green: 0.095, blue: 0.055)
    static let blue = Color(red: 0.025, green: 0.22, blue: 0.79)
    static let yellow = Color(red: 1, green: 0.84, blue: 0)
    static let interval: TimeInterval = 180
    static func alternate(_ seconds: TimeInterval) -> Bool {
        Int(seconds / interval) % 2 != 0
    }
    static func bar(_ r: CGRect, pressed: Bool) -> CGRect {
        let h = min(r.height * 0.16, pressed ? 10 : 7)
        return CGRect(x: r.minX, y: r.maxY - h, width: r.width, height: h)
    }
}

// Work in distances along and across the strip only for the painted grid.
struct Grid {
    let side: Bool
    let size: CGSize
    var span: CGFloat { side ? size.width : size.height }
    var length: CGFloat { side ? size.height : size.width }
    func swap(_ r: CGRect) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }
    func gap(_ left: CGFloat, _ right: CGFloat) -> CGRect {
        let w = min(5, max(0, right - left))
        return CGRect(x: (left + right - w) / 2, y: 0, width: w, height: span)
    }
    // Reserve two points on each side before measuring the visible pigment.
    static func pigment(_ slot: CGRect) -> CGRect? {
        guard slot.size.width >= 9, slot.size.height >= 9 else { return nil }
        return slot.insetBy(dx: 2, dy: 2)
    }
    static func slider(_ slot: CGRect, phase: Bool) -> CGRect? {
        guard pigment(slot) != nil else { return nil }
        let h = max(9, (slot.height * 0.56).rounded())
        return CGRect(x: slot.minX, y: phase ? slot.maxY-h : slot.minY,
                      width: slot.width, height: h)
    }
    func margin(_ tile: CGRect, end: Bool) -> CGRect {
        let h = max(0, end ? span - tile.maxY : tile.minY)
        let w = min(tile.width * 0.72, span * 1.42)
        return CGRect(x: end ? tile.maxX - w : tile.minX, y: end ? tile.maxY : 0,
                      width: w, height: h)
    }
}

struct Composition: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var origin = Date()
    var active: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
            return c.tiles[i]
        }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        ZStack(alignment: .topLeading) {
            if reduce {
                painting(false)
            } else {
                TimelineView(.periodic(from: origin, by: Paint.interval)) { tick in
                    let phase = Paint.alternate(tick.date.timeIntervalSinceReferenceDate)
                    painting(phase).animation(.easeInOut(duration: 1.2), value: phase)
                }
            }
            ForEach(Array(c.occupied.enumerated()), id: \.offset) { _, r in
                let bar = Paint.bar(r, pressed: c.pressedControl != nil || c.pressedIndex != nil)
                Highlight(r: r, bar: bar, side: c.edge != .bottom, reduce: reduce, active: active == r)

                    .offset(x: r.minX, y: r.minY)
            }
        }
    }

    func painting(_ phase: Bool) -> some View {
        let g = Grid(side: c.edge != .bottom, size: c.size)
        let tiles = c.tiles.map(g.swap).sorted { $0.minX < $1.minX }
        let controls = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }.map(g.swap)
        let track: CGRect? = {
            if let pin = c.pinButton {
                let b = g.swap(pin)
                return CGRect(x: 0, y: b.maxY, width: b.maxX + 2, height: g.span-b.maxY)
            }
            guard tiles.count >= 3 else { return nil }
            let i = (tiles.count - 1) / 2
            let x = tiles[i-1].maxX
            return CGRect(x: x, y: 0, width: tiles[i].minX-x, height: g.span)
        }()
        return ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                func fill(_ r: CGRect, _ color: Color) {
                    guard r.width > 0, r.height > 0 else { return }
                    ctx.fill(Path(g.swap(r)), with: .color(color))
                }
                func panel(_ r: CGRect, _ color: Color) {
                    guard let inner = Grid.pigment(r) else { return }
                    fill(r, .black)
                    fill(inner, color)
                }
                fill(CGRect(x: 0, y: 0, width: g.length, height: g.span), Paint.paper)
                for t in tiles { fill(t, .white) }
                for (i,t) in tiles.enumerated() {
                    let start = i > 0 ? tiles[i-1].maxX :
                        controls.filter { $0.maxX <= t.minX }.map(\.maxX).max() ?? 0
                    let space = t.minX - start
                    let slot = CGRect(x: start, y: 0, width: space, height: g.span)
                    if slot == track, Grid.pigment(slot) != nil {
                        panel(slot, Paint.paper)
                    } else if (i == 0 || i == max(1, tiles.count * 2 / 3)),
                              Grid.pigment(slot) != nil {
                        let h = max(9, (g.span * 0.68).rounded())
                        panel(slot, Paint.paper)
                        panel(CGRect(x: start, y: i == 0 ? 0 : g.span-h,
                                     width: space, height: h), i == 0 ? Paint.red : Paint.blue)
                    } else {
                        fill(g.gap(start, t.minX), .black)
                    }
                    if i == 0 { panel(g.margin(t, end: false), Paint.red) }
                    if i == tiles.count-1 { panel(g.margin(t, end: true), Paint.blue) }
                }
                if let last = tiles.last {
                    let end = controls.filter { $0.minX >= last.maxX }.map(\.minX).min() ?? g.length
                    fill(g.gap(last.maxX, end), .black)
                }
                // The pin and paired buttons leave room for larger blocks at the ends.
                if let pin = c.pinButton {
                    let b = g.swap(pin)
                    panel(CGRect(x: 0, y: 0, width: b.maxX + 2, height: b.minY), Paint.red)
                    if let track { panel(track, Paint.paper) }
                }
                if let add = c.addButton, let settings = c.settingsButton {
                    let a = g.swap(add), b = g.swap(settings)
                    let x = min(a.minX, b.minX) - 2
                    let y = max(a.maxY, b.maxY)
                    panel(CGRect(x: x, y: y, width: g.side ? g.length-x : max(a.maxX,b.maxX)-x, height: g.span-y), Paint.blue)
                    if g.side {
                        panel(CGRect(x: x, y: 0, width: g.length-x, height: min(a.minY,b.minY)), Paint.blue)
                    } else {
                        panel(CGRect(x: x, y: 0, width: max(a.maxX,b.maxX)-x, height: min(a.minY,b.minY)), Paint.yellow)
                        let right = max(a.maxX,b.maxX)
                        panel(CGRect(x: right, y: 0, width: g.length-right, height: g.span), Paint.red)
                    }
                }
                for b in controls {
                    fill(b.insetBy(dx: -2, dy: -2), .black)
                    fill(b, .white)
                }
                let border = min(2, (tiles + controls).map { min($0.minY, g.span-$0.maxY) }.min() ?? 2)
                ctx.stroke(Path(CGRect(origin: .zero, size: c.size)), with: .color(.black), lineWidth: 2 * max(0,border))
            }
            if let track, let slider = Grid.slider(track, phase: phase) {
                let block = g.swap(slider)
                Rectangle().fill(Paint.yellow)
                    .border(Color.black, width: 2)
                    .frame(width: block.width, height: block.height)
                    .offset(x: block.minX, y: block.minY)
            }
        }
    }
}

struct Highlight: View {
    let r: CGRect
    let bar: CGRect
    let side: Bool
    let reduce: Bool
    let active: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            if side && active {
                Rectangle().strokeBorder(Paint.yellow, lineWidth: min(3, bar.height / 2))
            }
            Rectangle().fill(Paint.yellow).frame(height: bar.height)
                .offset(x: active ? 0 : -r.width)
        }
        .frame(width: r.width, height: r.height, alignment: .bottom).clipped()
        .animation(reduce || !active ? nil : .easeOut(duration: 0.19), value: active)
    }
}
