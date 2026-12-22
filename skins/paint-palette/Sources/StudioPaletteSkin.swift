import DockMagicKit
import SwiftUI

struct StudioPaletteSkin: DockSkin {
    let id = "studio-palette"
    let name = "Studio Palette"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.teal.opacity(0.14),
                   text: Color(red:0.07,green:0.09,blue:0.12), secondaryText: Color(white:0.24),
                   separator: Color.brown.opacity(0.7))
    }
    func background(_ c: SkinContext) -> some View { StudioTable(c:c) }
}

enum Pigment {
    static func hue(_ i:Int) -> Double {
        (0.008 + Double(i) * 0.61803398875).truncatingRemainder(dividingBy:1)
    }
    static func color(_ i:Int, _ value:Double = 0.94) -> Color {
        Color(hue:hue(i),saturation:0.89,brightness:value)
    }
    static func reach(_ amount:CGFloat,_ j:Int) -> CGFloat {
        amount*(0.85+0.14*abs(cos(CGFloat(j)*14.6)))
    }
    static func shine(_ t:Double,_ i:Int) -> CGFloat {
        0.17 * sin(t * .pi / 5 + Double(i)*1.9)
    }
}

struct StudioTable: View {
    let c: SkinContext
    var side:Bool { c.edge != .bottom }
    var buttons:[CGRect] { [c.addButton,c.settingsButton,c.pinButton].compactMap{$0} }
    var reserved:[CGRect] { (buttons + [c.separator].compactMap{$0}).map{$0.insetBy(dx:-1,dy:-1)} }
    var active:Int? {
        if let i = c.pressedIndex ?? c.hoveredIndex { return i }
        let frame:CGRect?
        switch c.pressedControl ?? c.hoveredControl {
        case .add: frame = c.addButton
        case .settings: frame = c.settingsButton
        case .pin: frame = c.pinButton
        default: frame = nil
        }
        return frame.flatMap{buttons.firstIndex(of:$0)}.map{c.tiles.count+$0}
    }
    var body:some View {
        let frames = c.tiles + buttons
        let layout = StudioLayout(size:c.size, side:side, tiles:c.tiles, reserved:reserved)
        let paint = layout.dabs
        ZStack {
            Canvas { g,s in
                wood(&g,s)
                for (j,b) in layout.brushes.enumerated() {
                    brush(&g,b.minX,b.midY,b.width,j)
                }
                for r in frames {
                    let p = Path(roundedRect:r,cornerRadius:min(9,r.height*0.22))
                    g.fill(p,with:.color(.white.opacity(0.39)))
                    g.stroke(p,with:.color(.white.opacity(0.63)),lineWidth:0.8)
                }
                for (i,b) in layout.splashes.enumerated() {
                    splatter(&g,b,i)
                }
                for (i,r) in paint.enumerated() { blob(&g,r,i) }
            }
            DMAnimation(c,fps:8) { t in
                Canvas { g,_ in
                    for (i,r) in paint.enumerated() {
                        let x = r.midX + r.width * (Pigment.shine(t,i) + (i%2==1 ? 0.055 : -0.055))
                        let y = r.minY + r.height*0.36
                        var gleam = Path()
                        gleam.move(to:CGPoint(x:x-r.width*0.12,y:y+r.height*0.09))
                        gleam.addQuadCurve(to:CGPoint(x:x+r.width*0.1,y:y-r.height*0.07),
                                           control:CGPoint(x:x-r.width*0.06,y:y-r.height*0.09))
                        g.stroke(gleam,with:.color(.white),style:StrokeStyle(lineWidth:min(r.width,r.height)*0.16,lineCap:.round))
                    }
                }
            }
            ForEach(frames.indices,id:\.self) { i in
                PaintSweep(index:i, lit:active == i, pressed:c.pressedIndex == i || (active == i && c.pressedControl != nil))
                    .frame(width:frames[i].width,height:frames[i].height - (i<c.tiles.count ? (side ? 2:4):0))
                    .position(x:frames[i].midX,y:frames[i].midY - (i<c.tiles.count ? (side ? 1:2):0))
            }
        }
    }

