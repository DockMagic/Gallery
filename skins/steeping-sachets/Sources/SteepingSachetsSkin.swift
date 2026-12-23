import DockMagicKit
import SwiftUI

struct SteepingSachetsSkin: DockSkin {
    let id = "steeping-sachets"
    let name = "Steeping Sachets"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .orange.opacity(0.12),
                   text: ink, secondaryText: Color(red: 0.31, green: 0.17, blue: 0.09), separator: ink.opacity(0.6))
    }
    func background(_ c: SkinContext) -> some View { Wrapper(c: c) }
}
private let ink = Color(red: 0.19, green: 0.085, blue: 0.035)

func steep(_ seconds: Double) -> Double {
    let x = min(1, max(0, seconds / 3.2))
    return x*x*(3-2*x)
}

struct Wrapper: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Canvas { g,size in
                paper(&g, size, side)
                for (i,t) in c.tiles.enumerated() {
                    let bag = Bag(t,side,i)
                    bag.draw(&g)
                    if c.hoveredIndex != i && c.pressedIndex != i { bag.thread(&g,0) }
                }
                for (rect,key) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let r = rect {
                        let p = Path(ellipseIn:r.insetBy(dx:0.3,dy:0.3))
                        g.stroke(p,with:.color(.white.opacity(0.55)),lineWidth:2)
                        g.fill(p,with:.color(c.pressedControl == key ? .orange : cream.opacity(c.hoveredControl == key ? 0.98 : 0.61)))
                        g.stroke(p,with:.color(ink.opacity(0.66)),lineWidth:1)
                    }
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                let bag = Bag(c.tiles[i],side,i)
                Infusion(bag:bag,c:c,still:c.isPreview || reduced,down:c.pressedIndex == i)
                    .frame(width:bag.r.width,height:bag.r.height)
                    .offset(x:bag.r.minX,y:bag.r.minY).id(i)
            }
        }
    }
}

struct Infusion: View {
    let bag: Bag
    let c: SkinContext
    let still, down: Bool
    @State private var start = Date()
    var body: some View {
        if still { paint(1.95) }
        else {
            DMAnimation(c,fps: 9) { _ in
                paint(max(0,Date().timeIntervalSince(start)))
            }
        }
    }
    func paint(_ time: Double) -> some View {
        Canvas { g,_ in render(&g,time) }
    }
    func render(_ g:inout GraphicsContext,_ time:Double) {
            let r = bag.r
            g.translateBy(x:-r.minX,y:-r.minY)
            let f = down ? 1 : steep(time)
            g.drawLayer { layer in
                layer.clip(to:bag.outline)
                if down { layer.stroke(bag.outline,with:.color(ink.opacity(0.52)),lineWidth:5) }
                for edge in 0..<4 {
                    var wash = layer
                    let horizontal = edge % 2 == 0
                    wash.translateBy(x:edge == 1 || edge == 2 ? r.maxX:r.minX,
                                     y:edge >= 2 ? r.maxY:r.minY)
                    wash.rotate(by:.degrees(Double(edge)*90))
                    let length = horizontal ? r.width:r.height
                    let width = horizontal ? r.height:r.width
                    let phase = time*0.69 + Double(edge)*2.37
                    let reach = min(width*0.58, max(34,length*1.28))
                    let samples = max(12,Int(length/4))
                    var front = [CGFloat]()
                    for j in 0...samples {
                        let x = length*CGFloat(j)/CGFloat(samples)
                        let wave = 0.31*sin(x/14+phase) + 0.17*cos(x/7-phase*0.73)
                        let swell = 0.85 + wave + 0.13*sin(x/4.8+phase*1.3)
                        front.append(3 + reach*(0.13+0.86*f)*swell)
                    }
                    // Nested wash contours feather the entire edge without isolated spots.
                    for k in 1...18 {
                        let depth = CGFloat(k)/15
                        var p = Path()
                        p.move(to:pt(0,0))
                        for j in 0...samples {
                            p.addLine(to:pt(length*CGFloat(j)/CGFloat(samples),depth*front[j]))
                        }
                        p.addLine(to:pt(length,0))
                        p.closeSubpath()
                        let tea = Color(red:0.93,green:0.39+0.19*depth,blue:0.018)
                        let strength = (down ? 0.09:0.068)*(edge == 2 ? 1.24:0.91)
                        wash.fill(p,with:.color(tea.opacity(strength*(1.15-0.56*depth))))
                    }
                }
                layer.fill(Path(r),with:.linearGradient(Gradient(colors:[ink.opacity(down ? 0.45 : 0.24),.clear]),startPoint:pt(r.midX,r.maxY),endPoint:pt(r.midX,r.maxY-6)))
            }
            bag.thread(&g,down ? 1 : steep(time*1.65))
    }
}

