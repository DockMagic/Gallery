import DockMagicKit
import SwiftUI

private let brown = Color(red: 0.18, green: 0.095, blue: 0.065)
private let redInk = Color(red: 0.63, green: 0.074, blue: 0.18)
private let navy = Color(red: 0.09, green: 0.19, blue: 0.31)

struct StampPerforationSkin: DockSkin {
    let id = "stamp-perforation"
    let name = "Stamp Perforation"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: redInk.opacity(0.06),
                   text: brown, secondaryText: Color(red: 0.31, green: 0.18, blue: 0.12),
                   separator: navy.opacity(0.75))
    }
    func background(_ c: SkinContext) -> some View { Album(c: c) }
}

// Fit whole punches on each edge, preserving the square paper corners.
func punchPitch(_ length: CGFloat, _ target: CGFloat) -> CGFloat {
    length / max(1, (length / target).rounded())
}

private func paper(_ r: CGRect, pitch: CGFloat, endsOnly: Bool = false, side: Bool = false) -> Path {
    var p = Path()
    p.move(to: r.origin)
    func edge(_ start: CGPoint, _ dx: CGFloat, _ dy: CGFloat) {
        let length = abs(dx + dy)
        guard length > 0 else { return }
        let step = punchPitch(length, pitch)
        func point(_ d: CGFloat, _ h: CGFloat = 0) -> CGPoint {
            CGPoint(x: start.x + (dx*d - dy*h)/length, y: start.y + (dy*d + dx*h)/length)
        }
        if !endsOnly || (dy == 0) == side {
            let a = step * 0.315
            let b = endsOnly ? min(2.8,a) : min(pitch * (!side && dy != 0 ? 0.20 : 0.29),a)
            for i in 0..<Int((length/step).rounded()) {
                let d = (CGFloat(i)+0.5)*step
                p.addLine(to: point(d-a))
                p.addCurve(to: point(d,b), control1: point(d-a,b*0.55), control2: point(d-a*0.55,b))
                p.addCurve(to: point(d+a), control1: point(d+a*0.55,b), control2: point(d+a,b*0.55))
            }
        }
        p.addLine(to: point(length))
    }
    edge(r.origin,r.width,0)
    edge(CGPoint(x:r.maxX,y:r.minY),0,r.height)
    edge(CGPoint(x:r.maxX,y:r.maxY),-r.width,0)
    edge(CGPoint(x:r.minX,y:r.maxY),0,-r.height)
    p.closeSubpath()
    return p
}

private struct Album: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let unit = min(1.65,max(0.82,(side ? c.size.width/60 : c.size.height/55)))
        let animate = !reduced && c.dockVisible
        ZStack(alignment: .topLeading) {
            Canvas { g,s in
                let rect = CGRect(origin:.zero,size:s)
                let card = paper(rect,pitch:10*unit,endsOnly:true,side:side)
                g.clip(to:card)
                g.fill(card,with:.linearGradient(Gradient(colors:[
                    Color(red:0.44,green:0.56,blue:0.68),
                    Color(red:0.61,green:0.71,blue:0.8),
                    Color(red:0.43,green:0.55,blue:0.67)]),
                    startPoint:.zero,endPoint:side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)))
                var grid = Path()
                for x in stride(from:CGFloat(0),to:s.width,by:10*unit) {
                    grid.move(to:CGPoint(x:x,y:0))
                    grid.addLine(to:CGPoint(x:x,y:s.height))
                }
                for y in stride(from:CGFloat(0),to:s.height,by:10*unit) {
                    grid.move(to:CGPoint(x:0,y:y))
                    grid.addLine(to:CGPoint(x:s.width,y:y))
                }
                g.stroke(grid,with:.color(navy.opacity(0.27)),lineWidth:0.7)
                g.stroke(card,with:.color(navy.opacity(0.65)),lineWidth:3)
                g.stroke(card,with:.color(.white.opacity(0.7)),lineWidth:1.3)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let active = c.hoveredIndex == i || c.pressedIndex == i
                let down = c.pressedIndex == i
                let r = c.tiles[i]
                Stamp(side:side,unit:unit,lift:active ? 1 : 0,press:down ? 1 : 0)
                    .frame(width:r.width+20,height:r.height+20)
                    .position(x:r.midX,y:r.midY)
                    .animation(animate ? .easeInOut(duration:active ? 0.86 : 0.42) : nil,value:active)
                    .animation(animate ? .easeOut(duration:0.14) : nil,value:down)

            }
        }.id(animate).frame(width:c.size.width,height:c.size.height)
    }
}