    func wood(_ g:inout GraphicsContext,_ s:CGSize) {
        let base = Path(CGRect(origin:.zero,size:s))
        let cream = Color(red:0.98,green:0.955,blue:0.90)
        let oak = Color(red:0.59,green:0.39,blue:0.21)
        g.fill(base,with:.linearGradient(Gradient(colors:[cream,Color(red:0.91,green:0.86,blue:0.79),cream]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
        let w = side ? s.height : s.width
        let h = side ? s.width : s.height
        func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint { side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y) }
        for j in 0..<Int(h*1.45) {
            let y = CGFloat(j)*0.7
            var x = -CGFloat((j*71)%151)
            while x<w {
                let n = CGFloat(j*23)+x
                let length = 85+63*sin(n)
                var p = Path()
                p.move(to:pt(x,y))
                p.addCurve(to:pt(x+length,y+sin(n)),control1:pt(x+length*0.4,y+2*cos(n)),control2:pt(x+length*0.7,y-2))
                g.stroke(p,with:.color(j%3==0 ? oak.opacity(0.18) : .white.opacity(0.48)),lineWidth:0.55+0.42*sin(n))
                x += length+8
            }
        }
        for f in [0.24,0.81] {
            for k in 0...1 {
                let y = h*f + CGFloat(k)
                var p = Path()
                p.move(to:pt(0,y))
                p.addLine(to:pt(w,y))
                g.stroke(p,with:.color(k==0 ? oak.opacity(0.32) : .white.opacity(0.85)),lineWidth:0.9)
            }
        }
    }

    func blob(_ g:inout GraphicsContext,_ r:CGRect,_ i:Int) {
        var a = g
        a.translateBy(x:r.minX,y:r.minY)
        a.scaleBy(x:r.width/100,y:r.height/100)
        if i%2==1 {
            a.translateBy(x:100,y:0)
            a.scaleBy(x:-1,y:1)
        }
        var p = Path()
        p.move(to:CGPoint(x:5,y:46))
        p.addCurve(to:CGPoint(x:39,y:8),control1:CGPoint(x:12,y:12),control2:CGPoint(x:18,y:23))
        p.addCurve(to:CGPoint(x:76,y:22),control1:CGPoint(x:61,y:-6),control2:CGPoint(x:63,y:23))
        p.addCurve(to:CGPoint(x:87,y:62),control1:CGPoint(x:99,y:18),control2:CGPoint(x:103,y:55))
        p.addCurve(to:CGPoint(x:48,y:91),control1:CGPoint(x:59,y:68),control2:CGPoint(x:80,y:96))
        p.addCurve(to:CGPoint(x:5,y:46),control1:CGPoint(x:35,y:72),control2:CGPoint(x:-7,y:95))
        a.fill(p.offsetBy(dx:1,dy:6),with:.color(.brown.opacity(0.45)))
        a.fill(p,with:.radialGradient(Gradient(colors:[Pigment.color(i,1),Pigment.color(i),Pigment.color(i,0.40)]),center:CGPoint(x:43,y:32),startRadius:6,endRadius:59))
        a.fill(Path(ellipseIn:CGRect(x:73,y:33,width:14,height:16)),with:.color(.white.opacity(0.82)))
        var lip = Path()
        lip.move(to:CGPoint(x:40,y:70))
        lip.addQuadCurve(to:CGPoint(x:68,y:71),control:CGPoint(x:60,y:94))
        a.stroke(lip,with:.color(.white.opacity(0.45)),lineWidth:5)
    }

    func splatter(_ g:inout GraphicsContext,_ r:CGRect,_ i:Int) {
        var a = g
        a.translateBy(x:r.minX,y:r.minY)
        a.scaleBy(x:r.width/100,y:r.height/100)
        let stain = Pigment.color(i+4,0.73).opacity(0.89)
        var p = Path()
        p.move(to:CGPoint(x:12,y:16))
        for (x,y) in [(69,14),(96,49),(77,89),(30,96),(4,67),(12,16)] {
            p.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:49,y:53))
        }
        a.fill(p,with:.color(stain))
        for d in [CGRect(x:78,y:4,width:21,height:19),CGRect(x:0,y:31,width:17,height:17),CGRect(x:47,y:79,width:18,height:19)] {
            a.fill(Path(ellipseIn:d),with:.color(stain))
        }
    }

