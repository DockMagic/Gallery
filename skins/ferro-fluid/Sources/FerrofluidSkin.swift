import DockMagicKit
import SwiftUI

struct FerrofluidSkin: DockSkin {
    let id = "ferrofluid"
    let name = "Ferrofluid"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10, shadow: true) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.black.opacity(0.045),
                   text: Color(white: Bath.ink), secondaryText: Color(white: Bath.label),
                   separator: Color(white: 0.46))
    }
    func background(_ c: SkinContext) -> some View { Tray(c: c) }
}

// Sample the pull and release on the same low-frequency clock as the drifting bath.
// Preserve the current strength when the pointer reverses mid-transition.
struct Field {
    var index: Int?
    var start = 0.0
    var residual: [Int: Double] = [:]

    func strength(_ i: Int, _ now: Double) -> Double {
        let on = index == i
        let a = residual[i] ?? 0
        let t = min(1, max(0, (now - start) / (on ? 0.51 : 0.92)))
        return a + ((on ? 1 : 0) - a) * t * t * (3 - 2 * t)
    }

    func changing(to next: Int?, at now: Double) -> Field {
        var f = Field(index: next, start: now)
        for i in Array(residual.keys) + [index].compactMap({ $0 }) {
            let s = strength(i, now)
            if s > 0.001 { f.residual[i] = s }
        }
        return f
    }
}

private struct Tray: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var field = Field()
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }

    var body: some View {
        ZStack {
            LinearGradient(colors: [.white, Color(white: 0.961), .white],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            DMAnimation(c, fps: 9) { t in
                let now = ProcessInfo.processInfo.systemUptime
                let instant = reduced || c.isPreview || !c.dockVisible
                let state = instant ? Field(index: active, start: now - 2) : field
                Canvas { ctx, _ in
                    Bath(c: c, time: t).paint(&ctx, field: state, now: now)
                }
            }
        }
        .onChange(of: active) { _, next in
            field = field.changing(to: next, at: ProcessInfo.processInfo.systemUptime)
        }
        .onAppear { field = Field(index: active, start: ProcessInfo.processInfo.systemUptime - 2) }
    }
}

struct Bath {
    let c: SkinContext
    let time: Double
    static let ink = 0.055, label = 0.275, frost = 0.823
    var bottom: Bool { c.edge == .bottom }
    var length: Double { bottom ? c.size.width : c.size.height }
    var breadth: Double { bottom ? c.size.height : c.size.width }
    var unit: Double { min(1.4, breadth / 68) }
    var controls: [CGRect] { [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap { $0 } }
    func lo(_ r: CGRect) -> Double { bottom ? r.minX : r.minY }
    func hi(_ r: CGRect) -> Double { bottom ? r.maxX : r.maxY }
    func center(_ r: CGRect) -> Double { (lo(r) + hi(r)) * 0.5 }
    func margin(_ r: CGRect) -> Double {
        if bottom { return breadth - r.maxY }
        return c.edge == .left ? r.minX : breadth - r.maxX
    }
    func point(_ u: Double, _ depth: Double) -> CGPoint {
        if bottom { return CGPoint(x: u, y: breadth - depth) }
        return CGPoint(x: c.edge == .left ? depth : breadth - depth, y: u)
    }

    // Limit displacement so the two shores approach each other without folding.
    static func pull(_ u: Double, to target: Double, scale: Double, strength: Double) -> Double {
        let d = (target - u) / scale
        return strength * scale * 0.62 * d / (1 + d * d)
    }

    func paint(_ ctx: inout GraphicsContext, field: Field, now: Double) {
        guard breadth > 0, length > 0 else { return }
        var magnets: [(CGRect, Double)] = []
        for (i, r) in c.tiles.enumerated() {
            let s = field.strength(i, now)
            if s > 0 { magnets.append((r, s)) }
        }
        // All dark shapes are in the background. Exclude the actual control frames
        // even when the end cluster changes or the separator moves.
        var liquid = ctx
        for r in controls { liquid.clip(to: Path(r), style: .init(), options: .inverse) }
        pool(&liquid, magnets)
        drift(&liquid, magnets)
        ends(&liquid, firstPull: field.strength(0, now))
        for (r, s) in magnets { crown(&liquid, r, s) }

        for (i, tile) in c.tiles.enumerated() {
            let r = plate(tile, strength: field.strength(i, now))
            let surface = Path(roundedRect: r, cornerRadius: radius(r), style: .circular)
            ctx.fill(surface, with: .color(.white.opacity(Self.frost)))
            ctx.stroke(surface, with: .color(.black.opacity(0.068)), lineWidth: 0.7)
        }
        for (button, hot) in [(c.addButton, c.hoveredControl == .add || c.pressedControl == .add),
                              (c.settingsButton, c.hoveredControl == .settings || c.pressedControl == .settings),
                              (c.pinButton, c.hoveredControl == .pin || c.pressedControl == .pin)] {
            if let r = button, hot {
                ctx.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(.black.opacity(0.12)))
            }
        }
    }

