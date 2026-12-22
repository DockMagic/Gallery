import SwiftUI
import DockMagicKit

extension Color {
    init(_ rgb:Int) {
        self.init(red:Double(rgb>>16)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255)
    }
}
let ink = Color(0x302641)
let cream = Color(0xfff2d9)
let shades = [0x7362ac,0x30858a,0xca5961,0x527ac0,0xbc722f,0x69944e]
let names = ["Violet","Lagoon","Rose","Blue","Amber","Moss"]
let sky = LinearGradient(colors:[Color(0xb099d8),Color(0xffad93),Color(0xffdc98)],startPoint:.top,endPoint:.bottom)
struct Clouds:View {
    let seconds:Double
    var body:some View {
        Canvas { g,s in
            for i in 0..<4 {
                let x = (Double(i)*0.32 + seconds/110).truncatingRemainder(dividingBy:1.3)-0.15
                let y = [0.19,0.34,0.12,0.26][i]*s.height
                let w = s.height*0.43
                for j in 0..<2 {
                    let rect = CGRect(x:x*s.width+Double(j)*w*0.33,y:y-Double(j)*w*0.06,width:w*(j==0 ? 1:0.46),height:w*0.065)
                    g.fill(Path(roundedRect:rect,cornerRadius:w),with:.color(cream.opacity(0.62)))
                }
            }
        }
    }
}
struct Horizon:View {
    var body:some View {
        Canvas { g,s in
            let r: CGFloat = s.height*0.16
            let sun = CGRect(x:s.width*0.18-r,y:s.height*0.15,width:2*r,height:2*r)
            g.fill(Path(ellipseIn:sun.insetBy(dx:-r*0.3,dy:-r*0.3)),with:.color(cream.opacity(0.22)))
            g.fill(Path(ellipseIn:sun),with:.color(cream))
            for i in 0..<3 {
                var p = Path()
                p.move(to:CGPoint(x:0,y:s.height))
                for j in 0...12 {
                    let wave: Double = sin(Double(j*4+i*2))
                    let y: CGFloat = 0.55 + CGFloat(i)*0.14 + 0.13*wave
                    p.addLine(to:CGPoint(x:s.width*CGFloat(j)/12,y:s.height*y))
                }
                p.addLine(to:CGPoint(x:s.width,y:s.height))
                g.fill(p,with:.color(Color([0xe89287,0xb97084,0x754e73][i])))
            }
        }.background(sky)
    }
}
struct Mountain:View {
    var peak:Peak
    var day:Day
    var small = false
    var empty = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var lift = 0.0
    var body:some View {
        let progress = peak.height(day)
        let color = Color(shades[peak.hue])
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let u = min(w,h)
            let route = { (t:Double) in
                CGPoint(x:w*(0.19+0.31*t+0.22*(1-t)*abs(sin(t*7))),y:h*(0.94-0.70*t))
            }
            Canvas { g,s in
                func paper(_ pts:[(Double,Double)],_ c:Color) {
                    var path = Path()
                    path.addLines(pts.map{CGPoint(x:$0.0*w,y:$0.1*h)})
                    path.closeSubpath()
                    g.fill(path,with:.color(c))
                }
                paper([(-0.12,1),(0.5,0.24),(0.71,0.55),(0.75,0.54),(1.12,1)],color)
                paper([(0.5,0.24),(0.71,0.55),(0.75,0.54),(1.12,1),(0.63,1),(0.55,0.69),(0.61,0.72)],ink.opacity(0.38))
                paper([(-0.12,1),(0.5,0.24),(0.15,0.86),(0.2,0.82),(0.12,1)],cream.opacity(0.22))
                paper([(0.31,0.475),(0.5,0.24),(0.65,0.463),(0.546,0.41),(0.51,0.48),(0.45,0.39)],cream)
                if empty { return }
                var trail = Path()
                trail.addLines((0...64).map{route(Double($0)/64)})
                g.stroke(trail,with:.color(ink.opacity(0.55)),style:StrokeStyle(lineWidth:small ? 1:2,dash:small ? [2,2]:[4,4]))
                if !small {
                    for (i,camp) in peak.camps.enumerated() {
                        let t = Double(i+1)/Double(peak.camps.count+1)
                        let pt = route(t)
                        let x = pt.x + (i%2==0 ? 14 : -14)
                        var tent = Path()
                        tent.addLines([CGPoint(x:x-8,y:pt.y+5),CGPoint(x:x,y:pt.y-7),CGPoint(x:x+8,y:pt.y+5)])
                        tent.closeSubpath()
                        g.fill(tent,with:.color(camp.done ? Color(0xffc041):cream))
                        g.stroke(tent,with:.color(ink),lineWidth:1.4)
                        var door = Path()
                        door.addLines([CGPoint(x:x-3,y:pt.y+5),CGPoint(x:x,y:pt.y-1),CGPoint(x:x+3,y:pt.y+5)])
                        g.fill(door,with:.color(ink))
                    }
                }
            }
            if !empty {
                let pt = route(progress)
                if progress == 1 {
                    Image(systemName:"flag.fill").font(.system(size:max(10,u*0.17))).foregroundStyle(Color(0xc22143))
                        .position(x:w*0.5+u*0.07,y:h*0.145)
                        .transition(.scale(scale:0.1,anchor:.bottom).combined(with:.opacity))
                }
                let size = max(11,u*0.17)
                Image(systemName:"figure.hiking").font(.system(size:size,weight:.bold))
                    .foregroundStyle(ink).shadow(color:cream,radius:1)
                    .position(x:pt.x-(progress==1 ? size*0.35:0),y:pt.y-size*0.46)
                    .animation(reduced ? nil:.easeInOut(duration:0.48),value:progress)
                    .offset(y:-lift*u*0.065)
            }
        }
        .animation(reduced ? nil:.easeOut(duration:0.4),value:progress==1)
        .task(id:progress) {
            guard !reduced,!empty else { return }
            withAnimation(.easeOut(duration:0.22)) { lift = 1 }
            try? await Task.sleep(for:.milliseconds(220))
            if !Task.isCancelled { withAnimation(.easeIn(duration:0.26)) { lift = 0 } }
        }
    }
}
