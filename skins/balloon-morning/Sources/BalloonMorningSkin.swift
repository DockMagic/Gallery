import SwiftUI
import DockMagicKit

struct BalloonMorningSkin: DockSkin {
    let id = "balloon-morning"
    let name = "Balloon Morning"

    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.24), text: Color(rgb: 0x102344),
                   secondaryText: Color(rgb: 0x162946), separator: Color(rgb: 0x374464).opacity(0.68))
    }

    func background(_ c: SkinContext) -> some View {
        let sky = Landscape(size: c.size, vertical: c.edge != .bottom, tiles: c.tiles,
                            obstacles: [c.pinButton, c.separator, c.settingsButton, c.addButton].compactMap { $0 })
        let focus = (c.pressedIndex ?? c.hoveredIndex).flatMap {
            c.tiles.indices.contains($0) ? sky.nearest(to: c.tiles[$0]) : nil
        }
        return ZStack {
            TimelineView(.periodic(from: .now, by: 60)) { clock in
                Sunrise(sky: sky, rose: Dawn.rose(at: clock.date))
            }
            // Side flights use the space between rows, including the plate rims.
            Glass(c: c).zIndex(sky.vertical ? 1 : 2)
            Flight(c: c, sky: sky, focus: focus).zIndex(sky.vertical ? 2 : 1)
        }
    }
}

extension Color {
    init(rgb: Int, toward: Int? = nil, mix: Double = 0) {
        func component(_ shift: Int) -> Double {
            let a = Double((rgb >> shift) & 255)
            let b = Double(((toward ?? rgb) >> shift) & 255)
            return (a + (b - a) * mix) / 255
        }
        self.init(red: component(16), green: component(8), blue: component(0))
    }
}

enum Dawn {
    static func smooth(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }

    static func rose(at date: Date, calendar: Calendar = .current) -> Double {
        let local = calendar.dateComponents([.hour, .minute], from: date)
        let hour = Double(local.hour ?? 0) + Double(local.minute ?? 0) / 60
        return smooth((hour - 16) / 3) * (1 - smooth((hour - 21) / 3))
    }
}

struct Aerostat {
    let center: CGPoint
    let height: CGFloat
    let depth: Double
    let style: Int
    let phase: Double
    let lift: CGFloat
    let drift: CGFloat

    var speed: Double { 0.21 + 0.26 * depth }

    // Include the outline, the full burner glow and simultaneous bob and sway.
    static let halfWidth: CGFloat = 0.36
    static let halfHeight: CGFloat = 0.52
    static let bob: CGFloat = 0.042
    static let climb: CGFloat = 0.36
    static let travel: CGFloat = 0.18
    static let pathHeight = 2 * (halfHeight + bob) + climb
    static let pathWidth = 2 * (halfWidth + travel)

    func position(time: Double, response: Response) -> CGPoint {
        let aside = min(1, max(-1, response.aside))
        return CGPoint(x: center.x + drift * (0.36 * sin(time * speed * 0.71 + phase) + 0.64 * aside),
                       y: center.y + height * Self.bob * sin(time * speed + phase * 3) - lift * response.rise)
    }
}

struct Landscape {
    let size: CGSize
    let vertical: Bool
    let sun: CGPoint
    let radius: CGFloat
    let balloons: [Aerostat]
    let obstacles: [CGRect]