    func brush(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ l:CGFloat,_ j:Int) {
        var a = g
        a.translateBy(x:j==0 ? x:x+l,y:y)
        a.scaleBy(x:j==0 ? 1:-1,y:min(1.66,l/28))
        let tip = min(24,l*0.29)
        func shade(_ p:Path,_ colors:[Color]) {
            a.fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:-3),endPoint:CGPoint(x:0,y:3)))
        }
        var handle = Path()
        handle.move(to:CGPoint(x:tip*1.7,y:-2.8))
        handle.addLine(to:CGPoint(x:l-2,y:-2.1))
        handle.addQuadCurve(to:CGPoint(x:l-2,y:2.1),control:CGPoint(x:l+2,y:0))
        handle.addLine(to:CGPoint(x:tip*1.7,y:2.8))
        shade(handle,[.black,Pigment.color(j+3),Pigment.color(j+3,0.45),.black])
        let metal = Path(CGRect(x:tip,y:-3,width:tip*0.88,height:6))
        shade(metal,[.black,.white,.gray,.white,.black])
        for f in [1.1,1.68,1.79] { a.fill(Path(CGRect(x:tip*f,y:-3,width:0.7,height:6)),with:.color(.black.opacity(0.57))) }
        var hair = Path()
        hair.move(to:CGPoint(x:tip,y:-2.8))
        hair.addQuadCurve(to:CGPoint(x:0,y:-2.6),control:CGPoint(x:tip*0.5,y:-3.2))
        hair.addLine(to:CGPoint(x:tip*0.12,y:1.7))
        hair.addQuadCurve(to:CGPoint(x:tip,y:2.8),control:CGPoint(x:tip*0.48,y:3.65))
        shade(hair,[.brown,.orange,.brown,.black])
        a.clip(to:hair)
        a.fill(Path(ellipseIn:CGRect(x:-tip*0.4,y:-6,width:tip*0.92,height:12)),with:.color(Pigment.color(j)))
    }
}

struct PaintSweep:View {
    let index:Int
    let lit:Bool
    let pressed:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Swatch(amount:lit ? 1:0,index:index,pressed:pressed)
            .animation(reduce ? nil : (lit ? .easeOut(duration:0.34) : .linear(duration:0).delay(0.5)),value:lit)
            .opacity(lit ? 1:0)
            .animation(reduce ? nil : .easeOut(duration:lit ? 0.08:0.48),value:lit)
    }
}

