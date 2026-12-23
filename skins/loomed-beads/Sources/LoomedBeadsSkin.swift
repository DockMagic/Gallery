import DockMagicKit
import SwiftUI

struct LoomedBeadsSkin: DockSkin {
    let id = "loomed-beads"
    let name = "Loomed Beads"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.75))
    }

    func background(_ c: SkinContext) -> some View { LoomedBeadsSkinBackground(c: c) }
}

struct LoomedBeadsSkinBackground: View {
    let c: SkinContext

    var body: some View {
        let loom = Loom(c)
        let holes = loom.openings
        let buttons = [c.addButton == nil ? nil : SkinControl.add,
                       c.settingsButton == nil ? nil : SkinControl.settings,
                       c.pinButton == nil ? nil : SkinControl.pin].compactMap { $0 }
        ZStack {
            Textile(loom:loom).equatable()
            ForEach(holes.indices,id:\.self) { idx in
                let k = idx - c.tiles.count
                let control = buttons.indices.contains(k) ? buttons[k] : nil
                let over = control.map { $0 == c.hoveredControl } ?? (c.hoveredIndex == idx)
                let down = control.map { $0 == c.pressedControl } ?? (c.pressedIndex == idx)
                TravellingLight(context:c,loom:loom,hole:holes[idx],over:over,down:down)
            }
        }
    }
}
