import SwiftUI
import DockMagicKit

private func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255,
          blue: Double(rgb&255)/255, opacity: alpha)
}

struct SpecimenSlidesSkin: DockSkin {
    let id = "specimen-slides"
    let name = "Specimen Slides"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 18) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x202432), secondaryText: ink(0x41485a), separator: ink(0x83929f))
    }
    func background(_ c: SkinContext) -> some View { Tray(c: c) }
}

private extension GraphicsContext {
    func coat(_ r: CGRect, _ radius: CGFloat, _ colors: [Color], across: Bool = false) {
        let path = Path(roundedRect: r, cornerRadius: radius)
        let end = across ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint:r.origin, endPoint:end))
    }
    func rim(_ r: CGRect, _ radius: CGFloat, _ color: Color, _ weight: CGFloat) {
        stroke(Path(roundedRect:r,cornerRadius:radius),with:.color(color),lineWidth:weight)
    }
}

private struct Tray: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                let bar = CGRect(origin:.zero,size:size)
                g.coat(bar,18,[.white,ink(0xdbe0e7),ink(0xa5b1be)],across:side)
                g.coat(bar.insetBy(dx:1,dy:1.6),17,[.white,ink(0xf3f5f8),ink(0xe2e7ed),.white],across:side)
                // A continuous rolled lip wraps both ends of the tray.
                var rail = g
                if side {
                    rail.translateBy(x:size.width,y:0)
                    rail.rotate(by:.degrees(90))
                }
                let length = side ? size.height : size.width
                let breadth = side ? size.width : size.height
                let tray = CGRect(x:0,y:0,width:length,height:breadth)
                rail.rim(tray.insetBy(dx:3,dy:3),15,ink(0x9daab8),5.8)
                rail.rim(tray.insetBy(dx:2.6,dy:2.6),15.4,.white,4.7)
                rail.rim(tray.insetBy(dx:4.45,dy:4.45),13.6,ink(0xdde4ea),1)
                for tile in c.tiles {
                    let start = side ? tile.minY : tile.minX
                    let span = side ? tile.height : tile.width
                    let count = max(1,Int((span+10)/31))
                    for j in 0..<count {
                        let x = start + (CGFloat(j)+0.5)*span/CGFloat(count)
                        guard x > 19, x < length-19 else { continue }
                        for flip in [false,true] {
                            var wall = rail
                            if flip {
                                wall.translateBy(x:0,y:breadth)
                                wall.scaleBy(x:1,y:-1)
                            }
                            let slot = CGRect(x:x-3.1,y:0.65,width:6.2,height:5.95)
                            wall.coat(slot.insetBy(dx:-0.65,dy:-0.5),2.5,[.white,ink(0xfafcff)])
                            wall.coat(slot,2.2,[ink(0x47566c),ink(0x768597),ink(0xbac6d1),ink(0xe1e8ef)])
                            wall.coat(slot.insetBy(dx:0.35,dy:0.25),2,[ink(0x3b4b62,0.55),.clear,ink(0xffffff,0.6)],across:true)
                        }
                    }
                }
                func socket(_ rect: CGRect?, _ hot: Bool, _ down: Bool) {
                    guard let r = rect else { return }
                    let d = min(r.width,r.height)*0.94
                    let b = CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
                    g.coat(b,d/2,[ink(0x94a4b4),.white])
                    g.coat(b.insetBy(dx:1,dy:1),d/2,[down ? ink(0xd6b6ee) : hot ? ink(0xe8d8fa) : ink(0xdde4eb),.white])
                }
                socket(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                socket(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                socket(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i || c.pressedIndex == i
                let down = c.pressedIndex == i
                Slide(index:i,side:side,wet:hot ? (c.isPreview ? 0.86 : 1) : 0,pressure:down ? 1 : 0)
                    .frame(width:side ? r.height+3 : r.width+4.6,height:side ? r.width+5 : r.height+8)
                    .rotationEffect(.degrees(side ? 90 : 0))
                    .position(x:r.midX,y:r.midY)
                    .animation(reduce || c.isPreview ? nil : .easeInOut(duration:hot ? 1.85 : 2.65),value:hot)
                    .animation(reduce || c.isPreview ? nil : .easeOut(duration:0.32),value:down)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

struct Slide: View, Animatable {
    let index: Int
    let side: Bool
    var wet: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(wet,pressure) }
        set { wet = newValue.first; pressure = newValue.second }
    }
    func sheet(_ glass: CGRect) -> CGRect {
        let end: CGFloat = side ? (glass.width < 47 ? 4 : 6) : 5.6
        return glass.insetBy(dx:end,dy:3)
    }

    var body: some View {
        Canvas { g,size in
            let gap: CGFloat = side ? 5.85 : 6.15
            let glass = CGRect(origin:.zero,size:size).insetBy(dx:0.7,dy:gap)
            let slip = sheet(glass)
            guard slip.width > 8, slip.height > 8 else { return }
            let face = glass.insetBy(dx:1,dy:1)
            g.coat(glass.offsetBy(dx:0,dy:0.8),1.7,[ink(0x97b0bd),ink(0x718d9c)])
            g.coat(glass,1.6,[ink(0x578790),ink(0xa9dee1),.white,ink(0x67969e)])
            g.coat(face,1,[.white,ink(0x96d5de),ink(0xc1edf1),ink(0x86c5d1),.white])
            let patch = CGRect(x:glass.minX+0.35,y:face.minY,width:slip.minX-glass.minX-0.35,height:face.height)
            g.coat(patch,0,[ink(0xfff9e9),ink(0xfff8e6),ink(0xfff2d1)])
            g.coat(CGRect(x:patch.maxX-0.8,y:patch.minY,width:0.8,height:patch.height),0,[ink(0x706d63),ink(0x999488)])
            for j in 0..<100 {
                let t = CGFloat(j+index*31)
                let x = patch.minX+0.35+(patch.width-0.7)*noise(t)
                let y = patch.minY+0.35+(patch.height-0.7)*noise(t+124)
                let a = min(y-patch.minY,patch.maxY-y) < 6 ? 0.4 : 0.15
                g.fill(Path(ellipseIn:CGRect(x:x-0.32,y:y-0.32,width:0.64,height:0.64)),with:.color(ink(0x415568,a)))
            }
            var pencil = Path()
            pencil.move(to:.init(x:patch.minX+0.5,y:patch.minY+3.5))
            pencil.addLine(to:.init(x:patch.midX,y:patch.minY+5.1))
            pencil.addLine(to:.init(x:patch.maxX-0.9,y:patch.minY+1.1))
            g.stroke(pencil,with:.color(ink(0x343747)),lineWidth:1.2)
            g.rim(face,1,.white.opacity(0.8),0.7)

            let safe = min(slip.height/2,side ? 4.65 : (size.width < 51 ? 2.3 : 3.65))
            var border = g
            g.rim(slip.offsetBy(dx:0.45,dy:1),0,ink(0x30536e,0.12),1)
            border.rim(slip.offsetBy(dx:0.45,dy:1),0,ink(0x30536e,0.55),1.2)
            g.coat(slip,0,[ink(0xb6dfe6),ink(0xe1f6f8),ink(0xf4fdfd),ink(0xc4e1ea)])
            border.rim(slip,0,ink(0x46788e),0.95)
            border.rim(slip.insetBy(dx:0.9,dy:0.9),0,.white,1)
            let x = slip.midX + sin(CGFloat(index)*3.7)*slip.width*0.16
            var glint = Path()
            glint.move(to:.init(x:x,y:slip.minY))
            glint.addLine(to:.init(x:x+7,y:slip.minY))
            glint.addLine(to:.init(x:x-1,y:slip.minY+safe))
            glint.addLine(to:.init(x:x-6,y:slip.minY+safe))
            glint.closeSubpath()
            g.fill(glint,with:.linearGradient(Gradient(colors:[.white,.white.opacity(0.08)]),startPoint:slip.origin,endPoint:.init(x:slip.minX,y:slip.minY+safe)))
            if wet > 0 {
                stain(&border,slip,safe)
            }
        }
    }

    func noise(_ t: CGFloat) -> CGFloat {
        let v = sin(t*78.233+1.83)*43758.5453
        return v-floor(v)
    }

    // Two fronts start together. The upper one rounds the far corner
    // and turns back along the lower edge to meet the slower front.
    func reaches(_ p: CGFloat,_ r: CGRect) -> [CGFloat] {
        let w = r.width, h = r.height
        let t = min(1,max(0,(p-0.055)/0.945))
        let fast = t*(1.28*w+h)
        let slow = t*(0.72*w+h)
        return [min(w,fast), min(h,max(0,fast-w)), min(h,slow),
                min(w*0.72,max(0,slow-h)), min(w*0.28,max(0,fast-w-h))]
    }

    func stain(_ g: inout GraphicsContext,_ r: CGRect,_ depth: CGFloat) {
        let f = reaches(wet,r)
        let points = [r.origin,CGPoint(x:r.maxX,y:r.minY),r.origin,
                      CGPoint(x:r.minX,y:r.maxY),CGPoint(x:r.maxX,y:r.maxY)]
        for i in 0..<5 where f[i] > 0 {
            var edge = g
            edge.translateBy(x:points[i].x,y:points[i].y)
            if i == 1 || i == 2 { edge.rotate(by:.degrees(90)) }
            if i == 2 || i == 3 { edge.scaleBy(x:1,y:-1) }
            if i == 4 { edge.scaleBy(x:-1,y:-1) }
            let end = i == 1 || i == 2
            if end { edge.translateBy(x:0,y:side ? -0.85 : -1.35) }
            let d = end ? (side ? 2.15 : 1.85) : depth
            plume(&edge,f[i],d,CGFloat(index*17+i*79))
        }
        // A few larger membranes in the pools where the fronts turn.
        for i in 0..<4 {
            let lower = i >= 2
            let right = i%2 == 1
            let arrived = [f[0], f[1], f[3], f[4]][i]
            guard arrived > 0 else { continue }
            var pool = g
            pool.translateBy(x:right ? r.maxX : r.minX,y:lower ? r.maxY : r.minY)
            pool.scaleBy(x:right ? -1 : 1,y:lower ? -1 : 1)
            let t = CGFloat(index*11+i*13)
            for j in 0..<2 {
                let start: CGFloat = j == 0 ? (i == 0 ? 4.5 : 0.35) : 9
                let size = (j == 0 ? 4.65+noise(t)*0.35 : 2.5+noise(t+1))*min(1,max(0,(arrived-start)/4))
                guard size > 1 else { continue }
                let b = CGRect(x:start,y:-1.7+noise(t+9)*0.45,width:size,height:size*0.94)
                pool.fill(Path(ellipseIn:b),with:.color(ink(0x831192,0.99)))
                pool.fill(Path(ellipseIn:b.insetBy(dx:0.55,dy:0.55)),with:.color(ink(0xffeffa,0.96)))
                pool.fill(Path(ellipseIn:b.insetBy(dx:size*0.25,dy:size*0.24).offsetBy(dx:0.3,dy:-0.15)),with:.color(ink(0x63107b)))
            }
        }
        let touch = min(1,wet*8)
        let radius = min(3.3,depth*0.78)*touch
        let centre = CGPoint(x:r.minX+0.7,y:r.minY+0.6)
        let drop = CGRect(x:centre.x-radius,y:centre.y-radius,width:radius*2,height:radius*2)
        g.coat(drop,radius,[ink(0xff8fc3),ink(0xb2129e),ink(0x55148f)])
        g.fill(Path(ellipseIn:CGRect(x:centre.x-radius*0.55,y:centre.y-radius*0.66,width:radius*0.8,height:radius*0.44)),with:.color(.white.opacity(0.85)))
    }
    func plume(_ g: inout GraphicsContext,_ reach: CGFloat,_ d: CGFloat,_ seed: CGFloat) {
        let palette = [ink(0x6d0eb4),ink(0xe21891),ink(0x9825c8),ink(0xfc58aa),ink(0x7215a4)]
        for layer in 0..<3 {
            var p = Path()
            p.move(to:.init(x:0,y:-0.7))
            p.addLine(to:.init(x:reach,y:-0.7))
            let n = max(2,Int(reach/2))
            for j in 0...n {
                let x = reach*(1-CGFloat(j)/CGFloat(n))
                let u = seed+x
                let swell = 0.7+0.2*sin(u*0.21)+0.1*cos(u*0.51)
                let taper = min(1,(reach-x)/min(9,reach))
                let y = d*swell*taper*(1-CGFloat(layer)*0.245)
                p.addLine(to:.init(x:x,y:y))
            }
            p.closeSubpath()
            let alpha = [0.48,0.73,0.98][layer]
            g.fill(p,with:.linearGradient(Gradient(colors:palette.map{$0.opacity(alpha)}),startPoint:.zero,endPoint:.init(x:reach,y:d)))
        }
        for j in 0..<Int(reach/2) {
            let t = seed+CGFloat(j)
            let x = CGFloat(j)*2
            let tip = CGPoint(x:min(reach,x+1+noise(t)*5),y:d*(0.32+noise(t+21)*0.66))
            var finger = Path()
            finger.move(to:.init(x:x,y:-0.4))
            finger.addQuadCurve(to:tip,control:.init(x:x+0.5,y:tip.y*0.88))
            finger.addQuadCurve(to:.init(x:x+1.6,y:-0.4),control:.init(x:x+1.4,y:tip.y*0.52))
            g.fill(finger,with:.color(palette[j%5].opacity(0.17+noise(t+4)*0.49)))
        }
        var x: CGFloat = 4+noise(seed)*5
        while x < reach-3 {
            let t = floor(x)+seed
            for k in 0..<(2+Int(noise(t)*3)) {
                let a = t+CGFloat(k)*27
                let width = d*(0.36+0.62*noise(a+3))
                let h = width*(0.5+0.37*noise(a+1))
                let y = -0.4 + (d-h)*noise(a+5)
                let b = CGRect(x:x+noise(a)*6,y:y,width:width,height:h)
                if b.maxX > reach { continue }
                g.fill(Path(ellipseIn:b),with:.color(ink(0xffd2ed,0.32+noise(a+13)*0.6)))
                if noise(a+7)>0.42 {
                    g.fill(Path(ellipseIn:b.insetBy(dx:width*0.28,dy:h*0.27)),with:.color(ink(0x68227f,0.69)))
                }
            }
            x += 10+noise(t+15)*16
        }
        if pressure > 0 {
            let w = min(10,reach*0.55)
            let crest = CGRect(x:min(reach-w,12)*pressure,y:-0.8,width:w,height:d)
            g.coat(crest,d/2,[ink(0x6e109f,pressure),ink(0xff80bf,pressure),ink(0xa30fd8,pressure)],across:true)
        }
    }
}
