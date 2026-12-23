import SwiftUI

func lacquer(_ value: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double((value >> 16) & 255) / 255,
          green: Double((value >> 8) & 255) / 255,
          blue: Double(value & 255) / 255, opacity: opacity)
}

// Coordinates projected onto the normal of a slanted window reflection.
// Travel includes the whole footprint so both the back and front edges clear.
struct Reflection {
    let start, end: CGPoint
    init(rim: CGRect, phase: CGFloat) {
        let width = min(98, max(42, rim.width * 0.46))
        let slope = min(0.32, 18 / rim.height)
        let travel = rim.width + rim.height * slope + width
        let x = rim.minX - width + travel * phase
        let dx = width / (1 + slope * slope)
        start = CGPoint(x: x, y: rim.minY)
        end = CGPoint(x: x + dx, y: rim.minY + dx * slope)
    }
}

enum Urushi {
    typealias Stops = [(CGFloat, Int)]
    static func rounded(_ r: CGRect, _ radius: CGFloat) -> Path {
        Path(roundedRect: r, cornerRadius: radius, style: .circular)
    }
    static func gloss(_ r: CGRect, _ stops: Stops, vertical: Bool = false,
                      skew: CGFloat = 0) -> GraphicsContext.Shading {
        let a = CGPoint(x: r.minX, y: r.minY)
        let b = vertical ? CGPoint(x: r.minX + skew, y: r.maxY) : CGPoint(x: r.maxX, y: r.minY + skew)
        return .linearGradient(Gradient(stops: stops.map { .init(color: lacquer($0.1), location: $0.0) }),
                               startPoint: a, endPoint: b)
    }

    static let cinnabar: Stops = [(0, 0x52100C), (0.025, 0xFF7251), (0.06, 0xCF2811), (0.19, 0x811107),
                                   (0.44, 0xDE3114), (0.63, 0xA31607), (0.85, 0x580805),
                                   (0.96, 0xF5441F), (1, 0x8A1509)]
    static let black: Stops = [(0, 0x0C0607), (0.035, 0x322628), (0.07, 0x150D0D), (0.23, 0x090707),
                                (0.42, 0x2E2223), (0.45, 0x3E3232), (0.57, 0x140E10),
                                (0.78, 0x070505), (0.97, 0x191112), (1, 0x0F0809)]
    static func box(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool, _ tiles: [CGRect]) {
        let r = CGRect(origin: .zero, size: size).insetBy(dx: 0.3, dy: 0.3)
        let rad = min(min(size.width, size.height) * 0.24, 21)
        func layer(_ d: CGFloat, _ paint: GraphicsContext.Shading) {
            g.fill(rounded(r.insetBy(dx: d, dy: d), rad - d), with: paint)
        }
        layer(0, .color(lacquer(0x290605)))
        layer(0.65, gloss(r, cinnabar, vertical: side))
        layer(2.9, .color(lacquer(0x480705)))
        layer(3.75, gloss(r, black, vertical: side))
        let sheen = rounded(r.insetBy(dx: 1.15, dy: 1.15), rad - 1.15)
        g.stroke(sheen, with: gloss(r, [(0, 0xFEA381), (0.07, 0xC53924), (0.3, 0xFF9572),
                                      (0.55, 0xAC180B), (0.93, 0xF5572E), (1, 0xFFBA97)], vertical: side), lineWidth: 0.8)
        // One continuous reflection on the polished upper face, including the control end.
        let inner = rounded(r.insetBy(dx: 4.4, dy: 4.4), rad - 4.4)
        g.stroke(inner, with: gloss(r, [(0, 0x927977), (0.13, 0x382426), (0.26, 0x100808),
                                       (0.74, 0x221010), (0.94, 0x080505), (1, 0x5E3027)], vertical: !side), lineWidth: 1.3)
        // The high points of the dividers return into the two outer rails.
        for (a, b) in zip(tiles, tiles.dropFirst()) {
            var joint = g
            if side {
                joint.translateBy(x: size.width, y: 0)
                joint.rotate(by: .degrees(90))
            }
            let mid = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
            let span = side ? size.width : size.height
            let wide: CGFloat = side ? 4.8 : 5.6
            let section = CGRect(x: mid-wide/2, y: 4.4, width: wide, height: span-8.8)
            joint.fill(Path(section), with: gloss(section, [(0, 0x100607), (0.25, 0x4E3531), (0.39, 0x201819),
                                                          (0.64, 0x0A0808), (1, 0x300907)]))
            joint.fill(Path(section), with: .linearGradient(Gradient(colors:[
                lacquer(0xBFA39B, 0.52), .clear, .clear, lacquer(0x070505, 0.8), lacquer(0xC87761, 0.32)]),
                startPoint: CGPoint(x: mid, y: section.minY), endPoint: CGPoint(x: mid, y: section.maxY)))
        }
    }

    static func seat(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ pressed: Bool) {
        let radius = min(r.width, r.height) * 0.43
        g.fill(rounded(r.insetBy(dx: -1.7, dy: -1.7), radius + 1.7), with: .color(lacquer(0x080404)))
        g.fill(rounded(r.insetBy(dx: -1, dy: -1), radius + 1),
               with: gloss(r, [(0, 0xFF9766), (0.09, 0xBA2109), (0.4, 0x5E0D06), (0.86, 0xEF3916), (1, 0xFF9969)], vertical: true, skew: 4))
        let d: CGFloat = pressed ? 1 : (hover ? 3.2 : 2.2)
        let field = rounded(r.insetBy(dx: d, dy: d), radius - d * 0.6)
        g.fill(field, with: gloss(r, [(0, 0x080505), (0.65, 0x1A1011), (1, 0x311817)], vertical: true))
        if hover { g.stroke(field, with: .color(lacquer(0xFFCF77)), lineWidth: 1) }
    }

