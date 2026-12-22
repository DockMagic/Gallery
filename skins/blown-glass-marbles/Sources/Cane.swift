import SwiftUI

// Paint the cut faces once. Keep the curved surface reflections separate so
// they can stay under the same light as the flowers turn beneath them.
enum Cane {
    struct Glass {
        let edge, body, petal, eye, core: Int
        init(_ e: Int, _ b: Int, _ p: Int, _ i: Int, _ c: Int) {
            (edge, body, petal, eye, core) = (e,b,p,i,c)
        }
    }
    static let colors = [
        Glass(0xffbf48, 0xbf163d, 0xffc139, 0x962346, 0x4ffff2),
        Glass(0x81fbff, 0x064e9b, 0x24ffde, 0x13389c, 0xffd44d),
        Glass(0xff6481, 0x621263, 0xff3351, 0x6c0c55, 0xffea74),
        Glass(0x5affda, 0x026079, 0x51ffbd, 0xff4d33, 0xffee65),
        Glass(0xc995ff, 0x301c9b, 0xea62ff, 0x6714a4, 0xffbe20),
        Glass(0xffef88, 0xc84704, 0xffd728, 0xac152c, 0xfff6bd),
        Glass(0xffffff, 0x002cc5, 0x7aedff, 0x08238a, 0xff6440),
        Glass(0xff95a7, 0xb41443, 0xff93c1, 0x009d9f, 0xffef91)
    ]
    static func color(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
        CGColor(red: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: a)
    }
    static func paint(_ draw: (CGContext) -> Void) -> CGImage {
        let g = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8,
                          bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.translateBy(x: 48, y: 48)
        g.scaleBy(x: 48, y: -48)
        draw(g)
        return g.makeImage()!
    }
    // Keep strong ruby and blue hues while limiting the luminance of
    // the yellow, white and turquoise rods under a tile.
    static func submerged(_ ink: Int) -> CGColor {
        let red = Double(ink >> 16)/255
        let green = Double((ink >> 8) & 255)/255
        let blue = Double(ink & 255)/255
        let scale = min(1,0.585 / sqrt(0.21*red*red + 0.72*green*green + 0.07*blue*blue))
        return CGColor(red:red*scale,green:green*scale,blue:min(1,blue*scale*1.12),alpha:1)
    }
    static let variety = colors.count * 3
    static let faces = (0..<(variety * 2)).map { n in
        paint { g in
            let glass = colors[n % colors.count]
            let form = n / colors.count % 3
            func pigment(_ ink: Int) -> CGColor {
                n < variety ? color(ink) : submerged(ink)
            }
            func disc(_ radius: CGFloat, _ ink: Int) {
                g.setFillColor(pigment(ink))
                g.fillEllipse(in: CGRect(x: -radius, y: -radius, width: 2*radius, height: 2*radius))
            }
            disc(1, 0x010a45)
            disc(0.967, glass.edge)
            disc(0.89, glass.body)
            if form == 0 {
                disc(0.72, glass.petal)
                disc(0.49, glass.eye)
                disc(0.275, glass.core)
            } else {
                let count = form == 1 ? 7 : 9
                let half: CGFloat = .pi / CGFloat(count)
                // A scalloped sleeve of coloured rods with a contrasting heart.
                for i in 0..<count {
                    g.saveGState()
                    g.rotate(by: 2 * half * CGFloat(i))
                    let h: CGFloat = 0.805 + 0.035 * sin(CGFloat(i) * 3.6)
                    let w: CGFloat = form == 1 ? 0.285 : 0.202
                    let tip: CGFloat = form == 1 ? h : h - 0.24
                    g.move(to: CGPoint(x: 0, y: -0.13))
                    g.addCurve(to: CGPoint(x: 0, y: -h),
                               control1: CGPoint(x: -w * 0.83, y: -0.30),
                               control2: CGPoint(x: -w, y: -tip))
                    g.addCurve(to: CGPoint(x: 0, y: -0.13),
                               control1: CGPoint(x: w, y: -tip),
                               control2: CGPoint(x: w * 0.86, y: -0.32))
                    g.setFillColor(pigment(glass.petal))
                    g.fillPath()
                    g.restoreGState()
                }
                disc(0.345, glass.petal)
                disc(0.29, glass.eye)
                disc(0.163, glass.core)
            }
        }
    }
    static let lens = paint { g in
        g.addEllipse(in: CGRect(x:-1, y:-1, width:2, height:2))
        g.clip()
        let shade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [color(0xffffff,0.04),color(0x171459,0.02),color(0x050334,0.37),
                     color(0xffffff,0.26),color(0x060621,0.6)] as CFArray,
            locations: [0,0.55,0.83,0.94,1])!
        g.drawRadialGradient(shade, startCenter: .zero, startRadius: 0,
                             endCenter: .zero, endRadius: 1, options: [])
        g.setLineCap(.round)
        func shine(_ a: CGFloat, _ b: CGFloat, _ r: CGFloat, _ width: CGFloat, _ strength: CGFloat) {
            g.setStrokeColor(color(0xffffff, strength))
            g.setLineWidth(width)
            g.addArc(center: .zero, radius: r, startAngle: a, endAngle: b, clockwise: false)
            g.strokePath()
        }
        shine(3.78, 4.94, 0.77, 0.19, 0.29)
        shine(3.92, 4.48, 0.82, 0.103, 0.98)
        shine(5.05, 5.22, 0.77, 0.115, 0.81)
        shine(0.59, 1.43, 0.88, 0.085, 0.88)
    }
}
