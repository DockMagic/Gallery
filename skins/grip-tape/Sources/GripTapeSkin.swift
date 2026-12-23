import DockMagicKit
import SwiftUI

struct GripTapeSkin: DockSkin {
    let id = "grip-tape"
    let name = "Grip Tape"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: maple)
    }
    func background(_ c: SkinContext) -> some View { Board(c: c) }
}

private let pink = Color(red:1, green:0.16, blue:0.42)
private let sea = Color(red:0, green:0.88, blue:0.79)
private let maple = Color(red:1, green:0.76, blue:0.46)
private let resin = Color(red:0.29, green:0.11, blue:0.045)
private let ink = Color(white:0.033)
private typealias G = GraphicsContext

private func ramp(_ colors:[Color], _ a:CGPoint, _ b:CGPoint) -> G.Shading {
    .linearGradient(Gradient(colors:colors),startPoint:a,endPoint:b)
}
private func polygon(_ points:[CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}

struct Sand {
    var state: UInt64 = 3271
    mutating func unit() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1
        return CGFloat(state >> 40) / 16777216
    }
}

private enum Abrasive {
    static let texture: CGImage? = {
        let size = 512
        guard let ctx = CGContext(data:nil,width:size,height:size,bitsPerComponent:8,
            bytesPerRow:size*4,space:CGColorSpaceCreateDeviceRGB(),
            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        var rng = Sand()
        for _ in 0..<68000 {
            let x = rng.unit()*512, y = rng.unit()*512
            let d = 0.7+3.1*rng.unit()
            let shade = rng.unit()
            ctx.setFillColor(gray:shade < 0.58 ? 0 : 1,alpha:shade < 0.58 ? 0.87 : 0.12+0.56*rng.unit())
            ctx.move(to:CGPoint(x:x,y:y))
            ctx.addLine(to:CGPoint(x:x+d,y:y+d*rng.unit()))
            ctx.addLine(to:CGPoint(x:x+d*rng.unit(),y:y+d))
            ctx.fillPath()
        }
        return ctx.makeImage()
    }()
}

private struct Board: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side:Bool { c.edge != .bottom }

    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in deck(&g,s) }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,s in
                    var rng = Sand(state:763)
                    let mask = outline(s, 4.6).offsetBy(dx:side ? (c.edge == .left ? -2.5 : 2.5) : 0,dy:side ? 0 : -2.5)
                    let controls = [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0?.insetBy(dx:-1,dy:-1) }
                    for _ in 0..<Int((s.width+s.height)*0.82) {
                        let x = rng.unit()*s.width, y = rng.unit()*s.height
                        let phase = rng.unit()*6.28
                        let speed = 0.8+rng.unit()*1.3
                        guard (side ? min(x,s.width-x) : min(y,s.height-y)) > 3 else { continue }
                        if !mask.contains(CGPoint(x:x,y:y)) { continue }
                        guard !controls.contains(where: { $0.contains(CGPoint(x:x,y:y)) }) else { continue }
                        let light = max(0,cos(t*speed+phase))
                        if light > 0.45 {
                            g.fill(Path(ellipseIn:CGRect(x:x-0.65,y:y-0.55,width:1.3,height:1.1)),
                                   with:.color(.white.opacity(0.85*light*light*light)))
                        }
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let pressed = c.pressedIndex == i
                let hover = c.hoveredIndex == i
                let level:CGFloat = pressed ? -1 : hover ? (c.isPreview ? 0.94 : 1) : 0
                Cut(level:level,side:side,left:c.edge == .left,index:i)
                    .frame(width:r.width+4,height:r.height+6)
                    .offset(x:r.minX-2,y:r.minY-2)
                    .animation(reduce || !c.dockVisible || c.isPreview ? nil :
                        .easeInOut(duration:pressed ? 0.16 : 0.48),value:level)
            }
        }.frame(width:c.size.width,height:c.size.height).clipShape(outline(c.size,0))
    }

    func outline(_ s:CGSize,_ inset:CGFloat) -> Path {
        let r = CGRect(origin:.zero,size:s).insetBy(dx:inset,dy:inset)
        let radius = min(s.width,s.height)*0.48-inset
        return Path(roundedRect:r,cornerSize:CGSize(width:side ? radius : radius*0.72,
                                                   height:side ? radius*0.72 : radius))
    }

    func deck(_ g:inout G,_ s:CGSize) {
        let end = CGPoint(x:side ? s.width : 0,y:side ? 0 : s.height)
        // Project the laminations towards the screen interior on vertical Docks.
        let honey = Color(red:0.89,green:0.54,blue:0.24)
        let wood = Color(red:1,green:0.79,blue:0.48)
        let glue = Color(red:0.28,green:0.115,blue:0.045)
        let near = CGPoint(x:side && c.edge == .left ? s.width : 0,y:side ? 0 : s.height)
        let inside = CGPoint(x:near.x + (side ? (c.edge == .left ? -6 : 6) : 0),
                             y:near.y - (side ? 0 : 6))
        let shell = outline(s,0)
        g.fill(shell,with:ramp([honey,wood,maple],near,inside))
        var band = g
        band.clip(to:shell)
        for (offset,thickness,color) in [(1.8,0.62,glue),(3.0,1.0,Color(red:0.02,green:0.48,blue:0.44)),(4.25,0.55,glue)] {
            let d = CGFloat(offset)
            let rect = side ? CGRect(x:c.edge == .left ? s.width-d-thickness : d,y:0,width:thickness,height:s.height)
                            : CGRect(x:0,y:s.height-d-thickness,width:s.width,height:thickness)
            band.fill(Path(rect),with:.color(color))
        }
        let p = outline(s,3.55).offsetBy(dx:side ? (c.edge == .left ? -2.45 : 2.45) : 0,
                                         dy:side ? 0 : -2.45)
        g.fill(p,with:ramp([Color(white:0.24),ink,Color(white:0.16)],.zero,end))
        var grain = g
        grain.clip(to:p)
        if let texture = Abrasive.texture {
            let image = Image(decorative:texture,scale:2)
            for x in stride(from:CGFloat.zero,to:s.width,by:256) {
                for y in stride(from:CGFloat.zero,to:s.height,by:256) {
                    grain.draw(image,in:CGRect(x:x,y:y,width:256,height:256))
                }
            }
        }
        let length = side ? s.height : s.width
        let reach = min(length/2,side ? 25.0 : 16.0)
        for start in [true,false] {
            let origin:CGFloat = start ? 0 : length
            let stop = origin + (start ? reach : -reach)
            let from = CGPoint(x:side ? 0 : origin,y:side ? origin : 0)
            let to = CGPoint(x:side ? 0 : stop,y:side ? stop : 0)
            let zone = side ? CGRect(x:0,y:min(origin,stop),width:s.width,height:reach)
                            : CGRect(x:min(origin,stop),y:0,width:reach,height:s.height)
            band.fill(Path(zone),with:ramp([.black.opacity(0.62),maple.opacity(0.56),
                .white.opacity(0.37),.black.opacity(0.79),.clear],from,to))
        }
        func seat(_ frame:CGRect?,_ control:SkinControl) {
            guard let r = frame else {return}
            let active = c.hoveredControl == control
            let color = c.pressedControl == control ? pink : active ? sea : maple
            let rect = r.insetBy(dx:0.35,dy:0.35)
            g.fill(Path(ellipseIn:rect),with:ramp([.black,color,active ? sea : resin,color],
                CGPoint(x:r.midX,y:r.minY),CGPoint(x:r.midX,y:r.maxY)))
            g.fill(Path(ellipseIn:rect.insetBy(dx:active ? 2 : 1.1,dy:active ? 2 : 1.1)),with:.color(ink))
        }
        seat(c.addButton,.add)
        seat(c.settingsButton,.settings)
        seat(c.pinButton,.pin)
    }
}

