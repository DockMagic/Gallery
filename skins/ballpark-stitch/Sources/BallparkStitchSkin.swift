import SwiftUI
import DockMagicKit

private func leather(_ hex: Int, _ a: Double = 1) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255,
          blue: Double(hex & 255)/255, opacity: a)
}

struct BallparkStitchSkin: DockSkin {
    let id = "ballpark-stitch"
    let name = "Ballpark Stitch"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 1000) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: leather(0x773014,0.06),
                   text: leather(0x361b10), secondaryText: leather(0x603823),
                   separator: leather(0x754530,0.6))
    }
    func background(_ c: SkinContext) -> some View { Hide(c:c) }
}

enum Sewing {
    // Walk the straight runs and quarter circles by arc length.
    struct Loop {
        let box: CGRect
        let radius: Double
        var x: Double { box.width-2*radius }
        var y: Double { box.height-2*radius }
        var turn: Double { .pi*radius/2 }
        var length: Double { 2*(x+y)+4*turn }
        var count: Int { max(4,Int((length/14).rounded())) }
        func point(_ distance: Double, _ inset: Double = 0) -> CGPoint {
            var d = distance.truncatingRemainder(dividingBy:length)
            if d < 0 { d += length }
            var a = 0.0
            var origin = CGPoint(x:box.minX+radius,y:box.minY)
            for run in [x,y,x,y] {
                let dx = cos(a), dy = sin(a)
                if d <= run {
                    return CGPoint(x:origin.x+d*dx-inset*dy,y:origin.y+d*dy+inset*dx)
                }
                d -= run
                let cx = origin.x+run*dx-radius*dy
                let cy = origin.y+run*dy+radius*dx
                let angle = a+min(turn,d)/radius
                let r = radius-(d <= turn ? inset : 0)
                origin = CGPoint(x:cx+r*sin(angle),y:cy-r*cos(angle))
                if d <= turn { return origin }
                d -= turn
                a += .pi/2
            }
            return origin
        }
    }
    static func ramp(_ v: Double) -> Double {
        let x = min(1,max(0,v))
        return x*x*(3-2*x)
    }
    static func tension(_ progress: Double, _ position: Double) -> Double {
        ramp((progress-position*0.82)/0.18)
    }
}

