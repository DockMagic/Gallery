import SwiftUI

extension Color {
    init(wood hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255)
    }
    static let cream = Color(wood: 0xffedcc)
    static let gold = Color(wood: 0xebc077)
    static let ink = Color(wood: 0x321a10)
    static let recess = Color(wood: 0x1b0e09)
}

func wash(_ colors: Int..., across: Bool = false) -> LinearGradient {
    LinearGradient(colors: colors.map { Color(wood: $0) },
                   startPoint: across ? .leading : .top, endPoint: across ? .trailing : .bottom)
}

let brass = wash(0xffdf92, 0xc1873d, 0x996328, 0xe9b968, 0x85501c)
let tagPaper = wash(0xdec08a, 0xffedc5, 0xf5dca6)

struct Walnut: View {
    var seed = 0
    var dark = false
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var rng = UInt32(truncatingIfNeeded: seed) &+ 237
            func noise() -> CGFloat {
                rng = rng &* 1664525 &+ 1013904223
                return CGFloat(rng >> 8) / 16777216
            }
            let rect = Path(CGRect(origin: .zero, size: size))
            let shade = dark ? [0x46271a,0x311b12,0x29160f,0x392014] :
                [0x8d4b27,0x6f361c,0x7c4224,0x522512]
            ctx.fill(rect, with: .linearGradient(Gradient(colors: shade.map { Color(wood: $0) }),
                                                 startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            let knot = w * (0.1 + 0.8 * noise()), level = h * noise()
            for i in 0..<min(360, Int(h * 1.8 + 6)) {
                let y = h * CGFloat(i) / min(360, h * 1.8 + 6) + noise()
                let offset = (noise() - 0.5) * min(6, h * 0.15)
                var line = Path()
                let count = max(10, Int(w / 8))
                for j in 0...count {
                    let x = w * CGFloat(j) / CGFloat(count)
                    let dx = (x - knot) / max(1, w * 0.22)
                    let dy = (y - level) / max(1, h * 0.15)
                    let bend = dy * exp(-dx * dx - dy * dy) * min(h * 0.18, 15)
                    let p = CGPoint(x: x, y: y + bend + offset * sin(x * 0.031) + noise() * 0.55)
                    if j == 0 { line.move(to: p) } else { line.addLine(to: p) }
                }
                let tint: Color = noise() < 0.52 ? .black : Color(wood: 0xffb76a)
                ctx.stroke(line, with: .color(tint.opacity(noise() * (dark ? 0.045 : 0.16))), lineWidth: 0.25 + noise() * 1.2)
            }
            ctx.fill(rect, with: .linearGradient(Gradient(colors: [.black.opacity(0.22), .clear, .clear, .black.opacity(0.24)]),
                                                 startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
        }
    }
}

struct DrawerFront: View {
    var seed = 0
    var selected = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        Walnut(seed: seed)
            .clipShape(shape)
            .overlay(shape.strokeBorder(wash(0xce864a, 0x7f4225, 0x2d1208), lineWidth: 2))
            .overlay(shape.strokeBorder(selected ? Color.gold : Color.black.opacity(0.65), lineWidth: selected ? 1.6 : 0.6))
            .overlay(shape.inset(by: 4).strokeBorder(Color.black.opacity(0.26), lineWidth: 0.8))
    }
}

struct Screw: View {
    var body: some View {
        Circle().fill(wash(0xfae2a0, 0xb27b33, 0x794010))
            .overlay(Circle().strokeBorder(.black.opacity(0.62), lineWidth: 0.7))
            .overlay(Rectangle().fill(Color.ink).frame(height: 0.85).padding(.horizontal, 1).rotationEffect(.degrees(-35)))
    }
}

struct Tag: View {
    let title: String
    var size: CGFloat = 21
    var small = false
    var body: some View {
        let rim: CGFloat = small ? 1.6 : 4.5
        HStack(spacing: small ? 0 : 4) {
            if !small { Screw().frame(width: 6, height: 6) }
            Inscription(title: title, size: size)
                .foregroundStyle(Color.ink)
                .padding(.horizontal, small ? (size > 20 ? 5 : 2) : 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(tagPaper)
                .overlay(Rectangle().strokeBorder(Color.ink.opacity(0.85), lineWidth: small ? 0.5 : 1.1))
            if !small { Screw().frame(width: 6, height: 6) }
        }
        .padding(rim)
        .background(brass, in: RoundedRectangle(cornerRadius: small ? 2 : 4))
        .overlay(RoundedRectangle(cornerRadius: small ? 2 : 4).strokeBorder(Color.ink, lineWidth: 0.7))
        .compositingGroup()
        .shadow(color: .black.opacity(0.75), radius: small ? 0.6 : 1.5, y: small ? 1 : 2)
    }
}

struct Pull: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Capsule().fill(brass).frame(height: h * 0.62)
                    .overlay(Capsule().strokeBorder(Color.ink, lineWidth: 0.8))
                if w > 28 {
                    ForEach([-1,1], id: \.self) { side in
                        Screw().frame(width: h * 0.31, height: h * 0.31)
                            .offset(x: CGFloat(side) * w * 0.394)
                    }
                }
                Path { p in
                    p.move(to: CGPoint(x: w*0.18, y: h*0.76))
                    p.addCurve(to: CGPoint(x: w*0.82, y: h*0.76),
                               control1: CGPoint(x: w*0.20, y: -h*0.24),
                               control2: CGPoint(x: w*0.80, y: -h*0.24))
                    p.addQuadCurve(to: CGPoint(x: w*0.18, y: h*0.76),
                                   control: CGPoint(x: w*0.5, y: h*1.15))
                }
                .fill(wash(0xffdf87,0xa16d2c,0x724116,0xedbd65,0x784011))
                .shadow(color: .black.opacity(0.8), radius: 0.8, y: 1)
                Ellipse().fill(Color.recess).frame(width: w*0.55, height: h*0.20).offset(y: h*0.34)
            }
        }.shadow(color: .black.opacity(0.65), radius: 1, y: 1.5)
    }
}

struct Sprig: View {
    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / 32, y: s.height / 32)
            var stem = Path()
            stem.move(to: CGPoint(x: 3, y: 30))
            stem.addQuadCurve(to: CGPoint(x: 24, y: 7), control: CGPoint(x: 17, y: 20))
            ctx.stroke(stem, with: .color(Color.gold), lineWidth: 1.2)
            for (x,y,a) in [(10,24,-100),(11,23,11),(16,18,-87),(17,17,-5),(21,11,-73),(22,10,-12),(23,8,-42)] {
                var leaf = ctx
                leaf.translateBy(x: CGFloat(x), y: CGFloat(y))
                leaf.rotate(by: .degrees(Double(a)))
                var path = Path()
                path.move(to: .zero)
                path.addQuadCurve(to: CGPoint(x: 10, y: 0), control: CGPoint(x: 3, y: -4.5))
                path.addQuadCurve(to: .zero, control: CGPoint(x: 5, y: 4.5))
                leaf.fill(path, with: .color(Color.gold))
            }
        }
    }
}
