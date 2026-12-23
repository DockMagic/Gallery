import DockMagicKit
import SwiftUI

struct GeneLanesSkin: DockSkin {
    let id = "gene-lanes"
    let name = "Gene Lanes"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: Color(0xD6DEFF), separator: Color(0x9297DD))
    }

    func background(_ c: SkinContext) -> some View { GelTray(c: c) }
}

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct Lane {
    let x: CGFloat
    let top: CGFloat
    let height: CGFloat
    let width: CGFloat
    let seed: Int
    let active: Bool
    let pressed: Bool
    var spill: CGFloat = 1.95

    // Keep variations stable when the Dock moves or changes size.
    func variation(_ n: Int) -> CGFloat {
        let v = sin(CGFloat(73 * seed + n * 13 + 1) * 8.23) * 437.71
        return v - floor(v)
    }

    // Positions are fractions of the usable gel height. Each pair records the
    // same band's position at rest and after separation, followed by dye load.
    private typealias Mark = (start: CGFloat, finish: CGFloat, load: CGFloat)
    private static let tracks: [[Mark]] = [
        [(0.09,0.15,0.34), (0.235,0.30,1), (0.36,0.59,0.44),
         (0.45,0.76,0.57), (0.57,0.845,0.29), (0.855,0.93,0.88)],
        [(0.12,0.18,1), (0.25,0.49,0.33), (0.335,0.64,0.53),
         (0.43,0.735,0.39), (0.745,0.83,0.90), (0.875,0.94,0.35)],
        [(0.095,0.15,0.91), (0.22,0.41,0.39), (0.31,0.63,0.54),
         (0.54,0.72,0.29), (0.63,0.80,0.46), (0.86,0.92,1)],
        [(0.09,0.14,0.45), (0.18,0.24,0.28), (0.32,0.375,1),
         (0.44,0.73,0.45), (0.53,0.83,0.33), (0.84,0.92,0.73)],
        [(0.115,0.18,1), (0.29,0.425,0.30), (0.38,0.685,0.55),
         (0.66,0.755,0.34), (0.735,0.835,0.49), (0.862,0.935,0.82)],
        [(0.085,0.14,0.42), (0.205,0.27,0.94), (0.34,0.66,0.52),
         (0.60,0.75,0.31), (0.73,0.815,1), (0.875,0.94,0.28)]
    ]
    private static let short: [Mark] = [
        (0.13,0.195,1), (0.325,0.57,0.39), (0.46,0.79,0.52), (0.84,0.925,0.76)
    ]

    private var marks: [Mark] {
        height < 39 ? Self.short : Self.tracks[seed % Self.tracks.count]
    }
    var count: Int { marks.count }

    private func center(_ index: Int, phase: CGFloat) -> CGFloat {
        let mark = marks[index]
        let distance = mark.finish - mark.start
        let duration = distance < 0.1 ? 1.0 : (distance < 0.26 ? 1.2 : 1.4)
        let time = min(1, max(0, phase * 1.4 / duration))
        let eased = time * time * (3 - 2 * time)
        let shift = (variation(index * 7) - 0.5) * 0.02
        return height * (mark.start + shift + distance * eased)
    }

    func trace(_ index: Int, phase: CGFloat, pressure: CGFloat) -> Trace {
        let k = index * 7
        let y = center(index, phase: phase)
        let above = index == 0 ? 2*y : y - center(index - 1, phase: phase)
        let below = index == count - 1 ? 2*(height - y) : center(index + 1, phase: phase) - y
        let load = marks[index].load
        let bright = load > 0.7
        let spacing = min(above, below)
        let length = width * (bright ? 0.955 + 0.045 * pressure : 0.81 + 0.11 * variation(k+1) + 0.07 * pressure)
        let scale = min(7.8, height * 0.134, width * 0.73)
        let thickness = scale * (0.24 + 0.76 * load * load)
        let limit = min(spacing * (bright ? 0.94 : 0.52), 1.48 * min(y, height-y))
        let slope = min(0.10, 0.117 * spacing / length)
        return Trace(y: y, length: length,
                     thickness: min(limit, thickness * (1 + 0.08 * phase + 0.18 * pressure)),
                     tilt: (2 * variation(k + 3) - 1) * slope,
                     intensity: load, spacing: spacing,
                     travel: y - center(index, phase: 0))
    }
}

struct Trace {
    let y, length, thickness, tilt, intensity, spacing, travel: CGFloat
}

struct PlateLayout {
    let lanes: [Lane]
    let side: Bool