private struct Stamp: View, Animatable {
    let side: Bool
    let unit: CGFloat
    var lift: CGFloat
    var press: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(lift,press) }
        set { lift = newValue.first; press = newValue.second }
    }
    var body: some View {
        Canvas { g,bounds in
            let s = CGSize(width:bounds.width-20,height:bounds.height-20)
            g.translateBy(x:10,y:10)
            let up = min(1,lift*1.8)*(1-press)
            let curl = min(1,max(0,(lift-0.12)*2.3))*(1-press*0.65)
            let seal = max(press,max(0,(lift-0.62)/0.38))
            let u = unit
            let compact = side ? s.height < s.width * 0.8 : s.width < s.height * 1.1
            let pitch = (side ? (compact ? 9.1 : 10) : 8.8)*u
            let mount = CGRect(origin:.zero,size:s)
                .insetBy(dx:side ? 1.35*u : -0.95*u,dy:(compact ? (side ? -0.35 : 0.6) : (side ? 1.65 : 1.45))*u)
            if up > 0 {
                let footprint = paper(mount,pitch:pitch,side:side)
                g.fill(footprint,with:.color(.white.opacity(0.17*up)))
                g.stroke(footprint,with:.color(.white.opacity(0.62*up)),lineWidth:1.1*u)
            }
            let angle = min(0.052, 3.4*u/max(s.width,s.height))
            g.translateBy(x:mount.midX,y:mount.midY)
            g.rotate(by:.radians(-angle*up))
            g.translateBy(x:-mount.midX,y:-mount.midY)
            let r = mount.offsetBy(dx:side ? 1.65*up*u : 0,dy:press*u - 3*up)
            let outline = paper(r,pitch:pitch,side:side)
            let x = r.maxX, y = r.minY
            let d = curl*min((side ? 36 : 30)*u,r.width*0.52)
            let depth = min(d*(side ? 0.76 : 0.59),r.height*0.53)
            var cut = Path()
            cut.move(to:CGPoint(x:x-d,y:y))
            cut.addLine(to:CGPoint(x:x,y:y+depth))
            cut.addLine(to:CGPoint(x:x,y:y))
            cut.closeSubpath()
            var sheet = g
            sheet.clip(to:cut,style:FillStyle(),options:.inverse)
            sheet.drawLayer { layer in
                layer.addFilter(.shadow(color:navy.opacity(0.78),radius:0.8+up*4.3,x:-up*1.4,y:1.25+up*3.4))
                layer.fill(outline,with:.color(Color(red:0.73,green:0.61,blue:0.45)))
            }
            sheet.clip(to:outline)
            sheet.fill(outline,with:.linearGradient(Gradient(colors:[
                Color(red:1,green:0.98,blue:0.9),Color(red:1,green:0.955,blue:0.835),
                Color(red:0.945,green:0.862,blue:0.705)]),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
            sheet.stroke(outline,with:.color(.white.opacity(0.88)),lineWidth:1.4)
            let frame = r.insetBy(dx:pitch*(side ? 0.355 : 0.27),dy:pitch*0.355)
            sheet.stroke(Path(frame),with:.color(redInk),lineWidth:0.98*u)
            let inner = frame.insetBy(dx:(side ? 1.18 : 0.94)*u,dy:1.18*u)
            if !compact {
                sheet.stroke(Path(inner),with:.color(redInk.opacity(0.85)),lineWidth:0.52*u)
            }
            for a in [inner.minX,inner.maxX] {
                for b in [inner.minY,inner.maxY] {
                    var diamond = Path()
                    for (i,v) in [(0,-2),(2,0),(0,2),(-2,0)].enumerated() {
                        let point = CGPoint(x:a+CGFloat(v.0)*u,y:b+CGFloat(v.1)*u)
                        if i == 0 { diamond.move(to:point) } else { diamond.addLine(to:point) }
                    }
                    sheet.fill(diamond,with:.color(redInk))
                }
            }
            if seal > 0 {
                var mark = g
                let scale = min(1.06,max(0.94,u))*(1+0.05*(1-seal))
                let cx: CGFloat = side ? 6.4 : 7.8
                mark.translateBy(x:r.minX+cx*scale,y:y+10.2*scale)
                mark.scaleBy(x:scale,y:scale)
                let ink = Color(red:0.115,green:0.065,blue:0.035)
                mark.opacity = seal*(0.79+0.17*press)
                // Fixed dry spots stay in place as pressure changes.
                for (index,radius) in [11.0,8.1,5.45].enumerated() {
                    let count = index == 2 ? 7 : 12
                    for k in 0..<count {
                        let start = Double(k*30+index*47-157)
                        let dry = (k*7+index*3)%11
                        var arc = Path()
                        arc.addArc(center:.zero,radius:radius,startAngle:.degrees(start),
                                   endAngle:.degrees(start+(dry < 2 ? 24 : 30.2)),clockwise:false)
                        let strength = 0.55+Double(dry)*0.045
                        let mid = (start+15)*Double.pi/180
                        let underLabel = sin(mid) > 0 && cos(mid) > -0.45
                        let pressure = strength*(underLabel ? (side ? 0.47 : 0.22) : 1)
                        mark.stroke(arc,with:.color(ink.opacity(pressure)),
                                    lineWidth:(index == 0 ? 1.7 : 1.28)-CGFloat(dry%3)*0.16)
                    }
                }
                let span = min(39,max(12,(r.width-d*0.75)/scale-cx-12))
                for (row,h) in [-10.4,-7.35,-4.3].enumerated() {
                    var wave = Path()
                    wave.move(to:CGPoint(x:11,y:h))
                    let cycles = span < 24 ? 1 : 2
                    let period = span/CGFloat(cycles)
                    for k in 0..<cycles {
                        let a = 11+CGFloat(k)*period
                        wave.addCurve(to:CGPoint(x:a+period,y:h),
                            control1:CGPoint(x:a+period/3,y:h-3.9),
                            control2:CGPoint(x:a+2*period/3,y:h+3.9))
                    }
                    mark.stroke(wave,with:.color(ink.opacity(row == 1 ? 0.94 : 0.74)),
                                style:StrokeStyle(lineWidth:1.35,dash:[8,0.7,13,1.1],dashPhase:CGFloat(row*4)))
                }
            }
            if d > 0 {
                var flap = Path()
                flap.move(to:CGPoint(x:x-d,y:y))
                flap.addQuadCurve(to:CGPoint(x:x-d*0.86,y:y+depth*0.73),control:CGPoint(x:x-d*0.78,y:y+depth*0.42))
                flap.addQuadCurve(to:CGPoint(x:x,y:y+depth),control:CGPoint(x:x-d*0.44,y:y+depth*0.62))
                flap.closeSubpath()
                g.addFilter(.shadow(color:brown.opacity(0.6),radius:1.8*u,x:-1.4*u,y:1.8*u))
                g.fill(flap,with:.linearGradient(Gradient(colors:[.white,Color(red:1,green:0.93,blue:0.76),Color(red:0.65,green:0.48,blue:0.29)]),startPoint:CGPoint(x:x-d/2,y:y+depth/2),endPoint:CGPoint(x:x-d*0.86,y:y+depth*0.73)))
            }
        }
    }
}
