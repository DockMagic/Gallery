import DockMagicKit
import SwiftUI

struct PouredEnamelSkin: DockSkin {
    let id = "poured-enamel"
    let name = "Poured Enamel"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: Color(white: 0.075), secondaryText: Color(white: 0.18), separator: .black.opacity(0.6))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let lines = c.tiles.enumerated().map { Pour.ring($0.element,side:side,index:$0.offset,size:c.size) }
        return ZStack {
            Canvas { g,size in
                Cloth.ground(&g,size)
                Cloth.throwsAlongEdge(&g,c,side)
                Cloth.controls(&g,c,side)
                for line in lines { line.paint(&g,.black,wet:0.56) }
                Cloth.impacts(&g,c,side)
            }
            if let index = c.pressedIndex ?? c.hoveredIndex, lines.indices.contains(index), c.isPreview || c.dockVisible {
                WetStroke(line:lines[index],preview:c.isPreview,pressed:c.pressedIndex==index)
                    .id(index)
            }
        }
    }
}

struct WetStroke: View {
    let line: Pour
    let preview: Bool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var elapsed = 0.0
    var body: some View {
        let end = line.duration+0.8
        StrokeFrame(line:line,elapsed:preview ? 0.63*line.duration : (reduced ? end : elapsed),force:pressed ? 1 : 0)
            .animation(reduced ? nil : .easeOut(duration:0.22), value:pressed)
            .onAppear {
                if !preview && !reduced {
                    withAnimation(.linear(duration:end)) { elapsed = end }
                }
            }
    }
}

struct StrokeFrame: View, Animatable {
    let line: Pour
    var elapsed: Double
    var force: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { AnimatablePair(elapsed,force) }
        set { elapsed = newValue.first; force = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            let (t, wet) = line.state(at:elapsed)
            let part = line.prefix(t)
            part.paint(&g,.red,wet:max(wet,force),tip:t<1,pressure:force)
        }
    }
}