struct Profile {
    let width,height:CGFloat
    let side:Bool
    let level:CGFloat
    var kick:CGFloat { max(0,level) }
    var centerOffset:CGFloat = 0
    var compact:Bool { width < 60 && height <= 46 }
    var bottom:CGFloat { height - (side ? 0.35 : 2.15) }
    var plyDepth:CGFloat {
        (side && height>50 ? 5.8 : compact ? 3.1 : side ? 4 : 2.85) - sink*0.65
    }
    var contentBottom:CGFloat { height/2 + (compact ? 14.5 : side ? (height>55 ? 17 : 12.5) : 10.25) }
    var toe:CGFloat { width-2.5 }
    var hinge:CGFloat { 3.5 }
    var pivotY:CGFloat { height + (side ? 1.95 : 3.55) }
    var lift:CGFloat { kick * min(5.8, max(0,pivotY-(compact ? height/2+15 : contentBottom+8.1))) }
    var tipY:CGFloat { pivotY-lift }
    func paintTop(_ f:CGFloat) -> CGFloat { pivotY-lift*f }
    func faceLift(_ inset:CGFloat) -> CGFloat {
        let clearance = bottom-inset-contentBottom
        return min(lift,kick*max(0,clearance-1.25))
    }
    var gaugeMask:CGRect {
        let centre = CGPoint(x:width/2+centerOffset-hinge,y:height/2-pivotY)
        return CGRect(x:centre.x-22.75,y:centre.y-22.75,width:45.5,height:45.5)
    }
    var sink:CGFloat { max(0,-level)*2.6 }
    var bolt:CGFloat { min(side ? 8.8 : 7.4,height*0.18) }
}

