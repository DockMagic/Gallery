import SwiftUI

enum Wings {
    // Pigment at the tips, translucent inner cells, and a darker scalloped margin.
    static let pigments: [(Int, Int, Int)] = [
        (0xFFCC32, 0xFFF999, 0x92591D), (0x54BBFF, 0xB2F9FF, 0x235581),
        (0xFF7864, 0xFFD1A9, 0x9B3D43), (0xB28CF4, 0xFFE1FF, 0x644779),
        (0xFF99BD, 0xFFE4EC, 0xA73961), (0x3FCEC3, 0xC5FBE5, 0x206563),
        (0xFF9B48, 0xFFE9A8, 0x944D28), (0x8D99F6, 0xDACFFF, 0x3E4980)
    ]

    static func palette(_ index: Int) -> (Color, Color, Color) {
        if index < pigments.count {
            let (tip, center, edge) = pigments[index]
            return (Color(rgb: tip), Color(rgb: center), Color(rgb: edge))
        }
        // Longer bars keep getting distinct hues.
        let hue = (Double(index) * 0.61803398875).truncatingRemainder(dividingBy: 1)
        return (Color(hue: hue, saturation: 0.56, brightness: 0.97),
                Color(hue: hue, saturation: 0.19, brightness: 1),
                Color(hue: hue, saturation: 0.67, brightness: 0.5))
    }

    static let hind = Path { p in
        p.move(to: .init(x: 0, y: -1))
        p.addCurve(to: .init(x: 9.5, y: 5), control1: .init(x: 5, y: -3), control2: .init(x: 12, y: 0))
        p.addQuadCurve(to: .init(x: 6.5, y: 8), control: .init(x: 9, y: 8))
        p.addCurve(to: .init(x: 0, y: 1), control1: .init(x: 3, y: 11), control2: .init(x: 1, y: 6))
        p.closeSubpath()
    }
    static let fore = Path { p in
        p.move(to: .init(x: 0, y: 0.5))
        p.addCurve(to: .init(x: 12.8, y: -9.2), control1: .init(x: 2, y: -5), control2: .init(x: 9, y: -11))
        p.addCurve(to: .init(x: 11.9, y: -1), control1: .init(x: 14.4, y: -8), control2: .init(x: 13, y: -3))
        p.addQuadCurve(to: .init(x: 0, y: 1), control: .init(x: 10.8, y: 3.6))
        p.closeSubpath()
    }
    static let feeler = Path { p in
        p.move(to: .init(x: 0, y: -2))
        p.addQuadCurve(to: .init(x: 3.4, y: -8), control: .init(x: 0.5, y: -6))
    }
    static let cell = Path { p in
        p.move(to: .init(x: 1, y: 0))
        p.addQuadCurve(to: .init(x: 9.8, y: -6.9), control: .init(x: 6.5, y: -3))
        p.addQuadCurve(to: .init(x: 10.4, y: 0.2), control: .init(x: 8.3, y: -3))
    }

    static func draw(_ canvas: inout GraphicsContext, pose: Pose, index: Int) {
        var body = canvas
        body.translateBy(x: pose.point.x, y: pose.point.y)
        body.rotate(by: .radians(pose.angle))
        body.scaleBy(x: pose.scale, y: pose.scale)
        let (tip, light, rim) = palette(index)
        let dust = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [light, tip, rim]),
            startPoint: .zero, endPoint: .init(x: 14, y: -3))
        for sign in [-1.0, 1.0] {
            var g = body
            g.scaleBy(x: sign, y: 1)
            g.stroke(feeler, with: .color(Glass.ink), lineWidth: 1)
            g.scaleBy(x: pose.spread, y: 1)
            for wing in [hind, fore] {
                g.stroke(wing, with: .color(.white.opacity(0.94)), lineWidth: 3)
                g.fill(wing, with: dust)
                g.stroke(wing, with: .color(rim), lineWidth: 1.45)
            }
            g.stroke(cell, with: .color(rim.opacity(0.72)), lineWidth: 0.95)
            g.fill(Path(ellipseIn: CGRect(x: 9.7, y: -7.6, width: 2.5, height: 3.1)), with: .color(.white))
            g.fill(Path(ellipseIn: CGRect(x: 4.4, y: 3.2, width: 3.6, height: 3.6)), with: .color(rim))
            g.fill(Path(ellipseIn: CGRect(x: 5.1, y: 3.7, width: 2, height: 2)), with: .color(Glass.ivory))
        }
        body.fill(Path(ellipseIn: CGRect(x: -1.25, y: -4, width: 2.5, height: 11)), with: .color(Glass.ink))
    }
}