struct Swatch:View,Animatable {
    var amount:CGFloat
    let index:Int
    let pressed:Bool
    var animatableData:CGFloat {
        get { amount }
        set { amount=newValue }
    }
    var body:some View {
        Canvas { g,s in
            guard amount>0 else { return }
            let w=s.width, h=s.height
            let ink=Pigment.color(index)
            // A single wash keeps overlapping bristle marks out of the lettering.
            let reach = w * amount
            var wash = Path()
            wash.move(to:CGPoint(x:w*0.03,y:h*0.11))
            wash.addQuadCurve(to:CGPoint(x:reach*0.98,y:h*0.08),control:CGPoint(x:reach*0.5,y:h*0.01))
            wash.addLine(to:CGPoint(x:reach*0.94,y:h*0.98))
            wash.addLine(to:CGPoint(x:w*0.05,y:h*0.96))
            wash.closeSubpath()
            g.fill(wash,with:.linearGradient(Gradient(colors:[ink.opacity(0.13),ink.opacity(pressed ? 0.34:0.23),ink.opacity(0.42)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            let depth = min(6,h*0.12)
            for j in 0..<10 {
                let a = CGFloat(j)*7.3
                let x = w*(0.02+0.075*abs(sin(a)))
                let end = (w-1)*Pigment.reach(amount,j)
                guard end>x else { continue }
                let y = h-depth*(1.24-0.09*CGFloat(j))
                var line=Path()
                line.move(to:CGPoint(x:x,y:y))
                line.addCurve(to:CGPoint(x:end,y:y-depth*0.15),control1:CGPoint(x:end*0.36,y:y+depth*0.47),control2:CGPoint(x:end*0.71,y:y-depth*0.31))
                g.stroke(line,with:.color(Pigment.color(index,j==8 ? 0.70:1).opacity(j==0 ? 0.48:0.94)),lineWidth:depth*0.17)
            }
        }
    }
}

struct StudioLayout {
    var dabs = [CGRect]()
    var brushes = [CGRect]()
    var splashes = [CGRect]()

    init(size:CGSize, side:Bool, tiles:[CGRect], reserved:[CGRect]) {
        let bounds = CGRect(origin:.zero,size:size).insetBy(dx:1,dy:1)
        var taken = reserved
        func fits(_ r:CGRect)->Bool {
            bounds.contains(r) && !taken.contains { $0.intersects(r) }
        }
        let length = side ? size.width : min(size.width,reserved.map{$0.minX}.min() ?? size.width)
        let span = side ? min(95,length-12) : min(180,length*0.45)
        if span >= 34 {
            let rows = side ? tiles.reversed().flatMap{[$0.maxY-2,$0.maxY-4]} : [size.height-11,size.height-11]
            for (i,y) in rows.enumerated() {
                let x = side ? (length-span)/2 : length*(i==0 ? 0.26:0.74)-span/2
                let b = CGRect(x:x,y:y,width:span,height:10)
                if fits(b) {
                    brushes.append(b)
                    taken.append(b)
                    if brushes.count==2 { break }
                }
            }
        }
        func place(_ r:CGRect, wet:Bool) {
            guard fits(r) else { return }
            if wet { dabs.append(r) } else { splashes.append(r) }
            taken.append(r)
        }
        // Use the free columns flanking the pin or between divider and buttons.
        if side, let pin = reserved.min(by:{$0.minY < $1.minY}), pin.minY < 24 {
            let w = min(34,pin.minX-3)
            let right = min(28,size.width-pin.maxX-3)
            if w>=17 { place(CGRect(x:2,y:2,width:w,height:30),wet:true) }
            if right>=17 { place(CGRect(x:size.width-right-2,y:3,width:right,height:23),wet:false) }
        } else if !side, let divider = reserved.min(by:{$0.minX < $1.minX}),
                  let button = reserved.filter({$0.minX>divider.maxX}).map({$0.minX}).min() {
            let w = min(36,button-divider.maxX-2)
            if w>=16 {
                let h = min(41,size.height*0.54)
                place(CGRect(x:divider.maxX+1,y:3,width:w,height:h),wet:true)
                place(CGRect(x:divider.maxX+1,y:h+6,width:w,height:min(26,size.height-h-9)),wet:false)
            }
        }
        for i in tiles.indices {
            let t = tiles[i]
            let prev = i>0 ? tiles[i-1] : nil
            if side && i==0 && !dabs.isEmpty { continue }
            let start = side ? t.minY:t.minX
            let last = side ? prev?.maxY:prev?.maxX
            let mid = last.map{($0+start)/2} ?? start
            let wet = side ? i%3==1 || i==0 : i%2==0
            if !wet && (side ? i%3 != 2 : i%4 != 3) { continue }
            let w:CGFloat = wet ? (side ? 41:50):29
            let h:CGFloat = wet ? (side ? 17:19):16
            let b = side
                ? CGRect(x:i%2==1 ? size.width-w-2:2,y:max(2,mid-h/2),width:w,height:h)
                : CGRect(x:max(2,mid-w/2),y:1,width:w,height:h)
            place(b,wet:wet)
        }
    }
}
