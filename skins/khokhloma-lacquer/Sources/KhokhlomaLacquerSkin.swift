import SwiftUI
import DockMagicKit

private let cream = Color(red:1,green:0.94,blue:0.78)
private let gilt = Color(red:1,green:0.74,blue:0.23)
private let scarlet = Color(red:1,green:0.17,blue:0.045)
private let bronze = Color(red:0.51,green:0.24,blue:0.04)
private let ink = Color(red:0.026,green:0.016,blue:0.018)
struct KhokhlomaLacquerSkin: DockSkin {
    let id = "khokhloma-lacquer"
    let name = "Khokhloma Lacquer"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:12) }
    var colors: SkinColors {
        SkinColors(palette:.obsidian,hover:.clear,pressed:.clear,selected:gilt.opacity(0.07),text:cream,secondaryText:Color(red:0.91,green:0.79,blue:0.62),separator:gilt)
    }
    func background(_ c: SkinContext) -> some View { Lacquer(c:c) }
}

func reach(_ t:Double)->Double {
    let x = max(0,min(1,t/0.58))
    return 1 - (1-x)*(1-x)
}

func curlCount(_ run:CGFloat,_ compact:Bool)->Int {
    max(1,Int((run / (compact ? 8.3 : 10.2)).rounded()))
}

func brushLength(_ width:CGFloat,_ corner:Int)->CGFloat {
    let fraction:CGFloat = [0.30,0.255,0.275,0.29][corner]
    return min(width*0.46,max(31-2*CGFloat(corner),width*fraction))
}

func brushPoint(_ t:CGFloat,_ span:CGFloat,_ depth:CGFloat,_ bend:CGFloat)->CGPoint {
    if t == 0 { return CGPoint(x:0,y:depth) }
    let radius = min(depth*0.35,span*0.17)
    let run = span-radius
    let mid = depth/2
    if t < 0.66 {
        let u = t/0.66
        let valley = depth*0.24
        let y:CGFloat
        if u < bend {
            let v = 1-u/bend
            y = valley+(depth-valley)*v*v
        } else {
            let v = (u-bend)/(1-bend)
            y = valley+(mid+radius-valley)*v*v*(3-2*v)
        }
        return CGPoint(x:run*u,y:y)
    }
    let u = (t-0.66)/0.34
    let angle = u*6.8
    let r = radius*(1-0.81*u*u)
    return CGPoint(x:run+r*sin(angle),y:mid+r*cos(angle))
}

func brushThickness(_ t:CGFloat,_ down:Bool)->CGFloat {
    let fullness = t < 0.66 ? 0.38+0.62*pow(sin(.pi*t/0.66),2) : 0.38*(1-t)/0.34
    return (down ? 6.4 : 5.1)*fullness
}

private struct Lacquer: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var entered = Date.distantPast
    @State private var departures:[Int:(Date,Double)] = [:]
    var body: some View {
        ZStack {
            Canvas { g,_ in Painting(c).base(&g) }
            DMAnimation(c,fps:12) { t in
                Canvas { g,_ in
                    let now = Date()
                    let p = Painting(c)
                    if !reduced {
                        var reflectionLayer = g
                        p.reflection(&reflectionLayer,Double(t))
                    }
                    if c.isPreview {
                        if let index = c.hoveredIndex { p.bloom(&g,index,0.92,1,0.61) }
                        return
                    }
                    if !reduced {
                        for (i,exit) in departures where i != c.hoveredIndex {
                            let age = now.timeIntervalSince(exit.0)
                            if age < 0.72 { p.bloom(&g,i,reach(exit.1+age),1-age/0.72,exit.1+age) }
                        }
                    }
                    if let i = c.pressedIndex ?? c.hoveredIndex {
                        let age = now.timeIntervalSince(entered)
                        let progress = c.pressedIndex != nil || reduced ? 1 : reach(age)
                        p.bloom(&g,i,progress,1,reduced ? 2 : age)
                    }
                }
            }
        }.onChange(of:c.hoveredIndex) { old,new in
            let now = Date()
            departures = departures.filter { now.timeIntervalSince($0.value.0)<0.72 }
            if let i = old { departures[i] = (now,now.timeIntervalSince(entered)) }
            entered = now
        }
    }
}

