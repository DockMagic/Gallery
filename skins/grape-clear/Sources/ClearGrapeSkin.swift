import DockMagicKit
import SwiftUI

struct ClearGrapeSkin: DockSkin {
    let id = "clear-grape"
    let name = "Clear Grape"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: plum(0xEEE4FF), separator: plum(0xD9BBFF))
    }
    func background(_ c: SkinContext) -> some View { GrapeHousing(c: c) }
}

func plum(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: alpha)
}

func grapeCurve(_ t: CGFloat) -> CGFloat {
    let x = min(1, max(t, 0))
    return x * x * (3 - 2 * x)
}

// Coordinates run along the Dock and then across it. Transposing keeps the
// light source in the upper left on either side of the screen.
struct GrapeLayout {
    let side: Bool
    let length: CGFloat
    let span: CGFloat
    let far: Bool

    init(_ size: CGSize, side: Bool, far: Bool = false) {
        self.side = side
        self.far = far
        length = side ? size.height : size.width
        span = side ? size.width : size.height
    }

    var radius: CGFloat { min(length * 0.32, span * 0.38) }
    var bounds: CGRect { CGRect(x: 0, y: 0, width: length, height: span) }
    var outline: Path { rounded(bounds.insetBy(dx: 0.45, dy: 0.45), radius) }

    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }
    func orient(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
    }
}

struct GrapeHousing: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let layout = GrapeLayout(c.size, side: c.edge != .bottom, far: c.edge == .right)
        let still = c.isPreview || reduce || !c.dockVisible
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                layout.orient(&g)
                layout.cast(&g, tiles: c.tiles.map(layout.local), buttons:
                    [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }.map(layout.local))
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let t = layout.local(r)
                let halfGap = min(i > 0 ? (t.minX - layout.local(c.tiles[i-1]).maxX) / 2 : 5,
                                  i + 1 < c.tiles.count ? (layout.local(c.tiles[i+1]).minX - t.maxX) / 2 : 5)
                let active = c.hoveredIndex == i || c.pressedIndex == i
                let pad = max(0, min(layout.side ? 2.6 : 4.5, halfGap - 0.2))
                let box = CGRect(x: t.minX - pad, y: 0, width: t.width + pad * 2, height: layout.span)
                GrapeSwitch(layout: layout, rect: t, box: box, index: i,
                            travel: active ? (c.isPreview ? 0.5 : 1) : 0,
                            down: c.pressedIndex == i, still: still)
                    .animation(still ? nil : .linear(duration: active ? 0.7 : 0.5), value: active)
                    .frame(width: layout.side ? layout.span : box.width,
                           height: layout.side ? box.width : layout.span)
                    .position(x: layout.side ? layout.span / 2 : box.midX,
                              y: layout.side ? box.midX : layout.span / 2)
            }
            if let r = c.addButton {
                GrapeControl(r: r, lit: c.hoveredControl == .add, down: c.pressedControl == .add, still: still)
            }
            if let r = c.settingsButton {
                GrapeControl(r: r, lit: c.hoveredControl == .settings, down: c.pressedControl == .settings, still: still)
            }
            if let r = c.pinButton {
                GrapeControl(r: r, lit: c.hoveredControl == .pin, down: c.pressedControl == .pin, still: still)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .id(still)
        .transaction {
            if still {
                $0.animation = nil
                $0.disablesAnimations = true
            }
        }
    }
}

struct GrapeSwitch: View, Animatable {
    let layout: GrapeLayout
    let rect: CGRect
    let box: CGRect
    let index: Int
    var travel: CGFloat
    let down: Bool
    let still: Bool
    var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }
    var body: some View {
        GrapeCap(layout: layout, rect: rect, box: box, index: index, travel: travel,
                 pressure: down ? 1 : 0)
            .animation(still ? nil : .easeInOut(duration: down ? 0.16 : 0.24), value: down)
    }
}

struct GrapeCap: View, Animatable {
    let layout: GrapeLayout
    let rect: CGRect
    let box: CGRect
    let index: Int
    let travel: CGFloat
    var pressure: CGFloat
    var animatableData: CGFloat {
        get { pressure }
        set { pressure = newValue }
    }
    var body: some View {
        Canvas { g, _ in
            layout.orient(&g)
            g.translateBy(x: -box.minX, y: 0)
            g.clip(to: layout.outline)
            let geometry = CapGeometry(layout, rect: rect, box: box, travel: travel, pressure: pressure)
            geometry.draw(&g, index: index)
        }
    }
}
