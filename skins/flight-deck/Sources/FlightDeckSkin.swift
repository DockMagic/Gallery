import DockMagicKit
import SwiftUI

struct FlightDeckSkin: DockSkin {
    let id = "flight-deck"
    let name = "Flight Deck"

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .clear,
                   selected: Lighting.selection.color.opacity(Lighting.selectionOpacity), text: .white,
                   secondaryText: Lighting.label.color, separator: Ink(0xc9b798).color.opacity(0.6))
    }

    func background(_ c: SkinContext) -> some View { FlightPanel(c: c) }
}

struct Ink {
    let r, g, b: Double

    init(_ hex: Int) {
        self.init(Double(hex >> 16), Double((hex >> 8) & 255), Double(hex & 255))
    }

    private init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    func mix(_ other: Ink, _ amount: Double) -> Ink {
        Ink(r + (other.r - r) * amount, g + (other.g - g) * amount, b + (other.b - b) * amount)
    }

    var color: Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
}

enum Lighting {
    static let selection = Ink(0xff9500)
    static let selectionOpacity = 0.07
    static let label = Ink(0xffd398)
    static let amber = Ink(0xffb64e)
    static let floodOpacity = 0.12

    static func daylight(_ minute: Int) -> Double {
        let x = max(0, min(1, Double(min(minute - 360, 1200 - minute)) / 120))
        return x * x * (3 - 2 * x)
    }

    static func lamp(_ index: Int, day: Double) -> Ink {
        switch index % 3 {
        case 0: return Ink(0xff7134).mix(Ink(0xffb534), day)
        case 1: return Ink(0x6de59a).mix(Ink(0x42fbb1), day)
        default: return Ink(0xffd0c5).mix(Ink(0xf4fdff), day)
        }
    }

    static func intensity(_ index: Int, time: Double) -> Double {
        let phase = Double(index) * 2.4
        let period = Double(13 + index % 5 * 3)
        return 0.81 + 0.19 * sin(time * 2 * .pi / period + phase)
    }

    static func bank(_ time: Double) -> Double {
        0.78 * sin(time * 2 * .pi / 52 + 0.9) + 0.22 * sin(time * 2 * .pi / 83)
    }

    static func face(day: Double, active: Bool, down: Bool) -> [Ink] {
        if down { return [Ink(0x462007), Ink(0x643309), Ink(0x38190b)] }
        if active { return [Ink(0x713b0e), Ink(0x49250d), Ink(0x301b11)] }
        return [Ink(0x20252b).mix(Ink(0x393f45), day),
                Ink(0x12161b).mix(Ink(0x292e34), day),
                Ink(0x1c2026).mix(Ink(0x32373e), day)]
    }
}

// Work along the bar, with the edge nearest the screen boundary at the bottom.
struct DeckAxis {
    let size: CGSize
    let vertical, left: Bool
    var length: CGFloat { vertical ? size.height : size.width }
    var depth: CGFloat { vertical ? size.width : size.height }

    func local(_ r: CGRect) -> CGRect {
        guard vertical else { return r }
        return CGRect(x: r.minY, y: left ? depth - r.maxX : r.minX, width: r.height, height: r.width)
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        if !vertical { return CGPoint(x: x, y: y) }
        return CGPoint(x: left ? depth - y : y, y: x)
    }

    func orient(_ g: inout GraphicsContext) {
        if vertical {
            g.concatenate(CGAffineTransform(a: 0, b: 1, c: left ? -1 : 1, d: 0,
                                            tx: left ? depth : 0, ty: 0))
        }
    }
}

struct PanelLayout {
    let frames: [CGRect]
    let lamps: [CGRect]
    let strip: CGRect
    let dial: CGRect?

