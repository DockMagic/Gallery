import DockMagicKit
import SwiftUI

struct MizuhikiCordsSkin: DockSkin {
    let id = "mizuhiki-cords"
    let name = "Mizuhiki Cords"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: ink(0x100e0c),
                   secondaryText: ink(0x38302c), separator: ink(0x856748))
    }
    func background(_ c: SkinContext) -> some View { Wrapping(c: c) }
}

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
private func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }

struct Binding {
    let start, end, depth, gap: CGFloat
    let side: Bool
    var first = false
    var margin: CGFloat = .infinity
    var pinched: Bool { side && margin < min(2.55,depth*0.029)*5+1 }
    var limit: CGFloat { min(4,max(0,margin)) }
    var pitch: CGFloat {
        if pinched { return max(0,(limit-0.6)/5) }
        return min(side ? 2.55 : 2.15, depth * (side ? 0.029 : 0.028))
    }
    var rail: CGFloat { pitch*2.5+(pinched ? 0.3 : 0.8) }
    var axis: CGFloat {
        if first { return side ? start+7 : max(10.2,start-gap/2) }
        return start-gap/2
    }
    var halfWidth: CGFloat { side ? min(9,depth*0.18) : 9.15 }
    var halfHeight: CGFloat { min(12,depth*0.245) }
    var knotCentre: CGFloat { side ? depth/2 : halfHeight+1.25 }
    var rim: CGFloat { side ? 3.85 : 4.15 }
    func glint(_ centre:CGFloat,_ i:Int) -> CGFloat { centre + CGFloat(i)*0.14 }
    var split: CGFloat { (start+end)/2 }
    func strand(_ sign:CGFloat,_ i:Int) -> CGFloat {
        depth/2 + sign*(depth/2-rail-CGFloat(i)*pitch)
    }
    func knot(_ degrees:CGFloat, _ offset:CGFloat=0) -> CGPoint {
        let t = degrees * .pi/180
        let u = ((side ? halfWidth : halfHeight)-1.6)/2.56
        let v = ((side ? halfHeight : halfWidth)-1.6)/2.74
        let x = u*(cos(t)-2*cos(2*t)+0.45), y = v*(sin(t)+2*sin(2*t))
        let dx = u*(-sin(t)+4*sin(2*t)), dy = v*(cos(t)+4*cos(2*t))
        let len = max(0.01,hypot(dx,dy))
        let q = pt(x-offset*dy/len,y+offset*dx/len)
        return side ? q : pt(q.y,-q.x)
    }
}

