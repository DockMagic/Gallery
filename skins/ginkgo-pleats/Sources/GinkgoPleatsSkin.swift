import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct GinkgoPleatsSkin: DockSkin {
    let id = "ginkgo-pleats"
    let name = "Ginkgo Pleats"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x282d09), secondaryText: ink(0x484616), separator: ink(0x99813b))
    }
    func background(_ c: SkinContext) -> some View { Grove(c:c) }
}

private typealias P = CGPoint
private func point(_ x: CGFloat,_ y: CGFloat) -> P { P(x:x,y:y) }
private func wash(_ colors:[Color], _ h:CGFloat) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors), startPoint:.zero,endPoint:point(0,h))
}

private struct Grove: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let h = side ? c.size.width : c.size.height
        ZStack(alignment:.topLeading) {
            Canvas { ctx,_ in
                if side {
                    ctx.translateBy(x:h,y:0)
                    ctx.rotate(by:.degrees(90))
                }
                let border = Self.margin(length,h)
                ctx.fill(border,with:wash([ink(0xffef95),ink(0xfffad0),ink(0xffed91)],h))
                ctx.clip(to:border)
                var x = -h
                var i = 0
                while x < length {
                    let span = h*(1.6+0.31*sin(CGFloat(i)*4.2))
                    let base = point(x+span*(0.5+0.24*cos(CGFloat(i)*2)),h)
                    for j in 0...21 {
                        let end = x+span*CGFloat(j)/21
                        var ray = Path()
                        ray.move(to:base)
                        ray.addQuadCurve(to:point(end,0),control:point(0.33*base.x+0.67*end,h*0.64))
                        ctx.stroke(ray,with:.color(ink(0xc38c19).opacity(j%4==0 ? 0.27:0.155)),lineWidth:0.72)
                    }
                    x += span
                    i += 1
                }
                ctx.stroke(border,with:.color(ink(0xc19028)),lineWidth:1.6)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i || c.pressedIndex == i
                let amount: CGFloat = hot ? (c.isPreview ? 0.61 : 1) : 0
                Blade(progress:c.dockVisible || c.isPreview ? amount:0, pressed:c.pressedIndex == i, seed:CGFloat(i), side:side)
                    .frame(width:r.width+(side ? 0:10),height:r.height+(side ? 4:0))
                    .position(x:r.midX,y:r.midY)
                    .id(c.dockVisible)
                    .animation(reduced || !c.dockVisible || c.isPreview ? nil : .easeInOut(duration:hot ? 1.35:0.55),value:amount)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }

    static func margin(_ w:CGFloat,_ h:CGFloat) -> Path {
        var p = Path()
        let r = min(w*0.25,h*0.29)
        p.move(to:point(0,r))
        p.addQuadCurve(to:point(r,1),control:.zero)
        let n = max(1,Int((w-2*r)/(h*1.15)))
        for k in 0...1 {
            for i in 1...n {
                let t = CGFloat(i)/CGFloat(n)
                let u = t+0.22*sin(2.47*CGFloat(i))*sin(.pi*t)/CGFloat(n)
                let x = r+u*(w-2*r)
                let d = 4.85+0.44*sin(3.7*CGFloat(i+k))
                let a = k==0 ? x:w-x
                let b = p.currentPoint?.x ?? a
                let y:CGFloat = k==0 ? d:h-d
                let cy:CGFloat = k==0 ? -1.26:h+1.26
                p.addCurve(to:point(a,y),control1:point(b+(a-b)*0.21,cy),control2:point(a+(b-a)*0.24,cy))
            }
            if k==0 {
                p.addCurve(to:point(w-r,h-1),control1:point(w+r*0.26,0),control2:point(w+r*0.26,h))
            }
        }
        p.addQuadCurve(to:point(0,h-r),control:point(0,h))
        p.closeSubpath()
        return p
    }
}

struct Blade: View, Animatable {
    var progress: CGFloat
    let pressed: Bool
    let seed: CGFloat
    let side: Bool
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    static func light(_ t:CGFloat,_ fraction:CGFloat) -> CGFloat {
        min(1,max(0,(t-0.68*fraction)/0.32))
    }
    var body: some View {
        Canvas { g,s in
            let length = side ? s.height:s.width
            let breadth = side ? s.width:s.height
            guard length > 8, breadth > 10 else { return }
            if side {
                g.translateBy(x:0,y:s.height)
                g.rotate(by:.degrees(-90))
            }
            let inset: CGFloat = side ? 4.4:2.0
            g.translateBy(x:side ? 1.9:3.5,y:inset)
            draw(&g,length-(side ? 3.4:7),breadth-2*inset)
        }
    }

    // The veins share a base. Only light the parts that have diverged.
    static func spread(_ t:CGFloat) -> CGFloat {
        t*(1.18-0.18*t)
    }
    static func intervals(_ h:CGFloat) -> Int {
        max(2,Int(h/6.2))
    }
    static func beginning(_ j:Int, _ h:CGFloat, _ length:CGFloat) -> CGFloat {
        let offset = abs(j-intervals(h)/2)
        if offset == 0 { return 0 }
        let pitch = h/CGFloat(intervals(h))
        let slope = 0.65*h/length
        let distance:CGFloat = offset.isMultiple(of:2) ? 2:1
        let target = min(1,4.16*hypot(1,slope)/(pitch*distance))
        // Invert spread to leave a strip of gold between bright strokes.
        let start = 2*target/(1.18+sqrt(1.18*1.18-0.72*target))
        return start+(1-start)*0.085*(1+sin(3.9*CGFloat(j)))
    }