    init(axis: DeckAxis, tiles: [CGRect], controls: [CGRect], divider: CGRect?) {
        let bays = tiles.map(axis.local)
        frames = bays
        let occupied = bays + controls.map(axis.local) + [divider].compactMap { $0 }.map(axis.local)
        let margin = occupied.map { axis.depth - $0.maxY }.min() ?? 6
        let height = min(6, max(0, margin - 0.12))
        let width = min(224, axis.length * 0.62, height * 48)
        strip = CGRect(x: (axis.length - width) / 2, y: axis.depth - height - 0.06,
                       width: width, height: height)

        var lights: [CGRect] = []
        var instrument: CGRect?
        var end: CGFloat = 0
        for item in occupied.sorted(by: { $0.minX < $1.minX }) {
            let gap = item.minX - end
            let x = end + gap / 2
            let y = axis.depth / 2
            if gap >= 23, end > 0, instrument == nil, axis.depth >= 32 {
                let d = min(gap - 5, axis.depth * 0.55, 32)
                instrument = CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)
            } else if gap >= 4, end > 0 || gap >= 10 {
                let d = min(gap - 0.25, 8.5)
                lights.append(CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
            }
            end = max(end, item.maxX)
        }
        // On a single-bay Dock, stack the remaining colours in the widest gap.
        if lights.count < 3, let slot = lights.indices.max(by: { lights[$0].width < lights[$1].width }) {
            let count = 4 - lights.count
            let center = lights.remove(at: slot)
            let diameter = min(center.width, (axis.depth - 2 * height - 5) / CGFloat(count) - 2)
            if diameter >= 3 {
                for i in 0..<count {
                    let offset = (CGFloat(i) - CGFloat(count - 1) / 2) * (diameter + 2)
                    lights.insert(CGRect(x: center.midX - diameter / 2, y: center.midY + offset - diameter / 2,
                                         width: diameter, height: diameter), at: slot + i)
                }
            } else {
                lights.insert(center, at: slot)
            }
        }
        lamps = lights
        dial = instrument
    }
}

struct FlightPanel: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let axis = DeckAxis(size: c.size, vertical: c.edge != .bottom, left: c.edge == .left)
        let layout = PanelLayout(axis: axis, tiles: c.tiles,
                                 controls: [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 },
                                 divider: c.separator)
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: clock.date)
            let day = Lighting.daylight((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            ZStack {
                Canvas { g, _ in
                    axis.orient(&g)
                    let panel = Metalwork(day: day, axis: axis)
                    panel.backplate(&g)
                    for (index, frame) in layout.frames.enumerated() {
                        panel.bay(&g, frame, active: c.hoveredIndex == index || c.pressedIndex == index,
                                  down: c.pressedIndex == index)
                    }
                    if let r = c.addButton {
                        panel.button(&g, axis.local(r), c.hoveredControl == .add, c.pressedControl == .add)
                    }
                    if let r = c.settingsButton {
                        panel.button(&g, axis.local(r), c.hoveredControl == .settings, c.pressedControl == .settings)
                    }
                    if let r = c.pinButton {
                        panel.button(&g, axis.local(r), c.hoveredControl == .pin, c.pressedControl == .pin)
                    }
                    for r in layout.lamps {
                        panel.socket(&g, r, single: abs(r.midY - axis.depth / 2) < 0.01)
                    }
                }
                ForEach(layout.frames.indices, id: \.self) { i in
                    let r = layout.frames[i]
                    let active = c.hoveredIndex == i || c.pressedIndex == i
                    let scale = min(1, min(r.width, r.height) / 38)
                    GuardCover(lift: active ? 1 : 0, rise: min(6, r.minY + 0.7))
                        .frame(width: 22, height: 16)
                        .scaleEffect(scale)
                        .rotationEffect(.degrees(!axis.vertical ? 0 : axis.left ? 90 : -90))
                        .position(axis.point(r.midX, r.minY + 1.4 * scale))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.19), value: active)
                }
                DMAnimation(c, fps: 6) { time in
                    Canvas { g, _ in
                        axis.orient(&g)
                        let instruments = Instruments(day: day, time: time)
                        for (i, r) in layout.lamps.enumerated() {
                            instruments.bulb(&g, r, index: i)
                        }
                        instruments.horizon(&g, layout.strip, round: false)
                        if let r = layout.dial { instruments.horizon(&g, r, round: true) }
                    }
                }
            }
        }
    }
}