private struct Cut: View, Animatable {
    var level:CGFloat
    let side:Bool
    let left:Bool
    let index:Int
    var animatableData:CGFloat {
        get { level }
        set { level = newValue }
    }
    var body:some View {
        Canvas { g,s in
            let w = s.width-(side ? 8.5 : 4), h = s.height-6
            let m = Profile(width:w,height:h,side:side,level:level,centerOffset:side ? (left ? 2.25 : -2.25) : 0)
            g.translateBy(x:side && !left ? 6.5 : 2,y:2)
            let large = side && h>50
            let top:CGFloat = large ? 2 : -0.55
            let bottom = m.bottom
            let cut:CGFloat = CGFloat([7,5,8,6,9][index%5])
            let depth = m.plyDepth
            let a = CGPoint(x:0,y:0), b = CGPoint(x:w,y:h)
            func shape(_ d:CGFloat) -> Path {
                let x = (side ? -0.3 : -1.25)+d*(side ? 0.43 : 0.42)
                let y = top + d*0.8 + m.sink*0.4
                let l = bottom-d
                let r = l - m.faceLift(d)
                let bevel = 5 - 2.5*m.kick
                return polygon([.init(x:x,y:y+cut),.init(x:x+cut,y:y),
                    .init(x:w-x-7,y:y),.init(x:w-x,y:y+7),
                    .init(x:w-x,y:r-bevel),.init(x:w-x-bevel,y:r),
                    .init(x:x+cut+1,y:l),.init(x:x,y:l-cut)])
            }
            g.fill(shape(0),with:.color(.black))
            g.fill(shape(0.22),with:ramp([sea,sea,pink,pink],a,b))
            g.fill(shape(depth*0.43),with:ramp([pink,pink,sea,sea],a,b))
            g.fill(shape(depth*0.72),with:ramp([maple,maple,resin,maple],a,b))
            g.fill(shape(depth-0.32),with:.color(level<0 ? pink : .black))
            g.fill(shape(depth),with:.color(ink))
            if m.lift>0 { underside(g,m) }
            let radius = m.bolt/2
            for x in [cut+2,w-7] {
                let y = top+radius+0.15-m.sink*0.29
                bolt(&g,x,y,radius,Double(index)+Double(x)*0.11)
            }
        }
    }
    func underside(_ context:G,_ m:Profile) {
        var paint = context
        let start = m.hinge, span = m.toe-start
        let base = m.pivotY
        paint.translateBy(x:start,y:base)
        if m.compact {
            // Protect the centre of a compact gauge throughout the flip.
            paint.clip(to:Path(ellipseIn:m.gaugeMask),options:.inverse)
        }
        let tip = CGPoint(x:span,y:m.paintTop(1)-base)
        let lip = m.bottom-base
        let bevel = polygon([.init(x:0,y:lip-0.25),.init(x:span,y:lip-m.faceLift(0)-0.25),
                             tip,.zero])
        paint.opacity = m.kick
        paint.fill(bevel,with:ramp([.black,Color(white:0.17),.black],
                   CGPoint(x:0,y:lip-m.lift),.zero))
        let wedge = polygon([.zero,tip,.init(x:span,y:0)])
        let shadow = polygon([.zero,.init(x:span+1.5,y:-m.lift),.init(x:span+1.5,y:0.44)])
        paint.fill(shadow,with:ramp([.black,.black.opacity(0.8),.clear],
                                     CGPoint(x:0,y:-1.7),CGPoint(x:0,y:0.44)))
        paint.clip(to:wedge)
        paint.fill(wedge,with:.color(pink))
        var zig = Path()
        for k in 0...6 {
            let x = span*(0.31+CGFloat(k)*0.051)
            let y = k.isMultiple(of:2) ? 0.35 : -m.lift*x/span-0.1
            if k==0 { zig.move(to:.init(x:x,y:y)) }
            else { zig.addLine(to:.init(x:x,y:y)) }
        }
        paint.stroke(zig,with:.color(maple),style:StrokeStyle(lineWidth:1.85,lineJoin:.round))
        let x = span*0.75, r = min(12,span*0.105)
        var splash = Path()
        splash.move(to:.init(x:x-r*2,y:0))
        splash.addQuadCurve(to:.init(x:x-r,y:-3),control:.init(x:x-r*0.9,y:-1.4))
        splash.addLine(to:.init(x:x-r*1.6,y:-6))
        splash.addLine(to:.init(x:x,y:-2.4))
        splash.addLine(to:.init(x:x+r,y:-6))
        splash.addQuadCurve(to:.init(x:x+r*1.55,y:0),control:.init(x:x+r*0.18,y:-1))
        paint.fill(splash,with:.color(sea))
        for (f,d) in [(0.64,2.5),(0.87,2.1),(0.95,4.4)] {
            let size = min(CGFloat(d),span*0.093)
            let dot = CGRect(x:span*f-size/2,y:-(m.lift*f+size)/2,width:size,height:size)
            paint.fill(Path(ellipseIn:dot),with:.color(f==0.87 ? sea : maple))
        }
        paint.fill(wedge,with:ramp([.black.opacity(0.26),.clear,.clear,.black.opacity(0.23)],tip,CGPoint(x:span,y:0)))
    }
    func bolt(_ g:inout G,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ angle:Double) {
        var metal = g
        metal.translateBy(x:x,y:y)
        let start = CGPoint(x:-r*0.4,y:-r), end = CGPoint(x:r*0.4,y:r)
        func disk(_ k:CGFloat,_ colors:[Color]) {
            let d = k*r
            metal.fill(Path(ellipseIn:CGRect(x:-d,y:-d,width:2*d,height:2*d)),with:ramp(colors,start,end))
        }
        disk(1,[.black,.black,.gray,.white])
        disk(0.79,[.white,Color(white:0.73),Color(white:0.24),.black])
        metal.rotate(by:.radians(angle))
        for _ in 0..<2 {
            metal.fill(Path(CGRect(x:-r*0.54,y:-0.54,width:r*1.08,height:1.08)),with:.color(.black))
            metal.rotate(by:.degrees(90))
        }
    }
}
