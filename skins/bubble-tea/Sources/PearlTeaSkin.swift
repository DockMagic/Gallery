import DockMagicKit
import SwiftUI

func tea(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct PearlTeaSkin: DockSkin {
    let id = "pearl-tea"
    let name = "Pearl Tea"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: tea(0xff9922).opacity(0.16),
                   text: tea(0x30150e), secondaryText: tea(0x502514), separator: tea(0x854126))
    }
    func background(_ c: SkinContext) -> some View { TeaCup(c: c) }
}

enum TeaMotion {
    static func lift(_ age: Double) -> Double {
        guard age > 0, age < 1.25 else { return 0 }
        let p = age < 0.8 ? age/0.8 : (age-0.8)/0.45
        return 4*p*(1-p)*(age < 0.8 ? 1 : 0.24)
    }
    static func stir(_ t: Double) -> Double { sin(t * 2.1) }
    static func strawPoints(_ r: CGRect, _ width: CGFloat, _ side: Bool, _ left: Bool, _ t: Double) -> (CGPoint,CGPoint) {
        let u = min(r.width,r.height)
        let wave = stir(t)
        if side {
            let sign: CGFloat = left ? 1 : -1
            return (CGPoint(x:left ? width : 0,y:r.minY+r.height*0.08),
                    CGPoint(x:r.midX+sign*r.width*(0.26+0.043*wave),y:r.maxY-u*(0.136+0.012*cos(t*2.1))))
        }
        return (CGPoint(x:r.midX+u*0.32,y:0),
                CGPoint(x:r.midX-u*0.17+u*0.09*wave,y:r.maxY-u*0.18))
    }
    static func centers(_ low: CGFloat, _ high: CGFloat, _ diameter: CGFloat) -> [CGFloat] {
        let n = Int((high-low)/(diameter*1.42))
        guard n > 0 else { return [] }
        return (0..<n).map { low + (CGFloat($0)+0.5)*(high-low)/CGFloat(n) }
    }
}

