import DockMagicKit
import SwiftUI

struct BurlSlabSkin: DockSkin {
    let id = "burl-slab"
    let name = "Burl Slab"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 1, green: 0.943, blue: 0.806),
                   secondaryText: Color(red: 0.96, green: 0.85, blue: 0.68),
                   separator: Color(red: 0.19, green: 0.069, blue: 0.013))
    }
    func background(_ c: SkinContext) -> some View { Slab(c: c) }
}

extension Color {
    init(wood value: Int) {
        self.init(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255,
                  blue: Double(value & 255) / 255)
    }
}

struct Slab: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }

    var body: some View {
        let maple = DMResources.image("Maple.png")
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                var board = g
                if side {
                    board.translateBy(x: size.width, y: 0)
                    board.rotate(by: .degrees(90))
                }
                let length = side ? size.height : size.width
                let breadth = side ? size.width : size.height
                timber(&board, length, breadth, maple)
                for (i,r) in c.tiles.enumerated() {
                    Pool(r, i, side).pour(&g)
                }
                if let r = c.addButton { button(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { button(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
                if let r = c.pinButton { button(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                let r = c.tiles[i]
                let bounds = r.insetBy(dx: -5, dy: -5)
                let local = r.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
                Infusion(c: c, pool: Pool(local, i, side), pressed: c.pressedIndex == i)
                    .frame(width: bounds.width, height: bounds.height)
                    .position(x: bounds.midX, y: bounds.midY)
                    .id(i)
            }
        }.frame(width: c.size.width, height: c.size.height)
    }

    func timber(_ g: inout GraphicsContext,_ l: CGFloat,_ b: CGFloat,_ wood: Image?) {
        // Curved end grain on the two sawn ends. The two long edges are part of the grain map.
        var path = Path()
        path.move(to: CGPoint(x: 9,y: 0))
        path.addLine(to: CGPoint(x: l-12,y: 0))
        path.addCurve(to: CGPoint(x: l-2,y: b*0.48), control1: CGPoint(x: l+5,y: 1),
                      control2: CGPoint(x: l-5,y: b*0.25))
        path.addCurve(to: CGPoint(x: l-9,y: b), control1: CGPoint(x: l,y: b*0.79),
                      control2: CGPoint(x: l,y: b-2))
        path.addLine(to: CGPoint(x: 12,y: b))
        path.addCurve(to: CGPoint(x: 1.4,y: b*0.39), control1: CGPoint(x: -5,y: b-1),
                      control2: CGPoint(x: 5,y: b*0.70))
        path.addCurve(to: CGPoint(x: 9,y: 0), control1: CGPoint(x: 0,y: b*0.18),
                      control2: CGPoint(x: 1,y: 3))
        path.closeSubpath()
        g.clip(to: path)
        if let wood {
            let span = max(l, 2400 * min(1.42,max(0.84,b/80)) * (side ? 1.12 : 1))
            let shift = min(span-l, c.edge == .right ? 909 : side ? 382 : 0)
            g.draw(wood, in: CGRect(x: -shift,y: 0,width: span,height: b))
        } else {
            g.fill(path, with: .color(Color(wood: 0xb86b31)))
        }
        for x in [CGFloat(0), l] {
            let dx: CGFloat = x == 0 ? 1 : -1
            let grad = Gradient(colors: [0x230d04,0x55210b,0x280d02,0xf4a745].map { Color(wood: $0) } + [.clear])
            g.stroke(path, with: .linearGradient(grad,startPoint: CGPoint(x:x,y:0),
                     endPoint: CGPoint(x:x+dx*12,y:0)),lineWidth: 6)
        }
    }

    func button(_ g: inout GraphicsContext,_ r: CGRect,_ hover: Bool,_ pressed: Bool) {
        let seat = Path(roundedRect: r.insetBy(dx: -0.4,dy: -0.4), cornerRadius: min(r.width,r.height)*0.43)
        g.stroke(seat,with:.color(Color(wood:0xffcc7c)),lineWidth: 2.7)
        g.stroke(seat,with:.color(Color(wood:0x411708)),lineWidth: 1.7)
        g.fill(seat, with: wash(r, pressed ? [0x020e13,0x12565a] : hover ? [0x116468,0x03262a] : [0x100808,0x3c1c12]))
        g.stroke(seat.trimmedPath(from:0.06,to:0.30),with:.color(.white.opacity(0.46)),lineWidth:0.8)
    }
}

func wash(_ r: CGRect,_ colors: [Int]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map { Color(wood: $0) }),
        startPoint: CGPoint(x:r.midX,y:r.minY),endPoint: CGPoint(x:r.midX,y:r.maxY))
}
