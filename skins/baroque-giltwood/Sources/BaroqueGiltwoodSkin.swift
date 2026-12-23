import DockMagicKit
import SwiftUI

struct BaroqueGiltwoodSkin: DockSkin {
    let id = "baroque-giltwood"
    let name = "Baroque Giltwood"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette:.rosewood, hover:.clear, pressed:.clear,
                   selected: .clear, text: Color(gilt:0xfff1cf),
                   secondaryText: Color(gilt:0xe8cda4),
                   separator: Color(gilt:0xf3c574).opacity(0.8))
    }
    func background(_ c: SkinContext) -> some View { Gallery(c: c) }
}

private struct Gallery: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let side = c.edge != .bottom
        let controls = [c.separator,c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
        ZStack {
            Canvas { g,size in
                Silk.draw(&g,size:size,side:side)
            }
            ZStack {
                Canvas { g,_ in
                    for (i,t) in c.tiles.enumerated() {
                        GalleryFrame(t,side:side,hover:c.hoveredIndex==i,down:c.pressedIndex==i).draw(&g)
                    }
                }
                if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                    let frame = GalleryFrame(c.tiles[i],side:side,hover:true,down:false)
                    if c.isPreview {
                        Candle(frame:frame, progress:0.5)
                    } else if c.dockVisible && !reduceMotion {
                        CandlePass(context:c, frame:frame).id(i).opacity(c.pressedIndex == i ? 0 : 1)
                    }
                }
            }
            .clipShape(PlateArea(controls:controls, side:side), style:FillStyle(eoFill:true))
        }
    }
}

// Only the fabric and its edge rails extend beneath the Dock controls.
private struct PlateArea: Shape {
    let controls: [CGRect]
    let side: Bool
    func path(in rect: CGRect) -> Path {
        let inset = min(2.3,(side ? rect.width : rect.height)*0.031)
        let body = rect.insetBy(dx:side ? inset : 0,dy:side ? 0 : inset)
        var p = Path(body)
        for button in controls {
            let cut = button.intersection(body)
            if !cut.isNull { p.addRect(cut) }
        }
        return p
    }
}
