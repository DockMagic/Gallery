import SwiftUI

enum Ink: Int {
    case yellow, black, white

    var next: Ink {
        switch self {
        case .yellow: return .white
        case .white: return .black
        case .black: return .yellow
        }
    }
}

struct Roll: Equatable {
    static let interval = 7.0
    static let duration = 0.42
    private static let sequence: [Ink] = [
        .yellow, .black, .white,  .black, .yellow, .black,  .white, .black, .yellow,
        .yellow, .white, .black,  .white, .yellow, .white,  .yellow, .black, .black
    ]
    let step: Int
    let progress: Double

    init(time: Double) {
        // The first change follows a quiet start. All subsequent changes
        // are derived from elapsed time, even after a long sleep.
        let elapsed = max(0, time) + 3
        let tick = Int(elapsed / Self.interval)
        let fraction = elapsed.truncatingRemainder(dividingBy: Self.interval) / Self.duration
        step = tick
        progress = tick == 0 ? 1 : min(1, fraction)
    }

    func state(_ index: Int, count: Int) -> (Ink, Ink, Double) {
        // Interleave the two ends of the board. Every leaf gets one turn per pass.
        let order = index < (count + 1) / 2 ? index * 2 : (count - index) * 2 - 1
        var ink = Self.sequence[index % Self.sequence.count]
        let done = max(0, step - 1)
        let turns = done / count + (order < done % count ? 1 : 0)
        for _ in 0..<(turns % 3) { ink = ink.next }
        guard step > 0 && order == done % count else { return (ink, ink, 1) }
        return (ink, ink.next, progress)
    }
}

struct FlapLayout {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    let divider: CGRect?
    var rim: CGFloat { min(5.5, (side ? size.width : size.height) * 0.068) }

    var leaves: [CGRect] {
        let length = side ? size.height : size.width
        let across = side ? size.width : size.height
        let safe = CGRect(origin: .zero, size: size).insetBy(dx: rim + 1, dy: rim + 1)
        let obstacles = tiles + controls + [divider].compactMap { $0 }
        var result = [CGRect]()
        func place(_ r: CGRect) {
            guard r.width >= 5.5, r.height >= 4.3, safe.contains(r),
                  !obstacles.contains(where: { $0.intersects(r) }),
                  !result.contains(where: { $0.intersects(r) }) else { return }
            result.append(r)
        }

        // Project occupied frames onto the long axis, merging overlapping buttons.
        let runs = obstacles.map { side ? ($0.minY, $0.maxY) : ($0.minX, $0.maxX) }
            .sorted { $0.0 < $1.0 }
        var cursor = rim + 1
        for run in runs + [(length - rim - 1, length)] {
            let space = run.0 - cursor
            let nearDivider = divider.map {
                side ? (run.0 == $0.minY || (cursor == $0.maxY && !result.isEmpty)) : run.0 == $0.minX
            } ?? false
            if space >= (side ? 5 : 6.5) && !nearDivider {
                let mid = cursor + space / 2
                let w = side ? min(13, (space - 0.6) * 2.1, across * 0.15) : min(13, space - 0.8, across * 0.19)
                let h = side ? min(space - (divider?.maxY == cursor ? 3 : 0.6), w * 1.18) : min(w * 1.64, across * 0.224)
                let pitch = (side ? w : h) + 2
                let n = min(3, Int((across - 2 * rim - 3) / pitch))
                for i in 0..<max(0, n) {
                    let cross = across / 2 + (CGFloat(i) - CGFloat(n - 1) / 2) * pitch
                    place(CGRect(x: (side ? cross : mid) - w / 2,
                                 y: (side ? mid : cross) - h / 2, width: w, height: h))
                }
            }
            cursor = max(cursor, run.1)
        }
        // On a side Dock the pin and the pair of buttons leave extra room at their sides.
        if side {
            for button in controls {
                let row = controls.filter { $0.maxY > button.minY && $0.minY < button.maxY }
                let left = row.map(\.minX).min() ?? 0
                let right = row.map(\.maxX).max() ?? across
                guard button.minX == left else { continue }
                let room = min(left, across - right) - rim - 1.1
                let n = room >= 20 ? 2 : 1
                let w = min(12, room / CGFloat(n) - 1.7)
                let h = min(button.height - 1, w * 1.35, button.maxY - safe.minY - 0.5)
                guard min(w, h) >= 5.5 else { continue }
                for i in 0..<n {
                    let x = left - CGFloat(i + 1) * (w + 1.7)
                    for start in [x, right + 1.7 + CGFloat(i) * (w + 1.7)] {
                        place(CGRect(x: start, y: max(safe.minY, button.midY - h / 2), width: w, height: h))
                    }
                }
            }
        }
        return result
    }
}

// A leaf falls around its horizontal spindle, revealing the new top first.
// Project the hinge angle onto the screen without changing the cell width.
struct Turn {
    static let hoverDuration = 0.26
    let upper: Bool
    let height: Double
    let lift: Double
    init(_ progress: Double) {
        let angle = .pi * min(1, max(0, progress))
        upper = progress < 0.5
        height = abs(cos(angle))
        lift = sin(angle)
    }
}