private struct Hide: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start: Date?
    @State private var finished: Int?
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            Canvas { g,s in
                base(&g,s)
                for (i,r) in c.tiles.enumerated() where i != (c.pressedIndex ?? c.hoveredIndex) {
                    patch(&g,r,i,0,false)
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                if let start, !reduced, !c.isPreview, c.pressedIndex == nil {
                    DMAnimation(c,fps: 12) { _ in
                        active(i,min(1,Date().timeIntervalSince(start)/1.65))
                    }
                } else {
                    active(i,c.isPreview ? 0.56 : (reduced || finished == i || c.pressedIndex != nil ? 1 : 0))
                }
            }
        }
        .task(id:c.hoveredIndex) {
            finished = nil
            start = nil
            guard c.hoveredIndex != nil, !reduced, !c.isPreview else { return }
            start = Date()
            do { try await Task.sleep(for:.seconds(1.75)) } catch { return }
            finished = c.hoveredIndex
            start = nil
        }
    }
    func active(_ i:Int,_ t:Double) -> some View {
        Canvas { g,_ in patch(&g,c.tiles[i],i,t,c.pressedIndex == i) }
    }

    func base(_ g:inout GraphicsContext,_ s:CGSize) {
        let b = CGRect(origin:.zero,size:s)
        let outer = Path(roundedRect:b,cornerRadius:min(s.width,s.height)/2)
        g.fill(outer,with:.linearGradient(Gradient(colors:[0xfffcf1,0xf3e6cd,0xe4cdb0,0xc69d79].map{ leather($0) }),
              startPoint:.zero,endPoint:side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)))
        g.stroke(outer,with:.color(leather(0x794525,0.32)),lineWidth:2)
        var seed: UInt64 = 834
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            return Double(seed >> 40)/16777216
        }
        var pores = [CGRect]()
        for _ in 0..<Int(s.width*s.height/4) {
            let x = random()*s.width, y = random()*s.height
            pores.append(CGRect(x:x,y:y,width:0.35+random()*0.9,height:0.35+random()*0.6))
        }
        g.withCGContext { ctx in
            ctx.setFillColor(CGColor(red:0.38,green:0.22,blue:0.12,alpha:0.16))
            ctx.fill(pores)
        }
        for _ in 0..<Int((s.width+s.height)/35) {
            let x = random()*s.width, y = random()*s.height
            let a = random()*4
            for j in 0..<3 {
                var p = Path()
                let d = random()*9+3
                p.move(to:CGPoint(x:x,y:y+Double(j)))
                p.addLine(to:CGPoint(x:x+d*cos(a),y:y+Double(j)+d*sin(a)))
                g.stroke(p,with:.color(leather(0x784628,0.09)),lineWidth:0.7)
            }
        }
        let long = side ? s.height : s.width
        let across = side ? s.width : s.height
        func scuff(_ u:Double,_ v:Double,_ a:Double) {
            var h = g
            h.translateBy(x:side ? v : u,y:side ? u : v)
            h.rotate(by:.degrees(a))
            h.scaleBy(x:1,y:0.43)
            for j in 0...3 {
                let m = CGPoint(x:Double(j)*3-5,y:random()*4-2)
                let area = CGRect(x:m.x-9,y:m.y-9,width:18,height:18)
                h.fill(Path(ellipseIn:area),with:.radialGradient(Gradient(colors:[leather(0x725b48,0.28),.clear]),center:m,startRadius:0,endRadius:9))
            }
        }
        scuff(5,across*0.46,side ? 8 : 74)
        scuff(long-13,across*0.74,-36)
        scuff(long-32,across*0.24,32)
        scuff(long-5,across*0.48,side ? -9 : 75)
        if let add = c.addButton, let gear = c.settingsButton {
            let bounds = add.union(gear)
            let u = side ? bounds.minY-4.1 : bounds.minX-7
            func arc(_ z:Double,_ depth:Double) -> CGPoint {
                let along = u + depth - z*z*(side ? -0.014 : 0.021)
                return side ? CGPoint(x:across/2+z,y:along) : CGPoint(x:along,y:across/2+z)
            }
            var curve = Path()
            for j in -16...16 {
                let pt = arc(Double(j),0)
                if j == -16 { curve.move(to:pt) } else { curve.addLine(to:pt) }
            }
            groove(&g,curve)
            for j in -1...1 {
                let z = Double(j)*(side ? 11 : 12.5)
                for sign in [-1.0,1.0] {
                    lace(&g,arc(z-3,sign*(side ? 1.7 : 3)),arc(z+3,sign*0.22),0,side ? 2.1 : 2.6)
                }
            }
        }
        func seat(_ r:CGRect?,_ hover:Bool,_ push:Bool) {
            guard let r else { return }
            let d = min(r.width,r.height)
            let p = Path(ellipseIn:CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d))
            g.fill(p.offsetBy(dx:0,dy:1),with:.color(leather(0xfffdef)))
            g.fill(p,with:.linearGradient(Gradient(colors:[leather(push ? 0x946142 : 0xc19b78),leather(hover ? 0xfffdf6 : 0xf7ebd7),leather(0xeed9bd)]),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
        }
        seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
    }

    func groove(_ g:inout GraphicsContext,_ p:Path) {
        g.stroke(p.offsetBy(dx:0,dy:0.8),with:.color(leather(0xfffef5)),lineWidth:3)
        g.stroke(p,with:.color(leather(0x875735,0.38)),lineWidth:3.2)
        g.stroke(p,with:.color(leather(0x57321b,0.78)),lineWidth:1.2)
    }

    func lace(_ g:inout GraphicsContext,_ hole:CGPoint,_ tip:CGPoint,_ gather:Double,_ weight:Double,_ bow:Double = 0) {
        let d = weight+0.85
        let punch = Path(ellipseIn:CGRect(x:hole.x-d/2,y:hole.y-d/2,width:d,height:d))
        if gather > 0 {
            let size = 3.4+3.6*gather
            let rect = CGRect(x:hole.x-size,y:hole.y-size,width:2*size,height:2*size)
            g.fill(Path(ellipseIn:rect),with:.radialGradient(Gradient(colors:[leather(0x52250e,0.85*gather),leather(0x9e5828,0.5*gather),.clear]),center:hole,startRadius:0,endRadius:size))
        }
        g.fill(punch.offsetBy(dx:0,dy:0.8),with:.color(leather(0xfff9ec)))
        g.fill(punch,with:.color(leather(0x482112)))
        var strand = Path()
        strand.move(to:CGPoint(x:hole.x*0.93+tip.x*0.07,y:hole.y*0.93+tip.y*0.07))
        strand.addQuadCurve(to:tip,control:CGPoint(x:(hole.x+tip.x)/2-(tip.y-hole.y)*bow,y:(hole.y+tip.y)/2+(tip.x-hole.x)*bow-0.35))
        func stroke(_ y:Double,_ w:Double,_ color:Color) {
            g.stroke(strand.offsetBy(dx:0,dy:y),with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round))
        }
        stroke(0.8,weight+0.6,leather(0x541908,0.37))
        stroke(0,weight,leather(0x780919))
        stroke(-0.22,weight*0.74,leather(0xcd1925))
        stroke(-0.62,weight*0.27,leather(0xff9282))
    }

    func patch(_ g:inout GraphicsContext,_ r:CGRect,_ index:Int,_ t:Double,_ pressed:Bool) {
        let up = pressed ? -0.32 : Sewing.ramp(t*2.6)
        let box = r.insetBy(dx:side ? 2.8 : 0.15,dy:side ? 2.35 : 1.45)
        let radius = min(index == 0 && !side ? 13.0 : 9.5,min(box.width,box.height)/2)
        let lifted = box.insetBy(dx:0.65*up,dy:1.7*up).offsetBy(dx:0,dy:-1.6*up)
        let loop = Sewing.Loop(box:lifted,radius:radius)
        let seam = Path(roundedRect:lifted,cornerRadius:radius,style:.circular)
        let face = box.insetBy(dx:1,dy:1).offsetBy(dx:0,dy:-3.85*up)
        let p = Path(roundedRect:face,cornerRadius:radius-1,style:.circular)
        for i in 1...5 {
            g.stroke(p.offsetBy(dx:0,dy:1.2+4*up),with:.color(leather(0x481c08,0.08+0.12*up)),lineWidth:Double(i)*(0.8+1.2*up))
        }
        g.fill(p.offsetBy(dx:0,dy:1.7+3.8*up),with:.color(leather(0x986443)))
        let colors = [leather(0xe4c5a6),leather(0xfffdf4),leather(0xfaf4e8),leather(0xf6ecdb),leather(0xd1aa85)]
        g.fill(p,with:.linearGradient(Gradient(stops:zip(colors,[0.0,0.12,0.5,0.85,1]).map{.init(color:$0.0,location:$0.1)}),startPoint:face.origin,endPoint:CGPoint(x:face.minX,y:face.maxY)))
        g.stroke(p,with:.color(leather(0xfffbed,0.8)),lineWidth:1.3)
        if pressed { g.stroke(p,with:.color(leather(0x774124,0.35)),lineWidth:4) }
        groove(&g,seam)
        let pitch = loop.length/Double(loop.count)
        for n in 0..<loop.count {
            let phase = Double(n+index*71)*2.39
            let tight = Sewing.tension(t,Double(n)/Double(loop.count-1))
            let gather = tight*(2.6-1.85*tight)
            let pos = (Double(n)+0.5)*pitch+0.18*sin(phase)
            let at = loop.point(pos-3.35)
            let endDistance = side ? min(at.y-box.minY,box.maxY-at.y) : min(at.x-box.minX,box.maxX-at.x)
            let room = Sewing.ramp(endDistance/6)
            let width = (1.95+0.98*room+0.12*cos(phase))*(1-0.46*tight)
            for sign in [-1.0,1.0] {
                let depth = sign < 0 && side ? width*0.84 : width
                let hole = loop.point(pos-3.35+3.25*tight,sign*depth)
                let tip = loop.point(pos+3.65+0.2*tight,sign*(0.15+0.14*room)*(1-0.6*tight))
                lace(&g,hole,tip,gather,2.5+0.12*room-0.08*tight,sign*(0.13+0.06*room)*(1-tight))
            }
        }
    }
}
