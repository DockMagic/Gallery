import DockMagicKit
import SwiftUI

struct CameoReliefSkin: DockSkin {
    let id = "cameo-relief"
    let name = "Cameo Relief"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .white,
                   secondaryText: .white, separator: Clay.slip.opacity(0.75))
    }
    func background(_ c: SkinContext) -> some View { CameoBar(c: c) }
}

struct CameoBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let axis = BarAxis(c)
        let plates = c.tiles.enumerated().map {
            Plate(slot: axis.along($0.element), side: axis.side, depth: axis.depth, index: $0.offset)
        }
        ZStack {
            Canvas { g, size in
                let ctx = axis.half(g, lower:false)
                let body = Path(roundedRect:CGRect(x:0,y:0,width:axis.length,height:axis.depth),cornerRadius:9)
                ctx.wash(body,[Clay.deep,Clay.blue,Clay.deep],pt(0,0),pt(0,axis.depth))
                ctx.line(body,Clay.body,1.5)
                for plate in plates { plate.drawFace(ctx) }
                for lower in [false,true] {
                    let h = axis.half(g,lower:lower)
                    for plate in plates { plate.fixedEdge(h,lower:lower) }
                    var previous: Plate?
                    for plate in plates {
                        plate.joint(h,after:previous)
                        previous = plate
                    }
                    previous?.joint(h,after:nil,tail:true)
                    axis.trim(h,first:plates.first?.slot.minX ?? axis.length/2,
                              last:plates.last?.slot.maxX ?? axis.length/2)
                }
                for rect in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    g.seat(rect)
                }
            }
            if c.isPreview || c.dockVisible {
                ForEach(plates, id: \.index) { p in
                    let down = c.pressedIndex == p.index
                    let active = c.hoveredIndex == p.index || down
                    let still = reduce || c.isPreview
                    let margin = 8*p.scale + 2
                    let run = p.width + margin*2
                    let before = p.index > 0 && plates[p.index-1].compact
                    let after = p.index+1 < plates.count && plates[p.index+1].compact
                    Wreath(axis: axis, plate: p, margin: margin, beforeGauge: after, afterGauge: before,
                           time: active ? (c.isPreview ? 0.64 : 1) : 0, pressure: down ? 1 : 0)
                        .animation(still ? nil : .easeInOut(duration: down ? 0.14 : 0.26), value: down)
                        .animation(still ? nil : .linear(duration: active ? 1.4 : 1.0), value: active)
                        .frame(width: axis.side ? axis.depth : run, height: axis.side ? run : axis.depth)
                        .position(x: axis.side ? axis.depth/2 : p.slot.midX,
                                  y: axis.side ? p.slot.midX : axis.depth/2)
                }
            }
        }
    }
}

struct Wreath: View, Animatable {
    let axis: BarAxis
    let plate: Plate
    let margin: CGFloat
    let beforeGauge, afterGauge: Bool
    var time: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(time,pressure) }
        set { time = newValue.first; pressure = newValue.second }
    }

    static func progress(_ time: CGFloat, _ distance: CGFloat) -> CGFloat {
        let t = min(1,max(0,(time*1.4 - 1.1*distance)/0.3))
        return t*t*(3-2*t)
    }

    var body: some View {
        Canvas { g, _ in
            guard time > 0 else { return }
            var ctx = axis.half(g,lower:false)
            ctx.translateBy(x:margin,y:0)
            let wreath = Circuit(plate:plate, previousGauge:afterGauge, nextGauge:beforeGauge)
            for edge in WreathEdge.allCases {
                var local = ctx
                local.concatenate(edge.transform(plate))
                for i in 0..<wreath.count(edge) {
                    let open = Self.progress(time,wreath.distance(edge,i))
                    guard open > 0 else { break }
                    wreath.draw(in:local,edge:edge,index:i,opening:open,press:pressure)
                }
            }
        }
    }
}
