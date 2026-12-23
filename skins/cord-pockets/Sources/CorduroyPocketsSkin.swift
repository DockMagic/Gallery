import DockMagicKit
import SwiftUI

func dye(_ n:Int, _ a:Double = 1) -> Color {
    Color(red: Double(n>>16)/255, green: Double((n>>8)&255)/255, blue: Double(n&255)/255, opacity:a)
}
struct CorduroyPocketsSkin: DockSkin {
    let id = "corduroy-pockets"
    let name = "Corduroy Pockets"
    var colors: SkinColors {
        SkinColors(palette:.mocha, hover:.clear, pressed:.clear, selected:dye(0xffbd59,0.08), text:dye(0xfff4d5), secondaryText:dye(0xffdfad), separator:dye(0xffdb86))
    }
    func background(_ c:SkinContext) -> some View { Trousers(c:c) }
}
struct Trousers: View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let side = c.edge != .bottom
        let h = side ? c.size.width : c.size.height
        let length = side ? c.size.height : c.size.width
        ZStack {
            Canvas { g,_ in
                orient(&g)
                cloth(&g, length,h,0)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let hot = (c.dockVisible || c.isPreview) && (c.hoveredIndex == i || down)
                Pocket(start:side ? r.minY : r.minX, w:side ? r.height : r.width, h:h, edge:c.edge == .bottom ? 0 : c.edge == .left ? 1 : 2, down:down, phase:hot ? (c.isPreview ? 0.81 : 1) : 0)
                    .animation(reduced || c.isPreview || !c.dockVisible ? nil : .easeInOut(duration:0.96), value:hot)
            }
        }.frame(width:c.size.width,height:c.size.height).clipped()
    }
    func orient(_ g:inout GraphicsContext) {
        rotateBar(&g,c.edge == .bottom ? 0 : c.edge == .left ? 1 : 2,c.size.width)
    }
}
func rotateBar(_ g:inout GraphicsContext,_ edge:Int,_ h:CGFloat) {
    if edge == 0 { return }
    if edge == 1 { g.translateBy(x:h,y:0) }
    g.rotate(by:.degrees(90))
    if edge == 2 { g.scaleBy(x:1,y:-1) }
}
func ramp(_ a:[Int],_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat)->GraphicsContext.Shading {
    .linearGradient(Gradient(colors:a.map{dye($0)}),startPoint:.init(x:x,y:y),endPoint:.init(x:u,y:v))
}
func seam(_ g:inout GraphicsContext,_ p:Path,_ s:CGFloat,_ weight:CGFloat = 1) {
    let st = StrokeStyle(lineWidth:weight*s,lineCap:.round,dash:[2.8*s,2*s])
    var shadow = g
    shadow.translateBy(x:0,y:0.72*s)
    shadow.stroke(p,with:.color(dye(0x441500)),style:st)
    g.stroke(p,with:.color(dye(0xf3b638)),style:st)
}
func line(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat)->Path {
    Path { p in p.move(to:.init(x:x,y:y)); p.addLine(to:.init(x:u,y:v)) }
}
// Each rib follows a slightly different grain. The nap brightens in a moving band.
func cloth(_ g:inout GraphicsContext,_ length:CGFloat,_ h:CGFloat,_ brush:CGFloat, offset:CGFloat = 0) {
    guard h>0,length>0 else { return }
    let s = h/48
    let field = Path(CGRect(x:0,y:0,width:length,height:h))
    g.fill(field,with:.color(dye(0x48170c)))
    let step = 7.6*s
    for i in Int(offset/step)-2...Int((offset+length)/step)+2 {
        let t = CGFloat(i)
        let x = t*step + sin(t*1.64)*0.68*s - offset
        let d = (1.4+cos(t*0.62)*1.3)*s
        let b = (7.35+sin(t*2.1)*0.72)*s
        var rib = g
        rib.concatenate(.init(a:1,b:0,c:d/h,d:1,tx:x,ty:0))
        let p = Path(CGRect(x:0,y:0,width:b,height:h))
        rib.fill(p,with:ramp([0x471509,0x893217,0xbf5829,0xc56332,0xa8421d,0x75240e,0x49160c],0,0,b,0))
        let amount = min(1,max(0,brush*2.1-x/length))
        if amount > 0 {
            rib.opacity = amount
            rib.fill(p,with:ramp([0x59200c,0x963518,0xd6652a,0xf59448,0xffbd6a,0xd56e2c,0x62230c],0,0,b,0))
            rib.opacity = 1
        }
        rib.fill(p,with:.color(dye(0x481606,0.10+0.09*cos(t*1.73))))
        for j in 0..<32 {
            let k = CGFloat(j)+t*37
            let a = b*(0.5+0.46*sin(k*22.14))
            let y = h*(0.5+0.5*cos(k*3.637))
            rib.stroke(line(a,y,a+0.32,y+1.6*s),with:.color(dye(j%2 == 0 ? 0xffdd91 : 0x411000,0.22)),lineWidth:0.55*s)
        }
    }
    for y in [2*s,h-2*s] {
        g.stroke(line(0,y,length,y),with:.color(dye(0x451002,0.44)),lineWidth:3.8*s)
        seam(&g,line(-offset,y,length,y),s*1.16,1.12)
    }
}
func foldProgress(_ phase:CGFloat) -> CGFloat {
    min(1,max(0,(phase-0.23)/0.77))
}
struct FlapPose {
    let radius, depth, hinge, reach, release: CGFloat
    init(width:CGFloat, side:Bool, phase:CGFloat) {
        radius = width * (width < 65 ? 0.29 : 0.245)
        depth = side ? 9.15 : (width < 60 ? 9.2 : 11.4)
        release = min(1,phase/0.23)
        let angle = foldProgress(phase) * CGFloat.pi
        let projection = -cos(angle)
        // The fold rolls along the cloth as it turns, keeping the tip in the outer strip.
        let closed = depth * 0.9
        reach = projection * (projection < 0 ? closed : depth)
        hinge = 47.45-depth + max(0,-projection)*closed
    }
}
struct Pocket: View, Animatable {
    var start,w,h:CGFloat
    var edge:Int
    var down:Bool
    var phase:CGFloat
    var animatableData:CGFloat {
        get { phase }
        set { phase = newValue }
    }
    var body:some View {
        Canvas { g,_ in
            guard h>0,w>0 else { return }
            rotateBar(&g,edge,h)
            g.translateBy(x:start,y:0)
            if phase>0 {
                var nap = g
                nap.clip(to:Path(CGRect(x:0,y:0,width:w,height:h)))
                cloth(&nap,w,h,phase,offset:start)
            }
            let s = h/48
            g.scaleBy(x:s,y:s)
            let width = w/s
            let a:CGFloat = edge == 0 ? -1.5 : (width < 38 ? -0.5 : 1.4)
            let insetY:CGFloat = edge == 0 ? (width < 60 ? 4.0 : 6.15) : 4.0
            let b = width-a
            func patch(_ inset:CGFloat)->Path {
                let dx = edge == 0 ? inset*0.44 : inset
                let l = a+dx, r = b-dx, y = insetY+inset, z = 48-insetY-inset
                return Path { p in
                    p.move(to:.init(x:l,y:y))
                    p.addLine(to:.init(x:r,y:y))
                    p.addLine(to:.init(x:r,y:z-5))
                    p.addLine(to:.init(x:r-7,y:z))
                    p.addLine(to:.init(x:l+7,y:z))
                    p.addLine(to:.init(x:l,y:z-5))
                    p.closeSubpath()
                }
            }
            let shape = patch(0)
            var shade = g
            shade.translateBy(x:0.3,y:1.25)
            shade.stroke(shape,with:.color(dye(0x290900,0.68)),lineWidth:2.5)
            g.stroke(shape,with:.color(dye(0x421302)),lineWidth:1.8)
            g.fill(shape,with:ramp([0xe49a52,0xc57939,0xb66730,0xd88a42,0xa55725],0,insetY,0,48-insetY))
            g.stroke(shape,with:.color(dye(0xffc383,0.57)),lineWidth:0.6)
            let band:CGFloat = width < 50 ? 4.95 : 5.5
            g.fill(patch(band),with:.color(dye(down ? 0x36160c : 0x542710)))
            for inset in [CGFloat(1.05),band-1.45] {
                thread(&g,patch(inset))
            }
            for x in [a+2.8,b-2.8] { stud(&g,x,insetY+2.55,2.03) }
            g.translateBy(x:width/2,y:0)
            flap(&g,FlapPose(width:width,side:edge != 0,phase:phase))
        }
    }
    func thread(_ g:inout GraphicsContext,_ p:Path) {
        let stitch = StrokeStyle(lineWidth:0.65,lineCap:.round,dash:[3.1,1.65])
        g.stroke(p,with:.color(dye(0xffcf46)),style:stitch)
    }
    func stud(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
        let p = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
        g.stroke(p,with:.color(dye(0x451405)),lineWidth:1.6)
        g.fill(p,with:.radialGradient(Gradient(colors:[dye(0xffedbb),dye(0xff9e55),dye(0x912f10),dye(0xffb36c)]),center:.init(x:x-0.55,y:y-0.65),startRadius:0,endRadius:r*1.18))
    }
    func flap(_ g:inout GraphicsContext,_ f:FlapPose) {
        let r = f.radius
        let d = f.depth
        let turn = foldProgress(phase)
        let top = 47.45-d
        func cut(_ y:CGFloat,_ length:CGFloat,_ half:CGFloat)->Path {
            Path { p in
                p.move(to:.init(x:-half,y:y))
                p.addLine(to:.init(x:-half,y:y+length*0.42))
                p.addQuadCurve(to:.init(x:-half*0.76,y:y+length*0.72),
                               control:.init(x:-half,y:y+length*0.67))
                p.addLine(to:.init(x:0,y:y+length))
                p.addLine(to:.init(x:half*0.76,y:y+length*0.72))
                p.addQuadCurve(to:.init(x:half,y:y+length*0.42),
                               control:.init(x:half,y:y+length*0.67))
                p.addLine(to:.init(x:half,y:y))
                p.closeSubpath()
            }
        }
        func lining(_ p:Path) {
            var cloth = g
            cloth.clip(to:p)
            cloth.fill(p,with:.color(dye(0xffe6af)))
            let count = Int(r/7)+2
            for i in -count...count {
                let x = CGFloat(i)*7
                cloth.stroke(line(x-3,top,x+3,48),with:.color(dye(i%2 == 0 ? 0x9f3823 : 0x22524c)),lineWidth:3.8)
            }
        }
        if turn > 0 {
            let opening = cut(top,d*min(0.82,turn*1.6),r*0.95)
            lining(opening)
        }
        let panel = cut(f.hinge,f.reach,r)
        g.stroke(panel,with:.color(dye(0x381306)),lineWidth:1.65)
        if f.reach > 0 {
            lining(panel)
        } else {
            g.fill(panel,with:ramp([0xf0a859,0xbf692e,0x8b4319],0,top,0,top+d))
        }
        if abs(f.reach)>3 {
            if f.reach < 0 { thread(&g,cut(f.hinge+f.reach*0.14,f.reach*0.7,r-1.4)) }
            let slot = line(-3,f.hinge+f.reach*0.55,3,f.hinge+f.reach*0.55)
            g.stroke(slot,with:.color(dye(0xffcd69)),lineWidth:2.6)
            g.stroke(slot,with:.color(dye(0x431706)),lineWidth:1.45)
        }
        g.stroke(line(-r,f.hinge,r,f.hinge),with:.color(dye(0x6d2f13)),lineWidth:1.1)
        stud(&g,min(8,r*0.63)*f.release,top+d*(0.405-0.06*f.release), down ? 2.05 : 2.75)
    }
}
