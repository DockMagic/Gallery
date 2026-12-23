import DockMagicKit
import SwiftUI

func flax(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct TatreezBorderSkin: DockSkin {
    let id = "tatreez-border"
    let name = "Tatreez Border"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: flax(0x321a10), secondaryText: flax(0x593625), separator: flax(0x815735))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    func background(_ c: SkinContext) -> some View { LinenBar(c: c) }
}

struct LinenBar: View {
    let c: SkinContext
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { ctx,_ in Cloth(c:c).sew(&ctx) }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                NeedlePass(pattern: Sampler(r.size,side:c.edge != .bottom),
                           active: c.hoveredIndex == i || c.pressedIndex == i,
                           down: c.pressedIndex == i, visible:c.dockVisible, preview:c.isPreview)
                    .offset(x:r.minX-7,y:r.minY-7)
            }
        }
        .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
    }
}

private struct NeedlePass: View {
    let pattern: Sampler
    let active, down, visible, preview: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var phase = 0.0
    @State private var tension = 0.0
    var body: some View {
        let move = visible && !reduced && !preview
        ThreadLayer(pattern:pattern, active:active,
                    phase: preview ? 0.5 : (move ? phase : 1),
                    tension: move ? tension : (down ? 1 : 0))
            .onChange(of: active && move,initial:true) { _,go in
                withAnimation(go ? .linear(duration:pattern.duration+0.2) : nil) {
                    phase = go ? 1 : 0
                }
            }
            .onChange(of: down && move,initial:true) { _,press in
                withAnimation(move ? .easeOut(duration:0.14) : nil) { tension = press ? 1 : 0 }
            }
    }
}
