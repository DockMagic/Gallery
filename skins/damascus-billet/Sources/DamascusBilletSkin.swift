import DockMagicKit
import SwiftUI

struct DamascusBilletSkin: DockSkin {
    let id = "damascus-billet"
    let name = "Damascus Billet"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .white.opacity(0.06),
                   text: steel(0xf4faff), secondaryText: steel(0xd1deeb), separator: steel(0xb6c5d4))
    }
    func background(_ c: SkinContext) -> some View { Billet(c: c) }
}

private func steel(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

private struct Billet: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var side: Bool { c.edge != .bottom }
    var length: CGFloat { side ? c.size.height : c.size.width }
    var breadth: CGFloat { side ? c.size.width : c.size.height }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }

    var body: some View {
        ZStack {
            Canvas { g, _ in
                grain(&g)
                for r in c.tiles { bevel(&g, r) }
            }
            if let i = active, c.tiles.indices.contains(i) {
                let r = c.tiles[i]
                Canvas { g, _ in
                    grain(&g, tile:r)
                }
                    .mask {
                        DMAnimation(c, fps: 8) { time in
                            Color.black
                                .opacity(c.pressedIndex == nil ? 0.95 + 0.05*cos(time*1.5) : 1)
                        }
                    }
                    .transition(.modifier(active: Spread(rect: r, amount: 0),
                                          identity: Spread(rect: r, amount: 1)))
                    .id(i)
            }
            Canvas { g, _ in
                for (i, r) in c.tiles.enumerated() {
                    face(&g, r, i == c.pressedIndex)
                }
                for r in [c.pinButton, c.addButton, c.settingsButton].compactMap({ $0 }) {
                    g.fill(Path(roundedRect: r, cornerRadius: min(r.width,r.height)*0.36),
                           with: .color(steel(0x0a111b).opacity(0.83)))
                }
            }
        }
        .animation(reduced ? nil : .easeInOut(duration: 0.85), value: active)
        .clipShape(fold.outline)
    }

    var fold: Fold {
        var f = Fold(length:length, breadth:breadth, side:side)
        f.locateEyes(c.tiles, add:c.addButton)
        return f
    }

    func grain(_ g: inout GraphicsContext, tile: CGRect? = nil) {
        let f = fold
        let bounds = Path(CGRect(origin:.zero,size:c.size))
        let (layers,brush) = f.paths(brushed:tile == nil)
        func p(_ x: Double,_ y: Double) -> CGPoint {
            side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
        }
        // Use one mask for the silver plies and their incandescent state.
        func silver(_ ink: inout GraphicsContext) {
            ink.fill(layers,with:.color(.white))
            for (outer,band,core) in [(f.heart(6.8),f.heart(5.5),f.heart(3)),
                                      (f.seamEyes(1),f.seamEyes(0.78),f.seamEyes(0.4))] {
                ink.blendMode = .destinationOut
                ink.fill(outer,with:.color(.white))
                ink.blendMode = .normal
                ink.fill(band,with:.color(.white))
                ink.blendMode = .destinationOut
                ink.fill(core,with:.color(.white))
                ink.blendMode = .normal
            }
        }
        if let r = tile {
            g.clip(to:Heat.halo(r,excluding:c.occupied))
            g.clipToLayer { ink in silver(&ink) }
            // Concentric contours measure distance from the bevel, even at corners.
            let tones = [0xffed83,0xffca40,0xff8b0e,0xff4706,0xcd1b09,0x950913,0x700d19,0x700d19,0x700d19,0x700d19]
            for i in tones.indices {
                let d = CGFloat(i)+0.5
                let alpha = min(1,(Heat.reach-d)/3.6)
                g.stroke(Heat.window(r,d),with:.color(steel(tones[i]).opacity(alpha)),lineWidth:1.22)
            }
            return
        }
        g.fill(bounds,with:.color(steel(0x3a414b)))
        var metal = g
        metal.clipToLayer { ink in
            ink.addFilter(.blur(radius:0.55))
            ink.drawLayer { layer in silver(&layer) }
        }
        metal.fill(bounds,with:.color(steel(0xb9c0c8)))
        metal.stroke(brush,with:.color(.white.opacity(0.23)),lineWidth:0.38)
        metal.stroke(brush.offsetBy(dx:side ? 0.36 : 0,dy:side ? 0 : 0.36),
                     with:.color(.black.opacity(0.11)),lineWidth:0.32)
        let sheen = Gradient(colors:[.black.opacity(0.13),.clear,.white.opacity(0.19),
                                     .clear,.black.opacity(0.12),.white.opacity(0.12),.clear])
        g.fill(bounds,with:.linearGradient(sheen,startPoint:.zero,endPoint:p(length,breadth)))
        g.stroke(f.outline,with:.linearGradient(Gradient(colors:[.white.opacity(0.75),.black.opacity(0.85)]),
                 startPoint:.zero,endPoint:p(0,breadth)),lineWidth:1.45)
    }

    func bevel(_ g: inout GraphicsContext, _ r: CGRect) {
        let outer = Heat.window(r,2.8)
        let a = CGPoint(x:r.minX,y:r.minY)
        let b = CGPoint(x:r.maxX,y:r.maxY)
        g.fill(outer,with:.color(steel(0x111923).opacity(side ? 0.34 : 0.43)))
        g.stroke(outer,with:.color(.black.opacity(0.72)),lineWidth:0.55)
        var light = g
        var plane = Path()
        plane.addLines([CGPoint(x:r.minX-4,y:r.minY-4),CGPoint(x:r.maxX+4,y:r.minY-4),
                        CGPoint(x:r.maxX-6,y:r.minY+6),CGPoint(x:r.minX+6,y:r.maxY-6),
                        CGPoint(x:r.minX-4,y:r.maxY+4)])
        plane.closeSubpath()
        light.clip(to:plane)
        let polished = [0xfaffff,0x8794a2,0xf6fbff,0xb7c1cb,0xffffff].map { steel($0).opacity(side ? 0.39 : 0.49) }
        light.fill(outer,with:.linearGradient(Gradient(colors:polished),startPoint:a,endPoint:b))
        light.stroke(Heat.window(r,2.4),with:.color(.white.opacity(0.85)),lineWidth:0.65)
        g.stroke(Heat.window(r,0.95),with:.color(.white.opacity(0.44)),lineWidth:0.55)
    }

    func face(_ g: inout GraphicsContext, _ r: CGRect, _ down: Bool) {
        let a = CGPoint(x:r.minX,y:r.minY)
        g.fill(Heat.window(r,0.48), with: .color(.black))
        if down { g.stroke(Heat.window(r,1.3),with:.color(steel(0xffcd76)),lineWidth:1.4) }
        let face = down ? [0x10141b,0x381c12] : [0x293440,0x1a222e]
        g.fill(Heat.window(r,0), with: .linearGradient(Gradient(colors: face.map(steel)),startPoint:a,endPoint:CGPoint(x:r.minX,y:r.maxY)))
        var shadow = g
        shadow.clip(to:Heat.window(r,0))
        shadow.stroke(Heat.window(r,0).offsetBy(dx:1,dy:1.25),with:.color(.black.opacity(0.35)),lineWidth:2.6)
    }
}

private struct Spread: AnimatableModifier {
    let rect: CGRect
    var amount: Double
    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }
    func body(content: Content) -> some View {
        let distance = Heat.reach*CGFloat(amount)
        content.mask {
            Heat.window(rect,distance).fill(.white)
        }.opacity(min(1,amount*2))
    }
}
