import DockMagicKit
import SwiftUI

struct BubbleFilmSkin: DockSkin {
    let id = "bubble-film"
    let name = "Bubble Film"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.21, green: 0.15, blue: 0.245),
                   secondaryText: Color(red: 0.34, green: 0.25, blue: 0.38),
                   separator: Color(red: 0.48, green: 0.40, blue: 0.55))
    }
    func background(_ c: SkinContext) -> some View { Foam(c: c) }
}

struct Pressure {
    var start = 0.0
    var end = 0.0
    var onset = 0.0
    var duration = 0.0
    var release = false

    func sample(_ now: Double) -> Double {
        guard duration > 0, now < onset + duration else { return end }
        let t = max(0, (now - onset) / duration)
        if release {
            // A soft overshoot and a much smaller return wave, both stopped at the ends.
            let damping = (1 - t) * (1 - t) * (1 + 2*t)
            return end + (start - end) * damping * cos(2.5 * .pi * t) * exp(-2.05*t)
        }
        return start + (end - start) * t*t*(3 - 2*t)
    }

    mutating func aim(_ value: Double, at time: Double, over seconds: Double, bounce: Bool = false) {
        if end == value { return }
        self = Pressure(start: sample(time), end: value, onset: time, duration: seconds, release: bounce)
    }
}

struct Response {
    var swell = Pressure()
    var wash = Pressure()
    var indent = Pressure()
    var angle = 0.0
    var since: Double?
    func rotation(_ t: Double) -> Double {
        angle + (t - (since ?? t)) * .pi / 4
    }
    mutating func aim(active: Bool, down: Bool, at t: Double) {
        if active != (since != nil) {
            angle = rotation(t).truncatingRemainder(dividingBy: 2 * .pi)
            since = active ? t : nil
        }
        swell.aim(active ? 1 : 0, at: t, over: active ? 0.5 : 0.8, bounce: !active)
        wash.aim(active ? 1 : 0, at: t, over: 0.7)
        indent.aim(down ? 1 : 0, at: t, over: down ? 0.15 : 0.34, bounce: !down)
    }
    func pose(at t: Double) -> Pose {
        Pose(lift: swell.sample(t), color: wash.sample(t), press: indent.sample(t), phase: rotation(t) + 0.54 * indent.sample(t))
    }
}
struct Pose {
    var lift = 0.0
    var color = 0.0
    var press = 0.0
    var phase = 0.0
    var push: Double { lift - 0.65 * press }
}

struct Foam: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var waves = [Response]()
    @State private var settling = false

    private func index(_ pressed: Bool) -> Int? {
        switch pressed ? c.pressedControl : c.hoveredControl {
        case .add: return c.tiles.count
        case .settings: return c.tiles.count + 1
        case .pin: return c.tiles.count + 2
        default: return pressed ? c.pressedIndex : c.hoveredIndex
        }
    }
    var body: some View {
        let down = index(true)
        let active = down ?? index(false)
        let still = reduce || c.isPreview || !c.dockVisible
        let count = c.tiles.count + 3
        let key = [active ?? -1, down ?? -1, count, still ? 1 : 0]
        Group {
            if still {
                surface((0..<count).map { i in
                    let on = i == active
                    return Pose(lift: on ? 1 : 0, color: on ? 1 : 0, press: i == down ? 1 : 0, phase: on ? 2.35 : 0)
                })
            } else if settling {
                DMAnimation(c, fps: 30) { _ in
                    let now = Date.timeIntervalSinceReferenceDate
                    surface(waves.map { $0.pose(at: now) })
                }
            } else if let active, waves.indices.contains(active), waves[active].since != nil {
                // Only the film on the selected bubble changes during a long hover.
                let timestamp = Date.timeIntervalSinceReferenceDate
                let rest = waves.map { $0.pose(at: timestamp) }
                ZStack {
                    surface(rest, .bed(active))
                    DMAnimation(c, fps: 12) { _ in
                        let now = Date.timeIntervalSinceReferenceDate
                        surface(waves.map { $0.pose(at: now) }, .flow(active))
                    }
                    surface(rest, .edge)
                }
            } else {
                surface(waves.map { $0.pose(at: Date.timeIntervalSinceReferenceDate) })
            }
        }
        .task(id: key) {
            if Task.isCancelled { return }
            if still {
                waves = []
                settling = false
                return
            }
            let t = Date.timeIntervalSinceReferenceDate
            if waves.count != count { waves = Array(repeating: Response(), count: count) }
            for i in waves.indices {
                waves[i].aim(active: active == i, down: down == i, at: t)
            }
            if waves.contains(where: { $0.swell.onset + 0.81 > t || $0.indent.onset + 0.35 > t }) {
                settling = true
                try? await Task.sleep(for: .milliseconds(830))
                if !Task.isCancelled { settling = false }
            }
        }
    }

    private func surface(_ poses: [Pose], _ layer: Film.Layer = .all) -> some View {
        Canvas { context, size in
            let side = c.edge != .bottom
            if side { context.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
            func orient(_ r: CGRect) -> CGRect {
                side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
            }
            let box = orient(CGRect(origin: .zero, size: size))
            let tiles = c.tiles.map(orient)
            let controls = [c.addButton, c.settingsButton, c.pinButton].map { $0.map(orient) }
            let foam = Film(box: box, side: side, tiles: tiles, controls: controls, poses: poses)
            foam.draw(&context, layer: layer)
        }
    }
}
