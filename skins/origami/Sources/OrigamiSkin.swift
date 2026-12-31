import DockMagicKit
import SwiftUI

struct OrigamiSkin: DockSkin {
    let id = "origami"
    let name = "Origami"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .white.opacity(0.06),
                   text: .white, secondaryText: .white.opacity(0.93), separator: .white.opacity(0.5))
    }
    func background(_ c: SkinContext) -> some View { OrigamiSkinBackground(c: c) }
}

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

private func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
    Path { p in
        for (i, point) in points.enumerated() {
            let v = CGPoint(x: point.0, y: point.1)
            if i == 0 { p.move(to: v) } else { p.addLine(to: v) }
        }
        p.closeSubpath()
    }
}

private struct OrigamiSkinBackground: View {
    let c: SkinContext
    private let papers = [(0x126260,0x79E2C3), (0x923849,0xFF9880), (0x344F91,0x89C9F7),
                          (0x89501F,0xFFD078), (0x624180,0xDAAEFF), (0x216044,0xBADC80)]

    private func paper(_ r: CGRect, _ i: Int, _ hover: Bool, _ down: Bool, small: Bool = false) -> some View {
        let pair = papers[i % papers.count]
        return Sheet(face: ink(pair.0), accent: ink(pair.1), small: small, hover: hover, down: down)
            .frame(width: r.width, height: r.height)
            .position(x: r.midX, y: r.midY)
            .zIndex(hover ? 2 : 1)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let side = c.edge != .bottom
                let w = side ? size.height : size.width
                let h = side ? size.width : size.height
                if side {
                    g.translateBy(x: h, y: 0)
                    g.rotate(by: .degrees(90))
                }
                let cut = min(h * 0.14, w * 0.1)
                g.clip(to: polygon([(0,cut),(cut,0),(w-cut,0),(w,cut),(w,h-cut),(w-cut,h),(cut,h),(0,h-cut)]))
                g.fill(Path(CGRect(x: 0,y: 0,width: w,height: h)), with: .color(ink(0x242338)))
                for x in stride(from: CGFloat(0), to: w, by: max(1,h * 1.45)) {
                    g.fill(polygon([(x,0),(x+h*1.45,0),(x+h*0.5,h)]), with: .color(ink(0x383651)))
                    g.fill(polygon([(x,0),(x+h*0.5,h),(x-h*0.45,h)]), with: .color(ink(0x2C3049)))
                }
                g.fill(polygon([(0,0),(h,0),(0,h)]), with: .color(ink(0xE27561)))
                g.fill(polygon([(w,h),(w-h,h),(w,0)]), with: .color(ink(0x4BABA1)))
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                paper(c.tiles[i], i, c.hoveredIndex == i, c.pressedIndex == i)
            }
            if let r = c.addButton { paper(r, 2, c.hoveredControl == .add, c.pressedControl == .add, small: true) }
            if let r = c.settingsButton { paper(r, 4, c.hoveredControl == .settings, c.pressedControl == .settings, small: true) }
            if let r = c.pinButton { paper(r, 3, c.hoveredControl == .pin, c.pressedControl == .pin, small: true) }
        }.frame(width: c.size.width, height: c.size.height)
    }
}

private struct Sheet: View {
    let face: Color
    let accent: Color
    let small: Bool
    let hover: Bool
    let down: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let raised = hover && !down
        let unit: CGFloat = small ? 0.48 : 1
        return ZStack {
            Canvas { g, size in
                let w = size.width, h = size.height
                g.fill(polygon([(0,3*unit),(w,0),(w-2*unit,h-2*unit),(unit,h)]), with: .color(accent))
                g.fill(polygon([(3*unit,0),(w-2*unit,2*unit),(w,h-unit),(2*unit,h-6*unit)]), with: .color(ink(0xFFE8BE)))
            }
            Canvas { g, size in
                let w = size.width, h = size.height
                let f = min(w,h) * (small ? 0.21 : 0.25)
                let path = polygon([(0,0),(w-f,0),(w,f),(w,h),(0,h)])
                g.clip(to: path)
                g.fill(path, with: .color(face))
                g.fill(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.055),.clear,.black.opacity(0.24)]), startPoint: .zero, endPoint: CGPoint(x:w*0.45,y:h)))
                g.fill(polygon([(0,0),(w*0.34,h),(0,h)]), with: .color(.black.opacity(0.11)))
                g.fill(polygon([(0,h),(w,h*0.68),(w,h)]), with: .color(.white.opacity(0.055)))
                g.fill(polygon([(w-f,0),(w-f*1.18,f*1.45),(w,f)]), with: .color(.black.opacity(0.32)))
                g.fill(polygon([(w-f,0),(w-f,f),(w,f)]), with: .color(accent))
                g.fill(polygon([(w-f,0),(w-f,f),(w-f*0.5,f*0.5)]), with: .color(.white.opacity(0.38)))
                g.stroke(path, with: .color(.white.opacity(raised ? 0.8 : 0.34)), lineWidth: raised ? 2 : 1)
            }
            .padding(.horizontal, 2.5*unit)
            .padding(.bottom, 5*unit)
            .shadow(color: .black.opacity(raised ? 0.72 : 0.5), radius: (raised ? 3 : 1)*unit, x: unit,y: (raised ? 5 : 1)*unit)
            .scaleEffect(raised ? 1.035 : 1)
            .offset(y: (raised ? -3 : down ? 2 : 0)*unit)
            .animation(reduce ? nil : .easeOut(duration: down ? 0.08 : 0.18), value: down ? 2 : hover ? 1 : 0)
        }.padding(unit)
    }
}
