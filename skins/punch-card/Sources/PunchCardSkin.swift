import SwiftUI
import DockMagicKit

struct PunchCardSkin: DockSkin {
    let id = "punch-card"
    let name = "Punch Card"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 1) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(ink: 0x251c17), secondaryText: Color(ink: 0x463528),
                   separator: Color(ink: 0x824323))
    }
    func background(_ c: SkinContext) -> some View { PunchDeck(c: c) }
}

struct PunchDeck: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let deck = c.tiles.enumerated().map {
            Card(tile: $0.element, side: c.edge != .bottom, index: $0.offset, bar: c.size)
        }
        let play = c.dockVisible && !c.isPreview && !reduced
        ZStack {
            Canvas { g, _ in Stock(c: c, cards: deck).draw(&g) }
            ForEach(deck.indices, id: \.self) { i in
                let card = deck[i]
                let down = c.pressedIndex == i
                let active = (c.hoveredIndex == i || down) && c.dockVisible
                let phase = active ? (c.isPreview ? 0.53 : 1.0) : 0.0
                PunchPass(card: card, moving: active && (!reduced || c.isPreview),
                          phase: phase, pressure: down ? 1 : 0, bar: c.size)
                    .frame(width: card.plate.width + 16*card.scale,
                           height: card.plate.height + 16*card.scale)
                    .position(card.plate.middle)
                    .animation(play ? .easeOut(duration: 0.15) : nil, value: down)
                    .animation(play ? (active ? .linear(duration: card.duration) : .easeOut(duration: 0.24)) : nil,
                               value: active)
            }
            Canvas { g, _ in
                if let control = c.pressedControl ?? c.hoveredControl {
                    let seat = control == .pin ? c.pinButton : (control == .settings ? c.settingsButton : c.addButton)
                    if let seat {
                        g.stroke(Path(ellipseIn: seat),with: .color(Color(ink: c.pressedControl == nil ? 0x00716b : 0x713217)),
                                 lineWidth: c.pressedControl == nil ? 1.5 : 2.5)
                    }
                }
            }
        }
    }
}
