import DockMagicKit
import SwiftUI

struct QuilledCoilsSkin: DockSkin {
    let id = "quilled-coils"
    let name = "Quilled Coils"

    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x073B3D), secondaryText: ink(0x62331E),
                   separator: ink(0x684331))
    }

    func background(_ c: SkinContext) -> some View { QuilledBar(c: c) }
}

private struct QuilledBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let loom = PaperLayout(c)
        ZStack {
            Canvas { ctx, _ in
                loom.orient(&ctx)
                loom.ground(&ctx)
                for card in loom.cards {
                    card.draw(&ctx)
                }
                for (box, down, over) in loom.buttons {
                    loom.seat(&ctx, box, down, over)
                }
            }
            if c.dockVisible || c.isPreview {
                ForEach(loom.cards.indices, id: \.self) { i in
                    let down = c.pressedIndex == i
                    let over = c.hoveredIndex == i || down
                    let instant = c.isPreview || reduced
                    MovingPaper(card: loom.cards[i],
                                opened: over ? (c.isPreview ? 0.62 : 1) : 0,
                                pressed: down ? 1 : 0)
                        .animation(instant ? nil : .easeInOut(duration: over ? 0.8 : 0.7), value: over)
                        .animation(instant ? nil : .easeInOut(duration: down ? 0.18 : 0.26), value: down)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct MovingPaper: View, Animatable {
    let card: Card
    var opened: Double
    var pressed: Double
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(opened, pressed) }
        set { opened = newValue.first; pressed = newValue.second }
    }

    var body: some View {
        let span = card.box.width + 2 * (card.corner + 4)
        let width = card.side ? card.breadth : span
        let height = card.side ? span : card.breadth
        Canvas { ctx, _ in
            if card.side { ctx.concatenate(swapAxes) }
            ctx.translateBy(x: span / 2 - card.box.midX, y: 0)
            card.corners(&ctx, open: opened, press: pressed)
        }
        .frame(width: width, height: height)
        .position(x: card.side ? card.breadth / 2 : card.box.midX,
                  y: card.side ? card.box.midX : card.breadth / 2)
    }
}

let swapAxes = CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)

struct PaperLayout {
    let side: Bool
    let length, breadth: Double
    let cards: [Card]
    let buttons: [(CGRect, Bool, Bool)]
    let divider: CGRect?

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        let width = vertical ? c.size.width : c.size.height
        func local(_ rect: CGRect) -> CGRect {
            vertical ? rect.applying(swapAxes) : rect
        }
        side = vertical
        length = vertical ? c.size.height : c.size.width
        breadth = width
        cards = c.tiles.map { Card(box: local($0), breadth: width, side: vertical) }
        divider = c.separator.map(local)
        var seats = [(CGRect, Bool, Bool)]()
        if let r = c.pinButton {
            seats.append((local(r), c.pressedControl == .pin, c.hoveredControl == .pin))
        }
        if let r = c.addButton {
            seats.append((local(r), c.pressedControl == .add, c.hoveredControl == .add))
        }
        if let r = c.settingsButton {
            seats.append((local(r), c.pressedControl == .settings, c.hoveredControl == .settings))
        }
        buttons = seats
    }

    func orient(_ g: inout GraphicsContext) {
        if side { g.concatenate(swapAxes) }
    }
}
