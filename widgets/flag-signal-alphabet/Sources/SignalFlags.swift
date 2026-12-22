import DockMagicKit
import SwiftUI

let ink = Color(red:0.047,green:0.15,blue:0.25)
let linen = Color(red:0.98,green:0.95,blue:0.875)
let rust = Color(red:0.73,green:0.19,blue:0.11)
let names = "Alfa Bravo Charlie Delta Echo Foxtrot Golf Hotel India Juliett Kilo Lima Mike November Oscar Papa Quebec Romeo Sierra Tango Uniform Victor Whiskey X-ray Yankee Zulu".components(separatedBy:" ")
func letter(_ i:Int)->String { String(names[i].prefix(1)) }
func letters(_ s:String)->[Int] {
    s.utf8.compactMap { b in
        let upper = b & 223
        return (65...90).contains(upper) ? Int(upper)-65 : nil
    }
}
func daily(_ date:Date, zone:TimeZone = .autoupdatingCurrent)->Int {
    var cal = Calendar(identifier:.gregorian)
    cal.timeZone = zone
    let start = cal.date(from:DateComponents(year:2026,month:1,day:1))!
    let days = cal.dateComponents([.day],from:start,to:cal.startOfDay(for:date)).day!
    return (days % 26 + 26) % 26
}

struct SignalFlags: DockWidget {
    let id = "signal-flags"
    let name = "Signal Flags"
    let symbol = "flag.fill"
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let s = CGSize(width:468,height:438)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewExamples:[String] { ["Spell","Blank","Long","Quiz","Answer"] }
    func tile(_ c:TileContext)->some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            let i = c.isPreview ? (c.previewExample == nil ? 22 : 25) : daily(time.date)
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let side = w > h
                let font = side ? min(w*0.30,h*0.51) : h*0.38
                let d = side ? min(w*0.49,h*0.775) : min(w*0.86,h*0.51)
                Flag(i:i,animate:!c.isPreview,mast:true)
                    .frame(width:d,height:d)
                    .position(x:side ? w*0.29 : w*0.5,y:side ? h/2 : h*0.32)
                Text(letter(i)).font(.system(size:max(c.tier == .compact ? 13 : 11,font),weight:.black,design:.serif))
                    .frame(width:side ? w*0.45 : w*0.93).minimumScaleFactor(0.89)
                    .foregroundStyle(linen).shadow(color:.black.opacity(0.8),radius:1)
                    .position(x:side ? w*0.76 : w/2,y:side ? h/2 : h*0.775)
            }.tileValue(letter(i)+" "+names[i])
        }
    }
    func popup(_ c:PopupContext)->some View { Book(c:c) }
}

// Coordinates on the fabric run from 0 to 1. Sample each edge so the
// insignia and both rows of thread follow exactly the same folds.
struct Flag:View {
    let i:Int
    var animate = false
    var mast = false
    var hanging = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var phase = 1.0
    var body:some View {
        Cloth(i:i,mast:mast,hanging:hanging,t:phase)
            .task(id:i) {
                guard animate && !reduced else { phase = 1; return }
                phase = 0
                try? await Task.sleep(for:.milliseconds(25))
                guard !Task.isCancelled else {return}
                withAnimation(.linear(duration:1.25)){ phase = 1 }
            }
    }
}