private struct Painting {
    let c:SkinContext
    let side:Bool
    let length,h,b:CGFloat
    init(_ context:SkinContext) {
        c = context
        side = c.edge != .bottom
        length = side ? c.size.height : c.size.width
        h = side ? c.size.width : c.size.height
        b = min(side ? 12 : 13, h * (side ? 0.156 : 0.17))
    }
    func rect(_ r:CGRect)->CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    func orient(_ g:inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
    }
    func rail(_ g:inout GraphicsContext,_ lower:Bool) {
        if lower { g.translateBy(x:length,y:h); g.scaleBy(x:-1,y:-1) }
    }
    func stroke(_ g:inout GraphicsContext,_ color:Color,_ a:[CGFloat],_ width:CGFloat) {
        var path = Path()
        path.move(to:.init(x:a[0],y:a[1]))
        for i in stride(from:2,to:a.count,by:6) {
            path.addCurve(to:.init(x:a[i+4],y:a[i+5]),control1:.init(x:a[i],y:a[i+1]),control2:.init(x:a[i+2],y:a[i+3]))
        }
        g.stroke(path,with:.color(color),lineWidth:width)
    }

    func vine(_ g:inout GraphicsContext,_ lower:Bool) {
        let depth = b - (side ? 4.6 : 4.8)
        var stem = Path()
        var x:CGFloat = lower ? -24 : -9
        var i = lower ? 5 : 0
        stem.move(to:CGPoint(x:x,y:depth/2))
        while x < length {
            let wave = sin(Double(i)*2.29)
            let w = (side ? 65.0 : 49.0) + 10*wave
            let sign:CGFloat = i.isMultiple(of:2) ? 1 : -1
            let mid = depth/2
            let crest = mid + sign*depth*0.42
            stem.addCurve(to:CGPoint(x:x+w,y:mid),
                control1:CGPoint(x:x+w*0.32,y:crest),
                control2:CGPoint(x:x+w*0.68,y:crest))
            var f = g
            f.translateBy(x:x,y:sign > 0 ? 0 : depth)
            f.scaleBy(x:w/50,y:depth/10)
            if sign < 0 { f.scaleBy(x:1,y:-1) }
            // A broad belly turns back on itself and finishes in a fine point.
            var blade = Path()
            blade.move(to:.init(x:3,y:6))
            blade.addCurve(to:.init(x:29,y:1),control1:.init(x:16,y:11),control2:.init(x:20+wave*4,y:0))
            blade.addCurve(to:.init(x:27,y:6),control1:.init(x:38,y:1),control2:.init(x:35,y:8))
            blade.addCurve(to:.init(x:30,y:4),control1:.init(x:24,y:5),control2:.init(x:28,y:3))
            blade.addCurve(to:.init(x:30,y:5),control1:.init(x:27,y:4),control2:.init(x:28,y:6))
            blade.addCurve(to:.init(x:25,y:4),control1:.init(x:34,y:4),control2:.init(x:30,y:1))
            blade.addCurve(to:.init(x:3,y:6),control1:.init(x:20,y:7),control2:.init(x:13,y:10))
            f.fill(blade,with:.color(i%3 == 2 ? scarlet : gilt))
            if !side || i%2 == 0 {
                var leaf = Path()
                leaf.move(to:.init(x:32,y:7.8))
                leaf.addCurve(to:.init(x:48,y:1),control1:.init(x:40,y:8),control2:.init(x:36,y:0))
                leaf.addCurve(to:.init(x:32,y:7.8),control1:.init(x:43,y:2),control2:.init(x:47,y:7))
                f.fill(leaf,with:.color(i%3 == 2 ? gilt : scarlet))
            }
            x += w
            i += 1
        }
        g.stroke(stem,with:.color(gilt),lineWidth:1.25)
    }

