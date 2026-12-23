import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
private let blue = ink(0x20416a), gold = ink(0xd4931b), red = ink(0xa22f30)
struct BlockImpressionSkin: DockSkin {
    let id = "block-impression"
    let name = "Block Impression"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: ink(0x102348),
                   secondaryText: ink(0x354467), separator: blue.opacity(0.6))
    }
    func background(_ c: SkinContext) -> some View { Cotton(c:c) }
}

struct Impression {
    var reach: CGFloat
    var lift: CGFloat
    var wet: CGFloat
    init(_ time: Double, pressed: Bool) {
        func ease(_ x: Double) -> Double {
            let t = min(1,max(0,x))
            return t*t*(3-2*t)
        }
        let down = ease(time/0.52)
        let up = ease((time-0.68)/0.65)
        reach = pressed ? 1 : down*(1-up)
        lift = pressed ? 0 : 1-down+up
        wet = pressed ? 1 : ease((time-0.28)/0.25)*(1-ease((time-1.25)/3.4))
    }
}

// Coordinates follow the strip. The same open centre applies to every
// pass, including shadows and carving during the lift.
struct PrintBounds {
    let compact: Bool
    let inset: CGFloat
    let scale: CGFloat
    let opening: CGRect

    init(length: CGFloat, across: CGFloat, bar: CGFloat, side: Bool) {
        let short = min(length,across)
        compact = short <= 52
        let limit = min(6.5,short*0.21)
        inset = compact ? min(1,limit*0.2) : (side ? 4.5 : 2)
        let regular = min(1.65,bar/80)*(side ? 0.82 : 1)
        let margin = max(0,(bar-across)/2)
        scale = compact ? min(regular,limit/16,(margin+0.5)/16) : regular
        let dx = compact ? min(3,limit) : inset+3
        let dy = compact ? min(0.5,limit) : max(0,15.6*scale-(bar-across)/2)
        opening = CGRect(x:-length/2+dx,y:-across/2+dy,
                         width:length-2*dx,height:across-2*dy)
    }
}

