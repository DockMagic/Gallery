import DockMagicKit
import SwiftUI

private func dye(_ n:Int) -> Color {
    Color(red:Double(n >> 16)/255, green:Double((n >> 8)&255)/255, blue:Double(n&255)/255)
}

struct BojagiLightSkin: DockSkin {
    let id = "bojagi-light"
    let name = "Bojagi Light"
    var shell: SkinShell { SkinShell(material:true, cornerRadius:1) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.black.opacity(0.05),
                   text:dye(0x202529), secondaryText:dye(0x38383e), separator:dye(0x685259))
    }
    func background(_ c: SkinContext) -> some View { Cloth(c:c) }
}

func face(_ r:CGRect, side:Bool) -> CGRect {
    let inset = side ? min(2.7,r.width*0.05) : 0
    return r.insetBy(dx:inset,dy:side ? 1.8 : 1.05)
}

private let silk = [0x91d6b9,0xffae68,0xc3a1e4,0xfffae9,0x79ccc2,0xffae88,0xe0c6e6,0xffedd9,0xb8dfbf]
private let fold = [0x286959,0xab4820,0x64417d,0x9a6743,0x246562,0xa6382e,0x793b65,0xa35a2f,0x356947]

private func wash(_ g: inout GraphicsContext,_ r:CGRect,_ colors:[Color], vertical:Bool = true) {
    g.fill(Path(r),with:.linearGradient(Gradient(colors:colors),
        startPoint:r.origin,endPoint:CGPoint(x:vertical ? r.minX:r.maxX,y:vertical ? r.maxY:r.minY)))
}

private func weave(_ g: inout GraphicsContext,_ r:CGRect,_ seed:Int,_ light:Bool) {
    g.drawLayer { layer in
        layer.clip(to:Path(r))
        var state = UInt64(seed+33)
        func random() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1
            return CGFloat(state >> 48)/65536
        }
        for vertical in [true,false] {
            let length = vertical ? r.width:r.height
            let span = vertical ? r.height:r.width
            func point(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                CGPoint(x:r.minX+(vertical ? x:y),y:r.minY+(vertical ? y:x))
            }
            var yarn = [Path(),Path(),Path()]
            var slubs = Path()
            var u:CGFloat = -3
            while u < length+2 {
                let weight = Int(random()*3)
                let drift = (random()-0.5)*(vertical ? 6.4:3.1)
                yarn[weight].move(to:point(u,0))
                yarn[weight].addQuadCurve(to:point(u+drift,span),
                    control:point(u+random()*2-1,span*0.52))
                u += vertical ? 2.6+random()*6.5:0.67+random()*random()*5.3
            }
            for i in yarn.indices {
                let w = [0.23,0.53,1.04][i]
                let strength = vertical ? (light ? 0.4:0.13):(light ? 1.0:0.63)
                layer.stroke(yarn[i],with:.color(dye(0x583027).opacity((light ? 0.23:0.105)*strength)),lineWidth:w)
                layer.stroke(yarn[i].applying(.init(translationX:0.65,y:0.65)),
                             with:.color(.white.opacity((light ? 0.92:0.34)*strength)),lineWidth:w)
            }
            guard !vertical else {continue}
            for j in 0..<4 {
                let x = (CGFloat(j)+0.2+random()*0.6)*length/4
                let y = random()*span*0.38
                let end = min(span,y+span*(0.35+random()*0.5))
                let mid = y+(end-y)*(0.28+random()*0.42)
                slubs.move(to:point(x,y))
                slubs.addQuadCurve(to:point(x+0.65,end),control:point(x-1.45,mid))
                slubs.addQuadCurve(to:point(x,y),control:point(x+2.1,mid))
            }
            layer.fill(slubs.applying(.init(translationX:0,y:0.72)),with:.color(dye(0x714828).opacity(0.13)))
            layer.fill(slubs,with:.color(.white.opacity(light ? 0.92:0.42)))
        }
    }
}

private func allowance(_ g:inout GraphicsContext,_ r:CGRect,_ i:Int,_ side:Bool) {
    let depth = min(side ? 4.2:3.7,min(r.width,r.height)*0.14)
    let ink = dye(fold[i%9])
    g.stroke(Path(r.insetBy(dx:depth/2,dy:depth/2)),with:.color(ink.opacity(0.135)),lineWidth:depth)
}

private func buttonPatch(_ g:inout GraphicsContext,_ r:CGRect,_ i:Int) {
    let w = min(2.4,min(r.width,r.height)*0.135)
    let ink = dye(i == 1 ? 0x387260:0x896345)
    let box = r.insetBy(dx:-0.45,dy:-0.45)
    g.fill(Path(box),with:.color(dye(i == 1 ? 0xc0e8d5:0xfffae9)))
    weave(&g,box,i+4,false)
    for t in [0.22,0.82] {
        g.stroke(Path(box.insetBy(dx:w*t,dy:w*t)),with:.color(ink.opacity(0.82)),lineWidth:w*0.43)
    }
    g.stroke(Path(box.insetBy(dx:w*0.5,dy:w*0.5)),with:.color(.white),
             style:StrokeStyle(lineWidth:0.85,dash:[1.9,1.5]))
}