    func draw(_ g:inout GraphicsContext,_ w:CGFloat,_ h:CGFloat) {
        let unit = min(h/38,w/36)
        let wide = min(1,max(0,(w/h-1.3)/1.35))
        let stemSize = min(1,unit)
        let base = side ? 7.3*stemSize : 7.6*stemSize-3
        let root = point(base,h*(0.50+0.013*sin(seed*2.3)+0.036*wide))
        let tip = h*(0.48+0.031*cos(seed*2.7))
        let split = min(w*0.24,h*(side ? 0.17:0.245-0.033*wide))
        let shoulder = w-h*(0.16+0.02*sin(seed))
        let span = shoulder-base
        let tall = side ? min(1,max(0,(w/h-1.15)*2.4)) : 0
        let throat = base+span*(0.18+0.078*tall-0.147*wide)
        let halfWidth = h*(0.338-0.058*wide-0.046*tall)
        var leaf = Path()
        leaf.move(to:root)
        leaf.addCurve(to:point(throat,root.y-halfWidth),
                      control1:point(base+0.33*(throat-base),root.y-0.055*h),
                      control2:point(base+0.52*(throat-base),root.y-halfWidth*0.83))
        leaf.addCurve(to:point(shoulder,0.02*h),
                      control1:point(throat+0.21*span,root.y-halfWidth-0.066*h),
                      control2:point(shoulder-0.22*span,0.035*h))
        // Four ripples, with a cleft separating the two halves of the fan.
        let wave = 0.073+0.018*sin(seed*3.1)
        leaf.addCurve(to:point(w-h*wave,h*0.215),
                      control1:point(w-0.04*h,-0.055*h),control2:point(w+0.01*h,0.12*h))
        leaf.addCurve(to:point(w-split,tip),
                      control1:point(w+0.07*h,0.32*h),control2:point(w-0.055*h,tip-0.05*h))
        leaf.addCurve(to:point(w-0.083*h,0.735*h),
                      control1:point(w-0.04*h,tip+0.04*h),control2:point(w+0.045*h,0.63*h))
        leaf.addCurve(to:point(shoulder-0.03*h,0.98*h),
                      control1:point(w+0.02*h,0.87*h),control2:point(w-0.06*h,1.04*h))
        leaf.addCurve(to:point(throat,root.y+halfWidth),
                      control1:point(shoulder-0.23*span,0.97*h),
                      control2:point(throat+0.21*span,root.y+halfWidth+0.052*h))
        leaf.addCurve(to:root,
                      control1:point(base+0.52*(throat-base),root.y+halfWidth*0.83),
                      control2:point(base+0.33*(throat-base),root.y+0.055*h))
        leaf.closeSubpath()

        let green = min(1,progress*1.7)
        if pressed { g.translateBy(x:0,y:unit) }
        var shade = g
        shade.translateBy(x:0,y:1.35*unit)
        shade.fill(leaf,with:.color(ink(0x985510).opacity(0.44)))
        var stem = Path()
        func stalk(_ x:CGFloat,_ y:CGFloat) -> P {
            point(root.x-x*stemSize,root.y+y*stemSize)
        }
        stem.move(to:stalk(-2,0))
        stem.addLine(to:stalk(5,0))
        stem.addCurve(to:stalk(7.55,3.4),control1:stalk(7,0),control2:stalk(7.7,1.2))
        stem.addQuadCurve(to:stalk(4.45,5.25),control:stalk(7.45,6.4))
        let line = StrokeStyle(lineWidth:2.55*stemSize,lineCap:.round,lineJoin:.round)
        g.stroke(stem,with:.color(ink(0x995502)),style:line)
        g.stroke(stem,with:.color(ink(0x498010).opacity(green)),style:line)
        g.stroke(stem,with:.color(ink(0xffda47)),lineWidth:0.72*stemSize)
        let outline = StrokeStyle(lineWidth:1.7*unit,lineJoin:.round)
        g.stroke(leaf,with:.color(ink(0xb96a01)),style:outline)
        g.stroke(leaf,with:.color(ink(0x448114).opacity(green)),style:outline)
        g.fill(leaf,with:wash([ink(0xffdf47),ink(0xffeb84),ink(0xffd049)],h))
        g.clip(to:leaf)
        let rim = StrokeStyle(lineWidth:(4.4-1.9*wide)*unit,lineJoin:.round)
        g.stroke(leaf,with:wash([ink(0xffbd03),ink(0xffd430),ink(0xe69909)],h),style:rim)
        g.stroke(leaf,with:wash([ink(0xa5dc30),ink(0x8dc828),ink(0x6dad14)].map{$0.opacity(green)},h),style:rim)

        let n = Self.intervals(h)
        let length = w-root.x
        for j in 0...n {
            let t = CGFloat(j)/CGFloat(n)
            let dy = h*t-root.y
            func ray(_ from:CGFloat,_ to:CGFloat) -> Path {
                var p = Path()
                p.move(to:point(root.x+length*from,root.y+dy*Self.spread(from)))
                let y = Self.spread(from)+(to-from)*(0.59-0.18*from)
                p.addQuadCurve(to:point(root.x+length*to,root.y+dy*Self.spread(to)),
                               control:point(root.x+length*(from+to)/2,root.y+dy*y))
                return p
            }
            g.stroke(ray(0,1),with:.color(ink(0xca7d00).opacity(0.26)),lineWidth:0.72*unit)
            let a = Self.light(progress,t)
            let begin = Self.beginning(j,h,length)
            if a > 0 {
                g.stroke(ray(begin,begin+(1-begin)*a),with:.color(ink(0xffffed)),lineWidth:min(1.08,unit))
            }
        }
        g.stroke(leaf,with:.color(.white.opacity(0.54)),lineWidth:1.4*unit)
        if pressed { g.fill(leaf,with:.color(ink(0xb67a00).opacity(0.22))) }
    }
}
