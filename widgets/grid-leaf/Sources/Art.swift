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

func blade(_ context:GraphicsContext,_ origin:CGPoint,_ angle:Double,_ length:Double,_ color:Color,_ fraction:Double = 1,_ broad:Bool = false) {
    var g = context
    g.translateBy(x:origin.x,y:origin.y)
    g.rotate(by:.radians(angle))
    g.scaleBy(x:length,y:length*(broad ? 1.42 : 1))
    func pt(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
    var leaf = Path()
    leaf.move(to:.zero)
    leaf.addCurve(to:pt(1,0),control1:pt(0.18,-0.46),control2:pt(0.72,-0.21))
    leaf.addCurve(to:.zero,control1:pt(0.75,0.25),control2:pt(0.28,0.38))
    g.fill(leaf,with:.color(paper))
    var fill = g
    fill.clip(to:leaf)
    fill.fill(Path(CGRect(x:0,y:-0.5,width:fraction,height:1)),with:.color(color))
    g.stroke(leaf,with:.color(ink),lineWidth:broad ? 0.039 : 0.027)
    var veins = Path()
    veins.move(to:pt(-0.13,0.016))
    veins.addQuadCurve(to:pt(0.91,0),control:pt(0.4,-0.065))
    for i in 1...(broad ? 3 : 2) {
        let x = Double(i)*0.19
        for sign in [-1.0,1.0] {
            veins.move(to:pt(x,-0.02))
            veins.addQuadCurve(to:pt(x+0.14,sign*(0.21-x*0.11)),control:pt(x+0.1,sign*0.06))
        }
    }
    g.stroke(veins,with:.color(ink.opacity(0.86)),lineWidth:broad ? 0.028 : 0.021)
}
struct Sprig:View {
    let band:String
    var body:some View {
        Canvas { g,s in
            let d = min(s.width,s.height)
            let levels = ["Very Low","Low","Moderate","High","Very High"]
            let i = levels.firstIndex(of:band)
            let colors = [Color.mint,moss,Color.orange,clay,Color.red]
            blade(g,CGPoint(x:s.width/2-d*0.29,y:s.height/2+d*0.3),-0.77,d*0.96,i.map{ colors[$0] } ?? fern,i.map { 1-Double($0)*0.20 } ?? 0,true)
        }
    }
}

struct Plant:View {
    let c:PopupContext
    let mix:[Fuel]
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var opened = Date()
    var body:some View {
        let sources = mix.sorted { $0.perc > $1.perc }
        ZStack {
            DMAnimation(c,fps:12) { seconds in
                Canvas { g,s in
                    let mid = s.width/2, h = s.height
                    let gap = h/Double(max(5,(sources.count+1)/2))
                    let elapsed = c.isPreview || reduced ? 5 : Date().timeIntervalSince(opened)
                    var stem = Path()
                    stem.move(to:CGPoint(x:mid,y:h-2))
                    stem.addCurve(to:CGPoint(x:mid,y:16),control1:CGPoint(x:mid,y:h*0.7),control2:CGPoint(x:mid,y:h*0.45))
                    g.stroke(stem,with:.color(ink),lineWidth:2)
                    blade(g,CGPoint(x:mid,y:17),-1.42+sin(seconds*1.7)*0.09,15,moss)
                    for (i,f) in sources.enumerated() {
                        let sign:Double = i%2 == 0 ? -1 : 1
                        let y = h-gap*(Double(i/2)+0.5)
                        let t = min(1,max(0,elapsed*0.85-Double(i)*0.045))
                        let growth = 1-pow(1-t,3)
                        let reach = min(mid-150, (mid-150)*f.perc/max(1,sources.first?.perc ?? 1))
                        let width = (11+reach)*growth
                        let tip = CGPoint(x:mid+sign*width,y:y)
                        var branch = Path()
                        branch.move(to:CGPoint(x:mid,y:y+gap*0.42))
                        branch.addQuadCurve(to:tip,control:CGPoint(x:mid+sign*width*0.34,y:y-2))
                        g.stroke(branch,with:.color(ink),lineWidth:1.45)
                        if f.perc > 0 && growth > 0.02 {
                            let sway = 0.10*sin(seconds*1.9+Double(i)*1.6)+0.045*sin(seconds*3.1+Double(i))
                            let angle = sign > 0 ? -0.32 : Double.pi+0.32
                            let size = (12+min(23,reach*0.42))*growth
                            blade(g,tip,angle+sway,size,i%3 == 0 ? moss : Color(red:0.32,green:0.59,blue:0.38))
                            if f.perc > 6 {
                                blade(g,CGPoint(x:tip.x-sign*size*0.35,y:y+1),angle+sign*0.98+sway,size*0.65,moss)
                            }
                        }
                    }
                }
            }
            ForEach(sources.indices,id:\.self) { i in
                let f = sources[i]
                GeometryReader { geo in
                    let rows = Double(max(5,(sources.count+1)/2))
                    HStack(spacing:3) {
                        Text(f.fuel.capitalized)
                        Spacer(minLength:0)
                        Text(String(format:"%g%%",f.perc)).monospacedDigit().bold()
                    }.font(.system(size:12)).frame(width:98)
                    .position(x:i%2 == 0 ? 49 : geo.size.width-49,y:geo.size.height*(1-(Double(i/2)+0.5)/rows))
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