private struct Cotton: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var moving = false
    @State private var strikes: [Int:Date] = [:]
    var body: some View {
        ZStack {
            Canvas { g, size in
                cloth(&g,size)
                for (i,r) in c.tiles.enumerated() {
                    frame(&g,r,i,nil)
                }
                for rect in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                    let d = min(rect.width,rect.height)
                    var textile = g
                    textile.translateBy(x:rect.midX,y:rect.midY)
                    for j in 0..<12 {
                        textile.rotate(by:.degrees(30))
                        leaf(textile,0,-d*0.48,0.25,d*0.28,d*0.16,j%2 == 0 ? gold:red)
                    }
                    let seat = Path(ellipseIn: CGRect(x:rect.midX-d*0.5,y:rect.midY-d*0.5,width:d,height:d))
                    g.fill(seat,with:.linearGradient(Gradient(colors:[ink(0xe9ca92),ink(0xfff4d7)]),startPoint:rect.origin,endPoint:CGPoint(x:rect.maxX,y:rect.maxY)))
                    g.stroke(seat,with:.color(red.opacity(0.55)),lineWidth:1.6)
                }
            }
            if c.isPreview || reduced || !strikes.isEmpty || c.pressedIndex != nil {
                DMAnimation(c, fps: moving ? 30 : 8) { tick in
                    Canvas { [tick] g,_ in
                        guard tick.isFinite else { return }
                        for (i,r) in c.tiles.enumerated() {
                            let held = c.pressedIndex == i
                            if c.isPreview || reduced {
                                if held || c.hoveredIndex == i {
                                    frame(&g,r,i,Impression(c.isPreview ? 0.81 : 1.35,pressed:held))
                                }
                            } else if let date = strikes[i] {
                                let age = -date.timeIntervalSinceNow
                                if held || age < 4.65 { frame(&g,r,i,Impression(age,pressed:held)) }
                            } else if held {
                                frame(&g,r,i,Impression(0,pressed:true))
                            }
                        }
                    }
                }
            }
        }
        .onChange(of:c.hoveredIndex) { _,i in strike(i) }
        .onChange(of:c.pressedIndex) { old,new in strike(new ?? old, releasing: new == nil) }
        .task(id:strikes.values.max()) {
            guard !strikes.isEmpty else { return }
            try? await Task.sleep(for:.seconds(1.4))
            guard !Task.isCancelled else { return }
            moving = false
            try? await Task.sleep(for:.seconds(3.4))
            if !Task.isCancelled { strikes.removeAll() }
        }
    }
    func strike(_ i:Int?, releasing:Bool = false) {
        guard let i, !reduced, !c.isPreview else { return }
        moving = true
        strikes = strikes.filter { $0.value.timeIntervalSinceNow > -4.7 }
        strikes[i] = Date().addingTimeInterval(releasing ? -0.68 : 0)
    }
    var side:Bool { c.edge != .bottom }

    // Work along the length of the bolt, with the same warp on either side.
    func cloth(_ g:inout GraphicsContext,_ size:CGSize) {
        let length = side ? size.height : size.width
        let width = side ? size.width : size.height
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        var seed:UInt64 = 381
        func rnd() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat((seed >> 8)&65535)/65536
        }
        let bolt = CGRect(x:4,y:0,width:max(0,length-8),height:width)
        let shades = [0xc69868,0xf4deb1,0xfff1d1,0xfff3d9,0xfff1d4,0xf3dba9,0xb58a60]
        g.fill(Path(bolt),with:.linearGradient(Gradient(colors:shades.map(ink)),startPoint:.zero,endPoint:CGPoint(x:0,y:width)))
        for i in 0..<Int(width) {
            let y = CGFloat(i)
            for x in [CGFloat(4),length-4] {
                let thread = x == 4 ? -1.0 : 1.0
                line(&g,x-thread*3,y,x+thread*(1+3*rnd()),y+rnd()-0.5,ink(rnd()>0.3 ? 0xf6e2ba : 0xc39866),0.85)
            }
            line(&g,4,y,length-4,y,ink(i%2 == 0 ? 0x89582d : 0xffffff).opacity(0.055+rnd()*0.06),0.8)
        }
        for i in stride(from:5,to:Int(length)-4,by:2) {
            let x = CGFloat(i)
            line(&g,x,0,x,width,ink(0x89582d).opacity(0.04+rnd()*0.06),0.75)
            let y = width*rnd()
            line(&g,x,y,min(length-4,x+12*rnd()),y,ink(0xffffff).opacity(0.45),0.9)
        }
        // Reserve a repeat down the centre of each exposed strip of cotton.
        let hardware = [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap{$0}
        func repeatPrint(_ x:CGFloat,_ factor:CGFloat) {
            let rows = max(3,Int((width-8)/19))
            for row in 0..<rows {
                let y = width*(CGFloat(row)+0.5)/CGFloat(rows)
                let centre = side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
                guard !hardware.contains(where:{$0.insetBy(dx:-5,dy:-5).contains(centre)}) else { continue }
                sprig(g,x,y,factor*(0.94+0.08*rnd()),rnd()*0.38-0.19)
            }
        }
        let slots = c.tiles.map { side ? $0.minY ... $0.maxY : $0.minX ... $0.maxX }
        for (left,right) in zip(slots,slots.dropFirst()) {
            let gap = right.lowerBound-left.upperBound
            let short = min(left.upperBound-left.lowerBound,right.upperBound-right.lowerBound) <= 52
            let fit = short ? (gap/2+1.5)/6.5 : 1.08
            repeatPrint(left.upperBound+gap/2,max(0,min(fit,(gap+2*inset-4)/11)))
        }
        let start = slots.first?.lowerBound ?? length
        let finish = slots.last?.upperBound ?? length
        if start >= 12 && c.pinButton == nil {
            repeatPrint((4+start+inset)/2,min(1.08,(start+inset-4)/12))
        }
        if length-finish >= 12 {
            repeatPrint(finish+(side ? 2.6 : 6),side ? 0.78 : 0.95)
        }
        for button in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
            let x = side ? button.midY : button.midX
            if side {
                let y: CGFloat = button.midX <= width/2 ? 8 : width-8
                if abs(button.midX-y) > button.width/2+5 {
                    sprig(g,x,y,1.05,0.23)
                    if abs(button.midX-width/2) < 2 { sprig(g,x,width-y,1.05,-0.23) }
                }
            } else if button.midY < width/2 {
                repeatPrint(button.minX-7,0.96)
                repeatPrint(length-10,0.92)
            }
        }
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
    }
    var inset: CGFloat { side ? 4.5 : 2 }
    func frame(_ context:inout GraphicsContext,_ r:CGRect,_ index:Int,_ state:Impression?) {
        var g = context
        g.translateBy(x:r.midX,y:r.midY)
        if side { g.rotate(by:.degrees(90)) }
        let length = side ? r.height : r.width
        let across = side ? r.width : r.height
        let bar = side ? c.size.width : c.size.height
        guard min(length,across,bar) >= 12 else { return }
        let bounds = PrintBounds(length:length,across:across,bar:bar,side:side)
        let inset = bounds.inset
        let a = length/2-inset
        let b = bar/2
        let s = bounds.scale
        g.clip(to:Path(bounds.opening),options:.inverse)
        let wet = state?.wet ?? 0
        let navy = wet > 0 ? ink(0x071c46) : blue
        let ochre = wet > 0 ? ink(0xffa600) : gold
        if state != nil { g.opacity = wet }
        for sign in [-1.0,1.0] {
            var h = g
            if sign < 0 { h.rotate(by:.degrees(180)) }
            h.translateBy(x:0,y:-b+7.8*s)
            let fold = CGRect(x:-a,y:-7.8*s,width:2*a,height:15.6*s)
            let dye = wet > 0 ? ink(0x24457d) : ink(0x914a17)
            let wash = Gradient(colors:[dye.opacity(0.24),gold.opacity(0.12),ink(0xfffbe4).opacity(0.45),dye.opacity(0.17),Color.clear])
            h.fill(Path(fold),with:.linearGradient(wash,startPoint:CGPoint(x:0,y:fold.minY),endPoint:CGPoint(x:0,y:fold.maxY)))
            let count = max(1,Int((2*a)/max(18,38*s)))
            let pitch = 2*a/CGFloat(count)
            var stem = Path()
            stem.move(to:CGPoint(x:-a,y:0))
            for j in 0..<count {
                let x = -a + CGFloat(j)*pitch
                stem.addCurve(to:CGPoint(x:x+pitch,y:0),control1:CGPoint(x:x+pitch*0.33,y:6*s),control2:CGPoint(x:x+pitch*0.66,y:-6*s))
            }
            var under = h
            under.translateBy(x:0.8*s,y:1.55*s)
            under.stroke(stem,with:.color(ochre.opacity(0.82)),lineWidth:2.7*s)
            if wet > 0 {
                h.stroke(stem,with:.color(navy.opacity(0.32)),lineWidth:6*s)
            }
            h.stroke(stem,with:.color(navy),lineWidth:(2.3+1.8*wet)*s)
            for j in 0..<count {
                let x = -a + CGFloat(j)*pitch
                let variation = sin(CGFloat(index*37+j*17)+sign)
                let mid = x+pitch*(0.49+variation*0.055)
                leaf(h,mid-11*s,0.9*s,0.66,s*11,s*5.6,navy)
                leaf(h,mid+11*s,-0.9*s,0.69,s*11,s*5.6,navy)
                if (j+index)%2 == 0 && count > 1 {
                    flower(h,mid,0,s*(1.16+variation*0.065+wet*0.08),navy,ochre,variation)
                } else {
                    sprig(h,mid,0,s*1.13,variation*0.35,wet > 0 ? ink(0x750922) : red)
                }
                if wet > 0 {
                    leaf(h,mid-11*s,0,0.6,6*s,1.65*s,ink(0xfff6ce))
                    leaf(h,mid+10*s,-2*s,0.65,5*s,1.6*s,ink(0xfff6ce))
                }
            }
        }
        let end = b-7.8*s
        for sign in [-1.0,1.0] {
            var h = g
            if sign < 0 { h.rotate(by:.degrees(180)) }
            h.translateBy(x:a,y:0)
            var runner = Path()
            runner.move(to:CGPoint(x:0,y:-end))
            for k in [-1.0,0.0] {
                runner.addQuadCurve(to:CGPoint(x:0,y:(k+1)*end),
                                    control:CGPoint(x:bounds.compact ? 0 : (k < 0 ? -1.6 : 1.6),y:(k+0.5)*end))
            }
            h.stroke(runner,with:.color(ochre),lineWidth:2.1+wet*(bounds.compact ? 0.9 : 2))
            if wet > 0 { h.stroke(runner,with:.color(navy),lineWidth:wet*(bounds.compact ? 2.7 : 3.5)) }
            if bounds.compact { continue }
            for k in [-1.0,1.0] {
                leaf(h,k*0.65,k*end*0.51,1.37,13*s,3.6+wet*1.6,navy)
                flower(h,-2*s,k*end,s*0.94,ochre,navy,k)
            }
            leaf(h,0,0,1.75,10*s,4.2+wet,wet > 0 ? navy : ochre)
        }
        if let state, state.reach > 0.001 {
            g.opacity = 1
            stamp(g,a,end,s,bounds,state)
        }
    }
}

