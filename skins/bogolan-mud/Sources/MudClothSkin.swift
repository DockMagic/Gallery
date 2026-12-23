import DockMagicKit
import SwiftUI

private func dye(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct MudClothSkin: DockSkin {
    let id = "mud-cloth"
    let name = "Mud Cloth"
    var shell: SkinShell { SkinShell(material: true, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: dye(0x261409), secondaryText: dye(0x42240f), separator: dye(0x603619))
    }
    func background(_ c: SkinContext) -> some View { Cloth(c: c) }
}

private struct Cloth: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    var body: some View {
        let size = CGSize(width:MudFrame.dimension(c.size.width),height:MudFrame.dimension(c.size.height))
        let bounds = local(CGRect(origin:.zero,size:size))
        let tiles = c.tiles.map(local)
        let focus = c.pressedIndex ?? c.hoveredIndex
        LinearGradient(colors:[dye(0xeab569),dye(0xffdfa2),dye(0xe2a85b)],
                       startPoint:side ? .leading : .top,endPoint:side ? .trailing : .bottom)
        .frame(width:size.width,height:size.height)
        .overlay(alignment:.topLeading) {
            Canvas(opaque:true) { g,_ in
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                let h = bounds.height
                let w = bounds.width
                func wash(_ rect: CGRect, _ colors: [Int], across: Bool = false, radius: CGFloat = 0) {
                    let end = across ? CGPoint(x:rect.maxX,y:rect.minY) : CGPoint(x:rect.minX,y:rect.maxY)
                    g.fill(Path(roundedRect:rect,cornerRadius:radius),with:.linearGradient(Gradient(colors:colors.map(dye)),startPoint:rect.origin,endPoint:end))
                }
                wash(bounds,[0xeab569,0xfbd592,0xf6ca81,0xf4c77e,0xe2a85b])
                for (i,r) in tiles.enumerated() where MudFrame.valid(r) {
                    let face = r.insetBy(dx:-0.7,dy:0)
                    wash(face,[0xa56228,0xf1c77e,0xffe2ab,0xffe2ab,0xf7d395,0xb47030],radius:3)
                    wash(face.insetBy(dx:0,dy:1.4),[0xffe7b2,i%2 == 0 ? 0xffdfa2 : 0xfbd999,0xf2c581],radius:2)
                }
                // Folded hems continue through the control area.
                let hem = max(3.7,min(10,tiles.first(where:MudFrame.valid)?.minY ?? 5))
                for y in [CGFloat.zero,h-hem] {
                    wash(CGRect(x:0,y:y,width:w,height:hem),[0x673815,0xf5bc62,0xfed890,0xe5a452,0x88451d])
                }
                for (i,r) in tiles.enumerated() where MudFrame.valid(r) {
                    let gap = i == 0 ? r.minX-(c.pinButton.map { local($0).maxX } ?? 0) : r.minX-tiles[i-1].maxX
                    let x = r.minX-gap/2
                    join(&g,x,h,min(9,gap),i)
                    if i == tiles.count-1 { join(&g,r.maxX+3,h,6,i+1) }
                }
                for x in [CGFloat.zero,w-4] {
                    wash(CGRect(x:x,y:0,width:4,height:h),[0x51270f,0xe5a14a,0x944b20,0x482411],across:true)
                }
                for (button,control) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    guard let button, MudFrame.valid(button) else { continue }
                    let b = local(button)
                    let down = c.pressedControl == control
                    let hot = c.hoveredControl == control
                    let tone = down ? 0xd79c54 : (hot ? 0xffeabc : 0xffdfa1)
                    g.fill(Path(roundedRect:b,cornerRadius:4),with:.color(dye(tone)))
                }
                let buttons = [c.addButton,c.settingsButton].compactMap { $0 }.filter(MudFrame.valid).map(local)
                if let b = buttons.first {
                    let zone = buttons.reduce(b) { $0.union($1) }
                    let limit = c.separator.map { local($0).maxX } ?? tiles.last?.maxX ?? 0
                    let start = max(limit+2,(tiles.last?.maxX ?? 0)+7)
                    for x in [zone.minX-9,w-12] where x >= start && (x+7 < zone.minX || x > zone.maxX+1) {
                        var pen = g
                        pen.translateBy(x:x+7,y:5)
                        pen.rotate(by:.degrees(90))
                        motifs(&pen,h-10,7,Int(x),0,1,0,false)
                    }
                    let depth = min(9,zone.minY-2,h-zone.maxY-2)
                    if depth >= 3 {
                        for row in 0...1 {
                            var pen = g
                            pen.translateBy(x:zone.minX,y:row == 0 ? 1 : h-1)
                            pen.scaleBy(x:1,y:row == 0 ? 1 : -1)
                            motifs(&pen,zone.width,depth,19+row,row,1,0,false)
                        }
                    }
                }
                if let pin = c.pinButton.map(local), MudFrame.valid(pin) {
                    for y in [CGFloat(3),pin.maxY+3] {
                        var pen = g
                        pen.translateBy(x:pin.midX+4,y:y)
                        pen.rotate(by:.degrees(90))
                        motifs(&pen,min(pin.minY,h-pin.maxY)-6,8,Int(y),0,1,0,false)
                    }
                }
                // Uneven yarn and intermittent pale floats.
                var rng = Yarn(seed:93)
                for k in 0..<2 {
                    var threads = Path()
                    for j in 0..<Int(w/1.45) {
                        let x = CGFloat(j)*1.45+rng.next()*0.55
                        let y = rng.next()*h
                        threads.addRect(CGRect(x:x,y:y*0.45,width:0.58,height:h*0.55))
                    }
                    for j in 0..<Int(h/1.6) {
                        let y = CGFloat(j)*1.6+rng.next()*0.45
                        var x = rng.next()*5
                        while x < w {
                            threads.addRect(CGRect(x:x,y:y,width:2+rng.next()*9,height:0.65))
                            x += 9+rng.next()*9
                        }
                    }
                    g.fill(threads,with:.color(k == 0 ? .black.opacity(0.074) : .white.opacity(0.22)))
                }
                // Draw a complete still frame even before a hover view mounts.
                for (i,r) in tiles.enumerated() where MudFrame.valid(r) {
                    var pen = g
                    pen.translateBy(x:r.minX-1,y:0)
                    if side {
                        pen.translateBy(x:0,y:h)
                        pen.scaleBy(x:1,y:-1)
                    }
                    Border(length:r.width+2,height:h,margin:MudFrame.depth(r.minY,side),
                           side:side,seed:i,time:1,pressure:0,fresh:false).draw(&pen)
                }
            }.frame(width:size.width,height:size.height)
        }
        .overlay(alignment:.topLeading) {
            if let i = focus, tiles.indices.contains(i), MudFrame.valid(tiles[i]) {
                let r = tiles[i]
                Painting(length:r.width+2,height:bounds.height,margin:MudFrame.depth(r.minY,side),side:side,seed:i,
                         active:c.hoveredIndex == i,preview:c.isPreview,down:c.pressedIndex == i)
                    .id(i)
                    .frame(width:r.width+2,height:bounds.height)
                    .rotationEffect(.degrees(side ? 90 : 0))
                    .position(x:side ? bounds.midY : r.midX,y:side ? r.midX : bounds.midY)
            }
        }
    }
}

