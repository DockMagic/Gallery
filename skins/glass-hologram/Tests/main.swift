import DockMagicKit
import SwiftUI

func luminance(_ color: NSColor) -> Double {
    let rgb = color.usingColorSpace(.sRGB)!
    func linear(_ v: CGFloat) -> Double {
        v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent)
        + 0.0722 * linear(rgb.blueComponent)
}

MainActor.assumeIsolated {
    for side in [DeckAxis.Side.bottom, .left, .right] {
        for length: CGFloat in [60, 430, 2048] {
            let size = side == .bottom ? CGSize(width: length, height: 52) : CGSize(width: 52, height: length)
            let a = DeckAxis(size, side)
            let edge = CGPoint(x: length / 2, y: 52).applying(a.transform)
            let destination = side == .bottom ? CGPoint(x: length / 2, y: 52)
                : CGPoint(x: side == .left ? 0 : 52, y: length / 2)
            expectEqual(edge, destination)
            let frames = stride(from: 4, to: length - 40, by: 48).map {
                CGRect(x: $0, y: 4, width: 40, height: 44)
            }
            let context = SkinContext(size: size, edge: side == .bottom ? .bottom : side == .left ? .left : .right,
                                      tiles: frames.map { $0.applying(a.transform) }, hoveredIndex: 0, pressedIndex: nil)
            let deck = Deck(context)
            expectEqual(deck.beams.map(\.frame), frames)
            expectEqual(deck.beams.filter(\.active).count, 1)
            expectEqual(deck.beams.first?.x, 24)
            let projected = deck.beams[0].ring.applying(a.transform)
            let gap: CGFloat
            switch side {
            case .bottom: gap = deck.base - projected.maxY
            case .left: gap = projected.minX - (a.height - deck.base)
            case .right: gap = deck.base - projected.maxX
            }
            expect(gap >= 3, "ring clears slit on every edge")
            if side != .bottom {
                expect(projected.width <= 10 && projected.height > 3 * projected.width, "side ring fits beside label")
            }
        }
    }
    for width: CGFloat in [20, 44, 133, 288] {
        let b = Projector(frame: CGRect(x: 3, y: 4, width: width, height: 42), active: true,
                          seed: width / 9, base: 46)
        expect(b.ring.minX > b.frame.minX && b.ring.maxX < b.frame.maxX, "ring fits tile")
        expect(b.ring.maxY <= b.base - 3, "ring floats clear of the emitter")
        if width >= 44 { expect((10...14).contains(b.ring.height), "elliptical hover ring") }
        expect(b.dashes(at: 0) != b.dashes(at: 1), "rotation")
        expectEqual(b.dashes(at: 0), b.dashes(at: 32))
        var inBounds = true
        var smooth = true
        var minimumVisible = b.speckCount
        for frame in -8...520 {
            let t = Double(frame) / 8
            let value = DeckLight.shimmer(t, seed: b.seed)
            smooth = smooth && (0...1).contains(value) && abs(value - DeckLight.shimmer(t - 0.125, seed: b.seed)) < 0.07
            var visible = 0
            for i in 0..<b.speckCount {
                let (p, fade) = b.speck(i, at: t)
                if fade >= 0.8 { visible += 1 }
                inBounds = inBounds && b.cone().contains(p) && (0...1).contains(fade)
            }
            minimumVisible = min(minimumVisible, visible)
        }
        expect(minimumVisible >= 2, "at least two specks stay visible through fade cycles")
        expect(inBounds, "specks remain in the beam")
        expect(smooth, "shimmer is bounded and gentle")
    }

    // Inspect the moving light alone, including anti-aliased edges and particle falloff.
    for hovered in [false, true] {
        let context = SkinContext(size: CGSize(width: 168, height: 64), edge: .bottom,
                                  tiles: [CGRect(x: 4, y: 4, width: 160, height: 56)],
                                  hoveredIndex: hovered ? 0 : nil, pressedIndex: nil)
        let deck = Deck(context)
        let light = Canvas { ctx, _ in deck.drawLight(&ctx, time: 2) }.frame(width: 168, height: 64)
        let renderer = ImageRenderer(content: light)
        renderer.scale = 2
        let pixels = NSBitmapImageRep(cgImage: renderer.cgImage!)
        var tinted = true
        var visible = 0
        for y in 0..<pixels.pixelsHigh {
            for x in 0..<pixels.pixelsWide {
                let c = pixels.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
                guard c.alphaComponent > 0.12 else { continue }
                tinted = tinted && c.greenComponent > 0.27 && c.greenComponent > c.blueComponent * 0.76
                    && c.greenComponent > c.redComponent * 1.3
                if c.alphaComponent > 0.6 { visible += 1 }
            }
        }
        expect(tinted, "no dark outlines or navy pixels in the light")
        expect(visible > (hovered ? 300 : 20), "cyan glow has visible cores")
    }

    // Composite over white, then sample the text area with the state fill in place.
    let ink = luminance(NSColor(DeckLight.label))
    for scale in [1, 2] {
        for h in [32, 50, 76] {
            for state in 0...2 {
                let rect = CGRect(x: 5, y: 4, width: 126, height: h - 8)
                let context = SkinContext(size: CGSize(width: 136, height: h), edge: .bottom, tiles: [rect],
                                          hoveredIndex: state == 1 ? 0 : nil, pressedIndex: state == 2 ? 0 : nil)
                let deck = Deck(context)
                var peak = 0.0
                var location = CGPoint.zero
                for time in [0.0, 1.1, 3.6, 7.1] {
                    let view = Canvas { ctx, _ in
                        var glass = ctx
                        deck.drawGlass(&glass)
                        deck.drawLight(&ctx, time: time)
                        let alpha = state == 0 ? 0.0 : state == 1 ? DeckLight.hoverAlpha : DeckLight.pressAlpha
                        ctx.fill(Path(rect), with: .color(DeckLight.ice.opacity(alpha)))
                    }.frame(width: 136, height: CGFloat(h)).background(Color.white)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = CGFloat(scale)
                    let rep = NSBitmapImageRep(cgImage: renderer.cgImage!)
                    for y in (6 * scale)..<((h - 8) * scale) {
                        for x in (9 * scale)..<(127 * scale) {
                            let light = luminance(rep.colorAt(x: x, y: y)!)
                            if light > peak {
                                peak = light
                                location = CGPoint(x: x, y: y)
                            }
                        }
                    }
                }
                let ratio = (ink + 0.05) / (peak + 0.05)
                print(scale, h, state, "minimum cyan contrast", ratio, "at", location)
                expect(ratio >= 4.5 && 1.05 / (peak + 0.05) >= 4.5, "label and white contrast")
            }
        }
    }
}
