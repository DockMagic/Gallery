import SwiftUI
import DockMagicKit

private func dye(_ n:Int, _ a:Double = 1) -> Color {
    Color(red:Double(n >> 16)/255, green:Double((n >> 8)&255)/255, blue:Double(n&255)/255, opacity:a)
}
struct PressedHerbariumSkin: DockSkin {
    let id = "pressed-herbarium"
    let name = "Pressed Herbarium"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:5) }
    var colors: SkinColors {
        SkinColors(palette:.mocha, hover:.clear, pressed:.clear, selected:dye(0x855390,0.1),
                   text:dye(0x382015),secondaryText:dye(0x573a28),separator:dye(0x795332,0.7))
    }
    func background(_ c:SkinContext) -> some View {
        ZStack {
            Canvas { g,s in
                let page = CGRect(origin:.zero,size:s)
                let side = c.edge != .bottom
                paper(&g,page,side,[c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap{$0})
                let controls = [c.pinButton,c.addButton,c.settingsButton].compactMap{$0}
                let avoid = controls + [c.separator].compactMap{$0}
                for (i,r) in c.tiles.enumerated() {
                    let large = r.width > r.height*1.8
                    let d = min(min(r.width,r.height)*(large ? 1.06 : 0.82), min(s.width,s.height)-3)
                    let sign:CGFloat = side && i%2 == 1 ? -1 : 1
                    let x = large ? r.midX + r.width*0.09 : r.midX + sign*(r.width-d)*0.49
                    let y = side ? (i%3 == 1 ? r.maxY-d*0.51 : r.minY+d*0.51) : r.midY
                    let area = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
                    if d >= 21 && !avoid.contains(where:{$0.intersects(area)}) {
                        var wash = g
                        wash.opacity = large ? 0.78 : 0.58
                        specimen(wash,x,y,d,i,sign)
                    }
                    let plate = Path(roundedRect:r,cornerRadius:5)
                    g.fill(plate,with:.color(dye(0xfff8df,large ? 0.46 : 0.56)))
                    g.stroke(plate,with:.color(dye(0x905e2f,0.28)),lineWidth:0.8)
                }
                // Use only clear pockets of the endpapers for full-colour blooms.
                let blocked = c.tiles + avoid
                for r in controls {
                    for dir:CGFloat in [-1,1] {
                        let gap = dir < 0 ? r.minX : s.width-r.maxX
                        let d = min(gap-2,r.height*0.94)
                        if d < 9 { continue }
                        let x = r.midX + dir*(r.width/2+d/2+1)
                        let box = CGRect(x:x-d/2,y:r.midY-d/2,width:d,height:d)
                        if !blocked.contains(where:{$0.intersects(box)}) {
                            bloom(g,x,r.midY,d*0.49,dir)
                        }
                    }
                }
                for (button,state) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let r = button {
                        let active = c.hoveredControl == state || c.pressedControl == state
                        let p = Path(roundedRect:r,cornerRadius:4)
                        g.fill(p,with:.color(active ? dye(0xe5be78) : dye(0xfff7db,0.58)))
                        g.stroke(p,with:.color(dye(0x74462a,active ? 1 : 0.35)),lineWidth:1)
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                if (c.pressedIndex ?? c.hoveredIndex) == i {
                    Mount(r:c.tiles[i],pressed:c.pressedIndex == i)
                }
            }
        }
    }
}

struct Mount: View {
    let r:CGRect
    let pressed:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var down = false
    static let duration = 0.24
    static func length(_ r:CGRect) -> CGFloat { min(26,min(r.width,r.height)*0.39) }
    var body:some View {
        Canvas { g,_ in
            let frame = Path(roundedRect:CGRect(origin:.zero,size:r.size).insetBy(dx:-0.6,dy:-0.6),cornerRadius:6)
            g.fill(frame,with:.color(dye(0xffdb88,pressed ? 0.48 : 0.22)))
            g.stroke(frame,with:.color(dye(pressed ? 0x492741 : 0x663050)),lineWidth:3)
            let l = Self.length(r)
            for dir:CGFloat in [-1,1] {
                let x = r.width/2 + dir*(r.width/2-l*0.29)
                let y = r.height/2 + dir*(r.height/2-l*0.29)
                tape(g,x,y,l,-0.785, true)
            }
        }
        .opacity(down || reduced ? 1 : 0.8)
        .scaleEffect(down || reduced ? 1 : 0.995,anchor:.center)
        .frame(width:r.width,height:r.height)
        .position(x:r.midX,y:r.midY)
        .onAppear { withAnimation(reduced ? nil : .easeOut(duration:Self.duration)) { down = true } }
    }
}

private func tape(_ context:GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ length:CGFloat,_ angle:Double,_ active:Bool=false) {
    var g = context
    g.translateBy(x:x,y:y)
    g.rotate(by:.radians(angle))
    let w = length/2, h = length*0.17
    var p = Path()
    p.move(to:CGPoint(x:-w,y:-h))
    for side:CGFloat in [1,-1] {
        for j in 0...6 {
            p.addLine(to:CGPoint(x:side*(w-(j%2 == 0 ? 0 : h*0.26)),y:side*h*(CGFloat(j)/3-1)))
        }
    }
    p.closeSubpath()
    g.fill(p,with:.linearGradient(Gradient(colors:[dye(0xffedbb),dye(0xe4ad54,0.86),dye(0xffda88)]),startPoint:.init(x:0,y:-h),endPoint:.init(x:0,y:h)))
    g.stroke(p,with:.color(dye(0x794219,active ? 0.95 : 0.65)),lineWidth:active ? 1 : 0.6)
    g.fill(Path(CGRect(x:-w*0.9,y:-h*0.68,width:w*1.8,height:h*0.24)),with:.color(.white.opacity(0.55)))
}

private func bloom(_ context:GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ radius:CGFloat,_ phase:CGFloat) {
    var g = context
    g.translateBy(x:x,y:y)
    g.scaleBy(x:radius,y:radius)
    g.rotate(by:.radians(phase))
    for i in 0..<5 {
        g.rotate(by:.radians(1.257))
        var p = Path()
        p.move(to:.zero)
        p.addCurve(to:.init(x:0,y:-0.94),control1:.init(x:-0.54,y:-0.42),control2:.init(x:-0.49,y:-1.04))
        p.addCurve(to:.zero,control1:.init(x:0.46,y:-1.06),control2:.init(x:0.51,y:-0.43))
        g.fill(p,with:.linearGradient(Gradient(colors:[dye(0x492554),dye(i%2==0 ? 0x9565a3 : 0x734381)]),startPoint:.zero,endPoint:.init(x:0,y:-1)))
        g.stroke(p,with:.color(dye(0x48233b)),lineWidth:0.04)
        for dx:CGFloat in [-0.14,0,0.14] {
            var v = Path()
            v.move(to:.zero)
            v.addLine(to:.init(x:dx,y:-0.67+abs(dx)))
            g.stroke(v,with:.color(dye(0xffdfdf,0.55)),lineWidth:0.034)
        }
    }
    g.fill(Path(ellipseIn:CGRect(x:-0.19,y:-0.19,width:0.38,height:0.38)),with:.color(dye(0xffce54)))
}

private func specimen(_ context:GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ d:CGFloat,_ i:Int,_ sign:CGFloat) {
    var g = context
    g.translateBy(x:x,y:y)
    g.scaleBy(x:d/64*sign,y:d/64)
    let fern = i%3 == 1
    var stem = Path()
    stem.move(to:.init(x:-18,y:28))
    stem.addQuadCurve(to:.init(x:15,y:-22),control:.init(x:3,y:4))
    g.stroke(stem,with:.color(dye(0x51552a)),lineWidth:1.45)
    func leaf(_ a:CGFloat,_ b:CGFloat,_ angle:Double,_ len:CGFloat,_ width:CGFloat) {
        var k = g
        k.translateBy(x:a,y:b)
        k.rotate(by:.radians(angle))
        k.scaleBy(x:len,y:width)
        var p = Path()
        p.move(to:.zero)
        p.addCurve(to:.init(x:1,y:0),control1:.init(x:0.21,y:-0.81),control2:.init(x:0.62,y:-0.44))
        p.addCurve(to:.zero,control1:.init(x:0.64,y:0.29),control2:.init(x:0.27,y:0.84))
        k.fill(p,with:.linearGradient(Gradient(colors:[dye(0x354f39),dye(0x95a154)]),startPoint:.zero,endPoint:.init(x:1,y:0)))
        var vein = Path()
        vein.move(to:.zero)
        vein.addQuadCurve(to:.init(x:0.94,y:0),control:.init(x:0.4,y:-0.15))
        k.stroke(vein,with:.color(dye(0xf1de97)),lineWidth:0.06)
    }
    if fern {
        for j in 0..<5 {
            let n = CGFloat(j), a = -10+5.5*n, b = 18-8.7*n
            leaf(a,b,-1.85,20-n*2,8-n*0.7)
            leaf(a,b,-0.12,24-n*2.4,9-n*0.8)
        }
        leaf(12,-17,-0.88,16,8)
    } else {
        leaf(-8,16,-2.13,26,14)
        leaf(-6,13,-0.06,29,14)
        leaf(1,3,-1.96,17,9)
        leaf(4,-2,0.06,18,8)
        bloom(g,13,-17,14,CGFloat(i)*0.41)
        if i%2 == 0 { bloom(g,-8,-14,8,0.3) }
    }
    tape(g,-13,22,19,0.42)
}

private func paper(_ g:inout GraphicsContext,_ r:CGRect,_ side:Bool,_ exclusions:[CGRect]) {
    let w = r.width,h = r.height
    g.fill(Path(r),with:.linearGradient(Gradient(colors:[dye(0xe2bf83),dye(0xffefc6),dye(0xeed09a)]),startPoint:.zero,endPoint:.init(x:w,y:h)))
    for vertical in [true,false] {
        let span = vertical ? w : h
        func at(_ n:CGFloat) -> CGPoint { vertical ? CGPoint(x:n,y:0) : CGPoint(x:0,y:n) }
        for edge:CGFloat in [0,span] {
            g.fill(Path(r),with:.linearGradient(Gradient(colors:[dye(0x79411e,0.58),dye(0xfff6cc,0.85),dye(0x955928,0.23),.clear]),startPoint:at(edge),endPoint:at(edge+(edge==0 ? 8 : -8))))
        }
        if vertical != side {
            g.fill(Path(r),with:.linearGradient(Gradient(colors:[.clear,dye(0x9a602f,0.3),dye(0xfffada,0.95),.clear]),startPoint:at(span/2-9),endPoint:at(span/2+9)))
        }
    }
    let radius = min(w,h)*0.36
    for j in 0...2 {
        let a = radius+CGFloat(j)*1.2
        let ring = CGRect(x:radius*0.38-a,y:h-radius*0.62-a,width:2*a,height:2*a)
        g.stroke(Path(ellipseIn:ring),with:.color(dye(0x954819,0.19)),lineWidth:j==0 ? 2.6 : 0.9)
    }
    let span = side ? h : w
    for n in stride(from:CGFloat(12),to:span-45,by:87) {
        let bounds = side ? CGRect(x:0,y:n,width:6,height:42) : CGRect(x:n,y:0,width:42,height:6)
        if exclusions.contains(where:{$0.intersects(bounds)}) { continue }
        var pen = g
        if side { pen.translateBy(x:3,y:n);pen.rotate(by:.degrees(90)) }
        else { pen.translateBy(x:n,y:3) }
        var p = Path()
        p.move(to:.zero)
        for j in 0..<11 {
            let x = CGFloat(j)*3.6
            p.addCurve(to:.init(x:x+3.6,y:0),control1:.init(x:x+4,y:-2-CGFloat(j%3)),control2:.init(x:x-1,y:2))
        }
        pen.stroke(p,with:.color(dye(0x603519,0.64)),lineWidth:0.72)
    }
    var fibres = Path()
    for j in 1...max(1,Int(w*h/15)) {
        let x = CGFloat((j*7127)%10009)/10009*w
        let y = CGFloat((j*j*37)%10007)/10007*h
        fibres.move(to:.init(x:x,y:y))
        fibres.addLine(to:.init(x:x+1.4,y:y+0.45))
    }
    g.stroke(fibres,with:.color(dye(0x804214,0.15)),lineWidth:0.56)
}
