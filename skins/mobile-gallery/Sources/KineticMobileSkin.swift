import DockMagicKit
import SwiftUI

struct KineticMobileSkin: DockSkin {
    let id = "kinetic-mobile"
    let name = "Kinetic Mobile"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Paint.gold.opacity(0.095),
                   text: .black, secondaryText: .black, separator: .black.opacity(0.45))
    }

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    func background(_ c: SkinContext) -> some View { Gallery(c: c) }
}

struct Push {
    let source: Double
    let start: Double

    func displacement(at position: Double, now: Double) -> Double {
        let distance = abs(position - source)
        let age = now - start - distance / 450
        guard age > 0, age < 6, distance < 540 else { return 0 }
        return sin(5.6 * age) * exp(-0.76 * age - distance / 200) * min(1, 6 - age) * min(1, (540 - distance) / 150)
    }
}

struct Air {
    let time: Double
    let now: Double
    let pushes: [Push]

    func swing(_ position: Double, _ phase: Double) -> Double {
        let breeze = 0.13 * sin(time * 0.63 + phase) + 0.07 * sin(time * 0.97 - phase)
        let wave = pushes.reduce(0.0) { $0 + $1.displacement(at: position, now: now) }
        return breeze + 0.8 * tanh(1.45 * wave)
    }

    func facing(_ phase: Double) -> Double {
        0.84 + 0.16 * cos(time * 0.71 + phase)
    }

    static func light(hour: Double) -> CGSize {
        let angle = (hour - 12) * .pi / 12
        return CGSize(width: -4.6 * sin(angle), height: 3.3 - 1.5 * cos(angle))
    }
}

private struct Gallery: View {
    let c: SkinContext
    @State private var pushes: [Push] = []
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let side = c.edge != .bottom
        let active = c.pressedIndex ?? c.hoveredIndex
        let layout = Rig(size: c.size, side: side, tiles: c.tiles, controls: [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap { $0 })
        ZStack {
            LinearGradient(colors: [Color.white, Color(white: 0.971)], startPoint: .top, endPoint: .bottom)
            ForEach(Array(c.tiles.enumerated()), id: \.offset) { i, r in
                RoundedRectangle(cornerRadius: min(6, min(r.width, r.height) * 0.15))
                    .fill(Paint.plate(active: active == i, pressed: c.pressedIndex == i))
                    .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
            }
            TimelineView(.periodic(from: .now, by: 60)) { clock in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: clock.date)
                let hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
                let light = Air.light(hour: hour)
                DMAnimation(c, fps: 10) { t in
                    Canvas { g, _ in
                        let air = Air(time: reduced ? 0 : t, now: Date.timeIntervalSinceReferenceDate,
                                      pushes: reduced ? [] : pushes)
                        Artist(layout, air: air).draw(in: g, light: light)
                    }
                }
            }
            ForEach(Array([c.addButton, c.settingsButton, c.pinButton].enumerated()), id: \.offset) { i, frame in
                if let r = frame {
                    let over = (i == 0 && c.hoveredControl == .add) || (i == 1 && c.hoveredControl == .settings) || (i == 2 && c.hoveredControl == .pin)
                    let down = (i == 0 && c.pressedControl == .add) || (i == 1 && c.pressedControl == .settings) || (i == 2 && c.pressedControl == .pin)
                    Circle().fill(Paint.plate(active: over, pressed: down))
                        .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                }
            }
        }
        .onChange(of: c.hoveredIndex) { _, value in
            guard !reduced, let i = value, c.tiles.indices.contains(i) else { return }
            let now = Date.timeIntervalSinceReferenceDate
            let tile = c.tiles[i]
            pushes = Array(pushes.filter { now - $0.start < 7.2 }.suffix(3))
                + [Push(source: side ? tile.midY : tile.midX, start: now)]
        }
    }
}

enum Paint {
    static let red = Color(red: 0.94, green: 0.095, blue: 0.052)
    static let gold = Color(red: 1, green: 0.76, blue: 0)
    static let blue = Color(red: 0.015, green: 0.24, blue: 0.84)
    static let ink = Color(white: 0.045)
    static func plate(active: Bool, pressed: Bool) -> Color {
        if pressed { return gold.opacity(0.36) }
        return active ? gold.opacity(0.21) : .white.opacity(0.6)
    }
}

// The end fittings vary by edge. Find free strips around them, including the
// outside of the last button and both sides of the pin.
struct Rig {
    let side: Bool
    // The upper suspension rail, or the two vertical suspension wires.
    let top: Double
    let margin: Double
    let ends: [CGRect]
    let gaps: [CGRect]
    let endRails: [CGRect]

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) {
        self.side = side

        var strips: [CGRect] = []
        var spaces: [CGRect] = []
        var rails: [CGRect] = []
        let all = controls.map { $0.insetBy(dx: -0.5, dy: -0.5) } + tiles
        top = max(0, min(8, all.map(\.minY).min() ?? 0))
        let left = all.map(\.minX).min() ?? 0
        let right = size.width - (all.map(\.maxX).max() ?? size.width)
        margin = max(0, min(5, left, right))
        let bounds = CGRect(origin: .zero, size: size)
        func collect(_ area: CGRect) {
            guard area.width >= 6, area.height >= 8 else { return }
            let blocks = all.map { $0.intersection(area) }.filter { !$0.isNull && !$0.isEmpty }
            let clearance = (blocks.map(\.minY).min() ?? area.maxY) - area.minY
            if side && clearance >= 3 {
                rails.append(CGRect(x: area.minX, y: area.minY, width: area.width, height: min(8, clearance)))
            }
            var x = area.minX
            for b in blocks.sorted(by: { $0.minX < $1.minX }) + [CGRect(x: area.maxX, y: 0, width: 0, height: 0)] {
                if b.minX - x >= 6 {
                    strips.append(CGRect(x: x, y: area.minY, width: b.minX - x, height: area.height))
                }
                x = max(x, b.maxX)
            }
        }
        if let first = tiles.first, let last = tiles.last {
            if side {
                collect(CGRect(x: 0, y: 0, width: size.width, height: first.minY))
                let y = max(last.maxY, all.filter { $0.minY >= last.maxY && $0.width > size.width * 0.5 }.map(\.maxY).max() ?? last.maxY)
                collect(CGRect(x: 0, y: y, width: size.width, height: max(0, size.height - y)))
            } else {
                collect(CGRect(x: 0, y: 0, width: first.minX, height: size.height))
                collect(CGRect(x: last.maxX, y: 0, width: max(0, size.width - last.maxX), height: size.height))
            }
            for (a,b) in zip(tiles, tiles.dropFirst()) {
                let gap = side ? CGRect(x: 0, y: a.maxY, width: size.width, height: b.minY - a.maxY)
                               : CGRect(x: a.maxX, y: 0, width: b.minX - a.maxX, height: size.height)
                if side ? b.minY > a.maxY : b.minX > a.maxX {
                    if !all.contains(where: { !$0.intersection(gap).isEmpty }) { spaces.append(gap) }
                }
            }
        } else {
            let split = side ? all.first { $0.width > size.width * 0.5 && $0.height <= 3 } : nil
            if let split {
                collect(CGRect(x: 0, y: 0, width: size.width, height: split.minY))
                collect(CGRect(x: 0, y: split.maxY, width: size.width, height: size.height - split.maxY))
            } else { collect(bounds) }
        }
        ends = strips
        gaps = spaces
        endRails = rails
    }
}
