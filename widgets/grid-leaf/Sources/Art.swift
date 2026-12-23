import SwiftUI
import DockMagicKit

let ink = Color(red:0.09,green:0.22,blue:0.17)
let fern = Color(red:0.13,green:0.40,blue:0.27)
let moss = Color(red:0.48,green:0.61,blue:0.24)
let paper = Color(red:0.965,green:0.945,blue:0.876)
let clay = Color(red:0.72,green:0.28,blue:0.15)

struct Paper:View {
    var body:some View {
        Canvas { ctx,s in
            ctx.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            var seed:UInt32 = 123
            func random() -> Double {
                seed = seed &* 1664525 &+ 1013904223
                return Double(seed)/4294967296
            }
            for i in 0..<Int(s.width*s.height/37) {
                let x = random()*s.width, y = random()*s.height
                var p = Path()
                p.move(to:CGPoint(x:x,y:y))
                p.addLine(to:CGPoint(x:x+random()*2,y:y+random()*2-1))
                ctx.stroke(p,with:.color(i%2 == 0 ? ink.opacity(0.12) : .white.opacity(0.8)),lineWidth:random()+0.25)
            }
        }.drawingGroup()
    }
}

let bands = ["Very Low","Low","Moderate","High","Very High"]
func fillLevel(_ band:String) -> Double {
    guard let index = bands.firstIndex(of:band) else { return 0 }
    return [1,0.69,0.5,0.32,0.17][index]
}

struct Sprig:View {
    let band:String
    var body:some View {
        Canvas { g,s in
            let d = min(s.width,s.height)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:d,y:d)
            var leaf = Path()
            leaf.move(to:CGPoint(x:-0.29,y:0.3))
            leaf.addCurve(to:CGPoint(x:0.39,y:-0.4),control1:CGPoint(x:-0.52,y:-0.24),control2:CGPoint(x:0.04,y:-0.4))
            leaf.addCurve(to:CGPoint(x:-0.29,y:0.3),control1:CGPoint(x:0.39,y:0.12),control2:CGPoint(x:0.15,y:0.49))
            g.fill(leaf,with:.color(paper))
            if let i = bands.firstIndex(of:band) {
                let colors = [Color.mint,moss,Color.orange,clay,Color.red]
                var fill = g
                fill.clip(to:leaf)
                let y = 0.35-0.76*fillLevel(band)
                fill.fill(Path(CGRect(x:-0.5,y:y,width:1,height:1)),with:.color(colors[i]))
                if i > 0 {
                    fill.fill(Path(CGRect(x:-0.5,y:y,width:1,height:0.029)),with:.color(ink.opacity(0.7)))
                }
            }
            g.stroke(leaf,with:.color(ink),lineWidth:0.043)
            var veins = Path()
            veins.move(to:CGPoint(x:-0.38,y:0.4))
            veins.addQuadCurve(to:CGPoint(x:0.32,y:-0.33),control:CGPoint(x:-0.1,y:0))
            for x in [-0.2,-0.04,0.11] {
                veins.move(to:CGPoint(x:x,y:-x-0.038))
                veins.addQuadCurve(to:CGPoint(x:x-0.05,y:-x-0.22),control:CGPoint(x:x,y:-x-0.13))
                veins.move(to:CGPoint(x:x,y:-x-0.038))
                veins.addQuadCurve(to:CGPoint(x:x+0.19,y:-x+0.02),control:CGPoint(x:x+0.1,y:-x-0.03))
            }
            g.stroke(veins,with:.color(ink),lineWidth:0.029)
        }
    }
}

