import DockMagicKit
import SwiftUI

struct GoldSeamPotterySkin: DockSkin {
    let id = "gold-seam-pottery"
    let name = "Gold Seam Pottery"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 15, shadow: true) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color(clay:0xDB9B29).opacity(0.11),
                   text: Color(clay:Porcelain.ink), secondaryText: Color(clay:Porcelain.secondary),
                   separator: Color(clay:0x8D795D))
    }
    func background(_ c: SkinContext) -> some View {
        Pottery(c:c)
    }
}

private struct Pottery: View {
    let c: SkinContext

    var body: some View {
        let axis = KilnAxis(side:c.edge != .bottom,size:c.size)
        let radius = min(15,axis.depth*0.27)
        let buttons = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        let controls = buttons + [c.separator].compactMap { $0 }
        let safe = Path { path in
            path.addRect(CGRect(origin:.zero, size:c.size))
            for frame in controls { path.addRect(frame) }
        }
        let plan = RepairPlan(axis:axis,tiles:c.tiles,controls:controls,
                              active:c.pressedIndex ?? c.hoveredIndex)
        ZStack {
            Canvas { g,_ in
                Porcelain.glaze(&g,plan:plan,buttons:buttons,radius:radius,pressed:c.pressedIndex != nil)
                let base = g
                g.clip(to:safe, style:FillStyle(eoFill:true))
                for line in plan.ends + plan.forks { Porcelain.metal(line,&g) }
                for (i,line) in plan.cuts.enumerated() {
                    Porcelain.metal(line,&g,hot:plan.isHot(i))
                }
                for line in plan.rim { Porcelain.metal(line,&g,hot:true) }
                g = base
                let control = c.pressedControl ?? c.hoveredControl
                let frame = control == .add ? c.addButton : control == .settings ? c.settingsButton : control == .pin ? c.pinButton : nil
                if let frame {
                    let p = Path(roundedRect:frame,cornerRadius:min(frame.width,frame.height)*0.32)
                    g.fill(p,with:.color(Color(clay:Porcelain.honey).opacity(c.pressedControl == nil ? 0.68 : 0.92)))
                    g.stroke(p,with:.color(Color(clay:0xC48218)),lineWidth:1.6)
                }
            }
            DMAnimation(c,fps:8) { time in
                Canvas { g,_ in
                    g.clip(to:safe, style:FillStyle(eoFill:true))
                    let light = Gradient(colors:[.white.opacity(0),Color(clay:0xFFF07B).opacity(0.6),.white,
                                                 Color(clay:0xFFEE83).opacity(0.55),.white.opacity(0)])
                    for (i,line) in (plan.cuts + plan.rim + plan.ends).enumerated() where line.width > 0 {
                        if let (a,b) = line.light(at:GoldLine.phase(time:time,index:i)) {
                            let fill = GraphicsContext.Shading.linearGradient(light,startPoint:a,endPoint:b)
                            let path = line.stroke
                            var soft = g
                            soft.opacity = 0.34
                            soft.stroke(path,with:fill,style:StrokeStyle(lineWidth:line.width*2.4,lineJoin:.round))
                            g.stroke(path,with:fill,style:StrokeStyle(lineWidth:line.width*0.95,lineJoin:.round))
                        }
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:radius,style:.circular))
    }
}
