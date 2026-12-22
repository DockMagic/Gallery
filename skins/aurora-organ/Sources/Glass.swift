import SwiftUI

extension Bank {
    func glass(_ ctx: inout GraphicsContext) {
        for pipe in pipes {
            let r = pipe.frame
            let frost = pipe.tint.mix(.white, 0.42)
            let wall = Gradient(stops: [
                .init(color: frost.color(0.52), location: 0),
                .init(color: frost.color(0.25), location: 0.12),
                .init(color: frost.color(0.55), location: 0.24),
                .init(color: frost.color(0.21), location: 0.46),
                .init(color: pipe.tint.color(0.16), location: 0.76),
                .init(color: frost.color(0.48), location: 1)
            ])
            ctx.fill(pipe.body, with: .linearGradient(wall, startPoint: CGPoint(x: r.minX, y: 0),
                                                       endPoint: CGPoint(x: r.maxX, y: 0)))
            let opening = Path(ellipseIn: pipe.lip)
            ctx.fill(opening, with: .color(.black.opacity(0.7)))
            ctx.stroke(opening, with: .color(frost.color(0.91)), lineWidth: min(1.2, r.width * 0.14))
        }
        let base = CGRect(x: slot.minX, y: foot, width: slot.width, height: slot.maxY - foot)
        ctx.fill(Path(base), with: .linearGradient(Gradient(colors: [.white.opacity(0.25), .black]),
                           startPoint: CGPoint(x: 0, y: foot), endPoint: CGPoint(x: 0, y: slot.maxY)))
    }

    func play(_ ctx: inout GraphicsContext, time: Double, age: Double, power: Double) {
        ctx.blendMode = .plusLighter
        for pipe in pipes {
            let r = pipe.frame
            let light = Music.light(pipe, count: pipes.count, time: time, age: age, power: power)
            let brightness = light.brightness
            let tint = pipe.tint
            let glow = Gradient(stops: [
                .init(color: tint.mix(.white, 0.22).color(brightness), location: 0),
                .init(color: tint.color(brightness * 0.94), location: 0.26),
                .init(color: tint.color(brightness * 0.68), location: 0.62),
                .init(color: tint.color(0), location: 1)
            ])
            ctx.fill(pipe.body, with: .linearGradient(glow, startPoint: CGPoint(x: r.midX, y: r.maxY),
                endPoint: CGPoint(x: r.midX, y: r.maxY - light.height * r.height)))
            if power > 0 {
                let accent = light.accent
                ctx.stroke(pipe.body, with: .color(tint.color(0.17 * power + 0.83 * accent)), lineWidth: min(1.85, r.width * 0.2))
                ctx.fill(Path(ellipseIn: pipe.lip), with: .color(tint.mix(.white, 0.48).color(accent)))
                let head = CGPoint(x: r.midX, y: pipe.lip.midY)
                let shine = Gradient(colors: [tint.color(0.92 * accent), tint.color(0)])
                ctx.fill(Path(ellipseIn: CGRect(x: head.x - r.width, y: head.y - r.width,
                    width: 2 * r.width, height: 2 * r.width)), with:
                    .radialGradient(shine, center: head, startRadius: 0, endRadius: r.width))
            }
            let halo = Gradient(colors: [tint.color(brightness * 0.51), tint.color(0)])
            let center = CGPoint(x: r.midX, y: foot - 1)
            let radius = r.width * 1.38
            ctx.fill(Path(CGRect(x: center.x - radius, y: center.y - radius,
                                 width: 2 * radius, height: 2 * radius)), with:
                .radialGradient(halo, center: center, startRadius: 0, endRadius: radius))
        }
    }

    func frost(_ ctx: inout GraphicsContext, tile: CGRect, active: Bool, pressed: Bool) {
        let radius = min(tile.height, tile.width) * 0.21
        let plate = Path(roundedRect: tile, cornerRadius: radius)
        let center = pressed ? 0.69 : 0.62
        let edge = min(0.19, 5.0 / tile.height)
        let bottom = active ? 0.10 : 0.29
        let shade = Gradient(stops: [
            .init(color: .black.opacity(active ? 0.18 : 0.34), location: 0),
            .init(color: .black.opacity(center), location: edge),
            .init(color: .black.opacity(center), location: 1 - edge),
            .init(color: .black.opacity(bottom), location: 1)
        ])
        ctx.fill(plate, with: .linearGradient(shade, startPoint: CGPoint(x: 0, y: tile.minY),
                                            endPoint: CGPoint(x: 0, y: tile.maxY)))
        if active, let first = pipes.first, let last = pipes.last {
            let light = Gradient(colors: [first.tint.color(), first.tint.mix(.white, 0.58).color(),
                                          last.tint.color()])
            let rim = Path(roundedRect: tile.insetBy(dx: -0.75, dy: -0.75), cornerRadius: radius + 0.75)
            ctx.stroke(rim, with: .linearGradient(light, startPoint: CGPoint(x: tile.minX, y: 0),
                endPoint: CGPoint(x: tile.maxX, y: 0)), lineWidth: pressed ? 2.4 : 1.5)
        }
    }
}
