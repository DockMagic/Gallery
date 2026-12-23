import SwiftUI
import DockMagicKit

private func gold(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct PuffLayersSkin: DockSkin {
    let id = "puff-layers"
    let name = "Puff Layers"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: gold(0xffab30).opacity(0.12),
                   text: gold(0x391303), secondaryText: gold(0x602807), separator: gold(0x632004))
    }
    func background(_ c: SkinContext) -> some View { Bakery(c: c) }
}

private func wash(_ colors: [Int], _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(gold)), startPoint: CGPoint(x:x,y:y), endPoint: CGPoint(x:u,y:v))
}

private func panel(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect:r, cornerRadius:radius, style:.continuous)
}

private struct Bakery: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let side = c.edge != .bottom
                if side {
                    g.translateBy(x:s.width,y:0)
                    g.rotate(by:.degrees(90))
                }
                crust(&g, side ? s.height : s.width, side ? s.width : s.height)
            }
            DMAnimation(c, fps: 6) { t in
                Color.yellow.opacity(0.06 + 0.055*sin(t*0.65))
                    .clipShape(RoundedRectangle(cornerRadius:14)).padding(4)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let active = c.hoveredIndex == i
                let amount: CGFloat = down ? -0.45 : active ? (c.isPreview ? 0.88 : 1) : 0
                Pastry(seed:i, side:c.edge != .bottom, rising:active, puff:amount)
                    .frame(width:r.width+20,height:r.height+20)
                    .position(x:r.midX,y:r.midY)
                    .animation(reduce || c.isPreview ? nil : .easeInOut(duration:down ? 0.14 : active ? 0.82 : 1.45), value:amount)
            }
            Canvas { g,_ in
                for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    let radius = min(r.width,r.height)*0.3
                    g.fill(panel(r.insetBy(dx:-1,dy:-1),radius+1),with:.color(gold(0x813004)))
                    g.fill(panel(r,radius),with:wash([0xfff8bf,0xffdf8b,0xf5aa42],0,r.minY,0,r.maxY))
                }
            }
        }.frame(width:c.size.width,height:c.size.height).clipped()
    }
}

// Each turn overlaps its neighbour, with a curved, caramelised cut edge.
private func crust(_ g: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
    guard w > 0, h > 0 else { return }
    let count = w > h*10 ? 6 : 5
    let tip = min(w*0.26,h*1.04)
    let step = (w-tip*0.74)/CGFloat(count)
    g.clip(to:panel(CGRect(x:0,y:0,width:w,height:h),h*0.32))
    g.fill(Path(CGRect(x:0,y:h*0.084,width:w-tip*0.3,height:h*0.832)),with:.color(gold(0x752606)))
    for i in 0..<count {
        let a = CGFloat(i)
        let x = step*(a+0.06*sin(a*2.4))
        let b = step*(1.09+0.06*sin((a+1)*2.4)-0.06*sin(a*2.4))
        let d = h*(0.093+0.009*cos(a*2))
        var p = Path()
        p.move(to:.init(x:x,y:d))
        p.addCurve(to:.init(x:x+b,y:d),control1:.init(x:x+b*0.21,y:-d*0.33),control2:.init(x:x+b*0.73,y:-d*0.33))
        p.addQuadCurve(to:.init(x:x+b,y:h-d),control:.init(x:x+b*1.28,y:h*0.5))
        p.addCurve(to:.init(x:x,y:h-d),control1:.init(x:x+b*0.73,y:h+d*0.33),control2:.init(x:x+b*0.21,y:h+d*0.33))
        p.addQuadCurve(to:.init(x:x,y:d),control:.init(x:x-b*0.36,y:h*0.5))
        g.fill(p,with:wash([0x561601,0x9f3105,0xf48d19,0xffbe4d,0xcc5108,0x621901],x,0,x+b,0))
        var roll = g
        roll.clip(to:p)
        for j in 0..<2 {
            let u = x+b*(0.21+CGFloat(j)*0.11)
            var seam = Path()
            seam.move(to:.init(x:u,y:0))
            seam.addQuadCurve(to:.init(x:u,y:h),control:.init(x:u-b*0.67,y:h*0.5))
            seam.addQuadCurve(to:.init(x:u+b*0.073,y:0),control:.init(x:u-b*0.46,y:h*0.47))
            roll.fill(seam,with:wash([0x551605,0x963407,0x511603],0,0,0,h))
        }
        for bottom in [false,true] {
            var edge = roll
            edge.translateBy(x:x,y:bottom ? h : 0)
            if bottom { edge.scaleBy(x:1,y:-1) }
            var lip = Path()
            lip.move(to:.init(x:b*0.23,y:d*0.68))
            lip.addQuadCurve(to:.init(x:b*0.82,y:d*0.61),control:.init(x:b*0.47,y:-d*0.47))
            lip.addQuadCurve(to:.init(x:b*0.23,y:d*0.68),control:.init(x:b*0.54,y:d*0.53))
            edge.fill(lip,with:.color(gold(bottom ? 0xffcd5e : 0xffed9c)))
        }
    }
    // Folded end narrows towards the outermost point behind the controls.
    for j in 0..<4 {
        let u = CGFloat(j)/4
        let x = w-tip*(1-u)
        let y = h*(0.025+0.29*u*u)
        var fold = Path()
        fold.move(to:.init(x:x,y:y))
        fold.addQuadCurve(to:.init(x:w,y:h*0.54),control:.init(x:w,y:y))
        fold.addQuadCurve(to:.init(x:x,y:h-y),control:.init(x:w,y:h-y))
        fold.addQuadCurve(to:.init(x:x,y:y),control:.init(x:x+tip*0.43*(1-u),y:h*0.48))
        g.fill(fold,with:wash([0x561401,0xcf5608,0xffcc5e,0x893004],x,0,x+tip*0.41,0))
        g.stroke(fold,with:.color(gold(0x722204)),lineWidth:1.5)
    }
}