    init(_ c: SkinContext) {
        side = c.edge != .bottom
        var result: [Lane] = []
        for (i, r) in c.tiles.enumerated() {
            let pressed = c.pressedIndex == i
            let on = c.hoveredIndex == i || pressed
            if side {
                // Keep the centre free even for a square gauge in a narrow side slot.
                let width = min(11, max(6.25, c.size.width * 0.21 - 9))
                let inset = 2.15 + width * 0.5
                for end in 0...1 {
                    result.append(Lane(x: end == 0 ? inset : c.size.width - inset,
                                       top: r.minY, height: r.height, width: width,
                                       seed: i * 2 + end, active: on, pressed: pressed))
                }
            } else {
                // Adjacent wells share the channel at their boundary.
                // Borrow just the unused outer margin on a wide face. Square
                // gauges keep the entire tile, including their own padding.
                let right = r.minX + (r.width > r.height * 1.4 ? 1 : 0)
                let left: CGFloat
                if i == 0 {
                    left = 2.7
                } else {
                    let previous = c.tiles[i - 1]
                    left = previous.maxX - (previous.width > previous.height * 1.4 ? 1 : 0)
                }
                let width = max(2, min(15, right - left))
                let x = i == 0 ? right - width/2 : (right + left)/2
                let down = pressed || (i > 0 && c.pressedIndex == i - 1)
                let hot = on || (i > 0 && c.hoveredIndex == i - 1) || down
                result.append(Lane(x: x, top: r.minY, height: r.height, width: width,
                                   seed: i, active: hot, pressed: down, spill: i == 0 ? 2.5 : 4.5))
                if i == c.tiles.count - 1 {
                    let edge = c.separator?.minX ?? c.addButton?.minX ?? c.size.width - 2
                    let space = max(3, edge - r.maxX)
                    let endWidth = max(2, min(13, space - 2.5))
                    result.append(Lane(x: r.maxX + endWidth / 2, top: r.minY,
                                       height: r.height, width: endWidth, seed: i + 1,
                                       active: on, pressed: pressed))
                }
            }
        }
        lanes = result
    }
}

struct GelTray: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let layout = PlateLayout(c)
        let moving = c.dockVisible && !reduced && !c.isPreview
        ZStack(alignment: .topLeading) {
            Canvas { g, s in
                g.tray(s, side: layout.side)
                for (i, r) in c.tiles.enumerated() {
                    g.sample(r, index: i, side: layout.side)
                }
                for lane in layout.lanes { g.channel(lane) }
                g.terminals(c)
            }
            if c.dockVisible || c.isPreview {
                if moving {
                    DMAnimation(c, fps: 5) { t in
                        Canvas { g, _ in
                            let a = 0.055 + 0.05 * sin(t * .pi / 4)
                            for l in layout.lanes {
                                let box = CGRect(x: l.x - l.width/2, y: l.top, width: l.width, height: l.height)
                                g.ramp(box, [Color.clear, Color(0x28FF92).opacity(a), .clear], across: true)
                            }
                        }
                    }
                }
                ForEach(layout.lanes.indices, id: \.self) { i in
                    let l = layout.lanes[i]
                    Current(lane: l, phase: l.active ? (c.isPreview ? 0.55 : 1) : 0,
                            pressure: l.pressed ? 1 : 0)
                        .frame(width: l.width + 12, height: l.height + 6)
                        .offset(x: l.x - l.width/2 - 6, y: l.top - 3)
                        .animation(moving ? .linear(duration: l.active ? 1.4 : 1.1) : nil, value: l.active)
                        .animation(moving ? .easeOut(duration: 0.16) : nil, value: l.pressed)
                }
                ForEach(c.tiles.indices, id: \.self) { i in
                    let r = c.tiles[i]
                    let down = c.pressedIndex == i
                    let on = down || c.hoveredIndex == i
                    let span = min(96, r.width * 0.66)
                    let tight = r.width < 1.25 * r.height || r.height < 53
                    let depth: CGFloat = tight ? 6.1 : 8.2
                    let edgeDepth: CGFloat = tight ? 4.3 : 6.0
                    Refraction(power: on ? (c.isPreview ? 0.9 : 1) : 0)
                        .frame(width: r.width, height: edgeDepth)
                        .offset(x: r.minX, y: r.maxY + 3.1 - edgeDepth)
                        .animation(moving ? .easeInOut(duration: on ? 0.72 : 0.95) : nil, value: on)
                    Electrode(charge: on ? (c.isPreview ? 0.88 : 1) : 0, pressure: down ? 1 : 0)
                        .frame(width: span, height: depth)
                        .offset(x: r.midX - span/2, y: r.maxY + (tight ? -0.85 : -3.4))
                        .animation(moving ? .easeInOut(duration: on ? 0.8 : 0.65) : nil, value: on)
                        .animation(moving ? .easeOut(duration: 0.16) : nil, value: down)
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
        .transaction {
            if !moving {
                $0.animation = nil
                $0.disablesAnimations = true
            }
        }
    }
}
