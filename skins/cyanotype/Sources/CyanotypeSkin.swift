import DockMagicKit
import SwiftUI

struct CyanotypeSkin: DockSkin {
    let id = "cyanotype"
    let name = "Cyanotype"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.72))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 3) }
    func background(_ c: SkinContext) -> some View { SunPrint(c: c) }
}

extension Color {
    static let blueprint = Color(red: 0.025, green: 0.19, blue: 0.405)
    static let prussian = Color(red: 0.01, green: 0.11, blue: 0.28)
    static let bath = Color(red: 0.25, green: 0.75, blue: 0.9)
    static let emulsion = Color(red: 0.84, green: 0.93, blue: 0.52)
}

struct SunPrint: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let side = c.edge != .bottom
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                var sheet = g
                let length = side ? size.height : size.width
                let breadth = side ? size.width : size.height
                if side {
                    sheet.translateBy(x: breadth, y: 0)
                    sheet.rotate(by: .degrees(90))
                }
                let bounds = CGRect(x: 0, y: 0, width: length, height: breadth)
                if let image = Paper.sheet(length: length, breadth: breadth, side: side) {
                    sheet.draw(Image(decorative: image, scale: 2), in: bounds)
                } else {
                    sheet.fill(Path(bounds), with: .color(.blueprint))
                }
                // Let pigment pool beneath the controls, retaining the paper grain.
                for case let r? in [c.pinButton, c.addButton, c.settingsButton] {
                    let center = CGPoint(x: r.midX, y: r.midY)
                    let radius = min(r.width, r.height)
                    let pigment = Gradient(stops: [
                        .init(color: .prussian.opacity(0.69), location: 0),
                        .init(color: .prussian.opacity(0.47), location: 0.51),
                        .init(color: .prussian.opacity(0), location: 1)
                    ])
                    g.fill(Path(CGRect(origin: .zero, size: size)),
                           with: .radialGradient(pigment, center: center, startRadius: 0, endRadius: radius))
                }
                for (i, rect) in c.tiles.enumerated() {
                    let plate = Plate(rect: rect, side: side, index: i)
                    let before = i > 0 ? c.tiles[i-1] : nil
                    let after = i+1 < c.tiles.count ? c.tiles[i+1] : nil
                    func margin(_ neighbor: CGRect?) -> CGFloat {
                        guard let neighbor else { return 0 }
                        let gap = side ? max(rect.minY - neighbor.maxY, neighbor.minY - rect.maxY)
                                       : max(rect.minX - neighbor.maxX, neighbor.minX - rect.maxX)
                        return min(4.5, max(0, gap * 0.46))
                    }
                    plate.draw(in: g, leading: margin(before), trailing: margin(after))
                }
            }
            if let i = active, c.tiles.indices.contains(i) {
                let r = c.tiles[i]
                let local = CGRect(origin: CGPoint(x: 2, y: 2), size: r.size)
                let plate = Plate(rect: local, side: side, index: i)
                Exposure(c: c, plate: plate, pressed: c.pressedIndex == i, reduced: reduced)
                    .id(i)
                    .frame(width: r.width + 4, height: r.height + 4)
                    .offset(x: r.minX - 2, y: r.minY - 2)
            }
        }
    }
}

struct Plate {
    let rect: CGRect
    let side: Bool
    let index: Int
    var length: CGFloat { side ? rect.height : rect.width }
    var breadth: CGFloat { side ? rect.width : rect.height }
    var compact: Bool { length < (side ? 1.08 : 1.55) * breadth }
    var depth: CGFloat {
        let scale: CGFloat = side ? 0.15 : (compact ? 0.097 : 0.172)
        return min(side ? 17 : 13, max(4.0, breadth * scale))
    }

    var face: Path {
        let box = CGRect(x: 0, y: 0, width: length, height: breadth)
        return Path(roundedRect: box.insetBy(dx: compact ? min(depth, length * (side ? 0.081 : 0.098)) : 3.6, dy: depth),
                    cornerRadius: compact ? min(length, breadth) * (side ? 0.24 : 0.34) : 3)
    }

    func draw(in context: GraphicsContext, time: CGFloat? = nil, pressed: Bool = false,
              leading: CGFloat = 0, trailing: CGFloat = 0) {
        var g = context
        g.translateBy(x: side ? rect.maxX : rect.minX, y: rect.minY)
        if side { g.rotate(by: .degrees(90)) }
        let box = CGRect(x: 0, y: 0, width: length, height: breadth)
        let plate = Path(roundedRect: box.insetBy(dx: side ? 0.6 : 1.15, dy: 0.45), cornerRadius: 2.6)
        let origin = CGPoint.zero
        let bottom = CGPoint(x: 0, y: breadth)
        if time == nil {
            g.stroke(plate, with: .color(.prussian.opacity(0.65)), lineWidth: 1.4)
            g.stroke(plate.offsetBy(dx: 0, dy: 0.95), with: .color(.black.opacity(0.38)), lineWidth: 1.05)
        }
        var contact = g
        g.clip(to: plate)
        g.fill(plate, with: .color(pressed ? .prussian : .blueprint))
        let frame = plate.subtracting(face)
        g.clip(to: frame)
        let frond = FernBorder(length: length, breadth: breadth, depth: depth,
                               compact: compact, seed: UInt64(index) &* 85053 &+ 557).impression()
        let edge = Color(red: 0.035, green: 0.345, blue: 0.61)
        g.fill(frame, with: .linearGradient(Gradient(stops: [
            .init(color: edge, location: 0), .init(color: .prussian, location: 0.044),
            .init(color: .blueprint, location: 0.14), .init(color: .blueprint, location: 0.86),
            .init(color: .prussian, location: 0.965), .init(color: edge, location: 1)
        ]), startPoint: origin, endPoint: bottom))
        g.stroke(plate, with: .color(.bath.opacity(0.68)), lineWidth: 1.05)
        if time == nil {
            // Let the contact print run past the edge of the plate onto the paper.
            let paper = CGRect(x: -leading, y: -1.2, width: length + leading + trailing, height: breadth + 2.4)
            contact.clip(to: Path(paper))
            contact.clip(to: face, options: .inverse)
        } else {
            contact = g
        }
        frond.draw(in: contact)
        if let time {
            rinse(&g, frame: frame, frond: frond, time: time)
        }
        if pressed {
            g.stroke(plate, with: .color(.white), lineWidth: 5.6)
        }
    }
}