struct StackDepth {
    let thickness: CGFloat = 2
    let gap, depth, pitch, rise: CGFloat
    init(inset: CGFloat, puff: CGFloat, side: Bool) {
        rise = max(0,puff)
        let rest = max(8.6,min(10,inset-0.35))
        pitch = (rest-2)/2 + min(0,puff)*0.85
        depth = 2+2*pitch+4*rise
        gap = pitch-2+3.45*rise
    }
    func offset(_ j: Int, u: CGFloat, phase: CGFloat) -> CGFloat {
        let wave = 0.59*sin(u*12+phase)+0.23*cos(u*19+phase)
        let curl = pow(max(0,1-min(u,1-u)*9),2)*1.65
        let spread = j == 0 ? 0 : j == 1 ? rise*(0.55+0.46*cos(u*9+phase)) : 4*rise
        return CGFloat(j)*pitch+wave+curl+spread
    }
}

struct Rim {
    let x,y: CGFloat
    init(_ s: CGSize, side: Bool) {
        let k = min(s.width,s.height)
        x = side ? min(12,s.width*0.13) : s.width > s.height*1.25 ? 0 : k*0.054
        y = side ? k*0.036 : min(10,s.height*0.13)
    }
}

private struct Pastry: View, Animatable {
    let seed: Int
    let side: Bool
    let rising: Bool
    var puff: CGFloat
    var animatableData: CGFloat {
        get { puff }
        set { puff = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let r = CGRect(origin:.zero,size:size).insetBy(dx:10,dy:10)
            let rim = Rim(r.size,side:side)
            let f = r.insetBy(dx:rim.x,dy:rim.y)
            let k = min(r.width,r.height)
            let radius = k*0.14
            let lift = max(0,puff)
            let stack = StackDepth(inset:side ? rim.x : rim.y,puff:puff,side:side)
            let dx = side ? stack.depth : rim.x+2.5+puff
            let dy = side ? rim.y+2+puff : stack.depth
            let outer = f.insetBy(dx:-dx,dy:-dy)
            let shape = panel(outer,radius+min(dx,dy))
            g.fill(shape,with:wash([0xa4490e,0xd97616,0x933705],0,outer.minY,0,outer.maxY))
            g.drawLayer { layer in
                for j in (side ? [1,3] : [0,2]) {
                    var edge = layer
                    let even = j%2 == 0
                    edge.translateBy(x:j==0 || j==3 ? outer.minX : outer.maxX,
                                     y:j<2 ? outer.minY : outer.maxY)
                    edge.rotate(by:.degrees(Double(j)*90))
                    leaves(&edge,even ? outer.width : outer.height,even ? dy : dx,j,stack)
                }
            }
            let face = panel(f,radius)
            let glaze = puff < 0 ? [0xe99430,0xffce67,0xffdb82,0xf3ac42] : [0xffdc76,0xffefae,0xffdf89,0xffbf54]
            g.fill(face,with:wash(glaze,f.minX,f.minY,f.minX+3,f.maxY))
            g.fill(face,with:.color(gold(0xfffcd8).opacity(0.74*lift)))
            g.stroke(face,with:wash([0xffec9b,0xffda73,0xe88a1c],0,f.minY,0,f.maxY),lineWidth:0.7)
            if rising && lift > 0 && lift < 1 {
                g.opacity = min(1,(1-lift)*10)*min(1,lift*4)
                for j in [0,1] {
                    let x = f.minX+f.width*(j==0 ? 0.21 : 0.79)+lift*3
                    let y = f.maxY+dy*0.22+lift*(dy*0.78-1.4)
                    var shard = g
                    shard.translateBy(x:x,y:y)
                    shard.rotate(by:.degrees((j == 0 ? -34.0 : 23.0) + 36.0*(Double(lift)-0.8)))
                    if j == 1 { shard.scaleBy(x:-0.74,y:0.83) }
                    var flake = Path()
                    flake.move(to:.init(x:-5,y:-2))
                    flake.addQuadCurve(to:.init(x:4,y:-3),control:.init(x:-1,y:1.5))
                    flake.addLine(to:.init(x:3,y:1))
                    flake.addLine(to:.init(x:1,y:0.7))
                    flake.addQuadCurve(to:.init(x:-5,y:-2),control:.init(x:-3,y:5))
                    var shadow = shard
                    shadow.translateBy(x:0,y:1.1)
                    shadow.fill(flake,with:.color(gold(0x803105)))
                    shard.fill(flake,with:wash([0xffed8a,0xffb02b,0xa24307],0,-2,0,2))
                }
            }
        }
    }

