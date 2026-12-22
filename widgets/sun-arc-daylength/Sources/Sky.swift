import SwiftUI

func ink(_ a: Int, _ b: Int = 0, _ t: Double = 0) -> Color {
    func part(_ shift: Int) -> Double {
        (Double((a >> shift)&255)*(1-t)+Double((b >> shift)&255)*t)/255
    }
    return Color(red:part(16),green:part(8),blue:part(0))
}

struct Sky: View {
    let day: Day
    var large = false
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height, night = day.night
            let t = day.fraction
            let y = h * (large ? 0.85 : (h < 28 ? 0.51 : 0.60))
            let rise = h * (large ? 0.58 : (h < 28 ? 0.31 : 0.38))
            let margin = large ? 34.0 : min(w*0.21,h*0.18)
            let r = large ? 15.0 : min(h*0.113,w*0.14)
            let line = night ? Color.white : ink(0x212037)
            func skyColor(_ a:Int,_ b:Int,_ c:Int,_ d:Int) -> Color {
                if night { return ink(d) }
                return t < 0.5 ? ink(a,b,t*2) : ink(b,c,t*2-1)
            }
            let top = skyColor(0xff9c86,0x71b8fb,0x8465bf,0x151736)
            let bottom = skyColor(0xffe9bb,0xe6f6ff,0xffbfaf,0x7569ac)
            let ground = skyColor(0xffdfbe,0xcde5f8,0xe3c9ed,0x29284e)
            let rect = CGRect(origin:.zero,size:s)
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[top,bottom]),startPoint:.zero,endPoint:CGPoint(x:0,y:y)))
            func disk(_ p:CGPoint,_ radius:Double,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.color(color))
            }
            if night {
                for i in 1...(large ? 43 : 8) {
                    disk(CGPoint(x:w*Double(i*47%97)/97,y:y*Double(i*31%89)/100),large ? Double(i%3+2)*0.32 : 0.6,.white.opacity(0.75))
                }
            }
            if large {
                for j in 0...1 {
                    var hill = Path()
                    hill.move(to:CGPoint(x:0,y:y))
                    for i in 0...100 {
                        let x = Double(i)/100
                        let dy = (1+cos(x*7+Double(j)*1.5))*12 + sin(x*19+Double(j)*4)*4 + 6
                        hill.addLine(to:CGPoint(x:x*w,y:y-dy))
                    }
                    hill.addLine(to:CGPoint(x:w,y:y))
                    g.fill(hill,with:.color(top.opacity(j == 0 ? 0.28 : 0.48)))
                }
            }
            func point(_ u:Double) -> CGPoint {
                CGPoint(x:margin+(w-2*margin)*u,y:y-rise*4*u*(1-u))
            }
            func arc(_ a:Double,_ b:Double,_ dashed:Bool) {
                var path = Path()
                path.move(to:point(a))
                let mid = point((a+b)/2)
                path.addQuadCurve(to:point(b),control:CGPoint(x:mid.x,y:mid.y-rise*(b-a)*(b-a)))
                let dash:[CGFloat] = large ? [4,5] : [1.6,2.4]
                g.stroke(path,with:.color(line.opacity(dashed ? 0.54 : 0.85)),style:StrokeStyle(lineWidth:large ? 1.6 : 1.15,lineCap:.round,dash:dashed ? dash : []))
            }
            arc(0,t,false)
            arc(t,1,true)
            g.fill(Path(CGRect(x:0,y:y,width:w,height:h-y)),with:.color(ground))
            g.fill(Path(CGRect(x:0,y:y,width:w,height:1)),with:.color(.black))
            if large && !night {
                var last = -30.0
                for (i,m) in day.marks.enumerated() {
                    var p = point(m.2)
                    if abs(p.x-point(t).x) < 26 && abs(p.y-point(t).y) < 26 {
                        disk(p,3,line)
                        p.y -= 33
                    }
                    if p.x-last < 21 { disk(p,3,line); continue }
                    last = p.x
                    disk(p,9,line)
                    g.draw(Text("\(i+1)").font(.system(size:11,weight:.bold)).foregroundColor(.white),at:p)
                }
            }
            let p = point(t)
            let glow = night ? Color.white : ink(0xffed92)
            disk(p,r*1.85,glow.opacity(0.18))
            disk(p,r*1.38,glow.opacity(0.34))
            disk(p,r+0.8,night ? .white : ink(0xff972d))
            disk(p,r,night ? ink(0xfffbe4) : ink(0xffda4f))
            if night {
                disk(CGPoint(x:p.x+r*0.38,y:p.y-r*0.27),r*0.78,ink(0x575487))
            }
        }
    }
}