    func radius(_ r: CGRect) -> Double { min(13 * unit, min(r.width, r.height) * 0.235) }

    func pool(_ g: inout GraphicsContext, _ magnets: [(CGRect, Double)]) {
        let edge = c.tiles.map(margin).min() ?? breadth * 0.08
        let rim = min(8 * unit, max(2, edge))
        let count = max(8, Int(length / 2.6))
        let obstacles = controls
        let tide = time * 0.32
        var water = Path(), glint = Path(), lip = Path()
        water.move(to: point(0, 0))
        for j in 0...count {
            let x = length * Double(j) / Double(count)
            let a = x / unit
            let swell = 0.5 + 0.5 * sin(a * 0.035 + tide + 1.1 * sin(a * 0.021 - tide))
            let ripple = 0.5 + 0.5 * sin(a * 0.092 - 1.4 * tide + sin(0.047 * a))
            var h = rim * (0.66 + (bottom ? 1.5 : 3.1) * swell * swell + 0.75 * ripple * swell)
            var u = x
            for (r, s) in magnets {
                let target = bottom ? center(r) : hi(r)
                u += Self.pull(x, to: target, scale: 75 * unit, strength: s)
                    * min(1, min(x, length - x) / (85 * unit))
                let d = max(0, max(lo(r) - u, u - hi(r)))
                let w = max(0, 1 - d / (30 * unit))
                // Feed a broad swell into the foot first, then draw down
                // the liquid alongside the tips so their silhouettes stay clear.
                let feed = bottom ? min(abs(u - lo(r)), abs(u - hi(r))) : abs(u - hi(r) - 2 * unit)
                let crest = max(0, 1 - feed / ((bottom ? 19 : 10) * unit))
                let depth = (bottom ? 0.65 + 1.8 * ripple * swell : 0.38)
                    + (1 - s) * 6 + crest * crest * (bottom ? 2.1 : 8)
                h += (depth * unit - h) * w * w * s
            }
            // Surface tension draws the liquid up in both rounded ends.
            let end = max(0, 1 - min(u, length - u) / (24 * unit))
            h += 16 * unit * end * end * end
            for r in obstacles {
                let d = max(0, max(lo(r) - u, u - hi(r)))
                h = min(h, max(0, margin(r) - 1) + 0.17 * d * d)
            }
            water.addLine(to: point(u, h))
            let gleam = point(u, max(0, h - 1.3 * unit))
            let foot = point(u, min(0.72, h * 0.25))
            if j == 0 { glint.move(to: gleam); lip.move(to: foot) }
            else { glint.addLine(to: gleam); lip.addLine(to: foot) }
        }
        water.addLine(to: point(length, 0))
        water.closeSubpath()
        g.fill(water, with: .linearGradient(Gradient(colors: [Color(white: 0.16), .black, .black, Color(white: 0.22), .black]),
                                           startPoint: point(0, 0), endPoint: point(0, 11 * unit)))
        g.stroke(glint, with: .color(.white.opacity(0.54)), lineWidth: 0.82 * unit)
        g.stroke(lip, with: .color(.white.opacity(0.30)), lineWidth: 0.6)
    }
}