private struct Yarn {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 48)/65536
    }
}

private func join(_ g: inout GraphicsContext,_ x:CGFloat,_ h:CGFloat,_ width:CGFloat,_ i:Int) {
    guard x.isFinite, width >= 3 else { return }
    let r = CGRect(x:x-width/2,y:0,width:width,height:h)
    // Flat strip ends share the cloth's yarn overlay.
    g.fill(Path(r),with:.color(dye(0xeac17c)))
    g.fill(Path(CGRect(x:x,y:0,width:width/2,height:h)),with:.color(dye(0xf0c785)))
    var rng = Yarn(seed:UInt64(i+17))
    var groove = Path()
    groove.move(to:CGPoint(x:x,y:0))
    var y:CGFloat = 0
    while y < h {
        y = min(h,y+3+4*rng.next())
        groove.addLine(to:CGPoint(x:x+0.55*(rng.next()-0.5),y:y))
    }
    g.stroke(groove,with:.color(dye(0x55341f)),lineWidth:1.1)
    y = 5+rng.next()*6
    while y < h-4 {
        let reach = min(2.6,width*0.36)
        var thread = Path()
        thread.move(to:CGPoint(x:x-reach*(0.72+0.28*rng.next()),y:y))
        thread.addQuadCurve(to:CGPoint(x:x+reach,y:y+3.6*rng.next()-1.8),
                            control:CGPoint(x:x,y:y+1.4*rng.next()-0.7))
        g.stroke(thread,with:.color(dye(0xffe5b5)),style:StrokeStyle(lineWidth:1.35,lineCap:.round))
        y += 10+rng.next()*9
    }
}

