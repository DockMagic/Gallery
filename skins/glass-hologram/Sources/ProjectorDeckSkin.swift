import DockMagicKit
import SwiftUI

struct ProjectorDeckSkin: DockSkin {
    let id = "projector-deck"
    let name = "Projector Deck"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: DeckLight.ice.opacity(DeckLight.hoverAlpha),
                   pressed: DeckLight.ice.opacity(DeckLight.pressAlpha), selected: DeckLight.ice.opacity(DeckLight.pressAlpha),
                   text: .white, secondaryText: DeckLight.label,
                   separator: DeckLight.label.opacity(0.32))
    }

    func background(_ c: SkinContext) -> some View {
        let deck = Deck(c)
        return ZStack {
            Canvas { ctx, _ in
                ctx.concatenate(deck.transform)
                deck.drawGlass(&ctx)
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { ctx, _ in
                    ctx.concatenate(deck.transform)
                    deck.drawLight(&ctx, time: time)
                }
            }
        }
    }
}

enum DeckLight {
    static let hoverAlpha = 0.023
    static let pressAlpha = 0.032
    static let ice = Color(red: 0.34, green: 0.98, blue: 1)
    static let cyan = Color(red: 0.03, green: 0.83, blue: 1)
    static let label = Color(red: 0.75, green: 0.94, blue: 1)
    // Tint the ice to the glass's light level where a Widget can draw text.
    static let softIce = Color(red: 0.14, green: 0.338, blue: 0.405)
    static let core = Color(red: 0.82, green: 1, blue: 1)

    static func phase(_ time: Double, _ period: Double, _ offset: Double = 0) -> Double {
        let cycles = time / period + offset
        return cycles - floor(cycles)
    }

    static func shimmer(_ time: Double, seed: Double) -> Double {
        0.5 + 0.32 * sin(time * 0.93 + seed) + 0.18 * sin(time * 1.43 - seed)
    }
}

// Work in bottom-Dock coordinates, including the perspective and the ring.
struct DeckAxis {
    enum Side { case bottom, left, right }
    let length, height: CGFloat
    let transform: CGAffineTransform

    init(_ size: CGSize, _ side: Side) {
        length = side == .bottom ? size.width : size.height
        height = side == .bottom ? size.height : size.width
        switch side {
        case .bottom: transform = .identity
        case .left: transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: height, ty: 0)
        case .right: transform = CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)
        }
    }

    func local(_ frame: CGRect) -> CGRect { frame.applying(transform.inverted()) }
}

struct Projector {
    let frame: CGRect
    let active: Bool
    let seed: Double
    let base: CGFloat
    var x: CGFloat { frame.midX }
    var spread: CGFloat { frame.width * 0.48 }
    var foot: CGFloat { min(spread * 0.38, base * 0.46) }
    var sideways = false
    var ring: CGRect {
        let width = min(spread * 1.56, base * 1.14, 64)
        let depth = min(width * 0.39, sideways ? 9.6 : 13, base * 0.26)
        let gap = min(sideways ? 3.8 : 4.65, base * 0.102)
        return CGRect(x: x - width / 2, y: base - gap - depth, width: width, height: depth)
    }

    // Rotate in the plane of the emitter before projecting the circle into an ellipse.
    func dashes(at time: Double) -> Path {
        let rect = ring
        let count = max(10, Int(rect.width / 7) * 2)
        let step = 2 * Double.pi / Double(count)
        let angle = DeckLight.phase(time, 32) * 2 * Double.pi
        var path = Path()
        for i in 0..<count {
            let start = angle + Double(i) * step
            let end = start + step * (i % (count / 2) == 0 ? 0.88 : 0.63)
            path.move(to: CGPoint(x: rect.midX + rect.width * 0.5 * CGFloat(cos(start)),
                                  y: rect.midY + rect.height * 0.5 * CGFloat(sin(start))))
            path.addLine(to: CGPoint(x: rect.midX + rect.width * 0.5 * CGFloat(cos(end)),
                                     y: rect.midY + rect.height * 0.5 * CGFloat(sin(end))))
        }
        return path
    }

