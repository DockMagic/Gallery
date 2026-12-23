import DockMagicKit
import SwiftUI

struct Pulse {
    var pressed: Bool
    var lap: Double { pressed ? 0.86 : 1.8 }
    var delay: Double { pressed ? 0.045 : 0.085 }
    var tail: Double { pressed ? 0.42 : 0.60 }
    var duration: Double { lap + delay * 2 + tail }

    func arrival(phase: Double, lane: Int) -> Double {
        let travel = pressed && phase > 0 ? 1 - phase : phase
        return travel * lap + delay * Double(lane)
    }

    struct Change {
        let hue: Glass
        let intensity: Double
        let glint: Double?
    }

    func change(_ stitch: Stitch, at time: Double) -> Change? {
        let age = (time - arrival(phase:stitch.phase,lane:stitch.lane)) / tail
        guard age >= 0, age < 1 else { return nil }
        let source = stitch.seed.glass
        let warm = source == .coral || source == .poppy
        let target: Glass
        if pressed {
            target = warm ? .ice : (stitch.lane == 1 ? .coral : .amber)
        } else {
            target = stitch.lane == 0 && !warm ? .poppy : .amber
        }
        let ramp = min(1,min(age/0.16,(1-age)/0.25))
        let strength = ramp*ramp*(3-2*ramp)
        return Change(hue:target, intensity:strength, glint:age < 0.48 ? age / 0.48 : nil)
    }
}

struct TravellingLight: View {
    let context: SkinContext
    let loom: Loom
    let hole: Opening
    let over: Bool
    let down: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began: Date?
    @State private var pulse = Pulse(pressed:false)

    private enum Input: Equatable { case idle, hovering, pressing, hidden }
    private var input: Input {
        if !context.dockVisible || reduceMotion { return .hidden }
        return down ? .pressing : (over ? .hovering : .idle)
    }

    var body: some View {
        ZStack {
            Color.clear
            if context.isPreview || reduceMotion {
                if over || down {
                    let wave = Pulse(pressed:down)
                    Ripple(beads:loom.stitches(hole,seeds:loom.seeds()),side:loom.side,
                           pulse:wave,time:wave.duration*0.47)
                }
            } else if let began, context.dockVisible {
                let beads = loom.stitches(hole,seeds:loom.seeds())
                DMAnimation(context, fps:30) { _ in
                    Ripple(beads:beads,side:loom.side,pulse:pulse,time:Date.now.timeIntervalSince(began))
                }
            }
        }
        .onChange(of:input, initial:true) { old, new in
            guard !context.isPreview else { return }
            switch new {
            case .hidden: began = nil
            case .idle: break
            case .hovering where old == .pressing: break
            default:
                pulse = Pulse(pressed:new == .pressing)
                began = .now
            }
        }
        .task(id:began) {
            guard let start = began else { return }
            try? await Task.sleep(for:.seconds(pulse.duration))
            if !Task.isCancelled && began == start { began = nil }
        }
    }
}

struct Ripple: View {
    let beads: [Stitch]
    let side: Bool
    let pulse: Pulse
    let time: Double
    var body: some View {
        Canvas { g, _ in
            let box = side ? BeadBox.vertical : BeadBox.horizontal
            for bead in beads {
                if let change = pulse.change(bead,at:time) {
                    box.draw(bead.seed,in:g,color:change.hue,amount:change.intensity,glint:change.glint)
                }
            }
        }
    }
}
