import DockMagicKit
import SwiftUI

struct IsobarCellsSkin: DockSkin {
    let id = "isobar-cells"
    let name = "Isobar Cells"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.085, green: 0.15, blue: 0.21),
                   secondaryText: Color(red: 0.20, green: 0.29, blue: 0.36),
                   separator: Color(red: 0.25, green: 0.39, blue: 0.50))
    }
    func background(_ c: SkinContext) -> some View {
        Chart(c: c)
    }
}

private struct Chart: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let sheet = WeatherSheet(side: side, size: c.size)
        let cells = c.tiles.enumerated().map { index, tile in
            Cell(tile, side: side, index: index, size: c.size, tiles:c.tiles)
        }
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                sheet.draw(in: &g)
                for cell in cells { sheet.current(cell, in: &g) }
                for cell in cells { sheet.paint(cell, in: &g) }
                if let r = c.pinButton {
                    sheet.button(r, active:c.hoveredControl == .pin, pressed:c.pressedControl == .pin, in:&g)
                }
                if let r = c.addButton {
                    sheet.button(r, active:c.hoveredControl == .add, pressed:c.pressedControl == .add, in:&g)
                }
                if let r = c.settingsButton {
                    sheet.button(r, active:c.hoveredControl == .settings, pressed:c.pressedControl == .settings, in:&g)
                }
            }
            if (c.dockVisible || c.isPreview), let i = c.pressedIndex ?? c.hoveredIndex, cells.indices.contains(i) {
                Front(c:c, cell:cells[i], pressed:c.pressedIndex == i).id(i)
            }
        }
        .frame(width:c.size.width,height:c.size.height)
    }
}