    func cone(_ scale: CGFloat = 1) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x - foot * scale, y: base))
        p.addLine(to: CGPoint(x: x - spread * scale, y: 0))
        p.addLine(to: CGPoint(x: x + spread * scale, y: 0))
        p.addLine(to: CGPoint(x: x + foot * scale, y: base))
        p.closeSubpath()
        return p
    }

    var speckCount: Int { frame.width > 85 ? 6 : 4 }

    func speck(_ i: Int, at time: Double) -> (CGPoint, Double) {
        let key = Double(i) + seed
        let u = DeckLight.phase(time, 10 + 1.5 * cos(seed), seed + Double(i) / Double(speckCount))
        let rise = 0.16 + u * 0.75
        let radius = foot + (spread - foot) * rise
        let drift = 0.68 * sin(4.1 * key) + 0.14 * sin(time * 0.56 + key)
        return (CGPoint(x: x + radius * drift, y: base * (1 - rise)), min(1, sin(.pi * u) * 1.75))
    }
}

struct Deck {
    let axis: DeckAxis
    let beams: [Projector]
    let controls: [(frame: CGRect, active: Bool)]
    let base: CGFloat
    var length: CGFloat { axis.length }
    var h: CGFloat { axis.height }
    var transform: CGAffineTransform { axis.transform }
    var pane: Path {
        Path(roundedRect: CGRect(x: 1, y: 1, width: length - 2, height: h - 2),
             cornerRadius: min(12, h * 0.19, length * 0.18))
    }

    init(_ c: SkinContext) {
        let a = DeckAxis(c.size, c.edge == .left ? .left : c.edge == .right ? .right : .bottom)
        axis = a
        let line = a.height - min(3.85, a.height * 0.079)
        base = line
        beams = c.tiles.enumerated().map { i, rect in
            Projector(frame: a.local(rect), active: i == c.hoveredIndex || i == c.pressedIndex,
                      seed: Double(i) * 2.618 + 0.21, base: line, sideways: c.edge != .bottom)
        }
        var buttons: [(CGRect, Bool)] = []
        if let r = c.addButton { buttons.append((a.local(r), c.hoveredControl == .add || c.pressedControl == .add)) }
        if let r = c.settingsButton { buttons.append((a.local(r), c.hoveredControl == .settings || c.pressedControl == .settings)) }
        if let r = c.pinButton { buttons.append((a.local(r), c.hoveredControl == .pin || c.pressedControl == .pin)) }
        controls = buttons
    }

