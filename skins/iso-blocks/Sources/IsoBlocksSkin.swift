import DockMagicKit
import SwiftUI

struct IsoBlocksSkin: DockSkin {
    let id = "iso-blocks"
    let name = "Iso Blocks"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.06), text: .white,
                   secondaryText: Color(white: 0.91), separator: Color(white: 0.68))
    }

    func background(_ c: SkinContext) -> some View {
        BlockField(c: c)
    }
}

struct BlockGrid {
    let columns, rows: Int
    let r, h: CGFloat
    init(_ size: CGSize) {
        r = min(12, max(6, min(size.width, size.height) / 6))
        h = r
        columns = Int(ceil(size.width / (2*r))) + 1
        rows = Int(ceil(size.height / (1.5*h))) + 2
    }

    func center(_ i: Int, _ j: Int) -> CGPoint {
        CGPoint(x: CGFloat(2*i + j%2)*r, y: CGFloat(j-1)*1.5*h + h/2)
    }

    static func wave(_ time: Double, _ position: Double) -> Double {
        let v = max(0, (cos(time * .pi / 14 - position * 0.017) - 0.93) / 0.07)
        return v * v
    }

    static func step(_ amount: Double, _ distance: Double) -> Double {
        let t = min(1, max(0, amount * 1.45 - 0.45 * distance))
        return t * t * (3 - 2 * t)
    }
}

private struct BlockField: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(red: 0.16, green: 0.13, blue: 0.28)
            let grid = BlockGrid(c.size)
            Wall(grid: grid, side: c.edge != .bottom, time: nil)
            DMAnimation(c, fps: 6) { t in
                Wall(grid: grid, side: c.edge != .bottom, time: t)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let f = c.tiles[i]
                let active = c.pressedIndex == i || c.hoveredIndex == i
                Platform(index: i, amount: active ? 1 : 0)
                    .frame(width: f.width, height: f.height)
                    .animation(reduce ? nil : .linear(duration: 0.34), value: active)
                    .offset(x: f.minX, y: f.minY)
            }
            ForEach(0..<3, id: \.self) { i in
                let active = i == 0 ? (c.hoveredControl == .pin || c.pressedControl == .pin) : i == 1 ? (c.hoveredControl == .add || c.pressedControl == .add) : (c.hoveredControl == .settings || c.pressedControl == .settings)
                if active, let f = [c.pinButton, c.addButton, c.settingsButton][i] {
                    Capsule().fill(.white.opacity(0.18)).frame(width: f.width, height: f.height)
                        .offset(x: f.minX, y: f.minY)
                }
            }
        }.clipped()
    }
}

struct Wall: View {
    let grid: BlockGrid
    let side: Bool
    let time: Double?

    // Each swatch runs from the lit diamond through the two shadow faces.
    static let ink = [
        [0x67396b, 0x402348, 0x291c39],
        [0x474d91, 0x303367, 0x211e48],
        [0x40516f, 0x303e5b, 0x202a43]
    ]
    static let shades = ink.map { row in row.map { n in
        Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }}

    var body: some View {
        Canvas { g, size in
            let r = grid.r, h = grid.h
            var faces = Array(repeating: Path(), count: 9)
            for j in 0..<grid.rows {
                for i in 0..<grid.columns {
                    let point = grid.center(i,j)
                    let x = point.x, y = point.y
                    var lift = 0.0
                    if let time {
                        guard (i + 2*j) % 3 == 0 else { continue }
                        lift = h * 0.46 * BlockGrid.wave(time, side ? y : x)
                        guard lift > 0.01 else { continue }
                    }
                    let a = CGPoint(x:x, y:y-h/2-lift)
                    let b = CGPoint(x:x+r, y:y-lift)
                    let c = CGPoint(x:x, y:y+h/2-lift)
                    let e = CGPoint(x:x-r, y:y-lift)
                    let l = CGPoint(x:x-r, y:y+h)
                    let m = CGPoint(x:x, y:y+1.5*h)
                    let n = CGPoint(x:x+r, y:y+h)
                    let k = ((i*7 + j*5 + (i*j + i*i + j*j)/3) % 3)*3
                    faces[k].addLines([a,b,c,e,a])
                    faces[k+1].addLines([e,c,m,l,e])
                    faces[k+2].addLines([c,b,n,m,c])
                }
            }
            for k in faces.indices where !faces[k].isEmpty {
                g.fill(faces[k], with: .color(Self.shades[k/3][k%3]))
            }
        }
    }
}

struct Platform: View, Animatable {
    let index: Int
    var amount: Double
    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            guard w >= 12, h >= 12 else { return }
            let count = max(2, Int((w / 17).rounded()))
            let inset = w < 80 && h > 42 ? 4.0 : 1.5
            let r = (w - 2*inset) / Double(2 * count)
            let depth = min(3.5, h * 0.085)
            var back = [CGPoint]()
            var front = [CGPoint]()
            // Adjoining tops share a single unbroken plane under the label.
            for i in 0...2*count {
                let x = inset + Double(i)*r
                let rise = depth * BlockGrid.step(amount, Double(i)/Double(2*count))
                let tooth = i % 2 == 0 ? depth : 0
                back.append(CGPoint(x:x, y:depth + tooth - rise))
                front.append(CGPoint(x:x, y:h - depth - tooth - rise))
            }
            for i in 0..<2*count {
                let a = front[i], b = front[i+1]
                var face = Path()
                face.addLines([a,b,CGPoint(x:b.x,y:h - (i%2 == 1 ? depth : 0)),
                                CGPoint(x:a.x,y:h - (i%2 == 0 ? depth : 0)),a])
                let color = Wall.shades[(i/2+index)%3][i%2 == 0 ? 0 : 1]
                g.fill(face, with: .color(color))
            }
            var plane = Path()
            plane.addLines(back + front.reversed())
            plane.closeSubpath()
            g.fill(plane, with: .color(Wall.shades[index%3][2]))
            var surface = g
            surface.clip(to: plane)
            var diamonds = Path()
            for row in 0...Int(ceil(h/r)) {
                for col in 0...count {
                    let x = inset + Double(col*2 + row%2)*r
                    let y = Double(row)*r
                    diamonds.addLines([CGPoint(x:x-r,y:y), CGPoint(x:x,y:y-r/2),
                                       CGPoint(x:x+r,y:y), CGPoint(x:x,y:y+r/2),
                                       CGPoint(x:x-r,y:y)])
                }
            }
            surface.fill(diamonds, with: .color(.white.opacity(0.04)))
            if amount > 0 {
                let lavender = Color(red:0.81,green:0.73,blue:1)
                g.fill(plane, with: .color(lavender.opacity(amount*0.16)))
                g.stroke(plane, with: .color(lavender.opacity(amount*0.3)), lineWidth: 3)
                g.stroke(plane, with: .color(lavender.opacity(amount)), lineWidth: 1.2)
            }
        }
    }
}
