import DockMagicKit
import SwiftUI

struct LeopardRosettesSkin: DockSkin {
    let id = "leopard-rosettes"
    let name = "Leopard Rosettes"

    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.17, green: 0.075, blue: 0.04),
                   secondaryText: Color(red: 0.32, green: 0.15, blue: 0.07),
                   separator: Color.black.opacity(0.7))
    }

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }

    func background(_ c: SkinContext) -> some View {
        LeopardCoat(c: c)
    }
}

private struct LeopardCoat: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let side = c.edge != .bottom
        let move = c.dockVisible && !reduceMotion && !c.isPreview
        ZStack(alignment: .topLeading) {
            SandFur(side: side)
            ForEach(c.tiles.indices, id: \.self) { i in
                let t = c.tiles[i]
                let track = FurTrack(tile: t, side: side, bar: c.size)
                let down = c.pressedIndex == i
                let over = c.hoveredIndex == i || down
                if t.width > 6 && t.height > 6 {
                    Rosette(phase: over ? (c.isPreview ? 0.585 : 1) : 0,
                            pressure: down ? 1 : 0, seed: i * 283 + 16, track: track)
                        .animation(move ? .easeInOut(duration: over ? 1.2 : 1.4) : nil, value: over)
                        .animation(move ? .easeInOut(duration: down ? 0.2 : 0.35) : nil, value: down)
                        .id(move)
                }
            }
            Canvas { g, _ in
                for (i, button) in [c.addButton, c.settingsButton, c.pinButton].enumerated() {
                    if let r = button {
                        let active = [c.hoveredControl == .add, c.hoveredControl == .settings, c.hoveredControl == .pin][i]
                        let pressed = [c.pressedControl == .add, c.pressedControl == .settings, c.pressedControl == .pin][i]
                        let center = CGPoint(x:r.midX, y:r.midY)
                        let outer = min(r.width,r.height)*0.68
                        let tones: [Color] = [pressed ? .pelt(0xe3912e) : .pelt(0xffedb5),
                                             active ? .pelt(0xffbb39) : .pelt(0xffdb8d),
                                             .pelt(0x914412), .pelt(0xfee3a2), .clear]
                        g.fill(Path(ellipseIn: CGRect(x:center.x-outer,y:center.y-outer,
                                                      width:2*outer,height:2*outer)),
                               with:.radialGradient(Gradient(stops: zip(tones, [0,0.66,0.76,0.85,1]).map { Gradient.Stop(color: $0, location: $1) }),
                                                    center:center,startRadius:0,endRadius:outer))
                    }
                }
            }
            FurLight(side: side, tiles: c.tiles)
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }
}
