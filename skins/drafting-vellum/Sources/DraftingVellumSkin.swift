import DockMagicKit
import SwiftUI

struct DraftingVellumSkin: DockSkin {
    let id = "drafting-vellum"
    let name = "Drafting Vellum"
    var shell: SkinShell { SkinShell(cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: Ink.amber.opacity(0.14),
                   pressed: Ink.amber.opacity(0.22), selected: Ink.amber.opacity(0.12),
                   text: Ink.carbon, secondaryText: Ink.pencil, separator: Ink.pencil.opacity(0.7))
    }

    func background(_ c: SkinContext) -> some View {
        let drawing = Sheet(c)
        let construction = Construction(drawing)
        return ZStack {
            Canvas { g, size in
                drawing.paper(&g, size)
                drawing.illustrate(g)
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in construction.sketch(&g, time) }
            }
            Canvas { g, size in
                for tile in c.tiles {
                    let plate = Path(roundedRect: tile, cornerRadius: 3)
                    g.fill(plate, with: .color(Ink.milk.opacity(Ink.plateOpacity)))
                    g.stroke(plate, with: .color(Ink.pencil.opacity(0.24)), lineWidth: 0.6)
                }
                for button in drawing.buttons {
                    let disk = Path(ellipseIn: button.insetBy(dx: -0.5, dy: -0.5))
                    g.fill(disk, with: .color(Ink.milk.opacity(0.75)))
                    g.stroke(disk, with: .color(Ink.pencil.opacity(0.42)), lineWidth: 0.65)
                }
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    Dimension(tile: c.tiles[i], side: drawing.side, left: c.edge == .left)
                        .draw(&g, pressed: c.pressedIndex != nil)
                }
            }
        }
    }
}

enum Ink {
    static let sketchOpacity = 0.22
    static let plateOpacity = 0.55
    static let carbon = Color(red: 0.105, green: 0.112, blue: 0.123)
    static let pencil = Color(red: 0.155, green: 0.167, blue: 0.18)
    static let milk = Color(red: 1, green: 0.992, blue: 0.953)
    static let amber = Color(red: 0.92, green: 0.585, blue: 0.104)
    static let oxide = Color(red: 0.69, green: 0.235, blue: 0.105)
}

extension GraphicsContext {
    func rule(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat,
              _ color: Color, _ weight: CGFloat = 0.7, _ dash: [CGFloat] = []) {
        var path = Path()
        path.move(to: CGPoint(x: x, y: y))
        path.addLine(to: CGPoint(x: u, y: v))
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: weight, dash: dash))
    }
}

struct Sheet {
    let side: Bool
    let field: CGRect
    let margins: Margins
    let plan: Arrangement
    let buttons: [CGRect]
    let keepClear: [CGRect]

    init(_ c: SkinContext) {
        side = c.edge != .bottom
        buttons = [c.pinButton, c.settingsButton, c.addButton].compactMap { $0 }
        let controls = buttons + [c.separator].compactMap { $0 }
        margins = Margins(bounds: CGRect(origin: .zero, size: c.size), side: side,
                          occupied: c.tiles + controls)
        keepClear = controls + [margins.protractor, margins.square].compactMap { $0?.footprint }
        let run = c.tiles.reduce(CGRect.null) { $0.union($1) }
        if run.isNull { field = .zero }
        else if side {
            field = CGRect(x: 1, y: run.minY, width: c.size.width - 2, height: run.height)
        } else {
            field = CGRect(x: run.minX, y: 1, width: run.width, height: c.size.height - 2)
        }
        plan = Arrangement(field: field, side: side, tiles: c.tiles)
    }

