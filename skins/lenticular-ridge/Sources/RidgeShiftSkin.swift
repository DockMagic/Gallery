import DockMagicKit
import SwiftUI

struct RidgeShiftSkin: DockSkin {
    let id = "ridge-shift"
    let name = "Ridge Shift"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.78))
    }

    func background(_ c: SkinContext) -> some View { RidgeBar(c: c) }
}

// Give each plate its own clock. Interrupted rolls can return home while
// another one starts, even when the pointer skips several tiles.
struct Angles: VectorArithmetic {
    var values: [CGFloat]
    static let zero = Angles(values: [])
    static func == (lhs: Angles, rhs: Angles) -> Bool {
        (0..<max(lhs.values.count, rhs.values.count)).allSatisfy { lhs[$0] == rhs[$0] }
    }
    static func + (lhs: Angles, rhs: Angles) -> Angles {
        Angles(values: (0..<max(lhs.values.count, rhs.values.count)).map { lhs[$0] + rhs[$0] })
    }
    static func - (lhs: Angles, rhs: Angles) -> Angles {
        Angles(values: (0..<max(lhs.values.count, rhs.values.count)).map { lhs[$0] - rhs[$0] })
    }
    mutating func scale(by rhs: Double) { values = values.map { $0 * rhs } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + Double($1 * $1) } }
    subscript(_ i: Int) -> CGFloat { values.indices.contains(i) ? values[i] : 0 }
    init(values: [CGFloat]) { self.values = values }
    init(_ index: Int?, phase: CGFloat) {
        if let i = index, i >= 0 {
            values = Array(repeating: 0, count: i) + [phase]
        } else { values = [] }
    }
}

struct RidgeBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var focus: Int? {
        switch c.hoveredControl {
        case .add: return c.tiles.count
        case .settings: return c.tiles.count + 1
        case .pin: return c.tiles.count + 2
        default: return c.hoveredIndex
        }
    }

    private var down: Int? {
        switch c.pressedControl {
        case .add: return c.tiles.count
        case .settings: return c.tiles.count + 1
        case .pin: return c.tiles.count + 2
        default: return c.pressedIndex
        }
    }

    var body: some View {
        let animate = c.dockVisible && !c.isPreview && !reduceMotion
        let hover = focus ?? down
        RidgeDrawing(c: c, roll: Angles(hover, phase: c.isPreview ? 0.5 : 1),
                     pressure: Angles(down, phase: 1))
            .animation(animate ? .linear(duration: 0.9) : nil, value: hover)
            .animation(animate ? .easeInOut(duration: 0.2) : nil, value: down)
            .id(animate)
    }
}

struct RidgeDrawing: View, Animatable {
    let c: SkinContext
    var roll: Angles
    var pressure: Angles
    var animatableData: AnimatablePair<Angles, Angles> {
        get { AnimatablePair(roll, pressure) }
        set { roll = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { context, size in
            let side = c.edge != .bottom
            // Work along one strip, leading end to trailing end. Map the
            // thickness axis toward the screen edge on both side Docks.
            let left = c.edge == .left
            let map = side ? CGAffineTransform(a: 0, b: 1, c: left ? -1 : 1, d: 0,
                                               tx: left ? size.width : 0, ty: 0) : .identity
            let local = map.inverted()
            let bar = CGRect(origin: .zero, size: size).applying(local)
            var slots = c.tiles.map { $0.applying(local) }
            for button in [c.addButton, c.settingsButton, c.pinButton] {
                slots.append(button?.applying(local) ?? .zero)
            }
            context.concatenate(map)
            Sheet(bar: bar, side: side, slots: slots, tileCount: c.tiles.count,
                  roll: roll, pressure: pressure).draw(&context)
        }
    }
}

enum Fold {
    static func smooth(_ v: CGFloat) -> CGFloat {
        let u = max(0, min(1, v))
        return u * u * (3 - 2 * u)
    }
    static func slant(_ index: Int, x: CGFloat, length: CGFloat, thickness: CGFloat) -> CGFloat {
        // Close the first and last grooves squarely on the cut ends.
        let taper = smooth(min(x, length - x) / 55)
        return (0.145 + 0.105 * sin(CGFloat(index) * 0.28)) * min(48, thickness / 2) * taper
    }

    static func wave(_ distance: CGFloat, _ phase: CGFloat) -> CGFloat {
        let front = 150 * phase * (1.66 - 0.66 * phase)
        return smooth((front - distance) / 60) * smooth((150 - distance) / 42)
    }
    static func mint(_ fraction: CGFloat, _ phase: CGFloat) -> CGFloat {
        // Let the orange turn lead the mint by two tenths.
        let travel = (phase * 9 - 2) / 5
        return smooth((travel * (1.82 - 0.52 * travel) - fraction) / 0.30)
    }
    static func crest(_ rest: CGFloat, _ roll: CGFloat, _ mint: CGFloat, _ press: CGFloat) -> CGFloat {
        let blue = rest + (0.84 - rest) * min(1, roll / 0.32)
        let turn = blue + (0.16 - blue) * max(0, (roll - 0.32) / 0.68)
        let raised = turn + (0.22 - turn) * mint
        return raised + (0.88 - raised) * press
    }

    static func window(_ rect: CGRect, side: Bool) -> CGRect {
        let compact = rect.width < rect.height * 1.22
        let short = rect.width < rect.height * 0.91
        let end: CGFloat = short ? -1.75 : compact ? -0.5 : 0
        let inset: CGFloat = side ? (compact ? 3.75 : 5) : (compact ? 0 : 3.5)
        return rect.insetBy(dx: end, dy: min(inset, rect.height * 0.10))
    }

    static func divisions(length: CGFloat, side: Bool) -> [CGFloat] {
        let pitch: CGFloat = side ? 16 : 14
        let count = max(1, Int((length / pitch).rounded()))
        var x: CGFloat = 0
        var cuts: [CGFloat] = [0]
        for i in 0..<count {
            let k = CGFloat(i)
            x += 1 + 0.17 * sin(k * 1.42) + 0.11 * cos(k * 0.73)
            cuts.append(x)
        }
        return cuts.map { $0 / x * length }
    }
}
