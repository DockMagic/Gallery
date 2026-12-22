import SwiftUI

extension Color {
    init(metal value: Int) {
        self.init(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255,
                  blue: Double(value & 255) / 255)
    }
}

extension GraphicsContext {
    mutating func wash(_ rect: CGRect, _ colors: [Color], radius: CGFloat = 0, horizontal: Bool = false) {
        let path = Path(roundedRect: rect, cornerRadius: radius)
        let start = CGPoint(x: rect.minX, y: rect.minY)
        let end = horizontal ? CGPoint(x: rect.maxX, y: rect.minY) : CGPoint(x: rect.minX, y: rect.maxY)
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: start, endPoint: end))
    }

    mutating func edge(_ r: CGRect, _ radius: CGFloat, _ color: Color, _ width: CGFloat) {
        stroke(Path(roundedRect: r.insetBy(dx: width/2, dy: width/2),
                    cornerRadius: max(0, radius - width/2)), with: .color(color), lineWidth: width)
    }

    mutating func housing(_ size: CGSize, rim: CGFloat, side: Bool) {
        let bounds = CGRect(origin: .zero, size: size)
        let radius = rim * 1.65
        let steel = [0x757c82,0xd2d6d7,0x858c93,0xb4bbbe,0xf0f1ed,0xa0a6a9,0x727980,
                     0xc7cdcf,0x91989c,0xe7e8e5,0x878e94].map(Color.init(metal:))
        wash(bounds, steel, radius: radius, horizontal: !side)
        var brush = self
        brush.clip(to: Path(roundedRect: bounds, cornerRadius: radius))
        // Fixed, staggered machining lines on the long rails.
        let length = side ? size.height : size.width
        let cross = side ? size.width : size.height
        for i in 0..<Int(rim * 2) {
            for a in [CGFloat(i) * 0.5, cross - CGFloat(i + 1) * 0.5] {
                var b = -CGFloat((i * 41) % 103)
                var j = i
                while b < length {
                    let l = CGFloat(36 + (j * 83) % 127)
                    let r = side ? CGRect(x:a,y:b,width:0.45,height:l) : CGRect(x:b,y:a,width:l,height:0.45)
                    brush.fill(Path(r), with: .color(j.isMultiple(of: 2) ? .white.opacity(0.35) : .black.opacity(0.24)))
                    b += l
                    j += 1
                }
            }
        }
        edge(bounds, radius, Color(metal: 0x22262a), 0.9)
        edge(bounds.insetBy(dx: 1, dy: 1), radius - 1, .white.opacity(0.63), 0.65)
        let bed = bounds.insetBy(dx: rim, dy: rim)
        let inner = radius - rim
        edge(bed.insetBy(dx: -1.45, dy: -1.45), inner + 1.45, .black.opacity(0.62), 1.45)
        wash(bed, [0x111315,0x34373a,0x17191b,0x292c2e,0x111315].map(Color.init(metal:)),
             radius: inner, horizontal: !side)
        edge(bed, inner, .black, 1)
    }
}

struct Face {
    let top: Color
    let bottom: Color

    init(_ a: Int, _ b: Int, alpha: Double = 1) {
        top = Color(metal: a).opacity(alpha)
        bottom = Color(metal: b).opacity(alpha)
    }

    init(_ ink: Ink) {
        switch ink {
        case .white: self.init(0xfffef7, 0xd1d2cb)
        case .yellow: self.init(0xffdf37, 0xffb500)
        case .black: self.init(0x414448, 0x090a0b)
        }
    }
}

extension GraphicsContext {
    mutating func plate(_ r: CGRect, old: Face, new: Face, progress: Double,
                        small: Bool, button: Bool = false) {
        let short = min(r.width, r.height)
        let corner = min(short * 0.15, small ? 1.25 : 5)
        let seam: CGFloat = small ? 0.85 : (button ? 0.9 : 1.45)
        let pivot = r.midY
        let half = (r.height - seam) / 2
        let top = CGRect(x:r.minX,y:r.minY,width:r.width,height:half)
        let bottom = CGRect(x:r.minX,y:pivot + seam/2,width:r.width,height:half)
        let inset: CGFloat = small ? 0.25 : 0.85
        edge(r.insetBy(dx: -inset, dy: -inset), corner + inset, .black.opacity(0.9), inset + 0.25)
        var g = self
        g.clip(to: Path(roundedRect:r, cornerRadius:corner))
        g.fill(Path(CGRect(x:r.minX,y:pivot - seam/2,width:r.width,height:seam)), with:.color(.black))
        g.wash(top, [new.top, new.bottom])
        let lower = progress < 1 ? old : new
        g.wash(bottom, [lower.top, lower.bottom])
        g.fill(Path(bottom), with:.color(.black.opacity(small ? 0.045 : 0.16)))

        if progress < 1 {
            let turn = Turn(progress)
            let reach = half * turn.height
            let face = turn.upper ? old : new
            let y = turn.upper ? top.maxY - reach : bottom.minY
            let moving = CGRect(x:r.minX,y:y,width:r.width,height:reach)
            let shadow = CGRect(x:r.minX, y:turn.upper ? bottom.minY : y + reach,
                                width:r.width, height:half * turn.lift)
            g.wash(shadow, [.black.opacity(0.65), .clear])
            if reach > 0.05 {
                g.wash(moving, [face.top, face.bottom])
                g.fill(Path(moving), with:.color(.black.opacity(turn.lift * 0.58)))
            }
            let lip = CGRect(x:r.minX,y:(turn.upper ? y : moving.maxY) - 0.5,
                             width:r.width,height:small ? 0.6 : 1.4)
            g.fill(Path(lip), with:.color(.white.opacity(turn.lift * 0.34)))
        }
        let line = CGRect(x:r.minX,y:bottom.minY,width:r.width,height:small ? 0.5 : 0.8)
        g.fill(Path(line), with:.color(.white.opacity(small ? 0.2 : 0.13)))
        g.edge(r, corner, .white.opacity(small ? 0.32 : 0.23), small ? 0.55 : 0.85)
    }

    mutating func hinges(_ rect: CGRect, active: Bool) {
        let width = min(4.2, rect.width * 0.075)
        let height = min(10, rect.height * 0.22)
        let steel = active ? [0xffed86,0xd49b05,0xffda39] : [0xa3a9ad,0x41464a,0x848a8e]
        for x in [rect.minX, rect.maxX - width] {
            let r = CGRect(x:x, y:rect.midY-height/2, width:width, height:height)
            fill(Path(roundedRect:r.insetBy(dx:-0.85,dy:-1), cornerRadius:1.4), with:.color(.black))
            wash(r, steel.map(Color.init(metal:)), radius:0.85)
            fill(Path(CGRect(x:x,y:r.midY-0.6,width:width,height:1.2)), with:.color(.black.opacity(0.88)))
        }
    }
}