    func paper(_ g: inout GraphicsContext, _ size: CGSize) {
        let bounds = CGRect(origin: .zero, size: size)
        let paper = Path(roundedRect: bounds.insetBy(dx: 0.4, dy: 0.4), cornerRadius: 4.6)
        g.fill(Path(bounds), with: .linearGradient(Gradient(colors: [
            Ink.milk.opacity(0.94), Color(red: 0.948, green: 0.94, blue: 0.892).opacity(0.9),
            Ink.milk.opacity(0.93)]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
        let grid = Color(red: 0.21, green: 0.39, blue: 0.4)
        let step = max(6, min(10, (side ? size.width : size.height) / 6).rounded())
        var fine = Path(), major = Path(), ticks = Path()
        // Carry the same ruling through the full sheet, including the control end.
        for across in [true, false] {
            let count = Int((across ? size.width : size.height) / step)
            for i in 0...count {
                let a = CGFloat(i) * step + 0.5
                let p = across ? CGPoint(x: a, y: 0) : CGPoint(x: 0, y: a)
                let q = across ? CGPoint(x: a, y: size.height) : CGPoint(x: size.width, y: a)
                let bold = i % 4 == 0
                if bold { major.move(to: p); major.addLine(to: q) }
                else { fine.move(to: p); fine.addLine(to: q) }
                if across != side {
                    let h: CGFloat = bold ? 3.5 : 2
                    for edge in [p,q] {
                        let sign: CGFloat = edge == p ? 1 : -1
                        let tip = CGPoint(x: edge.x + (side ? sign*h : 0), y: edge.y + (side ? 0 : sign*h))
                        if keepClear.contains(where: { $0.insetBy(dx: -1, dy: -1).contains(tip) }) { continue }
                        ticks.move(to: edge); ticks.addLine(to: tip)
                    }
                }
            }
        }
        g.stroke(fine, with: .color(grid.opacity(0.18)), lineWidth: 0.55)
        g.stroke(major, with: .color(grid.opacity(0.28)), lineWidth: 0.7)
        g.stroke(ticks, with: .color(Ink.pencil.opacity(0.68)), lineWidth: 0.8)
        // Registration hatching runs down the spare outside margin after the controls.
        let end = side ? size.height : size.width
        let boundary = keepClear.map { side ? $0.maxY : $0.maxX }.max() ?? end
        let margin = min(9, end-boundary-2)
        let across = side ? size.width : size.height
        if margin > 4 {
            for k in stride(from: CGFloat(4), to: across-margin-3, by: 4) {
                if side { g.rule(k, end-1, k+margin, end-margin-1, Ink.pencil.opacity(0.52)) }
                else { g.rule(end-margin-1, k+margin, end-1, k, Ink.pencil.opacity(0.52)) }
            }
        }
        g.stroke(paper, with: .color(Ink.carbon.opacity(0.5)), lineWidth: 0.8)
    }
}

// Dimensions use the unmodified frame in logical points, independent of the edge.
struct Dimension {
    let tile: CGRect
    let side: Bool
    let left: Bool
    var width: String { String(Int(tile.width.rounded())) }
    var height: String { String(Int(tile.height.rounded())) }

    func draw(_ g: inout GraphicsContext, pressed: Bool) {
        let frame = Path(roundedRect: tile, cornerRadius: 2)
        g.fill(frame, with: .color(Ink.amber.opacity(pressed ? 0.28 : 0.16)))
        g.stroke(frame, with: .color(Ink.carbon.opacity(0.88)), lineWidth: 1.35)
        let top = tile.minY + (side ? 1.5 : 0)
        let x = left ? tile.maxX - 1.5 : tile.minX + (side ? 1.5 : 0)
        var horizontal = g
        horizontal.translateBy(x: tile.midX, y: top)
        arrow(&horizontal, tile.width, width, offset: side ? 0.5 : 0)
        var vertical = g
        vertical.translateBy(x: x, y: tile.midY)
        vertical.rotate(by: .degrees(-90))
        arrow(&vertical, tile.height, height, offset: side ? (left ? -1.4 : 1.4) : -0.5)
    }

    private func arrow(_ g: inout GraphicsContext, _ length: CGFloat, _ label: String, offset: CGFloat) {
        let half = length / 2
        let fontSize: CGFloat = length < 32 ? 9 : 11.5
        let gap = CGFloat(label.count) * fontSize * 0.31 + 1.2
        let head = min(10.5, max(2, half - gap - 0.5))
        let wing = min(3.6, head * 0.5)
        g.rule(-half, 0, half, 0, Ink.oxide, 1.55)
        for sign: CGFloat in [-1, 1] {
            let tip = sign * half
            let base = tip - sign * head
            var path = Path()
            path.move(to: CGPoint(x: tip, y: 0))
            path.addLine(to: CGPoint(x: base, y: -wing))
            path.addLine(to: CGPoint(x: base, y: wing))
            path.closeSubpath()
            g.fill(path, with: .color(Ink.oxide))
            g.rule(tip, -3.3, tip, 3.3, Ink.oxide, 1.2)
        }
        g.translateBy(x: 0, y: offset)
        g.fill(Path(CGRect(x: -gap, y: -5, width: gap*2, height: 10)), with: .color(Ink.milk))
        g.draw(Text(label).font(.system(size: fontSize, weight: .bold, design: .monospaced))
                .foregroundColor(Ink.carbon), at: .zero)
    }
}
