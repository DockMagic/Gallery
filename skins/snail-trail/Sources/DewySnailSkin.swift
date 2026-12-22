import DockMagicKit
import SwiftUI

func leafColor(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct DewySnailSkin: DockSkin {
    let id = "dewy-snail"
    let name = "Dewy Snail"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: leafColor(0x158364).opacity(0.13), text: leafColor(0x092f1d),
                   secondaryText: leafColor(0x184628), separator: leafColor(0x376539))
    }
    func background(_ c: SkinContext) -> some View { Garden(c: c) }
}

struct Crawl {
    let scale, low, high: CGFloat
    init(start: CGFloat, end: CGFloat, height: CGFloat) {
        scale = min(1.25, height/14, max(0,end-start)/27)
        low = start + 12.5*scale
        high = max(low,end - 12.5*scale)
    }
    func position(_ t: Double) -> (CGFloat, CGFloat) {
        let span = high-low
        guard span > 0 else { return (low,1) }
        let phase = (t * min(1.55,span/6) + span*0.63).truncatingRemainder(dividingBy:2*span)
        return (low + min(phase,2*span-phase), phase < span ? 1 : -1)
    }
    static func roll(_ age: Double) -> CGFloat {
        let u = min(1,max(0,age/1.65))
        return u*u*(3-2*u)
    }
}

