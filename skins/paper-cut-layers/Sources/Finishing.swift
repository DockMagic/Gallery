import SwiftUI
import DockMagicKit

extension Valley {
    struct Flight {
        let x, y, size, wing, opacity: CGFloat
    }

    func flight(_ time: Double) -> Flight? {
        let t = time.truncatingRemainder(dividingBy: 44)
        let duration = min(17, max(5, (side ? field.height : field.width) / unit * 0.81))
        guard t >= 3, t < 3 + duration else { return nil }
        let p = (t-3)/duration
        let size = min(unit*0.645,field.width*0.66,field.height*0.64)
        guard size > 10 else { return nil }
        let x = field.minX + size*0.55 + (field.width-size*1.1)*p
        let altitude = side ? 0.06 + 0.84*p : 0.16 + 0.12*sin(p*4 * .pi)
        let y = field.minY + size*0.59 + (field.height-size*1.03)*altitude
        return Flight(x:x,y:y,size:size,wing:sin(2 * .pi * t / 1.85),
                      opacity:min(1,p*13,(1-p)*13))
    }

    func bird(_ g: inout GraphicsContext, _ f: Flight) {
        g.translateBy(x:f.x,y:f.y)
        g.scaleBy(x:f.size,y:f.size)
        g.opacity = f.opacity
        g.addFilter(.shadow(color:paper(0x09232F,0.73),radius:1.6,x:1,y:2))
        g.drawLayer { layer in
            func facet(_ vertices: [(CGFloat, CGFloat)],_ color: Int) {
                let path = Path { p in
                    p.addLines(vertices.map { CGPoint(x:$0.0,y:$0.1) })
                    p.closeSubpath()
                }
                layer.fill(path,with:.color(paper(color)))
            }
            let wing = f.wing * 0.216
            facet([(-0.17,0.075),(0.14,-0.36+wing),(0.22,0),(0,0.15)],0xDA8128)
            facet([(-0.52,-0.08),(0.22,0.014),(0.35,-0.16),(0.51,-0.058),
                   (0.38,-0.065),(0.14,0.19),(-0.09,0.16)],0xDF8D27)
            facet([(-0.23,0.035),(-0.38,-0.23+wing),(0.13,0.077),(-0.08,0.16)],0xFFF8D3)
            facet([(-0.38,-0.23+wing),(-0.06,-0.12+wing*0.7),(0.13,0.077)],0x28A99A)
        }
    }

