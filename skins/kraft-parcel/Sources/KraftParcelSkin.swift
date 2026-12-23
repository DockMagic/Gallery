import DockMagicKit
import SwiftUI

struct KraftParcelSkin: DockSkin {
    let id = "kraft-parcel"
    let name = "Kraft Parcel"
    var shell: SkinShell { SkinShell(material:false, cornerRadius:4) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear, text:Color(white:0.14), secondaryText:Color(white:0.28), separator:ink.opacity(0.58))
    }
    func background(_ c: SkinContext) -> some View { Parcel(c:c) }
}
private let ink = Color(red:0.22,green:0.085,blue:0.025)
private let honey = Color(red:0.81,green:0.575,blue:0.33)
private let toast = Color(red:0.53,green:0.29,blue:0.115)
private let light = Color(red:1,green:0.84,blue:0.59)
private typealias P = CGPoint

private func ramp(_ colors:[Color],_ a:P,_ b:P)->GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors),startPoint:a,endPoint:b)
}
private func paper(_ g:inout GraphicsContext,_ w:CGFloat,_ h:CGFloat) {
    let bounds = Path(roundedRect:CGRect(x:0,y:0,width:w,height:h),cornerRadius:4)
    g.clip(to:bounds)
    let kraft = Color(red:0.79,green:0.59,blue:0.387)
    g.fill(bounds,with:ramp([honey,kraft,kraft,honey],.zero,P(x:0,y:h)))
    g.fill(bounds,with:ramp([.clear,light.opacity(0.38),.clear],
                            P(x:0,y:-h*0.24),P(x:h*0.025,y:h*0.55)))
    var seed:UInt64 = 316
    func rnd()->CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
    var x = -h
    var rising = true
    while x < w {
        let run = h*(1.6+rnd()*2)
        let y:CGFloat = rising ? h : 0
        var line = Path()
        line.move(to:P(x:x,y:y))
        line.addCurve(to:P(x:x+run,y:h-y),
                      control1:P(x:x+run*0.33,y:y*0.72+h*0.14),
                      control2:P(x:x+run*0.61,y:h*0.55+rnd()*4))
        g.stroke(line,with:.color(ink.opacity(0.055)),lineWidth:3)
        g.stroke(line,with:.color(ink.opacity(0.17)),lineWidth:1)
        var ridge=g
        ridge.translateBy(x:0,y:-1.05)
        ridge.stroke(line,with:.color(light.opacity(0.52)),lineWidth:1)
        x += h*(1.25+rnd()*1.7)
        rising.toggle()
    }
    for flipped in [false,true] {
        var f=g
        if flipped { f.translateBy(x:w,y:0); f.scaleBy(x:-1,y:1) }
        var flap=Path()
        flap.move(to:.zero)
        flap.addLine(to:P(x:h*0.36,y:h*0.51))
        flap.addLine(to:P(x:0,y:h))
        flap.closeSubpath()
        f.stroke(flap,with:.color(ink.opacity(0.6)),lineWidth:2.6)
        f.fill(flap,with:ramp([toast,honey,light],.zero,P(x:h*0.35,y:0)))
        f.stroke(flap,with:.color(light.opacity(0.75)),lineWidth:0.8)
    }
    for i in 0..<6 {
        var fibres=Path()
        for _ in 0..<Int(w*h/18) {
            let a=P(x:rnd()*w,y:rnd()*h)
            fibres.move(to:a)
            fibres.addLine(to:P(x:a.x+0.35+rnd()*CGFloat(i%3+1),y:a.y+rnd()*1.35-0.675))
        }
        g.stroke(fibres,with:.color((i<3 ? ink : Color.white).opacity(0.22)),lineWidth:0.48)
    }
    g.stroke(bounds,with:.color(ink.opacity(0.45)),lineWidth:1.5)
}
private struct Parcel: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        Group {
            Canvas { g,s in
                var base=g
                if side { base.translateBy(x:s.width,y:0); base.rotate(by:.degrees(90)) }
                paper(&base,side ? s.height:s.width,side ? s.width:s.height)
                for r in [c.pinButton,c.settingsButton,c.addButton].compactMap({$0}) {
                    let p=Path(ellipseIn:r.insetBy(dx:0.2,dy:0.2))
                    g.stroke(p,with:ramp([ink,light],P(x:r.midX,y:r.minY),P(x:r.midX,y:r.maxY)),lineWidth:1.6)
                    g.fill(p,with:ramp([honey,light],P(x:r.midX,y:r.minY),P(x:r.midX,y:r.maxY)))
                }
            }
            .overlay(alignment:.topLeading) { ZStack(alignment:.topLeading) {
            ForEach(c.tiles.indices,id:\.self) { i in
                let r=c.tiles[i]
                let down=c.pressedIndex==i
                let open=c.hoveredIndex==i || down
                LabelWrap(side:side,variant:i,previewOpen:c.isPreview && open,loose:open ? (c.isPreview ? 0.9:1):0,press:down && !c.isPreview ? 1:0)
                    .frame(width:r.width+12,height:r.height+12)
                    .offset(x:r.minX-6,y:r.minY-6)
                    .animation(reduce || c.isPreview ? nil:.easeInOut(duration:0.64),value:open)
                    .animation(reduce || c.isPreview ? nil:.easeOut(duration:0.16),value:down)
                
            }
            } }
        }
    }
}