    func vertical(_ colors: [Color], _ from: CGFloat, _ to: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: 0, y: from),
                        endPoint: CGPoint(x: 0, y: to))
    }

    func glow(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat,
              _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
        guard rx > 0, ry > 0 else { return }
        var g = ctx
        g.translateBy(x: x, y: y)
        g.scaleBy(x: rx, y: ry)
        g.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)),
               with: .radialGradient(Gradient(colors: [color, color.opacity(0.42), color.opacity(0)]),
                                     center: .zero, startRadius: 0, endRadius: 1))
    }

    func drawGlass(_ ctx: inout GraphicsContext) {
        let ice = DeckLight.ice, cyan = DeckLight.cyan
        let glass = pane
        ctx.stroke(glass, with: vertical([DeckLight.label.opacity(0.55), ice.opacity(0.18),
                                          cyan.opacity(0.6)], 1, h), lineWidth: 0.8)
        ctx.clip(to: glass)
        let smoke = Color(red: 0.018, green: 0.048, blue: 0.088)
        ctx.fill(glass, with: vertical([Color(red: 0.07, green: 0.14, blue: 0.19).opacity(0.92),
                                        smoke.opacity(0.96), smoke.opacity(0.97),
                                        Color(red: 0.01, green: 0.10, blue: 0.15).opacity(0.94)], 1, h))
        ctx.stroke(glass, with: vertical([DeckLight.label.opacity(0.13), cyan.opacity(0.025),
                                          Color.black.opacity(0.48)], 0, h), lineWidth: 3.5)
        // The narrow bevel transmits the desktop. Keep the main pane dark even on white.
        var bevel = ctx
        bevel.blendMode = .destinationOut
        bevel.stroke(glass, with: .color(.black.opacity(0.38)), lineWidth: 2.6)
        drawGrid(&ctx)
        for b in beams {
            let gain: Double = b.active ? 1.06 : 1
            let middle = b.active ? 0.127 : 0.059
            ctx.fill(b.cone(), with: vertical([cyan.opacity(0), cyan.opacity(middle),
                                               cyan.opacity(0.098 * gain)], 1, base))
            ctx.fill(b.cone(0.91), with: vertical([ice.opacity(0), ice.opacity(0.056 * gain)], h * 0.28, base))
            ctx.stroke(b.cone(), with: vertical([ice.opacity(0), ice.opacity(0.068 * gain),
                                                 ice.opacity(0.09 * gain)], h * 0.18, base), lineWidth: 0.65)
            glow(&ctx, b.x, base, b.foot * 1.65, min(4.2, h * 0.105), ice.opacity(0.33 * gain))
            if b.active {
                glow(&ctx, b.x, base - 1, b.ring.width * 0.66, 3.6, cyan.opacity(0.26))
            }
        }
        for (r, active) in controls {
            glow(&ctx, r.midX, r.midY, r.width * 0.72, r.height * 0.72, cyan.opacity(active ? 0.33 : 0.085))
        }

        // Recessed channel with a continuous luminous filament and local hot spots.
        let rail = Path(CGRect(x: 0, y: base - 3, width: length, height: 6))
        ctx.fill(rail, with: vertical([cyan.opacity(0), cyan.opacity(0.42), cyan.opacity(0)], base - 3, base + 3))
        ctx.fill(Path(CGRect(x: 0, y: base + 0.6, width: length, height: 1.2)), with: .color(smoke.opacity(0.85)))
        ctx.fill(Path(CGRect(x: 0, y: base - 0.5, width: length, height: 1)), with: .color(ice.opacity(0.78)))
        for b in beams {
            glow(&ctx, b.x, base, b.foot * 1.45, 2.8, b.active ? cyan.opacity(0.52) : ice)
            let radius = b.active ? b.foot * 0.66 : b.foot
            let slit = CGRect(x: b.x - radius, y: base - 0.8, width: 2 * radius, height: 1.6)
            ctx.fill(Path(roundedRect: slit, cornerRadius: 0.8), with: .color(DeckLight.core))
        }
    }

    func drawGrid(_ ctx: inout GraphicsContext) {
        let spacing = max(9, h * 0.29)
        let taper = min(0.52, h * 2.9 / max(length, 1))
        let count = Int(ceil(length * 0.5 / (spacing * (1 - taper))))
        let horizon = base * 0.35
        var mesh = Path()
        for index in -count...count {
            let dx = CGFloat(index) * spacing
            mesh.move(to: CGPoint(x: length / 2 + dx, y: base))
            mesh.addLine(to: CGPoint(x: length / 2 + dx * (1 - taper), y: horizon))
        }
        for depth in [0.22, 0.45, 0.63, 0.78, 0.9] {
            let y = base - (base - horizon) * depth
            mesh.move(to: CGPoint(x: 0, y: y))
            mesh.addLine(to: CGPoint(x: length, y: y))
        }
        ctx.stroke(mesh, with: vertical([DeckLight.cyan.opacity(0), DeckLight.cyan.opacity(0.145)],
                                        horizon, base), lineWidth: 0.55)
    }

    func drawLight(_ ctx: inout GraphicsContext, time: Double) {
        let ice = DeckLight.ice
        for b in beams {
            let wave = DeckLight.shimmer(time, seed: b.seed)
            let peak = (b.active ? 0.040 : 0.033) * wave
            ctx.fill(b.cone(0.80), with: vertical([ice.opacity(0), ice.opacity(peak)], 1, base))
            for i in 0..<b.speckCount {
                let (point, fade) = b.speck(i, at: time)
                let radius: CGFloat = i.isMultiple(of: 2) ? 3.1 : 2.55
                let dot = CGRect(x: point.x - radius, y: point.y - radius,
                                 width: radius * 2, height: radius * 2)
                let tint = DeckLight.softIce.opacity(fade)
                let sparkle = Gradient(colors: [tint, tint.opacity(0.3), tint.opacity(0)])
                ctx.fill(Path(ellipseIn: dot), with: .radialGradient(sparkle, center: point,
                                                                     startRadius: radius * 0.38, endRadius: radius))
            }
            if b.active {
                let dashes = b.dashes(at: time)
                let tint = DeckLight.softIce
                ctx.stroke(dashes, with: .color(tint.opacity(0.23)), lineWidth: 3.4)
                ctx.stroke(dashes, with: .color(tint), lineWidth: 1.9)
            }
        }
    }
}