    func leaves(_ g: inout GraphicsContext,_ length: CGFloat,_ depth: CGFloat,_ index: Int,_ stack: StackDepth) {
        let phase = CGFloat(seed*13+index*7)
        let margin = min(length*0.1,4)
        let span = length-2*margin
        let gap = stack.gap
        func level(_ j: Int, _ x: CGFloat) -> CGFloat {
            stack.offset(j,u:(x-margin)/span,phase:phase)
        }
        if stack.rise > 0 {
            var crumb = g
            crumb.opacity = min(1,stack.rise*2)
            let band = CGRect(x:margin,y:stack.pitch,width:span,height:depth-stack.pitch)
            crumb.fill(panel(band,3),with:wash([0xf8b839,0xffef91,0xffdc67],0,stack.pitch,0,depth))
            var x = margin+3
            var i = 0
            while x < length-margin-4 {
                let a = CGFloat(i)*2.17+phase
                let size = 0.38+0.62*pow(sin(a),2)
                let h = gap*size*0.96
                let w = min(length-margin-x,h*(1.4+0.49*cos(a*3)))
                let mid = (level(1,x)+2+level(2,x))*0.5
                let y = mid-h*0.5+sin(a*1.3)*(1-size)*gap*0.4
                let cell = panel(CGRect(x:x,y:y,width:w,height:h),min(h,w)*0.46)
                crumb.fill(cell,with:wash([0x712904,0xbf650b,0xffcf57],x,y,x+w*0.38,y+h))
                x += w+2.1+1.1*cos(a)
                i += 1
            }
        }
        // Identical sample positions keep the interpolated boundaries ordered.
        let n = max(24,Int(span/4))
        for j in 0..<3 {
            let points = (0...n).map { i -> CGPoint in
                let x = margin+span*CGFloat(i)/CGFloat(n)
                return CGPoint(x:x,y:level(j,x))
            }
            func strip(_ start: CGFloat, _ end: CGFloat, _ tones: [Int]) {
                var path = Path()
                path.addLines(points.map { CGPoint(x:$0.x,y:$0.y+start) })
                for p in points.reversed() { path.addLine(to:.init(x:p.x,y:p.y+end)) }
                path.closeSubpath()
                g.fill(path,with:wash(tones,margin,0,length-margin,0))
            }
            let tone = [0xd87813,0xf7af38,0xe78d1a][j]
            strip(2,2+min(0.85,stack.pitch-2),[0x632002,0x732706])
            strip(0,2,[0x8e3004,tone,tone,tone,0x973603])
            strip(0,0.8,[0xb7540b,0xffe399,0xffedac,0xffdf86,0xb85209])
        }
    }
}