private let ruby = Color(red:0.8,green:0.025,blue:0.075)
private func cord(_ g:inout GraphicsContext,_ p:Path,_ d:CGFloat) {
    var shadow=g
    shadow.translateBy(x:0.25,y:0.85)
    shadow.stroke(p,with:.color(ink.opacity(0.48)),style:StrokeStyle(lineWidth:d+0.7,lineCap:.round,lineJoin:.round))
    g.stroke(p,with:.color(Color(red:0.46,green:0.02,blue:0.03)),style:StrokeStyle(lineWidth:d+0.4,lineCap:.round,lineJoin:.round))
    g.stroke(p,with:.color(ruby),style:StrokeStyle(lineWidth:d,lineCap:.round,lineJoin:.round))
    for i in 0...3 {
        var strand=g
        let v=CGFloat(i)/3
        strand.translateBy(x:(v-0.5)*d*0.72,y:(v-0.5)*d*0.72)
        strand.stroke(p,with:.color(Color(white:1-0.16*Double(v))),style:StrokeStyle(lineWidth:d*0.31,lineJoin:.round,dash:[d*1.24,d*1.56],dashPhase:v*d*0.33))
    }
    var sheen=g
    sheen.translateBy(x:-0.38,y:-0.55)
    sheen.stroke(p,with:.color(.white.opacity(0.35)),lineWidth:0.55)
}
struct WrapGeometry {
    let length:CGFloat
    
    let side:Bool
    let t:CGFloat
    var end:CGFloat { side ? 0.28 : -1.45 }
    var edge:CGFloat { side ? 4.45 : 3.1 }
    var reach:CGFloat { min(21,length*0.38) }
    var knot:CGFloat { 7+(min(length*0.47,reach+6)-7)*t }
    var span:CGFloat { 2+(reach-2)*t }
    var tieY:CGFloat { side ? 3.93 : 1.95 }
    var tail:CGFloat { 8 + (reach*0.83-8)*t }
    var ripple:CGFloat { t*(side ? 0.75:1.1) }

    func outline(height h:CGFloat, variant:Int)->Path {
        var path=Path()
        let start=end+4
        let count=max(2,Int(length/30))
        path.move(to:P(x:start,y:edge))
        for bottom in [false,true] {
            func point(_ x:CGFloat,_ y:CGFloat)->P {
                bottom ? P(x:length-x,y:h-y) : P(x:x,y:y)
            }
            let step=(length-2*start)/CGFloat(count)
            for i in 0..<count {
                let x=start+CGFloat(i)*step
                let amp=ripple*(0.75+0.12*CGFloat((i+variant)%3))
                path.addCurve(to:point(x+step,edge), control1:point(x+step*0.28,edge-amp*2),
                              control2:point(x+step*0.66,edge+amp*1.4))
            }
            path.addQuadCurve(to:point(length-end,edge+4),control:point(length-end,edge))
            path.addLine(to:point(length-end,h-edge-4))
            path.addQuadCurve(to:point(length-start,h-edge),control:point(length-end,h-edge))
        }
        path.closeSubpath()
        return path
    }
}

private func tie(_ g:inout GraphicsContext,_ m:WrapGeometry,_ press:CGFloat) {
    g.translateBy(x:m.knot,y:m.tieY)
    g.scaleBy(x:1-press*0.1,y:1-press*0.3)
    let wine=Color(red:0.47,green:0.025,blue:0.04)
    let t=m.t
    for sign:CGFloat in [-1,1] {
        var f=g
        f.scaleBy(x:sign,y:1)
        let reach=m.span
        let lift=t*(sign<0 ? 5.48:5.25)
        var loop=Path()
        loop.move(to:.zero)
        loop.addCurve(to:P(x:reach,y:-lift*0.26),
                      control1:P(x:reach*0.48,y:-lift*0.4),
                      control2:P(x:reach*0.97,y:-lift*1.47))
        loop.addCurve(to:.zero,control1:P(x:reach*1.06,y:lift*0.57),
                      control2:P(x:reach*0.72,y:lift*0.25))
        var shade=f
        shade.translateBy(x:0,y:0.55)
        shade.stroke(loop,with:.color(ink.opacity(0.54)),lineWidth:2.5)
        f.stroke(loop,with:.color(wine),lineWidth:2.35)
        f.stroke(loop,with:.color(ruby),lineWidth:2.15)
        f.stroke(loop,with:.color(.white),style:StrokeStyle(lineWidth:1.85,dash:[2.1,6.4],dashPhase:sign))
        let l=m.tail*(sign<0 ? 0.86:1.08)
        var tail=Path()
        tail.move(to:.zero)
        tail.addCurve(to:P(x:l,y:sign<0 ? 4.25:3.75),
                      control1:P(x:2,y:4.35),control2:P(x:l*0.55,y:3.15))
        cord(&f,tail,2.05)
    }
    // Two curved passes of cord, with the upper pass catching the light.
    for over in [false,true] {
        var k=g
        if over { k.scaleBy(x:-1,y:1) }
        var cross=Path()
        cross.move(to:P(x:-3.45,y:-2.7))
        cross.addCurve(to:P(x:3.45,y:2.5),control1:P(x:-0.25,y:-2.6),control2:P(x:1.1,y:0.65))
        let stroke=StrokeStyle(lineWidth:3.9,lineCap:.round)
        k.stroke(cross,with:.color(wine),style:stroke)
        k.stroke(cross,with:ramp([.red,ruby,wine],P(x:0,y:-2),P(x:0,y:3)),
                 style:StrokeStyle(lineWidth:3.15,lineCap:.round))
        k.stroke(cross,with:.color(.white),style:StrokeStyle(lineWidth:2.9,dash:[3.2,7],dashPhase:over ? 6.8:9.5))
        k.translateBy(x:0,y:-0.95)
        k.stroke(cross,with:.color(.white.opacity(0.45)),lineWidth:0.65)
    }
}

