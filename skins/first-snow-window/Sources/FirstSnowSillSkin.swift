import DockMagicKit
import SwiftUI

enum Snow {
    static let ink = Color(red: 0.055, green: 0.14, blue: 0.25)
    static let label = Color(red: 0.14, green: 0.25, blue: 0.37)
    static let sky = Color(red: 0.65, green: 0.765, blue: 0.85)
    static func smooth(_ x: Double) -> Double {
        let v = max(0,min(1,x))
        return v*v*(3-2*v)
    }
    static func depth(_ t: Double, _ seed: Double, _ age: Double) -> Double {
        let phase = (t + seed*15).truncatingRemainder(dividingBy: 72)
        let bank = 0.53 + 0.47*smooth(phase/54)*smooth((72-phase)/18)
        return bank * smooth((age-2)/14)
    }
    static func count(_ size: CGSize) -> Int {
        min(115,max(9,Int(size.width*size.height/730)))
    }
    static func hash(_ i: Int) -> Double {
        let x = sin(Double(i)*78.233+1.23)*43758.545
        return x-floor(x)
    }
    static func plank(_ size: CGSize, side: Bool) -> Double {
        side ? min(9, size.width*0.16) : min(12,max(8,size.height*0.15))
    }

    // Fit the rotated mitten inside the open strip next to the controls.
    static func mitten(_ size: CGSize, side: Bool, divider: CGRect?, buttons: [CGRect], last: CGRect?) -> (x:Double, scale:Double) {
        let end = buttons.map(\.minX).min() ?? size.width
        let start = side ? 0 : (divider?.maxX ?? last?.maxX ?? 0)
        let room = max(0,end-start)
        let scale = min(side ? 1.05 : 1.42,room/(side ? 17 : 21))
        return (end-min(room*(side ? 0.57 : 0.5),scale*12),scale)
    }

    static func focus(_ tile: CGRect) -> CGRect { tile.insetBy(dx: -0.65, dy: -0.65) }
}