let cream = Color(red:1,green:0.96,blue:0.83)
func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
func line(_ points:[CGPoint])->Path {
    var p = Path()
    p.addLines(points)
    return p
}
struct Grain {
    var seed: UInt64
    mutating func next()->CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}
func paper(_ g:inout GraphicsContext,_ s:CGSize,_ side:Bool) {
    g.drawLayer { d in
        if side { d.translateBy(x:s.width,y:0); d.rotate(by:.degrees(90)) }
        let w = side ? s.height:s.width, h = side ? s.width:s.height
        let bounds = CGRect(x:0,y:0,width:w,height:h)
        d.fill(Path(bounds),with:.linearGradient(Gradient(colors:[Color(red:0.69,green:0.405,blue:0.19),Color(red:0.89,green:0.68,blue:0.43),Color(red:0.68,green:0.4,blue:0.18)]),startPoint:.zero,endPoint:pt(0,h)))
        var rng = Grain(seed:284)
        var tear = [pt(0,5.5)]
        var x:CGFloat = 0
        while x<w {
            x += 1.2+rng.next()*3
            tear.append(pt(x,5.45+(rng.next()-0.5)*1.1))
        }
        let strip = line([pt(0,0)] + tear + [pt(w,0)])
        d.fill(strip,with:.linearGradient(Gradient(colors:[ink.opacity(0.54),.clear,cream.opacity(0.52)]),startPoint:.zero,endPoint:pt(0,5.6)))
        d.stroke(line(tear),with:.color(ink.opacity(0.6)),lineWidth:2)
        d.stroke(line(tear),with:.color(cream),lineWidth:1.25)
        let holes = line([pt(4,2.7),pt(w-13,2.7)])
        d.stroke(holes,with:.color(ink.opacity(0.85)),style:StrokeStyle(lineWidth:1.35,lineCap:.round,dash:[4,3.4]))
        let tab = line([pt(w-19,5.6),pt(w-11,0),pt(w-5,1),pt(w-9,8)])
        d.fill(tab,with:.linearGradient(Gradient(colors:[ink,cream,.white,Color.brown]),startPoint:pt(w-16,2),endPoint:pt(w-8,7)))
        for j in 0..<4 {
            var fibers = Path()
            for _ in 0..<Int(w*h/21) {
                let x = rng.next()*w,y = rng.next()*h
                fibers.move(to:pt(x,y))
                fibers.addLine(to:pt(x+0.4+rng.next()*4,y+rng.next()*3-1.5))
            }
            d.stroke(fibers,with:.color((j%2==0 ? ink:cream).opacity(0.21)),lineWidth:j<2 ? 0.45:0.95)
        }
        d.stroke(Path(bounds),with:.color(ink.opacity(0.46)),lineWidth:2)
    }
}
struct Bag {
    let r:CGRect
    let side:Bool
    let index:Int
    init(_ tile:CGRect,_ vertical:Bool,_ i:Int) {
        side = vertical
        index = i
        var frame = tile.insetBy(dx:vertical ? 3 : -2.35,dy:vertical ? -1.15 : -1.1)
        if !vertical {
            frame.origin.y += 2.45
            frame.size.height -= 2.45
        }
        r = frame
    }
    var sealWidth:CGFloat { side && r.height < 46 ? 5.05:5.6 }
    var fold:CGFloat { side ? (r.height < 46 ? 2.45:3.8):3.8 }
    var topSeam:CGFloat { r.minY + fold + sealWidth }
    var bottomSeam:CGFloat { r.maxY - sealWidth }
    var outline:Path {
        let l=r.minX,u=r.minY,b=r.maxY,h=r.maxX
        let cut = min(side ? 10:9,r.width*0.23)
        var p = line([pt(l,b-1),pt(l,b-4)])
        let waist:CGFloat = side ? 1.1:1.9
        p.addQuadCurve(to:pt(l,u+cut),control:pt(l+waist,r.midY))
        for point in [pt(l+cut,u),pt(h-cut,u),pt(h,u+cut)] { p.addLine(to:point) }
        p.addQuadCurve(to:pt(h,b-4),control:pt(h-waist,r.midY))
        for point in [pt(h,b-1),pt(h-1,b),pt(l+1,b)] { p.addLine(to:point) }
        p.closeSubpath()
        return p
    }
    func draw(_ g:inout GraphicsContext) {
        let l=r.minX,u=r.minY,b=r.maxY,h=r.maxX
        g.stroke(outline,with:.color(ink.opacity(0.26)),lineWidth:3)
        g.drawLayer { d in
            d.clip(to:outline)
            d.fill(Path(r),with:.linearGradient(Gradient(colors:[cream,.white,cream,cream]),startPoint:pt(l,u),endPoint:pt(l,b)))
            var rng = Grain(seed:UInt64(index+7))
            for j in 0..<2 {
                var mesh = Path()
                var x = l-r.height
                while x<h+r.height {
                    mesh.move(to:pt(x,u))
                    mesh.addLine(to:pt(x+(j==0 ? 1 : -1)*r.height*0.65,b))
                    x += 1.35+rng.next()*0.35
                }
                d.stroke(mesh,with:.color(ink.opacity(0.095)),lineWidth:0.55)
            }
            // A rounded belly between two compressed long edges.
            let edge = 5.0 / (side ? r.width : r.height-fold)
            let shade = Gradient(stops:[
                .init(color:ink.opacity(0.31), location:0),
                .init(color:ink.opacity(0.105), location:edge*0.52),
                .init(color:ink.opacity(0.025), location:edge),
                .init(color:.white.opacity(0.21), location:0.46),
                .init(color:ink.opacity(0.04), location:1-edge),
                .init(color:ink.opacity(0.16), location:1-edge*0.53),
                .init(color:ink.opacity(0.36), location:1)])
            d.fill(Path(r),with:.linearGradient(shade,startPoint:pt(l,u+fold),
                                                  endPoint:side ? pt(h,u+fold):pt(l,b)))
            for sign:CGFloat in [1,-1] {
                let start = sign > 0 ? l:h
                func curled(_ inset:CGFloat,_ y:CGFloat,_ angle:Double,_ density:Double) {
                    var leaf = d
                    leaf.translateBy(x:start+sign*inset,y:y)
                    leaf.scaleBy(x:sign,y:1)
                    leaf.rotate(by:.degrees(angle+Double(rng.next())*13-6.5))
                    leaf.scaleBy(x:0.78+0.28*rng.next(),y:1.14+0.22*rng.next())
                    var blade = Path()
                    blade.move(to:pt(-4.6,1.3))
                    blade.addCurve(to:pt(4.7,-1.6),control1:pt(-3,-3.9),control2:pt(2.1,0.4))
                    blade.addCurve(to:pt(-4.6,1.3),control1:pt(2.5,2.8),control2:pt(-1,2.6))
                    leaf.fill(blade,with:.color(Color(red:0.27,green:0.22,blue:0.08).opacity(density*1.32)))
                    var curl = Path()
                    curl.move(to:pt(-4.4,1.1))
                    curl.addQuadCurve(to:pt(3,-0.5),control:pt(-2,-0.6))
                    leaf.stroke(curl,with:.color(cream.opacity(0.62)),lineWidth:0.6)
                }
                let base = side ? bottomSeam:b
                let offset = side ? 0.0:sealWidth
                curled(offset+4.9,base-2.75,3,0.46)
                curled(offset+1.55,base-6.2,-54,0.38)
                if r.width > 58 { curled(offset+13+rng.next()*3,base-2.25,26,0.35) }
                if r.height > 46 || !side {
                    curled(side ? 2.6:5.25,r.midY+rng.next()*4,95,0.33)
                }
                curled(side ? 3.2:10.6,side ? topSeam+2:u+fold+1.85,side ? -51:2,0.31)
            }
            let band = CGRect(x:l,y:u,width:r.width,height:fold)
            d.fill(Path(band),with:.linearGradient(Gradient(colors:[.white,cream,Color(red:0.8,green:0.65,blue:0.43)]),startPoint:pt(l,u),endPoint:pt(l,u+fold)))
            d.stroke(line([pt(l,u+fold),pt(h,u+fold)]),with:.color(ink.opacity(0.36)),lineWidth:0.7)
            var x=l+6
            while x<h-5 {
                let y=u+fold*0.53
                d.stroke(line([pt(x,y),pt(x+3+rng.next()*2,y-0.5)]),with:.color(ink.opacity(0.62)),style:StrokeStyle(lineWidth:1,lineCap:.round))
                x += 6+rng.next()*2
            }
            for edge in [l,h] {
                let sign:CGFloat = edge == l ? 1:-1
                let tip = pt(edge+sign*10,u)
                let foot = pt(edge,u+10)
                let flap = pt(edge+sign*9,u+fold+1)
                d.fill(line([tip,foot,flap]),with:.linearGradient(Gradient(colors:[cream,ink.opacity(0.29)]),startPoint:tip,endPoint:foot))
                d.stroke(line([foot,flap,tip]),with:.color(ink.opacity(0.38)),lineWidth:0.8)
            }
            for end in [false,true] {
                d.drawLayer { seal in
                    if side {
                        seal.translateBy(x:l,y:end ? b:u+fold)
                        seal.scaleBy(x:1,y:end ? -1:1)
                    } else {
                        seal.translateBy(x:end ? h:l,y:u)
                        seal.rotate(by:.degrees(90))
                        seal.scaleBy(x:1,y:end ? 1:-1)
                    }
                    let length = side ? r.width:r.height
                    let depth = sealWidth
                    var x:CGFloat = 0
                    while x<length {
                        let step = 4.1+rng.next()*1.65
                        let rib = line([pt(x,0),pt(x+step,0),pt(x+step*0.79,depth),pt(x+0.75,depth)])
                        let colors = [ink.opacity(0.71),cream.opacity(0.76),.white.opacity(0.68),Color.brown.opacity(0.52)]
                        seal.fill(rib,with:.linearGradient(Gradient(colors:colors),startPoint:pt(x,0),endPoint:pt(x+step,0)))
                        x += step
                    }
                    let crease = line([pt(0,depth-0.45),pt(length,depth-0.45)])
                    seal.stroke(crease,with:.color(ink.opacity(0.49)),lineWidth:0.85)
                    if side && r.height < 46 {
                        let light = Gradient(colors:[cream.opacity(0.92),cream.opacity(0)])
                        seal.fill(Path(CGRect(x:0,y:0,width:length,height:depth)),
                                  with:.radialGradient(light,center:pt(length/2,depth+1),startRadius:1,endRadius:10))
                    }
                }
            }
        }
        g.stroke(outline,with:.color(ink.opacity(0.56)),lineWidth:0.8)
    }
    var tagAnchor:CGPoint {
        if side || r.width < 75 { return pt(r.maxX-9,r.minY+5.2) }
        return pt(r.midX+min(16,r.width*0.1),r.minY+5.15)
    }
    func thread(_ g:inout GraphicsContext,_ f:CGFloat) {
        let y=r.minY, x=r.midX
        let h=r.maxX, l=r.minX, b=r.maxY
        let slack = 1-f
        let corner = min(side ? 10:9,r.width*0.23)
        let outer = h-1.2
        var p = Path()
        p.move(to:pt(x,y+1.45))
        let neck = y+corner
        let anchor = tagAnchor
        let tip = pt(outer+(anchor.x-outer)*slack,neck+(anchor.y-neck)*slack)
        p.addCurve(to:tip,control1:pt(x+(tip.x-x)*0.34,y+1.45+slack*9),
                   control2:pt(tip.x-5,y+1.45+slack*0.5))
        var border = line([pt(outer,neck),pt(h-1.85,r.midY+3),pt(outer,b-2),
                           pt(h-3,b-1.3),pt(l+2,b-1.3),pt(l+1.85,r.midY),
                           pt(l+1.2,y+corner),pt(l+corner,y+1.45),pt(x,y+1.45)])
        border = border.trimmedPath(from:0,to:f)
        p.addPath(border)
        let style = StrokeStyle(lineWidth:1.45,lineCap:.round,lineJoin:.round)
        var shadow = g
        shadow.translateBy(x:0.15,y:0.65)
        shadow.stroke(p,with:.color(ink.opacity(0.79)),style:StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round))
        g.stroke(p,with:.color(cream),style:style)
        g.stroke(p,with:.color(ink.opacity(0.22)),style:StrokeStyle(lineWidth:1,dash:[0.6,2]))
        if slack > 0 {
            var tag = g
            tag.translateBy(x:tip.x,y:tip.y)
            tag.rotate(by:.degrees(index%2 == 0 ? -19:-28))
            tag.scaleBy(x:slack,y:slack)
            let cut = line([pt(-1.7,-1.25),pt(1.7,-1.25),pt(3.6,0.6),pt(3.6,7),
                            pt(-3.6,7),pt(-3.6,0.6),pt(-1.7,-1.25)])
            var cast = tag
            cast.translateBy(x:0.4,y:1)
            cast.fill(cut,with:.color(ink.opacity(0.41)))
            let kraft = Gradient(colors:[Color(red:0.94,green:0.76,blue:0.48),Color(red:0.68,green:0.39,blue:0.15)])
            tag.fill(cut,with:.linearGradient(kraft,startPoint:pt(-3,0),endPoint:pt(3,7)))
            tag.stroke(cut,with:.color(ink.opacity(0.78)),lineWidth:0.7)
            let eye = Path(ellipseIn:CGRect(x:-1,y:-0.2,width:2,height:2))
            tag.stroke(eye,with:.color(cream),lineWidth:0.8)
            tag.fill(eye,with:.color(ink))
        }
        let staple = CGRect(x:x-4,y:y+0.6,width:8,height:2.8)
        g.fill(Path(roundedRect:staple,cornerRadius:0.8),with:.linearGradient(Gradient(colors:[ink,.white,ink]),startPoint:pt(x,y),endPoint:pt(x,y+3.4)))
    }
}