// Draw in local coordinates with the midrib along the x axis.
func specimen(_ context:GraphicsContext, at base:CGPoint, sign:Double, angle:Double,
              length:Double, fuel:String) {
    let variety = ["wind","gas","nuclear","solar","imports","biomass","hydro","other","coal"].firstIndex(of:fuel) ?? 0
    let teeth = 10-variety%5
    let breadth = [0.21,0.26,0.19,0.29,0.22,0.27,0.18,0.24,0.2][variety]
    var g = context
    g.translateBy(x:base.x,y:base.y)
    g.scaleBy(x:sign,y:1)
    g.rotate(by:.radians(angle))
    func point(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:length*x,y:length*y) }
    func edge(_ x:Double) -> Double { breadth*pow(max(0,sin(.pi*x)),0.78)*(1.2-0.45*x) }
    var leaf = Path()
    leaf.move(to:.zero)
    for n in 1...teeth {
        let x = Double(n)/Double(teeth), notch = x-0.32/Double(teeth)
        leaf.addLine(to:point(notch,-edge(notch)*0.85))
        leaf.addLine(to:point(x,-edge(x)))
    }
    for n in (1...teeth).reversed() {
        let x = Double(n)/Double(teeth), notch = x-0.32/Double(teeth)
        leaf.addLine(to:point(x,edge(x)))
        leaf.addLine(to:point(notch,edge(notch)*0.85))
    }
    leaf.closeSubpath()
    g.fill(leaf,with:.color(variety%2 == 0 ? moss : Color(red:0.39,green:0.64,blue:0.45)))
    g.stroke(leaf,with:.color(ink),style:StrokeStyle(lineWidth:0.9,lineJoin:.round))
    g.clip(to:leaf)
    var hatch = Path()
    for n in 1..<teeth {
        let x = Double(n)/Double(teeth)
        for side in [-1.0,1.0] {
            hatch.move(to:point(x-0.14,0))
            hatch.addQuadCurve(to:point(x,side*edge(x)),control:point(x-0.04,side*edge(x)*0.5))
        }
        hatch.move(to:point(x-0.10,0))
        hatch.addLine(to:point(x+0.04,edge(x)))
    }
    g.stroke(hatch,with:.color(ink.opacity(0.8)),lineWidth:0.52)
    g.fill(Path(CGRect(x:0,y:-0.52,width:length,height:1.04)),with:.color(ink))
}

struct Branch {
    let reach:Double
    let leaf:Double
    init(share:Double,largest:Double) {
        let ratio = min(1,max(0,share/max(1,largest)))
        reach = 7+76*ratio
        leaf = share > 0 ? 8+48*ratio : 0
    }
}