struct TeaCup: View {
    let c: SkinContext
    @State private var entry = Date.distantPast
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var unit: CGFloat { min(w,h) }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }
    var glass: Path { Path(roundedRect: CGRect(origin:.zero,size:c.size), cornerRadius:unit*0.18) }
    var body: some View {
        ZStack {
            Canvas { g,_ in
                g.clip(to:glass)
                brew(&g)
                lid(&g)
            }
            DMAnimation(c, fps: 10) { t in
                Canvas { g,_ in
                    g.clip(to:glass)
                    pearls(&g, t, reduced ? 2 : Date().timeIntervalSince(entry))
                    if let i = active, c.tiles.indices.contains(i) {
                        straw(&g,c.tiles[i],t)
                    }
                }
            }
            Canvas { g,_ in finish(&g) }
        }.onChange(of:c.hoveredIndex) { entry = Date() }
    }

    func brew(_ g: inout GraphicsContext) {
        let cream = tea(0xfff2cf)
        let end = side ? CGPoint(x:w,y:0) : CGPoint(x:0,y:h)
        g.fill(glass,with:.linearGradient(Gradient(colors:[tea(0xbe622e),tea(0xffcc89),cream,tea(0xf9bc76),tea(0xb85a25)]),startPoint:.zero,endPoint:end))
        // Long folded ribbons taper back into the milk.
        let length = side ? h : w
        func point(_ x:CGFloat,_ y:CGFloat)->CGPoint {
            side ? CGPoint(x:y*unit,y:x) : CGPoint(x:x,y:y*unit)
        }
        for i in -1...Int(length/(unit*2.9)) {
            let a = CGFloat(i)*unit*2.9
            for j in 0..<3 {
                let y = CGFloat(j)*0.13
                var p = Path()
                p.move(to:point(a,0.75+y))
                p.addCurve(to:point(a+unit*3.4,0.16+y), control1:point(a+unit*1.1,1.13+y), control2:point(a+unit*1.65,-0.59+y))
                p.addCurve(to:point(a,0.75+y),control1:point(a+unit*1.84,-0.24+y),control2:point(a+unit*1.62,1.42+y))
                g.fill(p,with:.color((j == 1 ? tea(0xc45a16) : cream).opacity(j == 1 ? 0.58 : 0.85)))
            }
        }
    }

    func bead(_ g: inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ d:CGFloat) {
        let r = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
        let spot = CGPoint(x:x-d*0.17,y:y-d*0.21)
        g.fill(Path(ellipseIn:r),with:.radialGradient(Gradient(colors:[tea(0x45212c),tea(0x150914),tea(0x0f0813),tea(0x381820)]),center:spot,startRadius:0,endRadius:d*0.72))
        g.fill(Path(ellipseIn:CGRect(x:spot.x-d*0.14,y:spot.y-d*0.12,width:d*0.29,height:d*0.21)),with:.color(.white.opacity(0.92)))
    }

    func pearls(_ g: inout GraphicsContext,_ t:Double,_ age:Double) {
        let d = min(side ? 8 : 10, unit*(side ? 0.14 : 0.19))
        let start = side ? max(unit*0.28,(c.pinButton?.maxY ?? 0)+d) : unit*0.28
        let controls = [c.separator,c.addButton,c.settingsButton].compactMap { $0 }
        let stop = controls.map { side ? $0.minY : $0.minX }.min() ?? (side ? h : w)-unit*0.16
        let hot = active.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        for (i,v) in TeaMotion.centers(start,stop-d*0.45,d).enumerated() {
            let phase = Double(i)*2.31
            let a = v + d*0.12*sin(t*0.96+phase)
            let hit = hot.map { side ? ($0.minY...$0.maxY).contains(v) : ($0.minX...$0.maxX).contains(v) } ?? false
            let bounce = hit ? TeaMotion.lift(age-Double(i%3)*0.054) : 0
            let inset = d*(0.64+0.09*cos(t*1.24+phase)+bounce*0.94)
            let x = side ? (c.edge == .left ? inset : w-inset) : a
            let y = side ? a-bounce*d*0.43 : h-inset
            var submerged = g
            submerged.opacity = 1 - 0.78 * bounce
            bead(&submerged,x,y,d)
        }
        if side {
            let controls = [c.addButton,c.settingsButton].compactMap { $0 }
            for row in [controls] {
                guard let first = row.first else { continue }
                let area = row.dropFirst().reduce(first) { $0.union($1) }
                for right in [false,true] {
                    let gap = right ? w-area.maxX : area.minX
                    let size = min(gap*0.74,area.height*0.90)
                    let offset = gap*0.57
                    let x = right ? w-offset : offset
                    let y = max(unit*0.18,min(h-unit*0.18,area.midY))
                    if size >= 6 && size <= offset*1.85 {
                        bead(&g,x,y,size)
                    }
                }
            }
        }
    }

    // The control end is reserved for the seal. Draw in axial/crosswise coordinates.
    func lid(_ g: inout GraphicsContext) {
        var cap = g
        let space = side ? (c.tiles.first?.minY ?? unit*0.34) : w-(c.separator?.maxX ?? c.tiles.last?.maxX ?? 0)
        let depth = min(unit*(side ? 0.41 : 1.05),space-1)
        guard depth > 0 else { return }
        if side {
            cap.translateBy(x:0,y:depth)
            cap.rotate(by:.radians(-.pi/2))
        } else { cap.translateBy(x:w-depth,y:0) }
        let u = unit
        func band(_ x: CGFloat,_ width: CGFloat,_ colors:[Int]) {
            let shape = Path(roundedRect:CGRect(x:x,y:0,width:width,height:u),cornerRadius:min(width*0.33,u*0.09))
            cap.fill(shape,with:.linearGradient(Gradient(colors:colors.map(tea)),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+width,y:0)))
        }
        let lip = min(depth*0.33,u*0.20)
        band(0,depth,[0xb94331,0xfa7050,0xffb388,0xce3928])
        band(0,lip,[0x993c22,0xffbd77,0xffffff,0xfff6df,0xb96d41])
        let face = CGRect(x:lip+0.75,y:1.4,width:max(1,depth-lip-2),height:u-2.8)
        let foil = Path(ellipseIn:face)
        cap.fill(foil,with:.linearGradient(Gradient(colors:[tea(0xff7458),tea(0xffdfaa),tea(0xff936c),tea(0xf75542)]),startPoint:face.origin,endPoint:CGPoint(x:face.maxX,y:face.maxY)))
        cap.stroke(foil,with:.color(.white.opacity(0.94)),lineWidth:1.8)
        if face.width > 16 {
            cap.stroke(Path(ellipseIn:face.insetBy(dx:3,dy:3)),with:.color(tea(0xbf4029)),lineWidth:1.6)
        }
        cap.clip(to:foil)
        var gloss = Path()
        gloss.move(to:CGPoint(x:face.minX,y:u*0.52))
        gloss.addLine(to:CGPoint(x:face.maxX,y:u*0.18))
        cap.stroke(gloss,with:.color(.white.opacity(0.53)),lineWidth:u*0.11)
    }

    func straw(_ g: inout GraphicsContext,_ r:CGRect,_ t:Double) {
        let u = min(r.width,r.height)
        let (entry,foot) = TeaMotion.strawPoints(r,w,side,c.edge == .left,t)
        let dx = entry.x-foot.x, dy = entry.y-foot.y
        let length = hypot(dx,dy)
        let radius = u*(side ? 0.135 : 0.157)
        var local = g
        let region = side ? CGRect(x:0,y:r.minY,width:w,height:r.height) : CGRect(x:r.minX,y:0,width:r.width,height:h)
        local.clip(to:Path(region))
        let rx = side ? r.width*0.32 : min(r.width*0.32,u*0.82)
        let ry = u*(side ? 0.102 : 0.164)
        let drift: CGFloat = side ? (c.edge == .left ? -0.17 : 0.17)*r.width : 0
        func whirl(_ front: Bool) {
            var spiral = Path()
            for i in 0...64 {
                let f = CGFloat(i)/64
                let angle = f*3.8*CGFloat.pi+t*2.1
                let point = CGPoint(x:foot.x+drift*f+rx*f*cos(angle),y:foot.y+ry*f*sin(angle))
                if i == 0 { spiral.move(to:point) } else { spiral.addLine(to:point) }
            }
            var liquid = local
            if front { liquid.clip(to:Path(CGRect(x:r.minX,y:foot.y,width:r.width,height:u))) }
            liquid.stroke(spiral,with:.color(tea(0xb75012)),style:StrokeStyle(lineWidth:u*0.126,lineCap:.round))
            liquid.stroke(spiral,with:.color(tea(0xfffbd5)),style:StrokeStyle(lineWidth:u*0.061,lineCap:.round))
        }
        whirl(false)
        var tube = local
        tube.translateBy(x:foot.x,y:foot.y)
        tube.rotate(by:.radians(atan2(dx,-dy)))
        let body = Path(CGRect(x:-radius,y:-length-radius,width:2*radius,height:length+radius*1.22))
        tube.fill(body,with:.linearGradient(Gradient(colors:[tea(0x982037),tea(0xfd5244),tea(0xff9b78),tea(0xee332a),tea(0x961b2a)]),startPoint:CGPoint(x:-radius,y:0),endPoint:CGPoint(x:radius,y:0)))
        tube.clip(to:body)
        for i in 0...1 {
            let x = radius * (i == 0 ? -0.51 : 0.72)
            tube.fill(Path(CGRect(x:x,y:-length-radius,width:radius*(i == 0 ? 0.27 : 0.10),height:length+radius)),with:.color(.white.opacity(0.83)))
        }
        whirl(true)
    }

    func finish(_ g: inout GraphicsContext) {
        g.clip(to:glass)
        for (i,r) in c.tiles.enumerated() {
            var plate = g
            let margin = unit * (side ? 0.113 : 0.15)
            let clearArea = side
                ? CGRect(x:c.edge == .left ? margin : 0,y:0,width:w-margin,height:h)
                : CGRect(x:0,y:0,width:w,height:h-margin)
            plate.clip(to:Path(clearArea))
            let p = Path(roundedRect:r,cornerRadius:unit*0.14)
            let hot = i == active
            plate.fill(p,with:.color(tea(0xfff4da).opacity(hot ? 0.47 : 0.31)))
            if hot && (side || r.width < unit*1.9) {
                let a = CGPoint(x:r.midX,y:r.midY)
                plate.fill(p,with:.radialGradient(Gradient(colors:[tea(0xfff4da).opacity(0.84),tea(0xfff4da).opacity(0)]),center:a,startRadius:unit*0.15,endRadius:unit*0.37))
            }
            g.stroke(p,with:.color(hot ? tea(c.pressedIndex == nil ? 0xc13330 : 0x802119) : .white.opacity(0.58)),lineWidth:hot ? 2.6 : 0.9)
        }
        for (control,r) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
            if let r {
                let p = Path(roundedRect:r,cornerRadius:r.height*0.33)
                g.fill(p,with:.color(tea(c.pressedControl == control ? 0xffb771 : 0xfff3da).opacity(0.91)))
                if c.hoveredControl == control { g.stroke(p,with:.color(tea(0xc13330)),lineWidth:2) }
            }
        }
        g.stroke(glass,with:.color(.white.opacity(0.82)),lineWidth:2)
        let shine = side ? CGRect(x:c.edge == .left ? w-3 : 1,y:h*0.07,width:2,height:h*0.65) : CGRect(x:w*0.04,y:1,width:w*0.7,height:2.5)
        g.fill(Path(roundedRect:shine,cornerRadius:1),with:.linearGradient(Gradient(colors:[.white,.white.opacity(0.34),.white,.clear]),startPoint:shine.origin,endPoint:CGPoint(x:shine.maxX,y:shine.maxY)))
    }
}