enum MudFrame {
    static func dimension(_ value:CGFloat) -> CGFloat {
        value.isFinite ? min(32768,max(0,value)) : 0
    }
    static func valid(_ rect:CGRect) -> Bool {
        !rect.isEmpty && abs(rect.midX) <= 65536 && abs(rect.midY) <= 65536 &&
            rect.width <= 32768 && rect.height <= 32768
    }
    static func depth(_ margin:CGFloat,_ side:Bool) -> CGFloat {
        max(0,min(side ? 9 : 8,margin+(side ? 3.5 : 0.5)))
    }
    static func column(_ length:CGFloat,_ side:Bool) -> CGFloat { side ? 4.9 : (length < 85 ? 4.4 : 3.1) }
    static func groups(_ length:CGFloat) -> Int { max(1,Int((length/38).rounded())) }
}

struct MudTiming {
    static func pigment(_ wet:CGFloat,_ base:CGFloat) -> (CGFloat,CGFloat,CGFloat) {
        let matte = base*(1-wet)
        return (matte+wet*90/255,matte*0.63+wet*47/255,matte*0.39+wet*20/255)
    }

    static func phase(_ time:CGFloat,_ location:CGFloat) -> CGFloat {
        min(1,max(0,(time-0.58*location)/0.42))
    }
}

private struct Painting: View {
    let length,height,margin: CGFloat
    let side: Bool
    let seed:Int
    let active,preview,down:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var time:CGFloat = 0
    var body: some View {
        let t:CGFloat = !active || reduced ? 1 : (preview ? 0.51 : time)
        Border(length:length,height:height,margin:margin,side:side,seed:seed,time:t,pressure:down ? 1 : 0,
               fresh:active).animation(reduced ? nil : .easeOut(duration:0.18),value:down)
            .onAppear {
                if active && !preview && !reduced {
                    withAnimation(.linear(duration:2.5)) { time = 1 }
                }
            }
    }
}

private struct Border: View, Animatable {
    let length,height,margin:CGFloat
    let side: Bool
    let seed:Int
    var time,pressure:CGFloat
    let fresh:Bool
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(time,pressure) }
        set { time = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in draw(&g) }
    }
    func draw(_ g:inout GraphicsContext) {
        let column = MudFrame.column(length,side)
        for row in 0...1 {
            var pen = g
            pen.translateBy(x:column+0.5,y:row == 0 ? 1 : height-1)
            pen.scaleBy(x:1,y:row == 0 ? 1 : -1)
            motifs(&pen,length-2*column-1,margin,seed*13+row,row,time,pressure,fresh)

            var cross = g
            cross.translateBy(x:row == 0 ? column : length,y:margin+3)
            cross.rotate(by:.degrees(90))
            motifs(&cross,height-2*margin-6,column,seed*19+row,row,time,pressure,fresh,end:row)
        }
    }
}