    static func wall(_ g: inout GraphicsContext, _ w: Well, _ lift: CGFloat, _ pressure: CGFloat,
                     _ gold: CGFloat, _ shine: CGFloat) {
        let r = w.rim(lift, pressure)
        let f = w.floor
        let radius = w.bend(lift, pressure)
        let bottomRadius = w.narrow ? w.radius * 1.31 : w.radius * 0.74
        let lip = rounded(r, radius)
        let foot = rounded(f, bottomRadius)
        let spread = w.side ? 0.8 : 1.0
        let crown = rounded(r.insetBy(dx: -spread, dy: -spread), radius + spread)
        g.fill(crown, with: gloss(r, [(0, 0x735958), (0.04, 0x190B09), (0.16, 0x050303),
                                   (0.85, 0x190B0C), (0.97, 0x492323), (1, 0x090506)], vertical: true))
        g.fill(lip, with: gloss(r, [(0, 0xFB6341), (0.045, 0xE0270C), (0.15, 0x660700),
                                 (0.39, 0x8A0E05), (0.75, 0xBD1B0A), (0.94, 0xF63511),
                                 (0.98, 0xFF6B3C), (1, 0x891008)], vertical: true))
        var wall = g
        wall.clip(to: lip)
        wall.opacity = 0.38
        wall.fill(lip, with: gloss(r, cinnabar, skew: w.side ? -9 : 4))
        wall.opacity = 1

        // Rounded hollow: the red face goes into shadow as it turns under at the floor.
        for (d, alpha) in [(2.1, 0.16), (1.15, 0.29), (0.65, 0.37)] {
            wall.fill(rounded(f.insetBy(dx: -d, dy: -d), bottomRadius + d),
                      with: .color(lacquer(0x260100, alpha)))
        }
        wall.stroke(lip, with: gloss(r, [(0, 0xFF976B), (0.04, 0xEC6240), (0.27, 0xBB210E),
                                       (0.67, 0xDE3014), (0.97, 0x841205), (1, 0x530705)], vertical: true), lineWidth: 2)
        // Broad pools of light on the turns, confined to the lacquer wall.
        let angle = sin(w.rect.midX * 0.1 + w.rect.midY)
        let hot = r.width * (0.08 + 0.03 * angle)
        if w.narrow {
            let reflection = Gradient(colors: [lacquer(0xFFB38A, 0.83), lacquer(0xFF4618, 0.63), .clear])
            wall.fill(lip, with: .radialGradient(reflection, center: CGPoint(x: r.minX+1, y: r.minY+radius),
                                               startRadius: 0, endRadius: 9+angle))
        }
        for (x, y, length) in [(r.minX + hot, r.minY + 1.8, 13.0),
                             (r.maxX - 3.4, r.maxY - w.radius * (0.63 + angle * 0.14), 10.0 + 2 * angle)] {
            let light = Gradient(colors:[lacquer(0xFFBC91, 0.85), lacquer(0xFF632B, 0.46), .clear])
            wall.fill(lip, with: .radialGradient(light, center: CGPoint(x: x, y: y), startRadius: 0, endRadius: length*w.scale))
        }
        if gold > 0 {
            // Start at the middle and follow both bends, including their rounded ends.
            let curve = min(radius, min(r.height, r.width) / 2)
            var crest = Path()
            crest.addArc(center: CGPoint(x: r.minX+curve, y: r.minY+curve), radius: curve,
                         startAngle: .degrees(190), endAngle: .degrees(270), clockwise: false)
            crest.addLine(to: CGPoint(x: r.maxX-curve, y: r.minY))
            crest.addArc(center: CGPoint(x: r.maxX-curve, y: r.minY+curve), radius: curve,
                         startAngle: .degrees(270), endAngle: .degrees(350), clockwise: false)
            let edge = crest.trimmedPath(from:(1-gold)/2, to:(1+gold)/2)
            wall.stroke(edge, with: .color(lacquer(0x640F02)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            g.stroke(edge, with: gloss(r, [(0, 0xC67A20), (0.12, 0xFFF8A3), (0.47, 0xFFCB49),
                                        (0.78, 0xFFF1A0), (1, 0xE69629)]),
                     style: StrokeStyle(lineWidth: 2.25, lineCap: .round))
        }
        if shine > 0 && shine < 1 {
            let sweep = Reflection(rim: r, phase: shine)
            let light = Gradient(stops: [
                .init(color: .clear, location: 0), .init(color: lacquer(0xFF743B, 0.48), location: 0.28),
                .init(color: lacquer(0xFFE3BB, 0.9), location: 0.47),
                .init(color: lacquer(0xFFC68B, 0.74), location: 0.52),
                .init(color: lacquer(0xFF5529, 0.17), location: 0.55),
                .init(color: lacquer(0xFFD7AA, 0.56), location: 0.64), .init(color: .clear, location: 1)])
            wall.fill(lip, with: .linearGradient(light, startPoint: sweep.start, endPoint: sweep.end))
        }
        g.fill(foot, with: .color(lacquer(0x090708)))
    }
}
