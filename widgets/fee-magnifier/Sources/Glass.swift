import SwiftUI

extension Color {
    init(hex n: Int) {
        self.init(red: Double(n >> 16 & 255)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
    static let ink = Color(hex: 0x083d3b)
    static let leather = Color(hex: 0x052e30)
    static let jade = Color(hex: 0x047566)
    static let mint = Color(hex: 0xb4e6cf)
    static let parchment = Color(hex: 0xfff6dc)
    static let brass = Color(hex: 0xffce74)
    static let rust = Color(hex: 0xa0381e)
}

struct Paper: View {
    var radius: CGFloat = 9
    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(LinearGradient(colors: [.parchment, Color(hex: 0xfffbed), Color(hex: 0xf4e6c6)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(.white.opacity(0.7)))
            .shadow(color: .black.opacity(0.3), radius: 2, y: 2)
    }
}

struct Seal {
    var line: String
    var caption: String
    var magnitude: Double?
    var color: Color
    var detail: Bool = true
    // Currency engraving, with a separate cost arc. Only the percentage drives the arc.
    func draw(_ g: inout GraphicsContext, at center: CGPoint, radius r: CGFloat) {
        var ctx = g
        ctx.translateBy(x: center.x, y: center.y)
        let ink = color
        let count = detail ? 30 : 16
        if r > 8 {
            var path = Path()
            let oval = Path(ellipseIn: CGRect(x: -r*1.19, y: -r*0.37, width: r*2.38, height: r*0.74))
            for i in 0..<count {
                path.addPath(oval, transform: CGAffineTransform(rotationAngle: CGFloat(i) * .pi / CGFloat(count)))
            }
            ctx.stroke(path, with: .color(ink.opacity(0.36)), lineWidth: max(0.4,r*0.012))
        }
        let circle = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2*r, height: 2*r))
        ctx.fill(circle, with: .color(.parchment))
        ctx.stroke(circle, with: .color(ink.opacity(0.6)), lineWidth: max(0.6, r*0.025))
        if let magnitude, magnitude != 0 {
            var arc = Path()
            arc.addArc(center: .zero, radius: r*0.92, startAngle: .degrees(-90),
                       endAngle: .degrees(-90 + 360 * (abs(magnitude)/(abs(magnitude)+5))), clockwise: false)
            ctx.stroke(arc, with: .color(ink), style: StrokeStyle(lineWidth: r*0.09, lineCap: .round))
        }
        let size = detail ? min(19, 106 / CGFloat(max(1,line.count))) : r*1.33
        ctx.draw(Text(line).font(.system(size: size, weight: .bold, design: .serif)).foregroundColor(ink),
                 at: CGPoint(x: 0, y: detail ? -7 : 0))
        if detail {
            ctx.draw(Text(caption).font(.system(size: 10.5, weight: .semibold)).foregroundColor(.ink), at: CGPoint(x: 0, y: 11))
        }
    }
}

enum Optics {
    static func paint(_ g: inout GraphicsContext, center: CGPoint, radius r: CGFloat, zoom: CGFloat,
                      under: (inout GraphicsContext) -> Void) {
        var glass = g
        glass.translateBy(x: center.x, y: center.y)
        let small = r < 20
        let edge = Color(hex: 0x4a270e)
        let gold = [Color(hex: 0x8b4e1b), .brass, .white, Color(hex: 0xe8a43c), Color(hex: 0x773b14), .brass, Color(hex: 0xfff0b8)]
        func disc(_ scale: CGFloat, y: CGFloat = 0) -> Path {
            let a = r*scale
            return Path(ellipseIn: CGRect(x: -a, y: -a+y*r, width: a*2, height: a*2))
        }
        func metal(_ k: CGFloat) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: gold), startPoint: CGPoint(x: -k*r, y: -k*r*0.72), endPoint: CGPoint(x: k*r, y: k*r*0.72))
        }
        var grip = glass
        grip.rotate(by: .degrees(42))
        func bar(_ a: CGFloat, _ b: CGFloat, _ width: CGFloat, _ corner: CGFloat, _ paints: [Color]) {
            let thick = width*r
            let p = Path(roundedRect: CGRect(x: a*r, y: -thick, width: r*(b-a), height: thick*2), cornerRadius: r*corner)
            grip.fill(p.offsetBy(dx: r*0.035, dy: r*0.045), with: .color(.black.opacity(0.24)))
            grip.fill(p, with: .linearGradient(Gradient(colors: paints), startPoint: CGPoint(x: 0,y: -thick), endPoint: CGPoint(x: 0,y: thick)))
            grip.stroke(p, with: .color(edge), lineWidth: max(0.6,r*0.018))
        }
        bar(0.86, 1.47, 0.129, 0.045, gold)
        let wood = [0x40170b,0x993513,0xf89b54,0xb94b1c,0x70220e,0x381407].map(Color.init(hex:))
        bar(1.22, 2.19, small ? 0.24 : 0.183, 0.155, wood)
        bar(1.10, 1.35, 0.19, 0.04, gold)
        if !small {
            bar(1.28, 1.34, 0.21, 0.03, gold)
            bar(2.02, 2.13, 0.177, 0.044, gold)
        }
        glass.fill(disc(1.035,y: 0.078), with: .color(.black.opacity(0.22)))
        glass.fill(disc(1.012,y: 0.044), with: .color(edge))
        glass.fill(disc(1), with: metal(0.81))
        glass.stroke(disc(1), with: .color(edge), lineWidth: max(0.6, r*0.018))
        let opening: CGFloat = small ? 0.76 : 0.847
        if !small {
            glass.stroke(disc(0.955), with: .color(.white.opacity(0.82)), lineWidth: r*0.018)
            glass.stroke(disc(0.91), with: metal(-0.73), lineWidth: r*0.054)
        }
        glass.fill(disc(opening + 0.04), with: .color(.leather))
        glass.fill(disc(opening), with: .color(.parchment))
        var lens = glass
        lens.clip(to: disc(opening))
        lens.scaleBy(x: zoom, y: zoom)
        lens.translateBy(x: -center.x, y: -center.y)
        under(&lens)
        glass.fill(disc(opening), with: .radialGradient(Gradient(colors: [.clear, .mint.opacity(0.13), .jade.opacity(0.38)]), center: .zero, startRadius: r*0.51, endRadius: r*opening))
        var shine = Path()
        shine.addArc(center: .zero, radius: r*opening*0.85, startAngle: .degrees(203), endAngle: .degrees(264), clockwise: false)
        glass.stroke(shine, with: .color(.white.opacity(0.88)), style: StrokeStyle(lineWidth: r*0.074, lineCap: .round))
    }
}

struct Inspection: View, Animatable {
    var focus: CGFloat
    var seals: [Seal]
    var animatableData: CGFloat {
        get { focus }
        set { focus = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let step = (size.width + 12) / 3
            func point(_ index: CGFloat) -> CGPoint { CGPoint(x: (index+0.5)*step - 6, y: 67) }
            func ink(_ ctx: inout GraphicsContext) {
                for (i, seal) in seals.enumerated() { seal.draw(&ctx, at: point(CGFloat(i)), radius: 38) }
            }
            ink(&g)
            Optics.paint(&g, center: point(focus), radius: 60, zoom: 1.25, under: ink)
        }
        .allowsHitTesting(false)
    }
}
