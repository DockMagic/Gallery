import DockMagicKit
import SwiftUI

struct TruchetMazeSkin: DockSkin {
    let id = "truchet-maze"
    let name = "Truchet Maze"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .white.opacity(0.09),
                   selected: .white.opacity(0.05), text: .white,
                   secondaryText: Color(red: 0.83, green: 0.9, blue: 1),
                   separator: .white.opacity(0.72))
    }

    func background(_ c: SkinContext) -> some View {
        let grid = MazeGrid(size: c.size, vertical: c.edge != .bottom)
        let buttons = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }
        let focus = c.pressedIndex ?? c.hoveredIndex
        let tile = focus.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let control = c.pressedControl ?? c.hoveredControl
        let button = control == .add ? c.addButton : control == .settings ? c.settingsButton : control == .pin ? c.pinButton : nil
        let target = tile ?? button
        return ZStack {
            Color(red: 0.012, green: 0.039, blue: 0.14)
            DMAnimation(c, fps: 10) { time in
                let turn = MazeTurn(time)
                MazeLines(grid: grid, step: turn.step, target: target).equatable()
                    .overlay {
                        if turn.angle > 0 {
                            Canvas { context, _ in
                                grid.draw(&context, step: turn.step, angle: turn.angle, target: target)
                            }
                        }
                    }
            }
            Canvas { context, _ in
                let navy = Color(red: 0.022, green: 0.066, blue: 0.174)
                for frame in c.tiles + buttons {
                    let radius = min(11, min(frame.width, frame.height) * 0.23)
                    let plate = Path(roundedRect: frame, cornerRadius: radius)
                    let focused = frame == target
                    let rim = navy.opacity(focused ? 0.22 : 0.48)
                    let core = navy.opacity(focused ? 0.81 : 0.89)
                    let shadow = Gradient(stops: [
                        .init(color: rim, location: 0), .init(color: core, location: 0.16),
                        .init(color: core, location: 0.84), .init(color: rim, location: 1)
                    ])
                    let start = CGPoint(x: frame.minX, y: frame.minY)
                    let end = grid.vertical ? CGPoint(x: frame.maxX, y: frame.minY)
                                            : CGPoint(x: frame.minX, y: frame.maxY)
                    context.fill(plate, with: .linearGradient(shadow, startPoint: start, endPoint: end))
                }
                if let line = c.separator {
                    context.fill(Path(line.insetBy(dx: -1, dy: -1)), with: .color(navy))
                }
            }
        }
    }
}

struct MazeTurn {
    let step: Int
    let angle: Double
    init(_ time: Double) {
        let cycle = max(0, time) / 1.7
        step = Int(cycle)
        let u = max(0, (cycle - Double(step)) * 1.7 - 1.1) / 0.6
        angle = 90 * u * u * (3 - 2 * u)
    }
}

struct MazeLines: View, Equatable {
    let grid: MazeGrid
    let step: Int
    let target: CGRect?
    var body: some View {
        Canvas { context, _ in
            grid.draw(&context, step: step, angle: nil, target: target)
        }
    }
}

struct MazeGrid: Equatable {
    let vertical: Bool
    let across, along: Int
    let side, offset: CGFloat
    let order: [Int]

    init(size: CGSize, vertical: Bool) {
        self.vertical = vertical
        let width = vertical ? size.width : size.height
        let length = vertical ? size.height : size.width
        across = max(2, Int((width / 15).rounded()))
        side = max(1, width / CGFloat(across))
        along = max(1, Int(ceil(length / side)))
        offset = (length - CGFloat(along) * side) / 2
        // Visit the two exposed edges in a shuffled order, skipping rounded ends.
        var slots = [Int]()
        for i in 0..<(along * across) {
            let row = i % across
            let col = i / across
            if (row == 0 || row == across - 1) && (along < 5 || (col >= 2 && col < along - 2)) {
                slots.append(i)
            }
        }
        order = slots.sorted { Self.seed($0 + 81) < Self.seed($1 + 81) }
    }

    static func seed(_ i: Int) -> Int {
        let x = (i + 31) &* 0x517cc1b727220a95
        return (x ^ (x >> 16)) &* 0x45d9f3b
    }

    func flipped(_ step: Int) -> Set<Int> {
        let cursor = step % order.count
        return step / order.count % 2 == 0 ? Set(order.prefix(cursor)) : Set(order.dropFirst(cursor))
    }

    func draw(_ context: inout GraphicsContext, step: Int, angle: Double?, target: CGRect?) {
        let cursor = step % order.count
        let active = order[cursor]
        let changed = flipped(step)
        var lines = Path()
        let r = side / 2
        let indices = angle == nil ? 0..<(along * across) : active..<(active + 1)
        for i in indices {
            let a = offset + CGFloat(i / across) * side
            let b = CGFloat(i % across) * side
            let x = vertical ? b : a
            let y = vertical ? a : b
            if let angle {
                let box = Path(CGRect(x: x, y: y, width: side, height: side))
                context.clip(to: box)
                context.fill(box, with: .color(Color(red: 0.012, green: 0.039, blue: 0.14)))
                context.translateBy(x: x + r, y: y + r)
                context.rotate(by: .degrees(angle))
                context.translateBy(x: -x - r, y: -y - r)
            }
            var flip = Self.seed(i + 13) & 128 != 0
            if changed.contains(i) { flip.toggle() }
            for j in 0..<2 {
                let right = (j == 1) != flip
                let center = CGPoint(x: right ? x + side : x, y: j == 0 ? y : y + side)
                let start = Double(j * 180 + (flip ? 90 : 0))
                lines.move(to: flip ? CGPoint(x: center.x, y: y + r) : CGPoint(x: x + r, y: center.y))
                lines.addArc(center: center, radius: r, startAngle: .degrees(start),
                             endAngle: .degrees(start + 90), clockwise: false)
            }
        }
        let weight = side * 0.265
        context.stroke(lines, with: .color(Color(red: 0.13, green: 0.36, blue: 1)), lineWidth: weight)
        if let target {
            context.clip(to: Path(roundedRect: target.insetBy(dx: -side * 0.74, dy: -side * 0.74), cornerRadius: side))
            context.stroke(lines, with: .color(Color(red: 1, green: 0.39, blue: 0.32)), lineWidth: weight * 1.12)
        }
    }
}