struct Cloth:View, Animatable {
    let i:Int
    let mast,hanging:Bool
    var t:Double
    var animatableData:Double { get {t} set {t = newValue} }
    var body:some View {
        Canvas { ctx,size in
            let d = min(size.width,size.height)
            let s = mast ? d*0.81 : (hanging ? d*0.86 : d)
            let x0 = (size.width-s)/2 + (mast ? d*0.047 : 0)
            let y0 = (size.height-s)/2 - (mast ? d*0.014 : 0)
            let brass = Color(red:0.79,green:0.52,blue:0.18)
            if mast {
                let width = max(1.5,d*0.038)
                let x = x0-width*0.8
                let pole = CGRect(x:x-width/2,y:d*0.052,width:width,height:d*0.945)
                ctx.fill(Path(roundedRect:pole,cornerRadius:width/2),with:.linearGradient(Gradient(colors:[brass,linen,brass]),startPoint:CGPoint(x:pole.minX,y:0),endPoint:CGPoint(x:pole.maxX,y:0)))
                let r = max(1.3,d*0.042)
                ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:d*0.05-r,width:2*r,height:2*r)),with:.color(brass))
            }
            let spread = 1-0.91*pow(max(0,1-t*2.35),3)
            let moving = t < 1
            func point(_ x:Double,_ y:Double)->CGPoint {
                let wave = moving ? 0.072*x*pow(1-t,1.35)*sin(8*x-14*t) : 0
                return CGPoint(x:x0+s*x*spread,y:y0+s*(y+wave))
            }
            typealias P = (Double,Double)
            func shape(_ pts:[P])->Path {
                var path = Path()
                var a = pts.last!
                path.move(to:point(a.0,a.1))
                for b in pts {
                    let count = moving ? 1+Int(abs(b.0-a.0)*26) : 1
                    for k in 1...count {
                        let f = Double(k)/Double(count)
                        path.addLine(to:point(a.0+(b.0-a.0)*f,a.1+(b.1-a.1)*f))
                    }
                    a = b
                }
                path.closeSubpath()
                return path
            }
            func edge(_ m:Double)->Path {
                var p:[P] = [(m,m),(1-m,m)]
                if i<2 { p[1]=(1-1.6*m,m); p.append((0.73-1.15*m,0.5)) }
                p += [(i<2 ? 1-1.6*m : 1-m,1-m),(m,1-m)]
                return shape(p)
            }
            let outline = edge(0)
            ctx.clip(to:outline)
            let red = Color(red:0.91,green:0.085,blue:0.135)
            let blue = Color(red:0.01,green:0.235,blue:0.66)
            let gold = Color(red:1,green:0.81,blue:0.025)
            let white = Color(red:1,green:0.99,blue:0.95)
            func fill(_ color:Color,_ p:[P]) { ctx.fill(shape(p),with:.color(color)) }
            func box(_ color:Color,_ x:Double=0,_ y:Double=0,_ w:Double=1,_ h:Double=1) {
                fill(color,[(x,y),(x+w,y),(x+w,y+h),(x,y+h)])
            }
            func bands(_ colors:[Color], vertical:Bool=false) {
                let n = 1/Double(colors.count)
                for (idx,c) in colors.enumerated() {
                    let a = Double(idx)*n
                    if vertical { box(c,a,0,1-a,1) } else { box(c,0,a,1,1-a) }
                }
            }
            switch i {
            case 0: bands([white,blue],vertical:true)
            case 1: box(red)
            case 2: bands([blue,white,red,white,blue])
            case 3: box(gold); box(blue,0,0.25,1,0.5)
            case 4: bands([blue,red])
            case 5: box(white); fill(red,[(0,0.5),(0.5,0),(1,0.5),(0.5,1)])
            case 6: bands([gold,blue,gold,blue,gold,blue],vertical:true)
            case 7: bands([white,red],vertical:true)
            case 8:
                box(gold)
                fill(.black,(0..<64).map { k in
                    let a = Double(k)*Double.pi/32
                    return (0.5+0.3*cos(a),0.5+0.3*sin(a))
                })
            case 9: bands([blue,white,blue])
            case 10: bands([gold,blue],vertical:true)
            case 11,13,20:
                let n = i==13 ? 4 : 2
                box(i==11 ? .black : white)
                for y in 0..<n { for x in 0..<n where (x+y)%2==0 {
                    let u = 1/Double(n)
                    box(i==11 ? gold : i==13 ? blue : red,Double(x)*u,Double(y)*u,u,u)
                }}
            case 12,21:
                box(i==12 ? blue : white)
                let c = i==12 ? white : red
                fill(c,[(0,0),(0.16,0),(1,0.84),(1,1),(0.84,1),(0,0.16)])
                fill(c,[(0,1),(0,0.84),(0.84,0),(1,0),(1,0.16),(0.16,1)])
            case 14: box(gold); fill(red,[(0,0),(1,0),(1,1)])
            case 15,18: box(i==15 ? blue : white); box(i==15 ? white : blue,0.25,0.25,0.5,0.5)
            case 16: box(gold)
            case 17,23:
                box(i==17 ? red : white)
                let c = i==17 ? gold : blue
                box(c,0.4,0,0.2,1); box(c,0,0.4,1,0.2)
            case 19: bands([red,white,blue],vertical:true)
            case 22: box(blue); box(white,0.17,0.17,0.66,0.66); box(red,0.33,0.33,0.34,0.34)
            case 24:
                box(gold)
                for k in 0..<5 {
                    let a = Double(k)*0.4+0.2
                    fill(red,[(0,a),(a,0),(a+0.2,0),(0,a+0.2)])
                }
            default:
                box(gold); fill(.black,[(0,0),(0.5,0.5),(0,1)])
                fill(blue,[(1,0),(1,1),(0.5,0.5)])
                fill(red,[(0,1),(0.5,0.5),(1,1)])
            }
            if s>36 {
                if !moving { for k in 1..<Int(s/2) {
                    let a = Double(k)*2/s
                    box(.black.opacity(0.055),0,a,1,0.6/s)
                    box(.white.opacity(0.105),a,0,0.7/s,1)
                }
                }
                let seam = edge(0.036)
                ctx.stroke(seam,with:.color(.black.opacity(0.27)),lineWidth:1.35)
                ctx.stroke(seam,with:.color(.white.opacity(0.87)),style:StrokeStyle(lineWidth:0.9,dash:[2.5,1.8]))
            }
            ctx.fill(outline,with:.linearGradient(Gradient(colors:[.black.opacity(0.14),.white.opacity(0.09),.black.opacity(0.06),.clear]),startPoint:point(0,0),endPoint:point(1,0.15)))
            ctx.stroke(outline,with:.color(ink.opacity(0.37)),lineWidth:1)
        }
    }
}
