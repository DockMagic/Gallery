import SwiftUI
import DockMagicKit

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    static let ivory = Color(0xFFF1D6)
    static let gold = Color(0xF3C47A)
    static let parchment = Color(0xCFBDA8)
    static let walnut = Color(0x251B18)
}

private let brass = [0x73421A,0xD69239,0xFFF3B5,0xDB9635,0x99541A,0xFBD77F]
private let cedar = [0x572413,0xC0612E,0xED9957,0xB34F22,0x893218,0x682512,0xAE4922,0xE1833D,0x471B11]

private struct Painter {
    var ctx: GraphicsContext

    init(_ context: GraphicsContext, size: CGSize) {
        ctx = context
        ctx.scaleBy(x: size.width / 160, y: size.height / 196)
    }
    func poly(_ points: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        for (i, pt) in points.enumerated() {
            let point = CGPoint(x: pt.0, y: pt.1)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 1) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
    }
    func line(_ x: CGFloat, _ y: CGFloat, _ end: CGFloat, _ bottom: CGFloat, _ color: Int, _ w: CGFloat) {
        var path = Path()
        path.move(to: CGPoint(x: x,y: y))
        path.addLine(to: CGPoint(x: end,y: bottom))
        ctx.stroke(path, with: .color(Color(color)), lineWidth: w)
    }
    func paint(_ path: Path, _ colors: [Int], vertical: Bool = false, rim: Int? = nil, width: CGFloat = 1) {
        let b = path.boundingRect
        let end = vertical ? CGPoint(x: b.minX, y: b.maxY) : CGPoint(x: b.maxX, y: b.minY)
        ctx.fill(path, with: .linearGradient(Gradient(colors: colors.map { Color($0) }), startPoint: b.origin, endPoint: end))
        if let rim { ctx.stroke(path, with: .color(Color(rim)), lineWidth: width) }
    }
    func grain(_ clip: Path) {
        var copy = ctx
        copy.clip(to: clip)
        for index in 0..<86 {
            let i = CGFloat(index)
            let x = i * 1.76 + 5
            let bend = 3 * sin(i * 8)
            var p = Path()
            p.move(to: CGPoint(x: x, y: 8))
            p.addCurve(to: CGPoint(x: x + bend, y: 182),
                       control1: CGPoint(x: x + bend * 7, y: 68),
                       control2: CGPoint(x: x - bend * 4, y: 153))
            copy.stroke(p, with: .color((index % 3 == 0 ? Color.black : .ivory).opacity(0.13)), lineWidth: index % 5 == 0 ? 1.35 : 0.6)
        }
    }
    func casework(detailed: Bool) {
        for x: CGFloat in [17,119] {
            paint(box(x,181,24,11,4), [0x351B11,0x965433,0x341C12])
            paint(box(x,184,24,3), brass)
        }
        let shell = poly([(56,15),(104,15),(147,174),(13,174)])
        paint(shell, cedar, rim: 0x431D11, width: 3)
        if detailed { grain(shell) }
        ctx.stroke(shell, with: .color(Color(0xF5BF72)), lineWidth: 1.4)
        let inner = poly([(63,23),(97,23),(124,138),(36,138)])
        paint(inner, [0x1F100C,0x562718,0x32150F,0x1B0F0A], rim: 0xF4B56D, width: 2)
        line(51,44,19,169,0xF7AB65,1.6)
        line(109,44,141,169,0x692513,2)
        paint(box(54,12,52,7,2), [0xFFB662,0xAE4D25,0x561D12], vertical: true)
        paint(box(56,18,48,2), brass)
        let scale = poly([(69,27),(91,27),(104,125),(56,125)])
        paint(scale, [0xB78D5A,0xFFF5D2,0xFFE6B2,0xD4AD6D], rim: 0x6F3D15)
        let count = detailed ? 24 : 10
        for i in 0...count {
            let fraction = CGFloat(i) / CGFloat(count)
            let y = 31 + 90 * fraction
            let x = 69 - fraction * 12
            let length: CGFloat = i.isMultiple(of: 2) ? 8 : 4
            let width: CGFloat = detailed ? 1.3 : 2.6
            line(x,y,x+length,y,0x4B2A19,width)
            line(160-x,y,160-x-length,y,0x4B2A19,width)
        }
        let cover = poly([(29,125),(131,125),(145,175),(15,175)])
        paint(cover, cedar, rim: 0x592114, width: 2)
        if detailed { grain(cover) }
        paint(box(28,125,104,3), brass)
        paint(box(25,131,110,5), [0x4B1F14,0x983F1E,0xF3A858], vertical: true)
        let border = poly([(33,140),(127,140),(135,169),(25,169)])
        ctx.stroke(border, with: .color(Color(0xFFBF70)), lineWidth: 1.2)
        // Marquetry and a brass escutcheon.
        for side: CGFloat in [-1,1] {
            paint(poly([(80+side*13,154),(80+side*23,152),(80+side*45,154),(80+side*23,156)]), brass, vertical: true)
        }
        paint(poly([(80,142),(94,154),(80,166),(66,154)]), brass, rim: 0x622610)
        paint(poly([(80,146),(89,154),(80,162),(71,154)]), [0x5D230F,0x2E1711])
        paint(box(77,151,6,6,3), brass)
        paint(box(11,172,138,8,2), [0xF7A962,0xA24922,0x3D150B], vertical: true)
        paint(box(7,179,146,7,2), [0xFDCA7B,0x8A421C,0x4A2114], vertical: true)
    }
    mutating func arm(_ angle: Double, level: Double) {
        ctx.translateBy(x: 80, y: 127)
        ctx.rotate(by: .degrees(angle * 25))
        ctx.fill(box(-3,-125,7,131), with: .color(.black.opacity(0.45)))
        paint(box(-2.5,-125,5,129,2), [0x281C15,0xFFEB9B,0x9D611D,0x41220F], rim: 0x311808)
        let y = -91 + level * 60
        let weight = poly([(-13,y), (13,y), (17,y+19),(-17,y+19)])
        ctx.fill(box(-16,y+4,34,19,3), with: .color(.black.opacity(0.48)))
        paint(weight, brass, rim: 0x4E2A0E, width: 1.8)
        paint(box(-14,y,28,3), [0xFFF9C8,0xCB8227], vertical: true)
        paint(box(-17,y+15,34,4), [0x8D4F11,0xFFE696,0xAE681C], vertical: true)
        paint(box(-9,-9,18,18,9), brass, rim: 0x45200A, width: 1.5)
        paint(box(-5,-5,10,10,5), [0xFFDC84,0xAA5515], vertical: true)
        line(-3,0,3,0,0x733411,1.5)
    }
}

struct Pendulum: View, Animatable {
    var level: Double
    let swing: Double
    var animatableData: Double {
        get { level }
        set { level = newValue }
    }
    var body: some View {
        Canvas { context, size in
            var painter = Painter(context, size: size)
            painter.arm(swing, level: level)
        }
    }
}

struct Instrument: View {
    let tempo: Int
    var playing = false
    var tile: TileContext?
    var popup: PopupContext?
    var previewSwing: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce

    private func arm(_ swing: Double) -> some View {
        let level = log(Double(max(20, min(300, tempo))) / 20) / log(15.0)
        return Pendulum(level: level, swing: swing)
            .animation(reduce ? nil : .easeInOut(duration: 0.24), value: level)
    }

    var body: some View {
        ZStack {
            Canvas { context, size in
                Painter(context, size: size).casework(detailed: size.height > 92)
            }
            if playing && !reduce, let tile {
                DMAnimation(tile, fps: 30) { _ in arm(Studio.shared.swing()) }
            } else if playing && !reduce, let popup {
                DMAnimation(popup, fps: 30) { _ in arm(Studio.shared.swing()) }
            } else {
                arm(previewSwing)
            }
        }
        .aspectRatio(160.0/196.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