struct Plant:View {
    let c:PopupContext
    let mix:[Fuel]
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var opened = Date()
    var body:some View {
        let sources = mix.sorted { $0.perc > $1.perc }
        let rows = Double(max(5,(sources.count+1)/2))
        ZStack {
            DMAnimation(c,fps:12) { seconds in
                Canvas { g,s in
                    let mid = s.width/2, ground = s.height-9
                    let gap = ground/rows
                    let still = c.isPreview || reduced
                    let elapsed = still ? 5 : Date().timeIntervalSince(opened)
                    var stem = Path()
                    stem.move(to:CGPoint(x:mid,y:ground))
                    stem.addLine(to:CGPoint(x:mid,y:gap*0.5))
                    g.stroke(stem,with:.color(ink),lineWidth:2.2)
                    var soil = Path()
                    soil.move(to:CGPoint(x:mid-48,y:ground+1))
                    soil.addQuadCurve(to:CGPoint(x:mid+48,y:ground+1),control:CGPoint(x:mid,y:ground-3))
                    for n in -9...9 {
                        let x = mid+Double(n)*4
                        soil.move(to:CGPoint(x:x,y:ground+2))
                        soil.addLine(to:CGPoint(x:x-3,y:ground+Double(6-abs(n)%3)))
                    }
                    g.stroke(soil,with:.color(ink),lineWidth:0.85)
                    for (i,f) in sources.enumerated() {
                        let sign:Double = i%2 == 0 ? -1 : 1
                        let y = ground-gap*(Double(i/2)+0.5)
                        let t = min(1,max(0,elapsed*0.85-Double(i)*0.045))
                        let growth = 1-pow(1-t,3)
                        let b = Branch(share:f.perc,largest:sources.first?.perc ?? 1)
                        let width = b.reach*growth, size = b.leaf*growth
                        let tip = CGPoint(x:mid+sign*width,y:y+size*0.13)
                        var branch = Path()
                        branch.move(to:CGPoint(x:mid,y:y+gap*0.39))
                        branch.addQuadCurve(to:tip,control:CGPoint(x:mid+sign*width*0.36,y:tip.y))
                        g.stroke(branch,with:.color(ink),lineWidth:1.45)
                        let sway = still ? 0 : 0.067*sin(seconds*1.9+Double(i)*1.6)+0.03*sin(seconds*3.1+Double(i))
                        if size > 0.5 {
                            specimen(g,at:tip,sign:sign,angle:-0.13+sway,length:size,fuel:f.fuel)
                        } else if b.leaf == 0 {
                            let bud = Path(ellipseIn:CGRect(x:tip.x-2.5,y:y-2.5,width:5,height:5))
                            g.fill(bud,with:.color(paper))
                            g.stroke(bud,with:.color(ink),lineWidth:1.2)
                        }
                        let anchor = mid+sign*(mid-94)
                        var leader = Path()
                        leader.move(to:CGPoint(x:anchor,y:y))
                        leader.addLine(to:CGPoint(x:mid+sign*(width+size+4),y:y))
                        g.stroke(leader,with:.color(fern.opacity(0.78)),style:StrokeStyle(lineWidth:0.8,dash:[2,2]))
                        g.fill(Path(ellipseIn:CGRect(x:anchor-1.5,y:y-1.5,width:3,height:3)),with:.color(fern))
                    }
                }
            }
            ForEach(sources.indices,id:\.self) { i in
                let f = sources[i]
                GeometryReader { geo in
                    HStack(spacing:2) {
                        Text(f.fuel.capitalized)
                        Spacer(minLength:0)
                        Text(String(format:"%g%%",f.perc)).monospacedDigit().bold()
                    }.font(.system(size:12)).lineLimit(1).minimumScaleFactor(0.85).frame(width:88)
                    .position(x:i%2 == 0 ? 44 : geo.size.width-44,y:(geo.size.height-9)*(1-(Double(i/2)+0.5)/rows))
                }
            }
        }.onAppear { opened = Date() }
    }
}

struct Curve:View {
    let slots:[Slot]
    let now:Date
    let window:Window
    var body:some View {
        let peak = max(1,slots.map(\.value).max() ?? 1)
        VStack(spacing:5) {
            HStack(spacing:8) {
                VStack(alignment:.trailing) { Text("\(peak)"); Spacer(); Text("0") }.monospacedDigit()
                Canvas { g,s in
                    func x(_ d:Date)->Double { d.timeIntervalSince(now)*s.width/86400 }
                    let rect = CGRect(x:x(window.start),y:0,width:s.width/8,height:s.height)
                    g.fill(Path(rect),with:.color(moss.opacity(0.3)))
                    var p = Path()
                    for (i,item) in slots.enumerated() {
                        let y = 2+(s.height-4)*(1-Double(item.value)/Double(peak))
                        if i == 0 { p.move(to:CGPoint(x:0,y:y)) }
                        p.addLine(to:CGPoint(x:min(s.width,max(0,x(item.start+900))),y:y))
                        if i == slots.count-1 { p.addLine(to:CGPoint(x:s.width,y:y)) }
                    }
                    g.stroke(p,with:.color(fern),style:StrokeStyle(lineWidth:2.2,lineJoin:.round))
                    p.addLine(to:CGPoint(x:s.width,y:s.height))
                    p.addLine(to:CGPoint(x:0,y:s.height))
                    g.fill(p,with:.linearGradient(Gradient(colors:[fern.opacity(0.27),fern.opacity(0.03)]),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
                }
            }
            HStack {
                ForEach(0...4,id:\.self) { i in
                    if i > 0 { Spacer() }
                    Text(i == 0 ? "Now" : stamp(now+Double(i)*21600))
                }
            }.padding(.leading,18)
        }.font(.system(size:11,weight:.medium))
    }
}