struct FirstSnowSillSkin: DockSkin {
    let id = "first-snow-sill"
    let name = "First Snow Sill"
    var shell: SkinShell { SkinShell(cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(hover: .white.opacity(0.19), pressed: Snow.ink.opacity(0.13),
                   selected: .white.opacity(0.36), text: Snow.ink, secondaryText: Snow.label,
                   separator: Snow.label.opacity(0.5))
    }
    func background(_ c: SkinContext) -> some View { WinterWindow(c: c) }
}

struct WinterWindow: View {
    let c: SkinContext
    @State private var brushed: [Int:Date] = [:]
    private var side: Bool { c.edge != .bottom }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Snow.sky, Color(red: 0.76,green: 0.85,blue: 0.92),
                                    Color(red: 0.70,green: 0.81,blue: 0.89)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { g,s in
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    let r = Snow.focus(c.tiles[i])
                    let frame = Path(roundedRect: r, cornerRadius: min(11,r.height*0.21,r.width*0.21))
                    g.fill(frame,with: .color(.white.opacity(0.49)))

                    g.stroke(Path(roundedRect:r.insetBy(dx:1.3,dy:1.3),cornerRadius:min(11,r.height*0.21,r.width*0.21)-1.3),with: .color(.white),lineWidth: 1)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,s in
                    snowfall(&g,s,t)
                    banks(&g,s,t)
                }
            }
            Canvas { g,s in sill(&g,s) }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let r = Snow.focus(c.tiles[i])
                RoundedRectangle(cornerRadius:min(11,r.height*0.21,r.width*0.21))
                    .stroke(Snow.label.opacity(0.72),lineWidth:1.3)
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
            }
        }
        .clipped()
        .onChange(of: c.hoveredIndex) { old,new in
            if let i = old { brushed[i] = .now }
            if let i = new { brushed[i] = .now }
        }
    }

    func snowfall(_ g: inout GraphicsContext,_ s: CGSize,_ t: Double) {
        for i in 0..<Snow.count(s) {
            let a = Snow.hash(i*3), b = Snow.hash(i*3+1), d = Snow.hash(i*3+2)
            let y = ((s.height+14)*b + t*(3.2+5*d)).truncatingRemainder(dividingBy: s.height+14)-7
            let x = a*s.width + 5*sin(t*0.53+b*38) + 2*sin(t*0.94+a*22)
            let r = 0.78+2.95*d*d
            let p = CGPoint(x:x,y:y)
            let alpha = (side ? 0.44 : 0.52) + 0.16*sin(t*0.67+a*25)
            if d > 0.46 {
                let halo = Path(ellipseIn: CGRect(x:x-r*1.7,y:y-r*1.7,width:r*3.4,height:r*3.4))
                g.fill(halo,with: .radialGradient(Gradient(colors:[.white.opacity(alpha),.white.opacity(0)]),
                                                  center:p,startRadius:r*0.38,endRadius:r*1.7))
            }
            g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(.white.opacity(alpha)))
        }
    }

    func banks(_ g: inout GraphicsContext,_ s: CGSize,_ t: Double) {
        let now = Date.now
        func age(_ i:Int) -> Double { brushed[i].map { now.timeIntervalSince($0) } ?? 100 }
        for (i,r) in c.tiles.enumerated() {
            let next = i+1
            let hovered = c.hoveredIndex == i || (!side && c.hoveredIndex == next)
            let elapsed = side ? age(i) : min(age(i),age(next))
            let k = Snow.hash(i)
            let x = side ? r.minX+r.width*(0.34+0.32*k) : r.maxX+3
            let y = side ? r.maxY+1 : s.height-Snow.plank(s,side:false)+0.4
            let w = side ? min(22,r.width*0.27) : min(24,r.width*0.42)
            let h = (side ? 9 : 15) * (0.72+k*0.28) * Snow.depth(t,k,hovered ? 0 : elapsed)
            if h > 0.1 { drift(&g,x,y,w,h) }
            if hovered, let active = c.hoveredIndex {
                let u = age(active)/0.92
                if u >= 0 && u < 1 {
                    for j in 0..<10 {
                        let dx = (Snow.hash(j)-0.5)*w*(0.5+u*1.6)
                        let dy = (6+Snow.hash(j+20)*13)*u*(2-u)
                        let radius = (1+Snow.hash(j+7)*2)*(1-u*0.45)
                        let rect = CGRect(x:x+dx-radius,y:y-dy-radius-2,width:radius*2,height:radius*2)
                        g.fill(Path(ellipseIn:rect),with:.color(.white.opacity(1-u*u)))
                    }
                }
            }
        }
    }

    func drift(_ g: inout GraphicsContext,_ x: Double,_ y: Double,_ w: Double,_ h: Double) {
        var p = Path()
        p.move(to:CGPoint(x:x-w,y:y))
        p.addCurve(to:CGPoint(x:x+w*0.35,y:y-h*0.61),
                   control1:CGPoint(x:x-w*0.43,y:y-h*0.08),control2:CGPoint(x:x-w*0.22,y:y-h*1.6))
        p.addQuadCurve(to:CGPoint(x:x+w,y:y),control:CGPoint(x:x+w*0.68,y:y-h*0.72))
        p.closeSubpath()
        g.fill(p,with:.linearGradient(Gradient(colors:[.white,.white,Color(red:0.78,green:0.86,blue:0.92)]),
                                      startPoint:CGPoint(x:x,y:y-h),endPoint:CGPoint(x:x,y:y)))
    }

    func sill(_ g: inout GraphicsContext,_ s: CGSize) {
        let h = Snow.plank(s,side:side)
        let y = s.height-h
        let edge = Snow.label.opacity(0.46)
        func strip(_ x: Double,_ top: Double,_ width: Double,_ height: Double,_ color: Color) {
            g.fill(Path(CGRect(x:x,y:top,width:width,height:height)),with:.color(color))
        }
        if side {
            for tile in c.tiles {
                let base = tile.maxY+1
                strip(0,base,s.width,3,.white)
                strip(0,base+2,s.width,1.1,edge)
            }
        }

        // The lip casts a narrow shadow over the whitewashed front board.
        strip(0,y,s.width,h,Color(red:0.985,green:0.978,blue:0.956))
        strip(0,y,s.width,h*0.24,.white)
        strip(0,y+h*0.24,s.width,1,edge)
        strip(0,y+h*0.24+1,s.width,1,.white)
        strip(0,s.height-1,s.width,1, Snow.label.opacity(0.34))
        var grain = Path()
        for i in 0...Int(s.width/11) {
            let x = Double(i)*11
            let v = y+h*(0.52+Snow.hash(i)*0.29)
            let len = 10+Snow.hash(i+1)*28
            grain.move(to:CGPoint(x:x,y:v))
            grain.addCurve(to:CGPoint(x:x+len,y:v+0.3),
                           control1:CGPoint(x:x+len*0.4,y:v-1.6),
                           control2:CGPoint(x:x+len*0.65,y:v+1.2))
            if i%8 == 2 {
                grain.addEllipse(in:CGRect(x:x-4,y:y+h*0.56,width:9,height:h*0.2))
            }
        }
        g.stroke(grain,with:.color(Color(red:0.51,green:0.44,blue:0.36).opacity(0.48)),lineWidth:0.72)
        if !side {
            for j in 0...Int(s.width/49) {
                drift(&g,Double(j)*49+15,y+0.6,34,1.6+Snow.hash(j)*2.6)
            }
        }
        let buttons = [c.addButton,c.settingsButton].compactMap { $0 }
        let (center,unit) = Snow.mitten(s,side:side,divider:c.separator,buttons:buttons,last:c.tiles.last)
        drift(&g,center,y+1,11*unit,4)
        g.translateBy(x:center,y:y-(side ? 7 : 4)*unit+1)
        g.scaleBy(x:unit,y:unit)
        g.rotate(by:.degrees(side ? 88 : -14))
        var hand = Path(roundedRect:CGRect(x:-8,y:-5,width:14,height:10),cornerRadius:5)
        hand.addRoundedRect(in:CGRect(x:0,y:-4,width:7,height:9),cornerSize:CGSize(width:2,height:2))
        var thumb = Path(roundedRect:CGRect(x:-2,y:-9,width:4.6,height:8),cornerRadius:2.3)
        thumb = thumb.applying(CGAffineTransform(rotationAngle:-0.55))
        g.fill(thumb,with:.color(Color(red:0.73,green:0.05,blue:0.12)))
        g.fill(hand,with:.linearGradient(Gradient(colors:[Color(red:1,green:0.23,blue:0.2),Color(red:0.68,green:0.015,blue:0.09)]),startPoint:CGPoint(x:0,y:-5),endPoint:CGPoint(x:0,y:5)))
        g.fill(Path(roundedRect:CGRect(x:4,y:-5,width:4,height:11),cornerRadius:1),with:.color(Color(red:0.61,green:0.03,blue:0.1)))
        g.fill(Path(CGRect(x:5,y:-4.6,width:1.3,height:10)),with:.color(.white.opacity(0.86)))
        for j in -1...1 {
            g.fill(Path(ellipseIn:CGRect(x:-2.5,y:Double(j)*2.3-0.7,width:1.4,height:1.4)),with:.color(.white))
        }
    }
}