func knotArea(_ size:CGSize,side:Bool,occupied:[CGRect])->CGRect {
    // The top corners beside the pin have more room than the paired controls.
    let h = max(0,min(size.height-4,side ? 13:30))
    let y = side ? 1.5:(size.height-h)/2
    let limit = occupied.filter { $0.maxY>y && $0.minY<y+h }.map(\.maxX).max() ?? 0
    let w = max(0,min(side ? 21:19,size.width-limit-3))
    return CGRect(x:size.width-w-2,y:y,width:w,height:h)
}

private func tie(_ context:inout GraphicsContext,_ box:CGRect,_ side:Bool) {
    guard min(box.width,box.height)>5 else {return}
    var g = context
    g.translateBy(x:box.midX,y:box.midY)
    if side { g.rotate(by:.degrees(90)) }
    let w = side ? box.height:box.width
    let h = side ? box.width:box.height
    g.scaleBy(x:w/12,y:h/30)
    g.addFilter(.shadow(color:dye(0x213e36).opacity(0.4),radius:0.85,x:0,y:0.8))
    g.drawLayer { cloth in
        let dark = dye(0x326955)
        for sign:CGFloat in [-1,1] {
            var layer = cloth
            layer.scaleBy(x:sign,y:sign)
            var tail = Path()
            tail.move(to:CGPoint(x:-3,y:2))
            tail.addQuadCurve(to:CGPoint(x:4.9,y:14.6),control:CGPoint(x:-4,y:10))
            tail.addQuadCurve(to:CGPoint(x:3,y:2),control:CGPoint(x:5.8,y:7))
            tail.closeSubpath()
            layer.fill(tail,with:.color(dye(sign>0 ? 0x80c6aa:0x97d7b9)))
            layer.stroke(tail,with:.color(dark),lineWidth:0.7)
            var stitch = Path()
            stitch.move(to:CGPoint(x:-1.9,y:4))
            stitch.addQuadCurve(to:CGPoint(x:4,y:12.7),control:CGPoint(x:-1.5,y:9))
            layer.stroke(stitch,with:.color(dye(0xfff8dc)),style:StrokeStyle(lineWidth:0.85,dash:[1.5,1]))
            var crease = Path()
            crease.move(to:CGPoint(x:1,y:2))
            crease.addQuadCurve(to:CGPoint(x:3.8,y:11),control:CGPoint(x:1,y:7))
            layer.stroke(crease,with:.color(dark.opacity(0.46)),lineWidth:0.85)
        }
        cloth.rotate(by:.degrees(-17))
        let core = Path(roundedRect:CGRect(x:-5,y:-4.6,width:10,height:9.2),cornerRadius:2.6)
        cloth.fill(core,with:.color(dye(0x529879)))
        cloth.stroke(core,with:.color(dark),lineWidth:0.8)
        cloth.rotate(by:.degrees(29))
        let band = Path(roundedRect:CGRect(x:-5.4,y:-2.8,width:10.8,height:5.6),cornerRadius:1.2)
        cloth.fill(band,with:.color(dye(silk[0])))
        cloth.stroke(band,with:.color(dark),lineWidth:0.8)
        cloth.fill(Path(CGRect(x:-4.8,y:0.8,width:9.6,height:1)),with:.color(dark.opacity(0.32)))
    }
}

private func hem(_ g:inout GraphicsContext,_ r:CGRect,_ vertical:Bool,_ index:Int) {
    guard r.width>0,r.height>0 else {return}
    let ink = dye(fold[index%9])
    let depth = vertical ? r.width:r.height
    g.fill(Path(r),with:.color(dye(silk[index%9])))
    g.fill(Path(r),with:.color(ink.opacity(0.38)))
    let half = vertical ? CGRect(x:r.minX,y:r.minY,width:depth/2,height:r.height)
                        : CGRect(x:r.minX,y:r.minY,width:r.width,height:depth/2)
    wash(&g,half,[.white.opacity(0.18),ink.opacity(0.52)],vertical:!vertical)
    var p = Path()
    p.move(to:CGPoint(x:vertical ? r.midX:r.minX,y:vertical ? r.minY:r.midY))
    p.addLine(to:CGPoint(x:vertical ? r.midX:r.maxX,y:vertical ? r.maxY:r.midY))
    g.stroke(p,with:.color(ink.opacity(0.65)),lineWidth:1.1)
    g.stroke(p,with:.color(dye(0xfffae3)),style:StrokeStyle(lineWidth:0.85,lineCap:.round,dash:[2.4,2.3]))
}

