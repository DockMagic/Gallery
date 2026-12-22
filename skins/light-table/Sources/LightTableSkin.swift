import DockMagicKit
import SwiftUI

struct LightTableSkin: DockSkin {
    let id = "light-table"
    let name = "Light Table"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.06),
                   text: Color(white: 0.16), secondaryText: Color(white: 0.30),
                   separator: Color(white: 0.4))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, s in
                let rect = CGRect(origin: .zero, size: s)
                let side = c.edge != .bottom
                let metal = [0.43,0.94,0.64,0.83,0.51,0.95,0.55].map { Color(white:$0) }
                g.fill(Path(rect), with:.linearGradient(Gradient(colors:metal), startPoint:.zero,
                    endPoint:CGPoint(x:s.width,y:s.height)))
                let glass = Path(roundedRect:rect.insetBy(dx:2,dy:2),cornerRadius:4)
                let end = side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)
                let frost = Color(red:0.74,green:0.80,blue:0.84)
                g.fill(glass,with:.linearGradient(Gradient(colors:[.gray,frost,.white,frost,.gray]),startPoint:.zero,endPoint:end))
                g.stroke(glass,with:.color(.black.opacity(0.48)),lineWidth:1.1)
                g.stroke(Path(roundedRect:rect.insetBy(dx:1,dy:1),cornerRadius:5),with:.color(.white.opacity(0.85)),lineWidth:0.8)
            }
            DMAnimation(c, fps: 4) { t in
                RoundedRectangle(cornerRadius:4).fill(.white.opacity(Self.light(t))).padding(2.5)
            }
            Canvas { g,s in
                let side = c.edge != .bottom
                let bounds = CGRect(origin:.zero,size:s)
                let blocked = c.occupied + [c.separator].compactMap { $0 }
                let spaces = Self.gaps(bounds,blocked,side)
                let inks = [Color(red:0,green:0.68,blue:0.8),Color(red:1,green:0.32,blue:0.39),Color(red:1,green:0.67,blue:0.04)]
                var count = 0
                for gap in spaces.sorted(by: { min($0.width,$0.height) > min($1.width,$1.height) }) {
                    let d = min(gap.width,gap.height)
                    if d >= 8 && count < 3 {
                        Self.slide(&g,gap,inks[count],count == 1 ? -0.09 : 0.08)
                        count += 1
                    } else if d >= 5 {
                        let r = min(5,d/2-0.1)
                        let nearLine = c.separator?.insetBy(dx:-2,dy:-2).intersects(gap) == true
                        let x = side && nearLine ? gap.minX + gap.width*0.25 : gap.midX
                        let y = side ? gap.midY : gap.minY + gap.height*0.5
                        var p = d < 10 ? Path() : Path(ellipseIn:CGRect(x:x-r*0.7,y:y-r*0.7,width:r*1.4,height:r*1.4))
                        p.move(to:CGPoint(x:x-r,y:y))
                        p.addLine(to:CGPoint(x:x+r,y:y))
                        p.move(to:CGPoint(x:x,y:y-r))
                        p.addLine(to:CGPoint(x:x,y:y+r))
                        g.stroke(p,with:.color(Color(white:0.26)),lineWidth:1.1)
                    }
                }
                for (i,r) in c.tiles.enumerated() {
                    Self.plate(&g,r,c.hoveredIndex == i,c.pressedIndex == i,false)
                }
                if let r = c.pinButton { Self.plate(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
                if let r = c.addButton { Self.plate(&g,r,c.hoveredControl == .add,c.pressedControl == .add,true) }
                if let r = c.settingsButton { Self.plate(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
            }
        }
    }

    static func light(_ t:Double) -> Double { 0.28 + 0.16*sin(t * .pi / 10) }

    // Sweep along the bar, then search the pockets beside the controls.
    static func gaps(_ bounds:CGRect,_ blocked:[CGRect],_ side:Bool) -> [CGRect] {
        let b = bounds.insetBy(dx:3,dy:3)
        func sweep(_ area:CGRect,_ vertical:Bool) -> [CGRect] {
            let lo:KeyPath<CGRect,CGFloat> = vertical ? \.minY : \.minX
            let hi:KeyPath<CGRect,CGFloat> = vertical ? \.maxY : \.maxX
            var start = area[keyPath:lo]
            var result = [CGRect]()
            for r in blocked.filter({$0.intersects(area)}).sorted(by:{$0[keyPath:lo] < $1[keyPath:lo]}) + [CGRect(origin:CGPoint(x:area.maxX,y:area.maxY),size:.zero)] {
                let span = r[keyPath:lo] - start
                if span >= 5 {
                    result.append(vertical ? CGRect(x:area.minX,y:start,width:area.width,height:span) :
                        CGRect(x:start,y:area.minY,width:span,height:area.height))
                }
                start = max(start,r[keyPath:hi])
            }
            return result
        }
        var slots = sweep(b,side)
        for r in blocked where max(r.width,r.height) < min(bounds.width,bounds.height)*0.49 {
            let band = side ? CGRect(x:b.minX,y:r.minY,width:b.width,height:r.height) :
                CGRect(x:r.minX,y:b.minY,width:r.width,height:b.height)
            guard band.intersects(b) else { continue }
            for pocket in sweep(band.intersection(b),!side) where !slots.contains(where:{$0.intersects(pocket)}) {
                slots.append(pocket)
            }
        }
        return slots
    }

    static func slide(_ ctx:inout GraphicsContext,_ space:CGRect,_ ink:Color,_ angle:Double) {
        var g = ctx
        g.translateBy(x:space.midX,y:space.midY)
        g.rotate(by:.radians(angle))
        let w = min(22,space.width*0.78,space.height*1.12)
        let h = min(28,space.height*0.78,w*2)
        let r = CGRect(x:-w/2,y:-h/2+0.6,width:w,height:h-1)
        let film = Path(roundedRect:r,cornerRadius:0.8)
        g.fill(film,with:.linearGradient(Gradient(colors:[ink.opacity(0.95),ink.opacity(0.51),ink.opacity(0.92)]),startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.maxX,y:r.maxY)))
        g.stroke(film,with:.color(.black.opacity(0.35)),lineWidth:0.6)
        g.stroke(Path(r.insetBy(dx:1.3,dy:1.5)),with:.color(.white.opacity(0.64)),lineWidth:0.6)
        g.rotate(by:.degrees(-9))
        let tape = Path(CGRect(x:-w*0.31,y:-h/2-0.1,width:w*0.62,height:min(4,h*0.38)))
        g.fill(tape,with:.color(Color(red:1,green:0.94,blue:0.73).opacity(0.88)))
        g.stroke(tape,with:.color(.black.opacity(0.25)),lineWidth:0.5)
    }

    static func plate(_ g:inout GraphicsContext,_ r:CGRect,_ hover:Bool,_ down:Bool,_ small:Bool) {
        let active = hover || down
        let shape = Path(roundedRect:r,cornerRadius:small ? 3 : 5)
        if active {
            var lamp = g
            lamp.translateBy(x:r.midX,y:r.midY)
            lamp.scaleBy(x:r.width,y:r.height)
            lamp.fill(Path(CGRect(x:-0.5,y:-0.5,width:1,height:1)),with:.radialGradient(
                Gradient(colors:[.white,.white,Color.cyan.opacity(0.54),.clear]),center:.zero,startRadius:0.24,endRadius:0.56))
        }
        g.fill(shape,with:.color(.white.opacity(active ? 0.46 : 0.27)))
        g.stroke(shape,with:.color(active ? .white : .black.opacity(0.12)),lineWidth:0.8)
        let length:CGFloat = small ? 3 : min(active ? 12 : 5,r.width/4,r.height/4)
        var marks = Path()
        for dx:CGFloat in [-1,1] {
            for dy:CGFloat in [-1,1] {
                let x = dx > 0 ? r.minX : r.maxX
                let y = dy > 0 ? r.minY : r.maxY
                marks.move(to:CGPoint(x:x+dx*length,y:y))
                marks.addLine(to:CGPoint(x:x,y:y))
                marks.addLine(to:CGPoint(x:x,y:y+dy*length))
            }
        }
        if !small || active {
            g.stroke(marks,with:.color(down ? .black : active ? Color(red:0,green:0.38,blue:0.48) : .black.opacity(0.34)),lineWidth:active ? 2.4 : 0.8)
        }
    }
}