private func line(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat,_ color:Color,_ weight:CGFloat) {
    var p = Path()
    p.move(to:CGPoint(x:x,y:y))
    p.addLine(to:CGPoint(x:u,y:v))
    g.stroke(p,with:.color(color),lineWidth:weight)
}
private func leaf(_ context:GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ angle:CGFloat,_ w:CGFloat,_ h:CGFloat,_ dye:Color) {
    var g = context
    g.translateBy(x:x,y:y)
    g.rotate(by:.radians(angle))
    var p = Path()
    p.move(to:CGPoint(x:-w/2,y:0))
    p.addQuadCurve(to:CGPoint(x:w/2,y:0),control:CGPoint(x:0,y:-h))
    p.addQuadCurve(to:CGPoint(x:-w/2,y:0),control:CGPoint(x:w*0.14,y:h))
    g.fill(p,with:.color(dye))
}
private func flower(_ context:GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ s:CGFloat,_ dye:Color,_ heart:Color,_ turn:CGFloat) {
    var g = context
    g.translateBy(x:x,y:y)
    g.scaleBy(x:s,y:s)
    g.rotate(by:.radians(turn))
    for _ in 0..<5 {
        let petal = Path(ellipseIn:CGRect(x:-2.25,y:-5.5,width:4.5,height:5.2))
        g.fill(petal,with:.color(dye))
        g.rotate(by:.degrees(72))
    }
    g.fill(Path(ellipseIn:CGRect(x:-1.55,y:-2.4,width:4.4,height:4.4)),with:.color(heart))
}
private func sprig(_ context:GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ s:CGFloat,_ turn:CGFloat,_ pigment:Color = red) {
    var g = context
    g.translateBy(x:x,y:y)
    g.scaleBy(x:s,y:s)
    g.rotate(by:.radians(turn))
    line(&g,-1,5,0,-2,pigment,1.4)
    leaf(g,-3,1,0.79,7,3.7,pigment)
    leaf(g,2.2,2,-0.6,7,3.9,pigment)
    flower(g,0,-2.5,0.63,pigment,gold,0)
}
// One continuous relief. The opening stays clear as the outside moves away.
private func stamp(_ context:GraphicsContext,_ a:CGFloat,_ end:CGFloat,_ s:CGFloat,_ bounds:PrintBounds,_ state:Impression) {
    var g = context
    let z = state.lift
    let outerX = a+(bounds.compact ? 2.6 : 5.4)+1.8*z
    let outerY = end+(5.4+1.8*z)*s
    let innerX = a-min(2,bounds.inset*0.8)+1.8*z
    let innerY = end-(5.6-5*z)*s
    let dark = ink(0x431d12)
    let light = ink(0xffc77d)
    func contour(_ x:CGFloat,_ y:CGFloat,_ radius:CGFloat) -> Path {
        Path(roundedRect:CGRect(x:-x,y:-y,width:x*2,height:y*2),cornerRadius:radius)
    }
    func ring(_ bevel:CGFloat) -> Path {
        var p = contour(outerX-bevel,outerY-bevel,max(1,10*s-bevel))
        p.addPath(contour(innerX+bevel,innerY+bevel,3*s+bevel))
        return p
    }
    let fill = FillStyle(eoFill:true)
    g.opacity = min(1,state.reach*2.4)
    g.drawLayer { wood in
        var shadow = wood
        shadow.translateBy(x:-2*z,y:1.8*s+3*z*s)
        shadow.fill(ring(0),with:.color(dark.opacity(0.6)),style:fill)
        wood.fill(ring(0),with:.color(dark),style:fill)
        let grain = Gradient(colors:[ink(0xe09752),ink(0x9e461e),ink(0xc57537),ink(0x823512)])
        wood.fill(ring(0.85),with:.linearGradient(grain,startPoint:CGPoint(x:-a,y:-end),endPoint:CGPoint(x:a,y:end)),style:fill)
        wood.stroke(contour(outerX-1.45,outerY-1.45,max(1,10*s-1.45)),with:.color(light),lineWidth:0.95)
        let x = (outerX+innerX)/2
        let y = (outerY+innerY)/2
        for sign in [-1.0,1.0] {
            var face = wood
            if sign < 0 { face.rotate(by:.degrees(180)) }
            if !bounds.compact {
                for k in [-1.0,1.0] {
                    flower(face,k*(x-2),-y+1,0.72,dark,light,k)
                }
            }
            let count = max(1,Int((2*x-12)/max(12,21*s)))
            let step = (2*x-12)/CGFloat(count)
            for j in 0..<count {
                let u = -x+6+(CGFloat(j)+0.5)*step
                flower(face,u,-y,0.68*s,dark,light,0.4)
                if j > 0 { leaf(face,u-step/2,-y,-0.26,step-9*s,3.6*s,light) }
            }
            if bounds.compact { continue }
            for k in -1...1 {
                let v = CGFloat(k)*y*0.53
                leaf(face,x,v,1.39,0.47*y,5,dark)
                leaf(face,x-0.6,v,1.39,0.31*y,1.65,light)
            }
        }
    }
}