    func grain(_ g: inout GraphicsContext) {
        var seed: UInt64 = 3217
        func pick() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 48) / 65536
        }
        for color in [paper(0x453016,0.054),paper(0xFFFFF6,0.205)] {
            var fibers = Path()
            for _ in 0..<min(4200,Int(w*h/18)) {
                let x = pick()*w, y = pick()*h
                fibers.move(to: CGPoint(x:x,y:y))
                fibers.addLine(to: CGPoint(x:x+0.4+1.45*pick(),y:y+pick()-0.5))
            }
            g.stroke(fibers,with:.color(color),lineWidth:0.53)
        }
    }

    func sheets(_ g: inout GraphicsContext, _ c: SkinContext) {
        let active = c.pressedIndex ?? c.hoveredIndex
        for (index,tile) in c.tiles.enumerated() {
            let frame = tile.insetBy(dx:0.35,dy:0.35)
            let r = min(unit*0.137, frame.width*0.18,frame.height*0.18)
            let face = Path(roundedRect:frame,cornerRadius:r)
            // Keep the skyline and the bottom edge open. The middle of the
            // sheet carries the type, with wider ivory ends on long tiles.
            let paperShade = Gradient(stops:[
                .init(color:paper(0xFFF7DF,0.12), location:0),
                .init(color:paper(0xE9FFF6,0.516), location:min(0.4,3.25/frame.height)),
                .init(color:paper(0xE9FFF6,0.516), location:max(0.6,1-3.25/frame.height)),
                .init(color:paper(0xFFF7DF,0.13), location:1)
            ])
            g.fill(face,with:.linearGradient(paperShade,startPoint:CGPoint(x:frame.midX,y:frame.minY),
                                              endPoint:CGPoint(x:frame.midX,y:frame.maxY)))
            var labels = g
            labels.clip(to:face)
            let cream = paper(0xFFF9E5)
            labels.addFilter(.shadow(color:paper(0x163F42,0.28),radius:1.6,x:0.65,y:1.5))
            if !side && frame.width > unit*1.65 {
                let window = frame.minX < sunX && frame.maxX > sunX ? radius*2+unit*0.16 : 0
                let cap = min(frame.width*0.395,unit*1.35,(frame.width-window)/2)
                for direction:CGFloat in [-1,1] {
                    var end = labels
                    end.translateBy(x:direction > 0 ? frame.minX : frame.maxX,y:frame.minY)
                    end.scaleBy(x:direction,y:1)
                    let height = frame.height
                    var tab = Path()
                    tab.move(to:CGPoint(x:0,y:0))
                    tab.addLine(to:CGPoint(x:cap*0.86,y:0))
                    tab.addCurve(to:CGPoint(x:cap*0.95,y:height),control1:CGPoint(x:cap*1.11,y:height*0.29),
                                 control2:CGPoint(x:cap*0.96,y:height*0.71))
                    tab.addLine(to:CGPoint(x:0,y:height))
                    tab.closeSubpath()
                    end.fill(tab,with:.color(cream))
                }
            } else {
                let height = side && index == 0 ? 0.534 : 0.646
                let card = frame.insetBy(dx:frame.width*0.092,dy:max(1,(frame.height-unit*height)/2))
                let cut = Path(roundedRect:card,cornerRadius:min(card.height,card.width)*0.32)
                let sky = !side && frame.minX < sunX && frame.maxX > sunX
                labels.fill(cut,with:.color(sky ? paper(0xFFF9E5,0.14) : cream))
            }
            if index == active { lift(&g,frame,c.pressedIndex == index) }
            else { g.stroke(face,with:.color(paper(0xFFFEF4,0.72)),lineWidth:0.8) }
        }
        func button(_ frame: CGRect?, _ hovered: Bool, _ down: Bool) {
            guard let f = frame else { return }
            let disc = Path(roundedRect: f.insetBy(dx:-0.32,dy:-0.32), cornerRadius: min(f.width,f.height)*0.35)
            g.fill(disc,with:.color(down ? paper(0xF6AE4A) : hovered ? paper(0xFFCE68) : paper(0xFFF6D9,0.81)))
            g.stroke(disc,with:.color(paper(0xFFFDF1,0.91)),lineWidth:0.64)
        }
        button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
        button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        if let f = c.separator {
            g.fill(Path(roundedRect:f.insetBy(dx:-1,dy:-1),cornerRadius:1.5),with:.color(paper(0xFFF8DC,0.68)))
        }
    }

    func lift(_ g: inout GraphicsContext, _ f: CGRect, _ down: Bool) {
        let r = min(f.width,f.height)*0.15
        let x = f.maxX, y = f.minY, fold = r*1.9
        var leaf = Path()
        leaf.move(to: CGPoint(x:f.minX+r,y:y))
        leaf.addLine(to: CGPoint(x:x-fold,y:y))
        leaf.addLine(to: CGPoint(x:x,y:y+fold))
        leaf.addLine(to: CGPoint(x:x,y:f.maxY-r))
        leaf.addQuadCurve(to:CGPoint(x:x-r,y:f.maxY),control:CGPoint(x:x,y:f.maxY))
        leaf.addLine(to: CGPoint(x:f.minX+r,y:f.maxY))
        leaf.addQuadCurve(to:CGPoint(x:f.minX,y:f.maxY-r),control:CGPoint(x:f.minX,y:f.maxY))
        leaf.addLine(to: CGPoint(x:f.minX,y:y+r))
        leaf.addQuadCurve(to:CGPoint(x:f.minX+r,y:y),control:CGPoint(x:f.minX,y:y))
        leaf.closeSubpath()
        var raised = g
        raised.addFilter(.shadow(color:paper(0x102834,0.67),radius:down ? 0.5 : 1.6,x:0,y:down ? 0.5 : 2))
        raised.stroke(leaf,with:.color(paper(0x529595)),lineWidth:3)
        g.fill(leaf,with:.color(paper(down ? 0xFFAF36 : 0xFFCF55,down ? 0.82 : 0.57)))
        g.stroke(leaf,with:.color(paper(0x529595)),lineWidth:3.3)
        g.stroke(leaf,with:.color(paper(0xFFB534)),lineWidth:1.55)
        var dogEar = Path()
        dogEar.addLines([CGPoint(x:x-fold,y:y),CGPoint(x:x-fold,y:y+fold),
                         CGPoint(x:x,y:y+fold)])
        dogEar.closeSubpath()
        var crease = g
        crease.addFilter(.shadow(color:paper(0xA75D12,0.43),radius:1.0,x:-0.5,y:1.0))
        crease.fill(dogEar,with:.color(paper(0xFFF5CF)))
    }
}