private struct Cloth:View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side:Bool { c.edge != .bottom }
    var body:some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                let length = side ? s.height:s.width
                let width = side ? s.width:s.height
                guard width>0,length>0 else {return}
                let rim = min(width*0.112,side ? 7:5.4)
                func strip(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {
                    side ? CGRect(x:y,y:x,width:h,height:w):CGRect(x:x,y:y,width:w,height:h)
                }
                g.fill(Path(bounds),with:.color(dye(0xffebcf)))
                for y in [0,width-rim] {
                    hem(&g,strip(0,y,length,rim),side,0)
                }
                if let pin = c.pinButton {
                    let top = strip(0,0,pin.maxY+0.5,width)
                    wash(&g,top,[dye(0xe0c6e6),dye(0xfff3db),dye(0xc1dfcd)],vertical:false)
                    weave(&g,top,5,false)
                    hem(&g,strip(0,0,pin.maxY+0.5,rim*0.68),true,0)

                }
                var previous:CGFloat?
                for (i,tile) in c.tiles.enumerated() {
                    let r = face(tile,side:side)
                    let a = side ? r.minY:r.minX
                    let b = side ? r.maxY:r.maxX
                    let start = max(previous ?? (c.pinButton?.maxY ?? 0),a-rim*1.55)
                    hem(&g,strip(start,0,a-start,width),!side,i)
                    let col = dye(silk[i%9])
                    g.fill(Path(r),with:.color(dye(0xfff9ed).opacity(0.68)))
                    g.fill(Path(r),with:.color(col.opacity(0.82)))
                    wash(&g,r,[.white.opacity(0.19),.white.opacity(0.02),.white.opacity(0.16)],vertical:i%2==0)
                    weave(&g,r,i,false)
                    allowance(&g,r,i,side)
                    let margin = side ? r.minX:r.minY
                    for y in [0,width-margin] {
                        hem(&g,strip(a,y,b-a,margin),side,i)
                    }
                    previous = b
                    if i == c.tiles.count-1 {
                        hem(&g,strip(b,0,rim,width),!side,i)
                    }
                }
                let buttons = [c.addButton,c.settingsButton,c.pinButton]
                if let last = previous {
                    let start = min(length,last+rim)
                    let panel = strip(start,0,length-start,width)
                    wash(&g,panel,[dye(0xffdfbc),dye(0xfff3db),dye(0xc1dfcd)],vertical:side)
                    weave(&g,panel,11,false)
                    if !side, let add = c.addButton {
                        let join = max(start,add.minX-4)
                        wash(&g,strip(start,0,join-start,width),[dye(0xe1cdec),dye(0xffeed8)])
                        hem(&g,strip(join-2,0,3,width),true,2)
                    }
                    for y in [0,width-rim*0.68] {
                        hem(&g,strip(start,y,length-start,rim*0.68),side,0)
                    }
                    if side { hem(&g,strip(length-rim,0,rim,width),false,0) }
                }
                for (i,button) in buttons.enumerated() {
                    if let button { buttonPatch(&g,button,i) }
                }
                tie(&g,knotArea(s,side:side,occupied:c.occupied),side)
            }
            DMAnimation(c,fps:6) { t in
                Canvas { g,s in
                    let u = 0.5+0.49*sin(t*0.09)
                    let length = side ? s.height:s.width
                    let center = CGPoint(x:side ? s.width/2:u*length,y:side ? u*length:s.height/2)
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.radialGradient(Gradient(colors:[.white.opacity(0.21),.white.opacity(0)]),center:center,startRadius:0,endRadius:max(70,length*0.34)))
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = face(c.tiles[i],side:side).insetBy(dx:0.8,dy:0.8)
                let down = c.pressedIndex == i
                let hot = c.hoveredIndex == i
                Canvas { g,s in
                    let box = CGRect(origin:.zero,size:s)
                    wash(&g,box,[dye(0xffac44).opacity(0.44),dye(0xffefab),.white,.white,dye(0xffefab),dye(0xffac44).opacity(0.44)],vertical:side)
                    weave(&g,box,i,true)
                    allowance(&g,box,i,side)
                }
                .opacity(down ? 0.18:hot ? (c.isPreview ? 0.9:1):0)
                .animation(reduced || c.isPreview || down ? nil:.easeInOut(duration:0.48),value:hot)
                .overlay(Color.black.opacity(down ? 0.13:0))
                .frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
            }
            ForEach([c.addButton,c.settingsButton,c.pinButton].indices,id:\.self) { i in
                if let r = [c.addButton,c.settingsButton,c.pinButton][i] {
                    let control: SkinControl = [.add,.settings,.pin][i]
                    Rectangle().fill(Color.white.opacity(c.hoveredControl == control ? 0.76:0))
                        .overlay(Color.black.opacity(c.pressedControl == control ? 0.16:0))
                        .frame(width:max(0,r.width-4),height:max(0,r.height-4)).position(x:r.midX,y:r.midY)
                }
            }
        }
    }
}