private struct LabelWrap:View,Animatable {
    let side:Bool
    let variant:Int
    let previewOpen:Bool
    var loose:CGFloat
    var press:CGFloat
    var animatableData:AnimatablePair<CGFloat,CGFloat> {
        get { .init(loose,press) }
        set { loose=newValue.first; press=newValue.second }
    }
    var body:some View {
        Canvas { g,s in
            g.translateBy(x:6,y:6)
            if side { g.translateBy(x:s.width-12,y:0); g.rotate(by:.degrees(90)) }
            let w=(side ? s.height:s.width)-12
            let h=(side ? s.width:s.height)-12
            let t:CGFloat=previewOpen ? 0.92 : loose*(1-press*0.58)
            let m=WrapGeometry(length:w,side:side,t:t)
            let e=m.end, a=m.edge
            let face=m.outline(height:h,variant:variant)
            var shadow=g
            shadow.translateBy(x:0,y:0.85)
            shadow.stroke(face,with:.color(ink.opacity(0.29)),lineWidth:1.8)
            g.fill(face,with:.color(Color(red:1,green:0.994,blue:0.975)))
            if t>0 {
                var paper=g
                paper.clip(to:face)
                let grey=Color(red:0.42,green:0.39,blue:0.36)
                for lower in [false,true] {
                    var f=paper
                    if lower { f.translateBy(x:w,y:h); f.rotate(by:.degrees(180)) }
                    f.clip(to:Path(CGRect(x:0,y:0,width:w,height:7)))
                    let count=max(2,Int(w/32))
                    for j in 0..<count {
                        let x=w*(CGFloat(j)+0.4+0.09*CGFloat((variant+j)%3))/CGFloat(count)
                        let d:CGFloat=j%2==0 ? 1:-1
                        var crease=Path()
                        crease.move(to:P(x:x-d*6,y:a-1))
                        crease.addQuadCurve(to:P(x:x+d*9*t,y:7),control:P(x:x,y:a+1.5))
                        let fade=ramp([grey.opacity(0.32*t),.clear],P(x:0,y:a),P(x:0,y:7))
                        for width:CGFloat in [4,2.5,1] {
                            var layer=f
                            layer.opacity=0.47
                            layer.stroke(crease,with:fade,lineWidth:width)
                        }
                    }
                }
            }
            var p=Path()
            let slack=t*(side ? 4.75:5.1)
            let gap = max(0,m.knot+m.span-4-e)
            p.move(to:P(x:e+4+gap,y:m.tieY-t))
            p.addCurve(to:P(x:w-e-4,y:a),control1:P(x:gap+(w-gap)*0.29,y:a-slack*1.48),control2:P(x:gap+(w-gap)*0.68,y:a-slack))
            p.addQuadCurve(to:P(x:w-e,y:a+4),control:P(x:w-e,y:a))
            p.addLine(to:P(x:w-e,y:h-a-4))
            p.addQuadCurve(to:P(x:w-e-4,y:h-a),control:P(x:w-e,y:h-a))
            p.addCurve(to:P(x:e+4,y:h-a),control1:P(x:w*0.76,y:h-a+slack*0.86),control2:P(x:w*0.38,y:h-a+slack*1.6))
            p.addQuadCurve(to:P(x:e,y:h-a-4),control:P(x:e,y:h-a))
            p.addLine(to:P(x:e,y:a+4))
            p.addQuadCurve(to:P(x:e+4,y:a),control:P(x:e,y:a))
            p.addLine(to:P(x:m.knot-m.span,y:m.tieY-t))
            cord(&g,p,side ? 2.9:2.55)
            tie(&g,m,press)
        }
    }
}
