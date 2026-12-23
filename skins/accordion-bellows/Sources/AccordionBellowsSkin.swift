import DockMagicKit
import SwiftUI

struct AccordionBellowsSkin: DockSkin {
    let id = "accordion-bellows"
    let name = "Accordion Bellows"

    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: .black, secondaryText: .black, separator: Color(white: 0.88))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    func background(_ c: SkinContext) -> some View { BellowsBody(c: c) }
}

// Each value belongs to a physical tile. Moving directly from one tile to
// another can leave several folds returning to rest at the same time.
struct Openings: VectorArithmetic {
    var values: [Double]
    static let zero = Openings(values: [])
    subscript(i: Int) -> Double { values.indices.contains(i) ? values[i] : 0 }
    static func + (a: Self, b: Self) -> Self {
        Self(values: (0..<max(a.values.count,b.values.count)).map { a[$0] + b[$0] })
    }
    static func - (a: Self, b: Self) -> Self {
        Self(values: (0..<max(a.values.count,b.values.count)).map { a[$0] - b[$0] })
    }
    mutating func scale(by rhs: Double) { for i in values.indices { values[i] *= rhs } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }

    static func target(hover: Bool, press: Bool, preview: Bool) -> Double {
        if press { return -0.38 }
        return hover ? (preview ? 0.81 : 1) : 0
    }
}

struct BellowsBody: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let vertical = c.edge != .bottom
        let length: Double = vertical ? c.size.height : c.size.width
        let span: Double = vertical ? c.size.width : c.size.height
        let animated = c.dockVisible && !c.isPreview && !reduced
        let motion: Animation? = !animated ? nil : .easeInOut(duration:
            c.pressedIndex != nil || c.pressedControl != nil ? 0.21 :
            c.hoveredIndex != nil || c.hoveredControl != nil ? 0.68 : 1.46)
        let openings = Openings(values: c.tiles.indices.map {
            Openings.target(hover: c.hoveredIndex == $0, press: c.pressedIndex == $0, preview: c.isPreview)
        })
        let fabric = FoldField(tiles: c.tiles, vertical: vertical, openings: openings)
            .animation(motion, value: openings)
        ZStack {
            if animated {
                // Transform only the cloth. The celluloid inlays are stationary.
                DMAnimation(c, fps: 6) { t in
                    let breath = 0.5 - 0.5 * cos(t * (2 * Double.pi / 7.8))
                    let along = 1 + min(0.015, 5 / max(length, 1)) * breath
                    let across = 1 + 1.5 / max(span, 1) * breath
                    fabric.scaleEffect(x: vertical ? across : along, y: vertical ? along : across)
                }
            } else {
                fabric
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                PearlPanel(rect: c.tiles[i], vertical: vertical, button: false,
                           seed: i, opening: openings[i])
                    .animation(motion, value: openings[i])
            }
            if let r = c.addButton {
                control(r, c.hoveredControl == .add, c.pressedControl == .add, motion)
            }
            if let r = c.settingsButton {
                control(r, c.hoveredControl == .settings, c.pressedControl == .settings, motion)
            }
            if let r = c.pinButton {
                control(r, c.hoveredControl == .pin, c.pressedControl == .pin, motion)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }

    func control(_ rect: CGRect, _ hover: Bool, _ press: Bool, _ motion: Animation?) -> some View {
        let amount = Openings.target(hover: hover, press: press, preview: c.isPreview)
        return PearlPanel(rect: rect, vertical: c.edge != .bottom, button: true, seed: 32,
                          opening: amount).animation(motion, value: amount)
    }
}