    func scallops(_ g:inout GraphicsContext,_ face:CGRect,_ radius:CGFloat,_ compact:Bool) {
        var scrolls = Path()
        for edge in 0..<4 {
            let across = edge.isMultiple(of:2)
            let run = (across ? face.width : face.height)-2*radius
            guard run > 1 else { continue }
            let count = curlCount(run,compact)
            let pitch = run/CGFloat(count)
            let depth:CGFloat = across ? (compact ? 3.65 : 4.35) : (side ? 2.1 : 3.9)
            let corner = [CGPoint(x:face.minX+radius,y:face.minY),
                          CGPoint(x:face.maxX,y:face.minY+radius),
                          CGPoint(x:face.maxX-radius,y:face.maxY),
                          CGPoint(x:face.minX,y:face.maxY-radius)][edge]
            let basis = CGAffineTransform(translationX:corner.x,y:corner.y).rotated(by:CGFloat(edge) * .pi/2)
            for n in -1..<count {
                let transform: CGAffineTransform
                if n == -1 {
                    transform = basis.translatedBy(x:0,y:radius).rotated(by: -.pi/4).translatedBy(x:-3.5,y:-radius).scaledBy(x:0.76,y:0.82)
                } else {
                    transform = basis.translatedBy(x:CGFloat(n)*pitch,y:0).scaledBy(x:pitch/9,y:depth/4)
                }
                func dot(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y).applying(transform) }
                scrolls.move(to:dot(0,0))
                scrolls.addCurve(to:dot(5.7,-4),control1:dot(2.8,0),control2:dot(2.4,-4))
                scrolls.addCurve(to:dot(5.1,-1.2),control1:dot(9.8,-4),control2:dot(8.3,-0.25))
                scrolls.addQuadCurve(to:dot(6.1,-2.55),control:dot(3.9,-2.6))
            }
        }
        g.stroke(scrolls,with:.color(.black),lineWidth:2)
        g.stroke(scrolls,with:.color(gilt),lineWidth:compact ? 0.88 : 1.0)
    }
    func base(_ g:inout GraphicsContext) {
        orient(&g)
        let whole = CGRect(x:0,y:0,width:length,height:h)
        g.fill(Path(whole),with:.linearGradient(Gradient(colors:[bronze,ink,.black,ink,bronze]),startPoint:.zero,endPoint:.init(x:0,y:h)))
        for lower in [false,true] {
            var a = g
            rail(&a,lower)
            a.fill(Path(CGRect(x:0,y:0,width:length,height:b+1)),with:.color(ink))
            vine(&a,lower)
        }
        for last in [false,true] {
            var a = g
            rail(&a,last)
            let d:CGFloat = side && !last ? 2 : 5
            stroke(&a,gilt,[d+6,3, d,3,d,h*0.18,d,h/2, d,h*0.82,d,h-3,d+6,h-3],1.25)
        }
        for tile in c.tiles {
            let r = rect(tile)
            let face = CGRect(x:r.minX,y:b,width:r.width,height:h-2*b)
            let path = Path(roundedRect:face,cornerRadius:min(10,h*0.13))
            g.stroke(path,with:.color(.black),lineWidth:3.6)
            g.fill(path,with:.linearGradient(Gradient(colors:[Color(white:0.115),ink,.black,Color(white:0.065)]),startPoint:.init(x:0,y:b),endPoint:.init(x:0,y:h-b)))
            g.stroke(path,with:.linearGradient(Gradient(colors:[cream,gilt,bronze,gilt,bronze]),startPoint:.init(x:0,y:b),endPoint:.init(x:0,y:h-b)),lineWidth:1.15)
            scallops(&g,face,min(10,h*0.13),r.width < 90)
        }
        for (button,hot,down) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
            guard let button else { continue }
            let r = rect(button)
            let seat = Path(ellipseIn:r.insetBy(dx:1,dy:1))
            if r.width >= 20 {
                for reverse in [false,true] {
                    var stem = g
                    stem.translateBy(x:r.midX,y:r.midY)
                    if reverse { stem.scaleBy(x:-1,y:-1) }
                    let radius = r.width/2
                    stem.scaleBy(x:radius/15,y:radius/15)
                    stroke(&stem,scarlet,[0,-15, 13,-16,17,-8,16,2],2.5)
                    stroke(&stem,gilt,[7,-15, 18,-18,21,-8,17,-5],1.4)
                }
            }
            g.fill(seat,with:.radialGradient(Gradient(colors:[down ? bronze : ink,hot ? Color(red:0.52,green:0.06,blue:0.01) : Color(red:0.19,green:0.025,blue:0.01)]),center:.init(x:r.midX,y:r.midY),startRadius:1,endRadius:r.width/2))
            g.stroke(seat,with:.color(hot ? cream : gilt),lineWidth:1.1)
        }
    }
    func reflection(_ g:inout GraphicsContext,_ t:Double) {
        orient(&g)
        let x = length*(0.5+0.55*sin(t*0.22))
        for y in [0,h-b] {
            g.fill(Path(CGRect(x:x-85,y:y,width:170,height:b)),with:.linearGradient(Gradient(colors:[.clear,cream.opacity(0.19),.clear]),startPoint:.init(x:x-85,y:y),endPoint:.init(x:x+85,y:y)))
        }
    }
    func bloom(_ canvas:inout GraphicsContext,_ i:Int,_ p:Double,_ alpha:Double,_ age:Double) {
        guard c.tiles.indices.contains(i) else { return }
        var g = canvas
        orient(&g)
        g.opacity = alpha
        let r = rect(c.tiles[i])
        let down = c.pressedIndex == i
        for lower in [false,true] {
            var a = g
            rail(&a,lower)
            a.translateBy(x:lower ? length-r.maxX : r.minX,y:1)
            for end in [false,true] {
                var f = a
                if end { f.translateBy(x:r.width,y:0); f.scaleBy(x:-1,y:1) }
                let corner = (lower ? 2 : 0) + (end ? 1 : 0)
                let span = brushLength(r.width,corner)
                let bend:CGFloat = [0.37,0.46,0.42,0.33][corner]
                let depth = max(5,b-1.6)
                let phase = min(1,p*[1.03,1.08,1.06,1.0][corner])
                guard phase > 0 else { continue }
                // Darken only the patch of vine reached by the brush.
                let reachX = min(1,phase/0.66)*span
                let shade = Path(CGRect(x:-4,y:-1,width:reachX+10,height:depth+1))
                let dark = Color.black.opacity(0.97)
                let wash = Gradient(stops:[.init(color:.clear,location:0),
                    .init(color:dark,location:0.14),.init(color:dark,location:0.84),
                    .init(color:.clear,location:1)])
                f.fill(shade,with:.linearGradient(wash,startPoint:.init(x:-4,y:0),endPoint:.init(x:reachX+6,y:0)))
                func point(_ t:CGFloat)->CGPoint { brushPoint(t,span,depth,bend) }
                var ribbon = Path()
                var back:[CGPoint] = []
                for n in 0...56 {
                    let t = phase*CGFloat(n)/56
                    let a = point(max(0,t-0.002))
                    let z = point(min(1,t+0.002))
                    let center = point(t)
                    let dx = z.x-a.x, dy = z.y-a.y
                    let scale = brushThickness(t,down)/max(0.001,2*hypot(dx,dy))
                    let left = CGPoint(x:center.x-dy*scale,y:center.y+dx*scale)
                    if n == 0 { ribbon.move(to:left) } else { ribbon.addLine(to:left) }
                    back.append(CGPoint(x:center.x+dy*scale,y:center.y-dx*scale))
                }
                ribbon.addLines(Array(back.reversed()))
                ribbon.closeSubpath()
                let shine = span*(age-0.16)
                let gold = Color(red:1,green:0.8,blue:0.19)
                let light = GraphicsContext.Shading.linearGradient(Gradient(colors:[gold,cream,gold]),
                    startPoint:.init(x:shine-3,y:0),endPoint:.init(x:shine+3,y:0))
                f.stroke(ribbon,with:.color(.black),style:StrokeStyle(lineWidth:4,lineJoin:.round))
                if down { f.stroke(ribbon,with:.color(scarlet),lineWidth:2) }
                f.fill(ribbon,with:light)

                // Lance-shaped side shoots share the root and open at staggered times.
                func shoot(_ x:CGFloat,_ y:CGFloat,_ dx:CGFloat,_ dy:CGFloat,
                           _ belly:CGFloat,_ delay:CGFloat,_ red:Bool) {
                    let growth = min(1,max(0,(phase-delay)/0.52))
                    guard growth > 0 else { return }
                    var blade = Path()
                    blade.move(to:.zero)
                    blade.addCurve(to:.init(x:dx,y:dy),control1:.init(x:dx*0.48,y:belly),
                                   control2:.init(x:dx*0.42,y:dy+belly))
                    blade.addCurve(to:.zero,control1:.init(x:dx*0.63,y:dy),
                                   control2:.init(x:dx*0.64,y:0))
                    var tip = f
                    tip.translateBy(x:x,y:y)
                    tip.scaleBy(x:growth,y:growth)
                    tip.stroke(blade,with:.color(.black),style:StrokeStyle(lineWidth:1.4,lineJoin:.round))
                    tip.fill(blade,with:red ? .color(scarlet) : .color(gilt))
                }
                shoot(1,depth,span*0.46,-depth*0.24,-4.8,0.09,true)
                shoot(span*0.43,depth*0.32,span*0.35,-depth*0.22,-2.4,0.26,false)
                if side {
                    shoot(0,depth+6, min(13,span*0.46),-6,-5.8,0.03,true)
                } else {
                    shoot(0,depth*0.85,span*0.19,-depth*0.86,-3,0.04,false)
                }
            }
        }
    }
}
