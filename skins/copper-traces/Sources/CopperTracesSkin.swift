import DockMagicKit
import SwiftUI

struct CopperTracesSkin: DockSkin {
    let id = "copper-traces"
    let name = "Copper Traces"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: Ink.color(0xF29536).opacity(0.12),
                   text: Ink.color(Ink.primary), secondaryText: Ink.color(Ink.secondary), separator: Ink.color(0xAB704B))
    }

    func background(_ c: SkinContext) -> some View { CopperBoard(c: c) }
}

enum Ink {
    static let cream = 0xFAEED9
    static let hover = 0xFFD092
    static let down = 0xFFB863
    static let primary = 0x291709
    static let secondary = 0x50311F
    static func color(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255, opacity: 1)
    }
}

struct CopperBoard: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let circuit = Circuit(c)
        ZStack {
            Canvas { g, _ in circuit.draw(&g) }
            if !reduceMotion && !circuit.tiles.isEmpty {
                Signals(c: c, board: circuit)
                    .id(circuit.target)
            }
        }
    }
}

// Only the traveling highlight changes between frames. Retargeting replaces
// the in-flight signal and a held hover settles back to the idle cadence.
private struct Signals: View {
    let c: SkinContext
    let board: Circuit
    @State private var launched: Double?
    @State private var arrived = false

    var body: some View {
        if let i = board.target, !arrived {
            let trace = board.route(i, ambient: false)
            DMAnimation(c, fps: 24) { t in
                let age = max(0, t - (launched ?? t))
                let finished = age >= Pulse.duration(trace.length, ambient: false)
                light(trace, age, ambient: false)
                    .onAppear { launched = t }
                    .onChange(of: finished) { _, done in
                        if done { arrived = true }
                    }
            }
        } else {
            DMAnimation(c, fps: 10) { t in
                if let event = Pulse.idle(t, count: board.tiles.count) {
                    light(board.route(event.index, ambient: true), event.age, ambient: true)
                } else {
                    Color.clear
                }
            }
        }
    }

    private func light(_ trace: Trace, _ age: Double, ambient: Bool) -> some View {
        Canvas { g, _ in
            guard let phase = Pulse.phase(age, distance: trace.length, ambient: ambient) else { return }
            board.orient(&g)
            let distance = trace.length * phase
            let head = trace.point(at: distance)
            let tail = min(distance, ambient ? 15 : min(100, 15 + trace.length / 18))
            var trail = Path()
            for k in 0...12 {
                let p = trace.point(at: distance - tail * (1 - CGFloat(k) / 12))
                if k == 0 { trail.move(to: p) } else { trail.addLine(to: p) }
            }
            let orange = Ink.color(0xFF6900)
            g.opacity = Double(min(1, phase * 12, (1 - phase) * 10))
            g.stroke(trail, with: .linearGradient(Gradient(colors: [orange.opacity(0),orange]),
                     startPoint: trace.point(at: distance-tail), endPoint: head),
                     style: .init(lineWidth: ambient ? 1.9 : 2.6, lineCap: .round, lineJoin: .round))
            let radius: CGFloat = ambient ? 4.5 : 6
            let glow = CGRect(x: head.x-radius, y: head.y-radius, width: radius*2, height: radius*2)
            g.fill(Path(ellipseIn: glow), with: .radialGradient(Gradient(colors: [
                .white, Ink.color(0xFFDE56), orange, orange.opacity(0.26), orange.opacity(0)
            ]), center: head, startRadius: 0, endRadius: radius))
        }
    }
}