// Each line is drawn in its own coordinates, including the two returns at the seams.
private func motifs(_ g:inout GraphicsContext,_ length:CGFloat,_ depth:CGFloat,_ seed:Int,
                    _ row:Int,_ time:CGFloat,_ pressure:CGFloat,_ fresh:Bool,end:Int? = nil) {
    guard length >= 8, depth >= 3 else { return }
    var rng = Yarn(seed:UInt64(truncatingIfNeeded:seed &+ 87))
    let groups = end == nil ? MudFrame.groups(length) : 1
    var start: CGFloat = 0
    for j in 0..<groups {
        let kind = end != nil ? 1+(seed%2) : ((j+row)%2 == 0 ? 0 : 1+(seed/2+j/2)%2)
        let stop = j+1 == groups ? length : length*(CGFloat(j+1)+rng.next()*0.23-0.115)/CGFloat(groups)
        let span = stop-start
        let pitch: CGFloat = end != nil ? 13 : (kind == 0 ? 17 : 11)
        let count = max(1,Int((span/pitch).rounded()))
        let step = span/CGFloat(count)
        for k in 0..<count {
            let x = start+CGFloat(k)*step
            let loc = end.map { CGFloat($0)*0.88+0.12*x/length } ?? (0.08+0.84*x/length)
            let t = max(pressure,MudTiming.phase(time,loc))
            let wet = min(1,(1-t)*1.55)
            let growth = min(1,t*3.6)
            let weight = rng.next()
            let tall = (kind == 2 ? 0.64 : 0.81)+weight*(kind == 2 ? 0.34 : 0.17)
            let shift = (1-tall)*rng.next()
            func point(_ u:CGFloat,_ v:CGFloat) -> CGPoint {
                CGPoint(x:x+step*u,y:depth*(shift+v*tall))
            }
            var vertices:[CGPoint] = []
            if kind == 0 {
                let apex = 0.33+0.31*rng.next()
                let thick = 0.44+0.26*rng.next()
                vertices = [point(0,0.93),point(apex-0.07,0),point(apex+0.07,0.03),
                            point(1,0.98),point(0.75-weight*0.09,1),point(apex,thick),point(0.22+weight*0.12,1)]
            } else if kind == 1 {
                let lean = 0.14+0.27*rng.next()
                let a = 0.05+0.13*rng.next()
                let b = min(0.96-lean,a+0.32+0.23*weight)
                vertices = [point(a,0.94),point(a+lean,0.01),point(b+lean,0.08),point(b,1)]
            } else {
                let radius = min(0.39,depth*tall*(end == nil ? 0.57 : 0.72)/step)
                let cx = 0.41+0.18*rng.next()
                for n in 0..<12 {
                    let angle = CGFloat(n)*CGFloat.pi/6
                    vertices.append(point(cx+radius*cos(angle)*(0.78+0.25*rng.next()),0.5+sin(angle)*0.48))
                }
            }
            var p = Path()
            guard var last = vertices.last else { continue }
            p.move(to:last)
            for v in vertices {
                let n = max(1,Int(hypot(v.x-last.x,v.y-last.y)/1.1))
                for i in 1..<n {
                    let f = CGFloat(i)/CGFloat(n)
                    let y = last.y+(v.y-last.y)*f+0.89*(rng.next()-0.5)
                    p.addLine(to:CGPoint(x:last.x+(v.x-last.x)*f,y:min(depth,max(0,y))))
                }
                p.addLine(to:v)
                last = v
            }
            p.closeSubpath()
            let tone = rng.next()
            let dry = 0.075+0.19*tone
            let base = fresh ? 0.025+0.045*tone : dry
            let (red,green,blue) = MudTiming.pigment(wet,base)
            let ink = Color(red:red,green:green,blue:blue)
            var brush = g
            if growth < 1 {
                brush.fill(p,with:.color(Color(red:dry,green:dry*0.63,blue:dry*0.39)))
                brush.clip(to:Path(CGRect(x:x,y:0,width:step*growth,height:depth)))
            }
            brush.fill(p,with:.color(ink))
            if fresh || pressure > 0 {
                brush.clip(to:Path(CGRect(x:0,y:0,width:length,height:depth)))
                let width = (fresh ? 0.52 : 0)+wet*growth*1.22+pressure*2.9
                brush.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:width,lineJoin:.round))
            }
            if wet > 0 && growth > 0 {
                let box = p.boundingRect
                let start = CGPoint(x:box.midX-box.width*0.12,y:box.minY+box.height*0.32)
                let glint = Path { q in
                    q.move(to:start)
                    q.addLine(to:CGPoint(x:start.x+min(1.85,box.width*0.26),y:start.y-0.35))
                }
                brush.clip(to:p)
                brush.stroke(glint,with:.color(dye(0xffddad).opacity(0.76*wet)),
                             style:StrokeStyle(lineWidth:0.65,lineCap:.round))
            }
        }
        start = stop
    }
}