    init(size: CGSize, vertical: Bool, tiles: [CGRect], obstacles: [CGRect]) {
        self.size = size
        self.vertical = vertical
        self.obstacles = obstacles
        let across = vertical ? size.width : size.height
        let unit = min(across, 92)
        let bar = CGRect(origin: .zero, size: size)
        let margin = min(1.75, across * 0.05)
        let frames = tiles.map { bar.intersection($0).insetBy(dx: margin, dy: margin) }.filter { !$0.isEmpty }
        let depths = [0.82, 1.0, 0.48, 0.91, 0.29, 0.79, 0.6]
        let styles = [0, 2, 1, 3, 0, 1, 2]
        var fleet: [Aerostat] = []
        func place(in box: CGRect, x: CGFloat, y: CGFloat, depth: Double, style: Int) {
            let desired = max(13, unit * (0.36 + depth * 0.23))
            let minimum = vertical ? max(10, min(16, unit * 0.25)) : 10
            let ideal = min(desired, box.height / Aerostat.pathHeight, box.width / Aerostat.pathWidth)
            // Only compress the motion at the smallest sizes. Never shrink a
            // balloon further or trade the row's text clearance for a longer climb.
            guard ideal >= minimum || unit < 40 else { return }
            let h = max(minimum, ideal)
            let foot = h * (Aerostat.halfHeight + Aerostat.bob)
            let lift = min(h * Aerostat.climb, box.height - 2 * foot)
            let drift = min(h * Aerostat.travel, box.width / 2 - h * Aerostat.halfWidth)
            guard lift >= h * 0.18, drift >= h * 0.06 else { return }
            let half = h * Aerostat.halfWidth + drift
            let cx = min(box.maxX - half, max(box.minX + half, box.minX + box.width * x))
            let cy = min(box.maxY - foot, max(box.minY + foot + lift, box.minY + box.height * y))
            let bounds = CGRect(x: cx - half, y: cy - foot - lift, width: 2 * half, height: 2 * foot + lift)
            guard !obstacles.contains(where: { bounds.intersects($0) }) else { return }
            let phase = Double(fleet.count) * 2.41 + 1.1
            fleet.append(Aerostat(center: CGPoint(x: cx, y: cy), height: h,
                                  depth: depth, style: style, phase: phase, lift: lift, drift: drift))
        }
        let last = frames.last ?? bar
        let wideCount = frames.filter { $0.width > unit * 1.85 }.count
        let widest = frames.max(by: { $0.width < $1.width }) ?? bar
        let sunFrame = vertical || wideCount == 0 ? last : widest
        let disk = frames.isEmpty ? 0 : min(unit * 0.324, sunFrame.height * 0.36, sunFrame.width * (vertical ? 0.31 : 0.24))
        radius = disk
        if vertical {
            sun = CGPoint(x: sunFrame.midX + sunFrame.width * (frames.count == 2 ? 0.17 : -0.17), y: sunFrame.midY - sunFrame.height * 0.13)
        } else {
            sun = CGPoint(x: sunFrame.minX + max(disk, sunFrame.width * 0.28), y: sunFrame.midY)
        }
        if vertical {
            // SkinContext supplies tile frames, not the individual glyphs.
            // Leave a full-width band for the centered icon or two text lines.
            let padding = min(23, across * 0.31)
            var top: CGFloat = 4
            for box in frames {
                let bottom = box.midY - padding
                defer { top = box.midY + padding }
                if box == last && fleet.count >= 3 { break }
                guard bottom > top else { continue }
                let inset: CGFloat = unit < 40 ? 0.75 : 2
                var gap = CGRect(x: inset, y: top, width: size.width - 2 * inset, height: bottom - top)
                let right = fleet.count.isMultiple(of: 2)
                for obstacle in obstacles where gap.intersects(obstacle) {
                    // At the top, use the wider flight path beside or below the pin.
                    let edge = right ? obstacle.maxX + 0.5 : obstacle.minX - 0.5
                    let beside = right ? gap.maxX - edge : edge - gap.minX
                    let below = gap.maxY - obstacle.maxY - 1
                    if beside / Aerostat.pathWidth > below / Aerostat.pathHeight {
                        gap = CGRect(x: right ? edge : gap.minX, y: gap.minY, width: max(0, beside), height: gap.height)
                    } else {
                        gap = CGRect(x: gap.minX, y: obstacle.maxY + 1, width: gap.width, height: max(0, below))
                    }
                }
                let i = fleet.count
                let depth = i.isMultiple(of: 2) ? 0.08 : depths[i % depths.count]
                place(in: gap, x: right ? 0.8 : 0.23, y: 0.62, depth: depth, style: styles[i % styles.count])
            }
        } else {
            var index = 0
            let hasWide = wideCount > 0
            for (i, box) in frames.enumerated() {
                let d = !hasWide && index % 2 == 1 ? 0.07 : depths[index % depths.count]
                let style = styles[index % styles.count]
                if box.width < unit * 1.85 && wideCount >= 2 && frames.count > 2 { continue }
                if !hasWide && frames.count > 2 && (box == last || (frames.count > 4 && i % 2 == 1)) { continue }
                if wideCount == 1 && frames.count > 3 && box != widest && i % 2 == 1 { continue }
                let sunny = box == sunFrame
                let pair = box.width > unit * 3.22
                // Keep both ends of long tiles clear for labels and glyphs.
                // Preserve each balloon's intended position within the free span.
                let inset = min(unit, max(0, (box.width - unit * 0.68) / 1.82))
                let span = CGRect(x: box.minX + inset, y: box.minY,
                                  width: box.width - 1.82 * inset, height: box.height)
                func fraction(_ x: CGFloat) -> CGFloat {
                    (box.width * x - inset) / span.width
                }
                let x = sunny ? 0.68 : (pair ? 0.51 : 0.50)
                place(in: span, x: fraction(x), y: 0.58, depth: d, style: style)
                if pair && (!sunny || box.width > unit * 4) {
                    let other: CGFloat = sunny ? 0.47 : index == 1 ? 0.32 : 0.68
                    place(in: span, x: fraction(other), y: index == 1 ? 0.39 : 0.53,
                          depth: 0.06, style: (style + 3) % 4)
                }
                index += 1
            }
        }
        balloons = fleet
    }

    func nearest(to tile: CGRect) -> Int? {
        func distance(_ i: Int) -> CGFloat {
            let p = balloons[i].center
            return hypot(p.x - tile.midX, p.y - tile.midY)
        }
        return balloons.indices.min { distance($0) < distance($1) }
    }
}
