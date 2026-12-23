import SwiftUI

let ink = Color(red:0.055, green:0.19, blue:0.33)
let blue = Color(red:0.14, green:0.39, blue:0.62)
let orange = Color(red:0.82, green:0.27, blue:0.06)
let paper = Color(red:1, green:0.976, blue:0.91)

struct GraphPaper: View {
    var pitch: CGFloat
    var body: some View {
        Canvas { g,s in
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            for i in 0...Int(max(s.width,s.height)/pitch) {
                let n = CGFloat(i)*pitch
                var p = Path()
                p.move(to: .init(x:n,y:0)); p.addLine(to:.init(x:n,y:s.height))
                p.move(to: .init(x:0,y:n)); p.addLine(to:.init(x:s.width,y:n))
                g.stroke(p,with:.color(blue.opacity(i%5 == 0 ? 0.21 : 0.11)),lineWidth:0.65)
            }
        }
    }
}

struct Elevation: View, Animatable {
    typealias Pair = AnimatablePair<Double,Double>
    typealias Four = AnimatablePair<Pair,Pair>
    var animatableData: AnimatablePair<Four,Four>
    let detailed: Bool
    let sideFull: Bool
    let draft: Bool
    let fit: Fit
    init(_ f: Fit, detailed: Bool, sideFull: Bool) {
        self.sideFull = sideFull
        fit = f
        self.detailed = detailed
        draft = f.target(.desk) == nil
        func value(_ m: Measure, _ fallback: Double) -> Double { f.target(m).map(Double.init) ?? fallback }
        let seat = value(.chair,44)
        let desk = value(.desk,seat+25)
        let eye = value(.screen,seat+78)
        let reach = value(.distance,76)
        animatableData = .init(.init(Pair(seat,desk),Pair(eye,reach)),
                               .init(Pair(f.length(.chair) ?? seat,f.length(.desk) ?? desk),
                                     Pair(f.length(.screen) ?? eye,f.length(.distance) ?? reach)))
    }
    var body: some View {
        Canvas { g,s in
            let a = animatableData.first, b = animatableData.second
            let seat = a.first.first, desk = a.first.second, eye = a.second.first
            let monitor = 47 + a.second.second
            let end = max(109,monitor+16)
            let w = detailed ? max(end,43+b.second.second+4) : end+(sideFull ? 5 : 16)
            let base = -6.0
            let top = max(sideFull ? 0 : 141,eye+15,seat+43,desk+12)
            let h = (detailed ? max(top,b.first.first+5,b.first.second+5,b.second.first+5) : top) - base
            // Keep the drafting gutters in points so labels stay legible at any scale.
            let left = detailed ? 32.0 : 0
            let right = detailed ? 110.0 : 0
            let above = detailed ? 27.0 : 0
            let k = min((Double(s.width)-left-right)/w,(Double(s.height)-above)/h)
            guard k > 0 else { return }
            let tiny = k < 0.215
            let origin = left + (Double(s.width)-left-right-w*k)/2
            func point(_ x:Double,_ y:Double) -> CGPoint {
                CGPoint(x:origin+x*k,y:Double(s.height)-(y-base)*k)
            }
            func rod(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ thickness:Double,_ color:Color, dash:Bool = false) {
                var p = Path()
                p.move(to:point(x,y)); p.addLine(to:point(u,v))
                let style = StrokeStyle(lineWidth:max(0.85,k*thickness),lineCap:.round,lineJoin:.round,dash:dash ? [3,4] : [])
                g.stroke(p,with:.color(color),style:style)
            }
            func disc(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
                let c = point(x,y)
                g.fill(Path(ellipseIn:CGRect(x:c.x-r*k,y:c.y-r*k,width:2*r*k,height:2*r*k)),with:.color(color))
            }
            func beam(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ t:Double,_ color:Color) {
                rod(x,y,u,v,t+1.8,ink)
                if !tiny {
                    rod(x,y,u,v,t,color)
                    rod(x-0.6,y+0.7,u-0.6,v+0.7,t*0.28,.white.opacity(0.26))
                }
            }
            let seatX = -6/k, deskX = w+27/k, screenX = w+78/k
            let reachY = eye+15+13/k
            func tick(_ x:Double,_ y:Double) {
                let r = 3.6/k
                rod(x-r,y-r,x+r,y+r,1.7/k,ink)
            }
            func label(_ m:Measure,_ x:Double,_ y:Double) {
                guard let value = fit.target(m) else { return }
                let string = (fit.estimated(m) ? "≈" : "") + String(value) + " cm"
                let text = g.resolve(Text(string).font(.system(size:12,weight:.bold,design:.rounded)).foregroundColor(ink))
                let size = text.measure(in:CGSize(width:100,height:22))
                let center = point(x,y)
                let box = CGRect(x:center.x-size.width/2-2,y:center.y-8,width:size.width+4,height:16)
                g.fill(Path(roundedRect:box,cornerRadius:3),with:.color(paper))
                g.draw(text,at:center)
            }
            if !tiny || sideFull {
                if sideFull {
                    // Extend the floor across the slot without stretching the figure.
                    rod((5-origin)/k,0,(Double(s.width)-5-origin)/k,0,1.3,ink.opacity(0.65))
                } else {
                    rod(4,0,detailed ? screenX+4/k : w-4,0,1.3,ink.opacity(0.65))
                }
                rod(47,eye,monitor,eye,1,blue)
                if detailed {
                    for (m,x,y,start) in [(Measure.chair,seatX,seat,18.0),(.desk,deskX,desk,end),(.screen,screenX,eye,monitor)] where fit.target(m) != nil {
                        rod(start,y,x,y,1/k,blue)
                        rod(x,0,x,y,1.5/k,blue)
                        rod(x-4/k,0,x+4/k,0,1/k,blue)
                        tick(x,0); tick(x,y)
                    }
                    if fit.target(.distance) != nil {
                        for x in [43.0,monitor-4] {
                            rod(x,eye+5,x,reachY+4/k,1/k,blue)
                            tick(x,reachY)
                        }
                        rod(43,reachY,monitor-4,reachY,1.5/k,blue)
                    }
                } else if !sideFull {
                    rod(end+9,0,end+9,desk,1.5,blue)
                    for y in [0,desk] { rod(end+6,y-3,end+12,y+3,1.5,blue) }
                }
            }
            // Chair, castors and desk frame
            beam(37,5,37,seat-4,5,blue)
            beam(21,4,54,4,3,blue)
            for x in [22.0,53.0] { disc(x,2,2.6,ink) }
            beam(19,seat-3,14,seat+37,6,blue)
            beam(20,seat-3,64,seat-3,5,blue)
            beam(end-6,3,end-6,desk-4,5,blue)
            rod(end-16,2,end,2,4,ink)
            let bottom = max(desk+3,eye-33)
            rod(monitor+4,desk+3,monitor+4,bottom+5,4,ink)
            rod(monitor-7,desk+2,monitor+10,desk+2,3,ink)
            beam(monitor,eye-2,monitor,bottom,6,blue)
            if !tiny { rod(monitor-2,eye-3,monitor-2,bottom,1.6,.cyan) }
            rod(66,desk-3,end,desk-3,6,ink)
            rod(65,desk-1,end,desk-1,tiny ? 9 : 4,blue)
            // Seated profile
            let shoulder = min(eye-10,max(desk+6,eye-21))
            beam(34,seat+7,75,seat+6,11,blue)
            beam(75,seat+6,77,5,8,blue)
            rod(76,3,91,3,6,ink)
            rod(33,shoulder,36,eye-7,8,ink)
            beam(34,seat+10,31,shoulder,16,blue)
            disc(37,eye-1,tiny ? 13 : 10.5,ink)
            if !tiny {
                disc(39,eye-3,7.6,Color(red:1,green:0.72,blue:0.46))
                rod(46,eye,48,eye-3,2,orange)
                rod(30,eye+2,40,eye+6,7,ink)
                disc(43,eye,1.1,ink)
            }
            beam(32,shoulder,37,desk+4,8,blue)
            beam(37,desk+4,67,desk+4,7,blue)
            if !tiny {
                rod(67,desk+4,75,desk+3,4,ink)
                disc(37,desk+4,2,paper)
                disc(75,seat+6,2.2,paper)
            }
            if detailed || k >= 0.3 {
                let width = (detailed ? 2.0 : 1.2)/k
                let chairStart = detailed ? seatX-4/k : 4
                let deskEnd = detailed ? deskX+5/k : w-3
                let screenEnd = detailed ? screenX+5/k : w-3
                for (m,x,u,y) in [(Measure.chair,chairStart,62.0,b.first.first),(.desk,67.0,deskEnd,b.first.second),(.screen,monitor-14,screenEnd,b.second.first)] where fit.length(m) != nil && y >= base && y < h+base {
                    rod(x,y,u,y,width,orange,dash:true)
                }
                let currentX = 43+b.second.second
                if fit.length(.distance) != nil && currentX < w {
                    rod(currentX,eye-13,currentX,detailed ? reachY+3/k : eye+10,width,orange,dash:true)
                }
            }
            if detailed {
                label(.chair,seatX,seat/2)
                label(.desk,deskX,desk/2)
                label(.screen,screenX,eye/2)
                label(.distance,(43+monitor-4)/2,reachY)
            }
        }.opacity(draft && fit.fields.isEmpty ? 0.54 : 1)
    }
}

struct Drawing: View {
    let fit: Fit
    var detailed = false
    var sideFull = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        Elevation(fit,detailed:detailed,sideFull:sideFull)
            .animation(reduce ? nil : .easeInOut(duration:0.42),value:fit)
    }
}
