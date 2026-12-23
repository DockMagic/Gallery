import SwiftUI

struct Pigment {
    let r, g, b: Double
    init(_ hex: Int) {
        r = Double(hex >> 16) / 255
        g = Double((hex >> 8) & 255) / 255
        b = Double(hex & 255) / 255
    }
    private init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }
    func mixed(_ other: Self, _ t: Double) -> Self {
        Self(r + (other.r-r)*t, g + (other.g-g)*t, b + (other.b-b)*t)
    }
    var color: Color { Color(red: r, green: g, blue: b) }
}

struct Floret {
    let point: CGPoint
    let radius: CGFloat
    let angle: Double
    let variation: Double
    let shade: Double
    let delay: Double
    var bed = false

    // The two colour fronts take 12 tenths to reach the ends. Each flower
    // spends four more tenths turning lilac, then rose.
    func bloom(_ wave: Double) -> Double {
        min(1, max(0, (wave * 1.6 - delay * 1.2) / 0.4))
    }

    static let sepal: Path = {
        var p = Path()
        p.move(to: .zero)
        p.addCurve(to: CGPoint(x: 0.73, y: -0.408),
                   control1: CGPoint(x: 0.22, y: -0.075), control2: CGPoint(x: 0.39, y: -0.52))
        p.addQuadCurve(to: CGPoint(x: 1, y: -0.08), control: CGPoint(x: 0.98, y: -0.32))
        p.addCurve(to: CGPoint(x: 0.55, y: 0.393),
                   control1: CGPoint(x: 0.91, y: 0.16), control2: CGPoint(x: 0.95, y: 0.416))
        p.addCurve(to: .zero, control1: CGPoint(x: 0.28, y: 0.39), control2: CGPoint(x: 0.23, y: 0.075))
        p.closeSubpath()
        return p
    }()

    func petalTransform(_ i: Int, cup: Double) -> CGAffineTransform {
        let a = angle + Double(i) * .pi/2 + 0.08 * sin(variation*48 + Double(i)*5)
        let length = (0.96 + 0.04*cos(a*3+variation*8)) * (1 - 0.25*cup)
        let width = (0.97 + 0.03*sin(a*2+shade*12)) * (1 - 0.36*cup)
        return CGAffineTransform(rotationAngle: a + cup*0.32).scaledBy(x: length, y: width)
    }

    func draw(in context: GraphicsContext, wave: Double = 0, cup: Double = 0) {
        let fraction = bloom(wave)
        let blue = bed ? Pigment(0x70afe5).mixed(Pigment(0xaf8ede), variation)
                       : Pigment(0x459af9).mixed(Pigment(0x896ceb), variation)
        let lilac = Pigment(0xbe7aed)
        let rose = Pigment(0xff5494).mixed(Pigment(0xdf206b), variation)
        let base = fraction < 0.5 ? blue.mixed(lilac, fraction*2) : lilac.mixed(rose, fraction*2-1)
        let dark = Pigment(0x252375).mixed(Pigment(0x921452), fraction)
        let hue = base.mixed(dark, cup*0.24)
        let light = Pigment(0xfffdff)
        var local = context
        local.translateBy(x: point.x, y: point.y)
        local.scaleBy(x: radius, y: radius)
        let root = hue.mixed(dark, 0.76).color
        let shadow = dark.color.opacity(bed ? 0.42 : 0.66)
        let tip = light.color.opacity(0.55)
        if !bed {
            let well = Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2))
            local.fill(well, with: .radialGradient(Gradient(colors: [
                root, hue.color.opacity(0.31), hue.color.opacity(0)
            ]), center: .zero, startRadius: 0.24, endRadius: 1))
        }
        for i in 0..<4 {
            let transform = petalTransform(i, cup: cup)
            let petal = Self.sepal.applying(transform)
            let sun = (1 - sin(atan2(transform.b,transform.a)+0.55))*0.5
            let mid = hue.mixed(light, shade*0.24+sun*0.2)
            let rim = mid.mixed(light, 0.24+sun*0.36)
            let end = CGPoint(x: 0.95, y: -0.16).applying(transform)
            local.fill(petal.offsetBy(dx: 0.024, dy: 0.081), with: .color(shadow))
            local.fill(petal, with: .linearGradient(Gradient(colors: [root, mid.color, rim.color]),
                                                   startPoint: .zero, endPoint: end))
            if !bed {
                local.stroke(petal, with: .linearGradient(Gradient(colors: [.clear, tip]),
                                                           startPoint: .zero, endPoint: end), lineWidth: 0.033)
            }
        }
        local.fill(Path(ellipseIn: CGRect(x: -0.19, y: -0.17, width: 0.38, height: 0.38)), with: .color(root))
        local.fill(Path(ellipseIn: CGRect(x: -0.13, y: -0.15, width: 0.26, height: 0.26)),
                   with: .color(Color(red: 1, green: 0.95, blue: 0.73)))
    }
}