private struct Wrapping: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    func along(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    var body: some View {
        let frames = c.tiles.map(along)
        let bindings = frames.indices.map { i in
            let f = frames[i]
            let available = i == 0 ? f.minX - (c.pinButton.map { along($0).maxX } ?? 0) : f.minX - frames[i-1].maxX
            return Binding(start:f.minX,end:f.maxX,depth:depth,gap:max(0,min(12,available)),side:side,first:i==0,margin:min(f.minY,depth-f.maxY))
        }
        ZStack {
            Canvas { g,_ in
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                paper(&g,bindings)
            }
            ForEach(bindings.indices,id: \.self) { i in
                let b = bindings[i]
                let down = c.pressedIndex == i
                let tied = c.hoveredIndex == i || down
                let x = (b.axis + b.end)/2
                Threads(b:b, tie:tied ? (c.isPreview ? 0.85 : 1) : 0, press:down ? 1 : 0)
                    .animation(reduce || c.isPreview ? nil : .easeInOut(duration:0.72), value:tied)
                    .animation(reduce || c.isPreview ? nil : .easeOut(duration:0.16), value:down)
                    .frame(width:side ? depth : b.end-b.axis+32,height:side ? b.end-b.axis+32 : depth)
                    .position(x:side ? depth/2 : x,y:side ? x : depth/2)
            }
            DMAnimation(c, fps: 6) { time in
                Canvas { g,_ in
                    if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                    for b in bindings where b.pitch > 0 {
                        for sign:CGFloat in [-1,1] {
                            let lo = sign < 0 ? b.split : b.pinched ? b.start : b.axis+(b.side ? 14 : 19)
                            let hi = sign < 0 ? b.end : b.split
                            guard hi > lo else { continue }
                            let phase = time*0.55+b.start*0.013
                            let x = lo+(hi-lo)*(0.5+0.47*sin(phase))
                            for i in -2...2 {
                                let y = b.strand(sign,i)-b.pitch*0.09
                                let cx = b.glint(x,i)
                                let a = max(lo,cx-12.5), z = min(hi,cx+12.5)
                                if z > a {
                                    var shine = Path()
                                    shine.move(to:pt(a,y))
                                    shine.addLine(to:pt(z,y))
                                    let gold = ink(0xffeb9c)
                                    let light = Gradient(colors:[gold.opacity(0),gold.opacity(0.28),gold.opacity(0.7),gold.opacity(0.28),gold.opacity(0)])
                                    g.stroke(shine,with:.linearGradient(light,startPoint:pt(cx-12.5,y),endPoint:pt(cx+12.5,y)),lineWidth:b.pitch*0.37)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func paper(_ g: inout GraphicsContext,_ bands:[Binding]) {
        let d = depth
        func wash(_ p:Path,_ colors:[Int],_ a:CGPoint,_ b:CGPoint) {
            g.fill(p,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:a,endPoint:b))
        }
        func fold(_ points:[CGPoint],_ colors:[Int],_ a:CGPoint,_ b:CGPoint) {
            var p = Path()
            p.addLines(points)
            p.closeSubpath()
            wash(p,colors,a,b)
        }
        let all = CGRect(x:0,y:0,width:length,height:d)
        wash(Path(all),[0xb0a294,0xfffdf5,0xe1d9cb,0xf9f5eb,0xb3a591],pt(0,0),pt(0,d))
        // Shared vertices keep the lit and shaded faces of each crease together.
        var seed: UInt64 = 7729
        func rand() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 48)/65536
        }
        var row:CGFloat = -14
        while row < d+12 {
            var a = pt(-6,row)
            let pitch = 7+rand()*6
            while a.x < length {
                let b = pt(a.x+19+rand()*26,row+(rand()-0.5)*10)
                let mid = pt((a.x+b.x)/2,(a.y+b.y)/2)
                for sign:CGFloat in [-1,1] {
                    let h = sign*pitch*(0.34+rand()*0.26)
                    let slope = (b.y-a.y)/(b.x-a.x)
                    var p = Path()
                    p.addLines([a,b,pt(b.x,b.y+h),pt(a.x,a.y+h),a])
                    let shade = sign < 0 ? Color.white.opacity(0.85) : ink(0x81776c).opacity(0.25)
                    g.fill(p,with:.linearGradient(Gradient(colors:[shade,shade.opacity(0)]),startPoint:mid,endPoint:pt(mid.x-slope*h,mid.y+h)))
                }
                a = b
            }
            row += pitch
        }

        // Lay each return over its predecessor, with a turned corner and
        // a broad contact shadow falling onto the layer underneath.
        func stack(_ base:CGFloat,_ dir:CGFloat,_ count:Int,_ step:CGFloat) {
            let lean = (rand()-0.5)*1.6
            let top = rand() > 0.5
            for i in (0..<count).reversed() {
                let x = base + dir*CGFloat(i)*step
                let tip = (top ? 0 : d)
                let shoulder = top ? d*0.34 : d*0.66
                let outer = pt(x+dir*(step+lean),tip)
                let corner = pt(x+dir*step,shoulder)
                let foot = pt(x+dir*(step-lean),d-tip)
                let turn = pt(outer.x+dir*(side ? 5.8 : 4.2),tip)
                var shadow = Path()
                shadow.addLines([corner,foot,pt(foot.x+dir*2.9,foot.y),pt(corner.x+dir*2.9,corner.y),corner])
                let grey = ink(0x81786e)
                let skew = (foot.x-corner.x)/(foot.y-corner.y)
                g.fill(shadow,with:.linearGradient(Gradient(colors:[grey.opacity(0.58),grey.opacity(0.14),grey.opacity(0)]),startPoint:corner,endPoint:pt(corner.x+dir*2.9,corner.y-dir*2.9*skew)))
                fold([pt(x-dir*0.45,tip),outer,corner,foot,pt(x-dir*0.45,d-tip)],
                     [0xd3cec5,0xfaf8f3,0xffffff],pt(x-dir,0),pt(x+dir*step,0))
                let rim = pt(turn.x+dir*2.5,turn.y)
                fold([turn,rim,corner],[0xc4bdb4,0xfffef9],turn,rim)
                fold([outer,turn,corner],[0xd0cac0,0xfffefa,0xf8f6f1],outer,turn)
            }
        }
        for b in bands {
            let r = b.pinched ? b.limit : b.rail
            let face = CGRect(x:b.start,y:r,width:b.end-b.start,height:d-2*r)
            wash(Path(face),[0xd4c7b9,0xfffefa,0xfffefb,0xfffdf8,0xc8bcab],pt(b.start,r),pt(b.start,d-r))
            if b.pinched { g.fill(Path(face),with:.color(ink(0xfffefa))) }
            let step = side ? 3.65 : 3.1
            let outset = side ? 2.7 : 3.55
            stack(b.start-outset,1,2,step)
            stack(b.end+outset,-1,2,step)
        }
        stack(0,1,3,3.4)
        stack(length,-1,3,3.4)
        let rail = Binding(start:0,end:length,depth:d,gap:0,side:side)
        let first = bands.first?.start ?? length/2
        let last = bands.last?.end ?? length/2
        for sign:CGFloat in [-1,1] {
            for i in -2...2 {
                let y = rail.strand(sign,i)
                let inset = 4+CGFloat(i+2)*0.52
                for (a,z,red) in [(inset,first,sign<0),(last,length-inset,sign>0)] where z>a {
                    var p = Path()
                    p.move(to:pt(a,y))
                    p.addLine(to:pt(z,y))
                    thread(&g,p,rail.pitch*0.56,red)
                }
            }
        }
        for (rect,active,pressed) in [(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin),(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)] {
            guard let rect else {continue}
            let r = along(rect).insetBy(dx:1,dy:side ? 1 : 3.8)
            let f = Path(roundedRect:r,cornerRadius:min(r.width,r.height)*0.34)
            wash(f,pressed ? [0xbaa995,0xfffdf3] : [0xffffff,0xfffcf4,0xd7c7af],pt(r.midX,r.minY),pt(r.midX,r.maxY))
            g.stroke(f,with:.color(ink(active ? 0xb41516 : 0xafa69a).opacity(active ? 1 : 0.55)),lineWidth:active ? 2 : 0.8)
        }
    }
}

private struct Threads: View, Animatable {
    let b: Binding
    var tie, press: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(tie,press) }
        set { tie = newValue.first; press = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            if b.side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            g.translateBy(x:16,y:b.depth/2)
            let run = b.end-b.axis
            let split = b.split-b.axis
            let pull = min(1,tie*2.6)
            let scale = min(1,max(0,(tie-0.35)/0.52))*(1-0.25*press)
            let centre = b.knotCentre-b.depth/2
            for sign:CGFloat in [-1,1] {
                for i in -2...2 {
                    let y = b.strand(sign,i)-b.depth/2
                    let offset = CGFloat(i)*b.pitch
                    let lane = CGFloat(i)*min(1.4,b.depth*0.02)
                    let target = centre + sign*(b.halfHeight-2+offset*0.38)*scale
                    let reach = b.pinched ? b.start-b.axis : min(b.side ? 14 : 19,split)
                    var cord = Path()
                    cord.move(to:pt(split,y))
                    cord.addLine(to:pt(reach,y))
                    let finish = pt((b.start-b.axis)*(1-pull)+lane*scale,y+(target-y)*pull)
                    if !b.pinched { cord.addCurve(to:finish,control1:pt(3+lane*pull,y),control2:pt(finish.x,y+(target-y)*pull*0.33)) }
                    if b.pitch > 0 {
                        thread(&g,cord,b.pitch*0.56,sign<0)
                    }
                    if b.pinched {
                        // Unfold the pinched bundle across the short return,
                        // keeping the straight section outside the tile.
                        let fan = min(1.02,b.depth/75)
                        let inset = (CGFloat(2-i)*fan+0.55)
                        let tip = y-sign*min(12,b.depth*0.16)
                        for direction:CGFloat in [-1,1] {
                            let leading = direction < 0
                            let edge = leading ? reach : run
                            let line = edge-direction*inset
                            let active = leading ? pull : 0
                            let end = pt(line+(lane*scale-line)*active,tip+(target-tip)*active)
                            var turn = Path()
                            turn.move(to:pt(edge,y))
                            turn.addCurve(to:end,control1:pt(line,y),control2:pt(end.x,y+(end.y-y)*0.42))
                            thread(&g,turn,fan*0.8,leading ? sign<0 : sign>0)
                        }
                    }
                    var other = Path()
                    other.move(to:pt(split,y))
                    other.addLine(to:pt(run,y))
                    if b.pitch > 0 { thread(&g,other,b.pitch*0.56,sign>0) }
                }
            }
            guard scale > 0 else { return }
            g.translateBy(x:0,y:centre)
            g.scaleBy(x:scale,y:scale)
            // Three lobes with alternating bridges. Each pass follows the
            // normal to the curve, keeping the fibres parallel around bends.
            func pass(_ start:Int,_ end:Int,_ red:Bool) {
                func arc(_ delta:CGFloat) -> Path {
                    var p = Path()
                    for n in stride(from:start,through:end,by:2) {
                        let q = b.knot(CGFloat(n),delta)
                        if n == start { p.move(to:q) } else { p.addLine(to:q) }
                    }
                    return p
                }
                g.stroke(arc(0),with:.color(ink(0x49240e).opacity(0.83)),lineWidth:b.rim)
                g.stroke(arc(0),with:.color(ink(red ? 0xab0012 : 0xac5b00)),lineWidth:b.rim-0.53)
                for n in -2...2 {
                    g.stroke(arc(CGFloat(n)*(b.rim-0.6)/5),with:.color(ink(red ? 0xff5643 : 0xffd344)),lineWidth:0.37)
                }
            }
            pass(0,180,false)
            pass(180,360,true)
            pass(84,126,false)
            pass(204,246,true)
            pass(324,360,true)
        }
    }
}

private func thread(_ g:inout GraphicsContext,_ p:Path,_ w:CGFloat,_ red:Bool) {
    var shade = g
    g.stroke(p,with:.color(ink(0xfffdf4)),lineWidth:w*1.73)
    shade.translateBy(x:0.06,y:0.19)
    shade.stroke(p,with:.color(ink(0x583211).opacity(0.35)),lineWidth:w+0.13)
    g.stroke(p,with:.color(ink(red ? 0x9e0010 : 0x99530a)),lineWidth:w)
    var light = g
    light.translateBy(x:-0.1,y:-w*0.13)
    light.stroke(p,with:.color(ink(red ? 0xf3131d : 0xffb514)),lineWidth:w*0.69)
    light.translateBy(x:0,y:-w*0.11)
    light.stroke(p,with:.color(ink(red ? 0xff836d : 0xffeb80)),lineWidth:w*0.2)
}
