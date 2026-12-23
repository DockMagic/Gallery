import DockMagicKit
import SwiftUI

struct RoadCaseSkin: DockSkin {
    let id = "road-case"
    let name = "Road Case"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .white.opacity(0.06),
                   text: .white, secondaryText: .white.opacity(0.87), separator: .white.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { RoadBar(c: c) }
}

struct RoadBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Laminate(side: side).equatable()
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let pressed = c.pressedIndex == i
                let hot = c.hoveredIndex == i
                Lid(r:r, side:side, lift:pressed ? -0.45 : hot ? (c.isPreview ? 0.78 : 1) : 0)
                    .animation(reduce || c.isPreview ? nil : .easeInOut(duration: pressed ? 0.15 : 0.58), value: pressed ? 2 : hot ? 1 : 0)
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,size in shine(&g,size,side,Double(t)) }
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
    func shine(_ g:inout GraphicsContext,_ size:CGSize,_ side:Bool,_ t:Double) {
        let span = side ? size.height : size.width
        let p = CGFloat(t.truncatingRemainder(dividingBy: 16))/16 * (span+320)-160
        for (i,r) in c.tiles.enumerated() where i != c.hoveredIndex && i != c.pressedIndex {
            let a = side ? r.minY : r.minX
            let b = side ? r.maxY : r.maxX
            if p+140 < a || p-140 > b { continue }
            let f = FrameSpec(r,side,0)
            var ring = Path(roundedRect:f.box,cornerRadius:f.cap/2)
            ring.addRect(f.face)
            let start = side ? CGPoint(x:0,y:p-140) : CGPoint(x:p-140,y:0)
            let end = side ? CGPoint(x:0,y:p+140) : CGPoint(x:p+140,y:0)
            g.fill(ring,with:.linearGradient(Gradient(colors:[.clear,.white.opacity(0.25),.clear]),startPoint:start,endPoint:end),style:FillStyle(eoFill:true))
        }
    }
}

func grey(_ v:Double) -> Color { Color(white:v) }

struct Laminate: View, Equatable {
    let side: Bool
    var body: some View {
        Canvas { g,size in laminate(&g,size,side) }
    }
}

func laminate(_ g:inout GraphicsContext,_ size:CGSize,_ side:Bool) {
    var seed:UInt64 = 251
    func rand() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
    if side {
        g.translateBy(x:size.width,y:0)
        g.rotate(by:.degrees(90))
    }
    let w = side ? size.height : size.width
    let h = side ? size.width : size.height
    let base = CGRect(x:0,y:0,width:w,height:h)
    g.fill(Path(base),with:.color(grey(0.105)))
    var bumps = Path()
    for i in 0..<Int(w*h/4) {
        if i % 90 == 89 {
            g.fill(bumps.offsetBy(dx:0,dy:-0.55),with:.color(grey(0.26)))
            g.fill(bumps,with:.color(grey(0.048)))
            bumps = Path()
        }
        bumps.addEllipse(in:CGRect(x:w*rand(),y:h*rand(),width:1+rand()*2,height:0.8+rand()*1.6))
    }
    g.fill(bumps.offsetBy(dx:0,dy:-0.55),with:.color(grey(0.26)))
    g.fill(bumps,with:.color(grey(0.048)))
    for edge in 0...1 {
        var x = 6+rand()*65
        while x < w {
            var tape = g
            let len = 23+rand()*49
            tape.translateBy(x:x,y:edge == 0 ? 0.55 : h-0.55)
            tape.rotate(by:.degrees(Double(rand()*5-2.5)))
            var strip = Path()
            for j in 0...14 {
                let point = CGPoint(x:rand()*3,y:CGFloat(j)*0.5-3.5)
                if j == 0 { strip.move(to:point) } else { strip.addLine(to:point) }
            }
            for j in 0...14 {
                strip.addLine(to:CGPoint(x:len-rand()*3,y:3.5-CGFloat(j)*0.5))
            }
            strip.closeSubpath()
            tape.clip(to:strip)
            tape.fill(strip,with:.color(Color(red:0.91,green:0.9,blue:0.83).opacity(0.68+rand()*0.23)))
            for _ in 0..<55 {
                tape.fill(Path(CGRect(x:rand()*len,y:rand()*5-2.5,width:rand()*12,height:0.45)),with:.color(.black.opacity(0.17)))
            }
            x += len+52+rand()*145
        }
        for _ in 0..<Int(w/17) {
            let x = rand()*w
            let y = edge == 0 ? rand()*6 : h-rand()*6
            var scratch = Path()
            scratch.addLines([CGPoint(x:x,y:y),CGPoint(x:x+rand()*24,y:y+rand()*5-2.5)])
            g.stroke(scratch,with:.color(.white.opacity(0.34)),lineWidth:0.55)
        }
    }
}

struct FrameSpec {
    let box,face:CGRect
    let cap,rail:CGFloat
    init(_ r:CGRect,_ side:Bool,_ lift:CGFloat) {
        let scale = min(1.6,min(r.width,r.height)/40)
        rail = min(6,4.85*scale)
        cap = min(9,7.65*scale)
        let shift = lift*min(2.4,2.2*scale)
        box = side ? r.insetBy(dx:1.25,dy:1.1).offsetBy(dx:-shift,dy:0)
                   : r.insetBy(dx:-1.45,dy:0.85).offsetBy(dx:0,dy:-shift)
        face = box.insetBy(dx:side ? rail : 1.85,dy:side ? 3.3 : rail)
    }
}

