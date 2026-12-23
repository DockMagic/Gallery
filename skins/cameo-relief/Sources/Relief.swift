import SwiftUI

// All relief is drawn in local coordinates with x along the bar and y into it.
enum Clay {
    static let white = Color(red: 1, green: 0.998, blue: 0.971)
    static let slip = Color(red: 0.93, green: 0.95, blue: 0.96)
    static let grey = Color(red: 0.62, green: 0.73, blue: 0.83)
    static let shade = Color(red: 0.16, green: 0.26, blue: 0.39)
    static let shadow = Color(red: 0.09, green: 0.19, blue: 0.31)
    static let rim = Color(red: 0.57, green: 0.70, blue: 0.80)
    static let body = Color(red: 0.386, green: 0.53, blue: 0.677)
    static let blue = Color(red: 0.23, green: 0.36, blue: 0.506)
    static let deep = Color(red: 0.192, green: 0.315, blue: 0.456)
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

extension GraphicsContext {
    func wash(_ shape: Path, _ colors: [Color], _ a: CGPoint, _ b: CGPoint) {
        fill(shape, with: .linearGradient(Gradient(colors: colors), startPoint: a, endPoint: b))
    }

    func line(_ path: Path, _ color: Color, _ width: CGFloat) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func raised(_ p: Path, _ lift: CGFloat) {
        fill(p.offsetBy(dx: 0.62 * lift, dy: 1.42 * lift), with: .color(Clay.shadow.opacity(0.64)))
        fill(p.offsetBy(dx: 0.24 * lift, dy: 0.65 * lift), with: .color(Clay.shade.opacity(0.82)))
    }

    // Low oval bosses, joined by a rolled fillet. Broad daylight across a satin surface.
    func bead(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, lift: CGFloat = 0.85) {
        let p = Path(ellipseIn: CGRect(x: x-w/2, y: y-h/2, width: w, height: h))
        raised(p, lift)
        wash(p, [Clay.white, Clay.slip, Clay.grey], pt(x-0.4,y-h*0.28), pt(x+0.4,y+h*0.49))
    }
}

// The main blade, incised fold and two banks of lobes have a common root at (0,0).
enum Acanthus {
    static let outline = Path { p in
        p.move(to: .zero)
        p.addCurve(to: pt(2.9,-2.15), control1: pt(1.35,-0.48), control2: pt(0.84,-2.14))
        p.addQuadCurve(to: pt(2.46,-1.12), control: pt(2.44,-1.55))
        p.addCurve(to: pt(6.7,-3.05), control1: pt(3.86,-3.35), control2: pt(5.55,-2.64))
        p.addQuadCurve(to: pt(5.76,-1.75), control: pt(6.46,-2.22))
        p.addCurve(to: pt(11,-2.45), control1: pt(7.85,-2.91), control2: pt(9.27,-1.58))
        p.addCurve(to: pt(7.0,0.9), control1: pt(10.0,-0.77), control2: pt(9.28,0.16))
        p.addQuadCurve(to: pt(8.25,1.15), control: pt(7.45,1.21))
        p.addCurve(to: pt(3.98,1.65), control1: pt(7.4,2.12), control2: pt(5.54,2.43))
        p.addQuadCurve(to: pt(4.77,2.62), control: pt(4.14,2.18))
        p.addCurve(to: .zero, control1: pt(2.38,2.72), control2: pt(1.98,0.68))
    }
    static let fold = Path { p in
        p.move(to: .zero)
        p.addCurve(to: pt(10.45,-2.1), control1: pt(3.45,1.95), control2: pt(4.75,-1.14))
        p.addCurve(to: .zero, control1: pt(5.75,-1.93), control2: pt(2.94,-0.53))
    }
    static let veins = Path { p in
        p.move(to:pt(2.6,0.26))
        p.addQuadCurve(to:pt(5.25,-2.4),control:pt(3.7,-1.95))
        p.addQuadCurve(to:pt(3.28,0.13),control:pt(4.14,-1.67))
        p.move(to:pt(4.0,0.14))
        p.addQuadCurve(to:pt(7.25,1.48),control:pt(5.1,1.54))
        p.addQuadCurve(to:pt(4.6,-0.20),control:pt(5.62,1.18))
    }
    static let lip = Path { p in
        p.move(to: pt(1,0.54))
        p.addCurve(to: pt(8.6,-1.22), control1: pt(3.1,2.1), control2: pt(5.13,-0.95))
        p.addCurve(to: pt(1,0.54), control1: pt(5.13,-1), control2: pt(3.1,0.86))
    }
    // Keep the complete blade within its strip, even while its tip is swinging.
    static func fitted(_ original: CGAffineTransform, _ band: ClosedRange<CGFloat>) -> CGAffineTransform {
        let bounds = outline.applying(original).boundingRect
        let ratio = min(1,(band.upperBound-band.lowerBound) / max(0.01,bounds.height))
        let low = max(band.lowerBound,min(bounds.minY,band.upperBound-bounds.height*ratio))
        return original.concatenating(CGAffineTransform(a:1,b:0,c:0,d:ratio,tx:0,ty:low-bounds.minY*ratio))
    }

    static func pose(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat, _ breadth: CGFloat,
                     _ degrees: CGFloat, _ opening: CGFloat, _ press: CGFloat) -> CGAffineTransform {
        let bend = (degrees + 55 * (1-opening)) * .pi / 180
        let stretch = opening * (0.76 + 0.24 * opening) * (1 - 0.26 * press)
        return CGAffineTransform(translationX: x, y: y)
            .rotated(by: bend)
            .scaledBy(x: length * stretch / 11, y: breadth * opening * (1 - 0.5 * press) / 5.7)
    }
}

extension GraphicsContext {
    func leaf(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat, _ breadth: CGFloat, _ degrees: CGFloat,
              opening: CGFloat = 1, press: CGFloat = 0, lift: CGFloat = 1, band: ClosedRange<CGFloat>? = nil) {
        guard opening > 0 else { return }
        let pose = Acanthus.pose(x,y,length,breadth,degrees,opening,press)
        let t = band.map { Acanthus.fitted(pose,$0) } ?? pose
        relief(t,lift:lift * opening * (1 - 0.86 * press))
    }

    func relief(_ t: CGAffineTransform, lift: CGFloat) {
        let p = Acanthus.outline.applying(t)
        raised(p, lift)
        wash(p, [Clay.white, Clay.slip, Clay.grey], pt(5,-1.8).applying(t), pt(5,2.64).applying(t))
        fill(Acanthus.fold.applying(t), with: .color(Clay.shade.opacity(0.77)))
        fill(Acanthus.veins.applying(t), with: .color(Clay.shade.opacity(0.53)))
        fill(Acanthus.lip.applying(t), with: .color(Clay.white))
    }
}