struct Garden: View {
    let c: SkinContext
    @State private var entered = Date.distantPast
    @State private var left = Date.distantPast
    var side: Bool { c.edge != .bottom }
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .pin: return c.pinButton
        case .settings: return c.settingsButton
        default: return nil
        }
    }
    var body: some View {
        ZStack {
            Canvas { g,s in
                blade(&g,s)
                for r in c.occupied {
                    let p = Path(roundedRect:r,cornerRadius:min(8,r.height/3,r.width/3))
                    g.fill(p,with:.color(leafColor(0xfaffcb).opacity(0.40)))
                    g.stroke(p,with:.color(.white.opacity(0.48)),lineWidth:0.8)
                }
                if let r = focus { lens(&g,r) }
                for (i,r) in c.tiles.enumerated() where r != focus {
                    let radius = min(6.1,min(r.width,r.height)*0.105)
                    let x = side ? (i.isMultiple(of:2) ? r.minX+radius : r.maxX-radius) : r.midX
                    let y = side ? r.maxY-radius : r.maxY-radius*0.45
                    bead(&g,x,y,radius)
                }
            }
            DMAnimation(c,fps: 10) { t in
                Canvas { g,s in
                    let age = Date.now.timeIntervalSince(entered)
                    let shy = focus == nil ? max(0,1-Date.now.timeIntervalSince(left)/0.55) : min(1,age/0.26)
                    var layer = g
                    visitor(&layer,s,t,shy)
                    if let r = focus, c.tiles.contains(r) {
                        let u = Crawl.roll(age)
                        let radius = min(7,min(r.width,r.height)*0.115)
                        let x = min(s.width-radius-1,r.maxX-radius*0.55)-1.5*sin(u * .pi)
                        bead(&g,x,r.minY+radius+(r.height-2*radius)*u,radius)
                    }
                }
            }
        }.onChange(of: focus) { _, value in
            if value == nil { left = .now } else { entered = .now }
        }
    }

    func blade(_ g: inout GraphicsContext,_ s: CGSize) {
        var g = g
        let l = side ? s.height : s.width
        let h = side ? s.width : s.height
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y*h) }
        let b = min(h*0.82,l*0.24)
        let root: CGFloat = side ? 4 : 9
        var path = Path()
        path.move(to:p(root,0.51))
        path.addCurve(to:p(b,0.035),control1:p(root,0.1),control2:p(b*0.53,0.05))
        path.addQuadCurve(to:p(l-b,0.055),control:p(l*0.5,-0.012))
        path.addCurve(to:p(l-0.8,0.46),control1:p(l-0.13*b,0.06),control2:p(l-0.32*b,0.36))
        path.addCurve(to:p(l-b,0.96),control1:p(l-0.27*b,0.60),control2:p(l-0.12*b,0.94))
        path.addQuadCurve(to:p(b,0.96),control:p(l*0.49,1.02))
        path.addCurve(to:p(root,0.51),control1:p(b*0.45,0.93),control2:p(root,0.88))
        let stem = Path { q in
            q.move(to:p(2,0.56))
            q.addQuadCurve(to:p(b,0.52),control:p(9,0.51))
        }
        g.stroke(stem,with:.color(leafColor(0x416b21)),style:StrokeStyle(lineWidth:4,lineCap:.round))
        g.stroke(stem,with:.color(leafColor(0xd4eb72)),lineWidth:2)
        g.fill(path,with:.linearGradient(Gradient(colors:[0x52973a,0xbbe862,0xe0f891,0xaedc54,0x61ad41,0x31733a].map(leafColor)),startPoint:p(0,0),endPoint:p(0,1)))
        g.stroke(path,with:.color(leafColor(0x396b28)),lineWidth:1)
        g.clip(to:path)
        let count = max(2,Int(l/(h*0.95)))
        let step = l/CGFloat(count)
        for i in -1..<count {
            for sign: CGFloat in [-1,1] {
                let x = CGFloat(i)*step + (sign>0 ? step*0.36 : 0)
                var q = Path()
                q.move(to:p(x,0.52))
                q.addQuadCurve(to:p(x+step*1.23,0.52+sign*0.55),control:p(x+step*0.84,0.52+sign*0.11))
                q.move(to:p(x+step*0.74,0.52+sign*0.20))
                q.addQuadCurve(to:p(x+step*1.38,0.52+sign*0.32),control:p(x+step,0.52+sign*0.29))
                g.stroke(q,with:.color(leafColor(0x377734).opacity(0.42)),lineWidth:2.4)
                g.stroke(q,with:.color(leafColor(0xfaff9f).opacity(0.9)),lineWidth:1.25)
            }
        }
        var rib = Path()
        rib.move(to:p(root,0.53))
        rib.addQuadCurve(to:p(l,0.46),control:p(l*0.46,0.57))
        g.stroke(rib,with:.color(leafColor(0x437929).opacity(0.45)),lineWidth:3.5)
        g.stroke(rib,with:.color(leafColor(0xf4ff9e)),lineWidth:2)
    }

    func lens(_ g: inout GraphicsContext,_ r: CGRect) {
        let a = r.insetBy(dx:-1,dy:-1)
        let rad = min(a.width,a.height)*0.27
        let path = Path { q in
            let l = a.minX, r = a.maxX, top = a.minY, bottom = a.maxY
            func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
            q.move(to:pt(l,top+rad))
            q.addCurve(to:pt(l+rad*1.6,top),control1:pt(l,top+1),control2:pt(l+rad,top+3))
            q.addQuadCurve(to:pt(r-rad,top+1),control:pt(a.midX,top-2))
            q.addQuadCurve(to:pt(r,top+rad),control:pt(r,top))
            q.addLine(to:pt(r,bottom-rad))
            q.addCurve(to:pt(r-1.4*rad,bottom),control1:pt(r,bottom),control2:pt(r-rad,bottom))
            q.addQuadCurve(to:pt(l+rad,bottom-1),control:pt(a.midX,bottom+1))
            q.addQuadCurve(to:pt(l,bottom-rad),control:pt(l,bottom))
            q.closeSubpath()
        }
        let pressed = c.pressedIndex != nil || c.pressedControl != nil
        g.fill(path,with:.linearGradient(Gradient(colors:[leafColor(0x72e6dc),leafColor(0xe1fff3),leafColor(pressed ? 0x49cabb : 0x89f4cd)]),startPoint:a.origin,endPoint:CGPoint(x:a.minX,y:a.maxY)))
        g.stroke(path,with:.color(leafColor(0x006e65)),lineWidth:4)
        g.stroke(path,with:.color(.white.opacity(0.95)),lineWidth:1.1)
        var glint = Path()
        glint.move(to:CGPoint(x:a.minX+4,y:a.minY+rad))
        glint.addQuadCurve(to:CGPoint(x:a.minX+rad*1.6,y:a.minY+4),control:CGPoint(x:a.minX+4,y:a.minY+3))
        g.stroke(glint,with:.color(.white),style:StrokeStyle(lineWidth:2.6,lineCap:.round))
    }

    func bead(_ g: inout GraphicsContext,_ x: CGFloat,_ y: CGFloat,_ r: CGFloat) {
        func circle(_ dx: CGFloat,_ dy: CGFloat,_ k: CGFloat) -> Path {
            Path(ellipseIn:CGRect(x:x+r*(dx-k),y:y+r*(dy-k),width:r*k*2,height:r*k*2))
        }
        g.fill(circle(0,0.19,1),with:.color(leafColor(0x215638).opacity(0.45)))
        g.fill(circle(0,0,1),with:.linearGradient(Gradient(colors:[0x197970,0x75daba,0xf3ffcc].map(leafColor)),startPoint:CGPoint(x:x,y:y-r),endPoint:CGPoint(x:x,y:y+r)))
        g.stroke(circle(0,0,1),with:.color(leafColor(0x186353)),lineWidth:0.7)
        g.fill(circle(-0.32,-0.37,0.31),with:.color(.white))
    }

    func visitor(_ g: inout GraphicsContext,_ s: CGSize,_ t: Double,_ shy: Double) {
        let pin = c.pinButton ?? .zero
        let right = c.edge == .right
        let start = side ? (right ? 1 : pin.maxX+1) : 12
        let limit = [c.separator,c.addButton,c.settingsButton].compactMap { $0?.minX }.min() ?? s.width
        let end = side ? (right && !pin.isEmpty ? pin.minX-1 : s.width-1) : limit-3
        let track = Crawl(start:start,end:end,height:side ? min(18,c.tiles.first?.minY ?? 15) : min(17.5,s.height*0.24))
        let (x,d) = track.position(t)
        let k = track.scale
        guard k > 0 else { return }
        g.translateBy(x:x,y:1+13*k)
        g.scaleBy(x:d*k,y:k)
        let tail = max(-130, (d > 0 ? start-x : x-end)/k)
        let shine = Path { q in
            q.move(to:CGPoint(x:tail,y:0))
            q.addQuadCurve(to:.zero,control:CGPoint(x:tail/2,y:-2))
        }
        g.stroke(shine,with:.linearGradient(Gradient(colors:[.clear,leafColor(0x24a790)]),startPoint:CGPoint(x:tail,y:0),endPoint:.zero),lineWidth:4)
        g.stroke(shine,with:.linearGradient(Gradient(colors:[.clear,.white,.white]),startPoint:CGPoint(x:tail,y:0),endPoint:.zero),lineWidth:1.4)
        let ink = leafColor(0x522919)
        let skin = leafColor(0xffdf99)
        func oval(_ x: CGFloat,_ y: CGFloat,_ r: CGFloat) -> Path {
            Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
        }
        let neck = Path { q in
            q.move(to:CGPoint(x:-10,y:-1.6))
            q.addLine(to:CGPoint(x:4,y:-1.6))
            q.addQuadCurve(to:CGPoint(x:8,y:-5),control:CGPoint(x:8,y:-1.6))
        }
        for i: CGFloat in [-1,1] {
            let reach = 5.0 + sin(t*1.6 + Double(i))*0.65
            let tip = CGPoint(x:8.0+Double(i)*(2.8-shy*1.25),y:-6.0-(1.0-shy)*reach)
            let stalk = Path { q in
                q.move(to:CGPoint(x:8+i,y:-5))
                q.addLine(to:tip)
            }
            g.stroke(stalk,with:.color(ink),lineWidth:1.25)
            g.fill(oval(tip.x,tip.y,1.25),with:.color(ink))
        }
        for (color,width) in [(ink,4.4),(skin,2.5)] {
            g.stroke(neck,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
        }
        g.fill(oval(8,-5,2.8),with:.color(ink))
        g.fill(oval(8,-5,1.95),with:.color(skin))
        g.translateBy(x:-2+0.5*sin(t*1.6),y:-7)
        let shell = oval(0,0,6)
        g.fill(shell,with:.linearGradient(Gradient(colors:[0xffdc73,0xff943e,0xd55121].map(leafColor)),startPoint:CGPoint(x:0,y:-6),endPoint:CGPoint(x:0,y:6)))
        g.stroke(shell,with:.color(ink),lineWidth:1.15)
        var spiral = Path()
        spiral.move(to:.zero)
        for i in 1...52 {
            let a = Double(i)*0.18
            spiral.addLine(to:CGPoint(x:0.51*a*cos(a),y:0.51*a*sin(a)))
        }
        g.stroke(spiral,with:.color(ink),lineWidth:1.3)
    }
}
