import DockMagicKit
import SwiftUI

struct GuillocheDialSkin: DockSkin {
    let id = "guilloche-dial"
    let name = "Guilloche Dial"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: silver(0x061936), secondaryText: silver(0x213953),
                   separator: silver(0x263853))
    }
    func background(_ c: SkinContext) -> some View {
        Dial(c: c)
    }
}

func silver(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255)
}

struct Dial: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let shell = Casework(size:c.size,side:c.edge != .bottom)
        let surface = Engine.surface(.init(length: shell.length, breadth: shell.breadth,
                                           side: shell.side, tiles: c.tiles))
        Backplate(shell:shell, tiles:c.tiles, texture:surface?.silver).equatable()
        .overlay(alignment:.topLeading) {
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i), c.dockVisible || c.isPreview {
                let barriers = Path { path in
                    for (n,r) in c.tiles.enumerated() where n != i && r.inset(-5).intersects(c.tiles[i].inset(-5)) {
                        path.addPath(Cartouche(r:r,side:shell.side,index:n).outline())
                    }
                    if let separator = c.separator { path.addRect(separator) }
                }
                Illumination(plate:Cartouche(r:c.tiles[i],side:shell.side,index:i),shell:shell,barriers:barriers,
                             response:surface?.response, pressed:c.pressedIndex == i,still:c.isPreview || reduced)
                    .id(i).id(reduced)
            }
        }
        .overlay {
            Canvas { g, _ in
                if let b = c.addButton {
                    shell.socket(&g,b,c.hoveredControl == .add,c.pressedControl == .add)
                }
                if let b = c.settingsButton {
                    shell.socket(&g,b,c.hoveredControl == .settings,c.pressedControl == .settings)
                }
                if let b = c.pinButton {
                    shell.socket(&g,b,c.hoveredControl == .pin,c.pressedControl == .pin)
                }
            }
        }
    }
}

struct Backplate: View, Equatable {
    let shell: Casework
    let tiles: [CGRect]
    let texture: CGImage?
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.shell.size == rhs.shell.size && lhs.shell.side == rhs.shell.side && lhs.tiles == rhs.tiles
    }
    var body: some View {
        Canvas { g, _ in
            shell.draw(&g, texture:texture)
            for (index,r) in tiles.enumerated() {
                let plate = Cartouche(r:r,side:shell.side,index:index)
                plate.draw(&g)
                plate.fasten(&g, lit:false)
            }
        }
    }
}
