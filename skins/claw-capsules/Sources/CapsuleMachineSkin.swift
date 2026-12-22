import DockMagicKit
import SwiftUI

struct CapsuleMachineSkin: DockSkin {
    let id = "capsule-machine"
    let name = "Capsule Machine"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9, shadow: true) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: toy(0xFF774E, 0.1),
                   text: toy(Ink.primary), secondaryText: toy(Ink.secondary), separator: toy(0xA12C44))
    }

    func background(_ c: SkinContext) -> some View { Machine(c: c) }
}

enum Ink {
    static let primary = 0x241932
    static let secondary = 0x42263F
}

func toy(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255,
          blue: Double(rgb & 255)/255, opacity: opacity)
}

struct Vend {
    static let duration = 1.46
    var time: Double

    func ramp(_ a: Double, _ b: Double) -> Double {
        min(1, max(0, (time-a)/(b-a)))
    }
    func ease(_ a: Double, _ b: Double) -> Double {
        let p = ramp(a, b)
        return p*p*(3-2*p)
    }
    var turn: Double { 249*ease(0,0.49) - 24*ease(0.49,0.65) }
    var release: Double { ease(0.27,0.39) }
    var fall: Double {
        let t = ramp(0.32,0.67)
        return t*t - 0.19*sin(.pi*ramp(0.67,0.84))
    }
    var open: Double { 1.11*ease(0.77,0.99) - 0.11*ease(0.99,1.15) }
    var burst: Double { ramp(0.82,Self.duration) }

    func jiggle(_ index: Int) -> Double {
        let p = ramp(0.03*Double(index%5), 0.83)
        return sin(p*5 * .pi) * (1-p)*(1-p)
    }
}

private struct Machine: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    var body: some View {
        let layout = MachineLayout(c)
        ZStack {
            Canvas { g, _ in
                Paint.shell(&g, layout, c)
            }
            if let start, !reduceMotion, c.hoveredIndex != nil {
                DMAnimation(c, fps: 24) { _ in
                    moving(layout, time: Date().timeIntervalSince(start))
                }
            } else {
                moving(layout, time: Vend.duration)
            }
        }
        .task(id: c.hoveredIndex) {
            guard c.hoveredIndex != nil, !reduceMotion else {
                start = nil
                return
            }
            start = Date()
            try? await Task.sleep(nanoseconds: UInt64(Vend.duration*1_000_000_000))
            if !Task.isCancelled { start = nil }
        }
    }

    func moving(_ layout: MachineLayout, time: Double) -> some View {
        Canvas { g, _ in
            Paint.prizes(&g, layout, c.pressedIndex ?? c.hoveredIndex, Vend(time: time))
        }
    }
}