struct Lid: View, Animatable {
    let r:CGRect
    let side:Bool
    var lift:CGFloat
    var animatableData:CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body: some View {
        Canvas { g,_ in drawLid(&g) }
    }
    func drawLid(_ g:inout GraphicsContext) {
        let f = FrameSpec(r,side,lift)
        let b = f.box
        let d = f.cap
        let blue = Color(red:0.13,green:0.66,blue:1)
        let seat = FrameSpec(r,side,0).box
        let rim = Path(roundedRect:b,cornerRadius:d/2)
        g.fill(Path(roundedRect:seat.insetBy(dx:-1,dy:-1),cornerRadius:d/2+1),with:.color(.black))
        if lift != 0 {
            let seam = Path(roundedRect:seat.insetBy(dx:-0.4,dy:-0.4),cornerRadius:d/2)
            g.stroke(seam,with:.color(blue.opacity(min(1,abs(lift)*1.5))),lineWidth:3)
            g.stroke(seam,with:.color(.cyan.opacity(abs(lift))),lineWidth:1.2)
        }
        let light = Color(red:0.93,green:0.96,blue:1)
        let dark = Color(red:0.22,green:0.25,blue:0.29)
        func metal(_ rect:CGRect,_ horizontal:Bool,_ colors:[Color]) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors:colors),startPoint:rect.origin,endPoint:CGPoint(x:horizontal ? rect.minX : rect.maxX,y:horizontal ? rect.maxY : rect.minY))
        }
        g.fill(rim,with:metal(b,true,[light,grey(0.48),light,dark,grey(0.75)]))
        var rails = g
        rails.clip(to:rim)
        for y in [b.minY,f.face.maxY] {
            let bar = CGRect(x:b.minX,y:y,width:b.width,height:f.face.minY-b.minY)
            rails.fill(Path(bar),with:metal(bar,true,[.white,grey(0.78),light,dark,grey(0.84)]))
        }
        for x in [b.minX,f.face.maxX] {
            let bar = CGRect(x:x,y:b.minY,width:f.face.minX-b.minX,height:b.height)
            rails.fill(Path(bar),with:metal(bar,false,[light,grey(0.63),light,dark]))
        }
        let panel = Path(roundedRect:f.face,cornerRadius:2)
        g.stroke(panel,with:.color(.black.opacity(0.8)),lineWidth:1.6)
        g.fill(panel,with:.color(grey(lift < 0 ? 0.018 : 0.055)))
        let len = side ? b.height : b.width
        let lock = len - d*1.85
        for row in 0...1 {
            let cross = row == 0 ? f.rail/2 : (side ? b.width : b.height)-f.rail/2
            let stop = row == 0 ? len-d-4 : lock-d*1.35
            let first = d+4
            if stop >= first {
                let n = max(1,Int((stop-first)/(d*2.6))+1)
                for j in 0..<n {
                    let along = n == 1 ? (first+stop)/2 : first+(stop-first)*CGFloat(j)/CGFloat(n-1)
                    let x = b.minX+(side ? cross : along)
                    let y = b.minY+(side ? along : cross)
                    let a = f.rail*0.43
                    let rivet = CGRect(x:x-a,y:y-a,width:a*2,height:a*2)
                    g.fill(Path(ellipseIn:rivet),with:metal(rivet,true,[.black,dark,.white]))
                    g.fill(Path(ellipseIn:rivet.insetBy(dx:0.7,dy:0.7)),with:metal(rivet,true,[light,grey(0.5),dark]))
                    g.fill(Path(ellipseIn:CGRect(x:x-0.6,y:y-0.6,width:1.2,height:1.2)),with:.color(.black))
                }
            }
        }
        for x in [b.minX,b.maxX-d] {
            for y in [b.minY,b.maxY-d] {
                let rect = CGRect(x:x,y:y,width:d,height:d)
                let ball = Path(roundedRect:rect,cornerRadius:d*0.41)
                g.stroke(ball,with:.color(.black.opacity(0.88)),lineWidth:1.5)
                g.fill(ball,with:.radialGradient(Gradient(colors:[.white,light,grey(0.64),dark,grey(0.78),dark]),center:CGPoint(x:x+d*0.31,y:y+d*0.24),startRadius:0,endRadius:d*0.92))
            }
        }
        var latch = g
        latch.translateBy(x:side ? b.maxX-f.rail/2 : b.minX+lock,y:side ? b.minY+lock : b.maxY-f.rail/2)
        if side { latch.rotate(by:.degrees(90)) }
        latch.scaleBy(x:d/7.3,y:d/7.3)
        let plate = CGRect(x:-6.4,y:-3.35,width:12.8,height:6.7)
        let housing = Path(roundedRect:plate,cornerRadius:1.6)
        latch.stroke(housing,with:.color(.black),lineWidth:1.2)
        latch.fill(housing,with:metal(plate,true,[.white,dark,.black,grey(0.6)]))
        latch.fill(Path(roundedRect:plate.insetBy(dx:1,dy:0.9),cornerRadius:1),with:.color(lift > 0 ? blue : .black))
        latch.rotate(by:.degrees(Double(lift)*88))
        for _ in 0...1 {
            var wing = Path()
            wing.addLines([CGPoint(x:0,y:-0.9),CGPoint(x:4.6,y:-2.15),CGPoint(x:4.6,y:2.15),CGPoint(x:0,y:0.9)])
            wing.closeSubpath()
            latch.stroke(wing,with:.color(.black),lineWidth:0.9)
            latch.fill(wing,with:metal(wing.boundingRect,true,[.white,light,grey(0.52)]))
            latch.rotate(by:.degrees(180))
        }
        latch.fill(Path(ellipseIn:CGRect(x:-1.2,y:-1.2,width:2.4,height:2.4)),with:.color(light))
    }

}
