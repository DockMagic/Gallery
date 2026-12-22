import SwiftUI
import DockMagicKit

func reefColor(_ hex: Int) -> Color {
    Color(red:Double(hex>>16)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
}
let ink = reefColor(0x103855), cream = reefColor(0xfffae7)
let paints = [0xff793b,0xff5084,0x9670ff,0xffbe20]
func roundFont(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size:size,weight:weight,design:.rounded)
}

struct Tank: View {
    let progress: Double
    let fish: Int
    let time: Double
    let splash: Date
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height, unit = min(w,h)
            let age = max(0,-splash.timeIntervalSinceNow)
            let surge = age < 2 && time != 0 ? exp(-2.1*age) : 0
            func p(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x,y:y) }
            func oval(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-a,y:y-b,width:a*2,height:b*2)),with:.color(color))
            }
            let sky = Path(CGRect(origin:.zero,size:s))
            g.fill(sky,with:.linearGradient(Gradient(colors:[reefColor(0x80e5f5),reefColor(0xeaffed)]),startPoint:.zero,endPoint:p(0,h*0.63)))
            oval(w*0.78,h*0.2,unit*0.105,unit*0.105,reefColor(0xffef99))
            for i in 0...2 { oval(w*0.18+Double(i)*unit*0.09,h*0.22,unit*0.102,unit*(i==1 ? 0.095:0.055),.white.opacity(0.87)) }
            // A shallow pool keeps the fish submerged even before breakfast.
            let level = h*(0.61-progress*0.54)
            for layer in 0...1 {
                var wave = Path()
                for i in 0...48 {
                    let u = Double(i)/48
                    let phase = u*8 + time*1.35 + Double(layer)*2
                    let y = level + h*(Double(layer)*0.048-0.04 + sin(phase)*0.029 + surge*0.18*sin(u*10-age*14))
                    if i==0 { wave.move(to:p(0,y)) } else { wave.addLine(to:p(w*u,y)) }
                }
                let edge = wave
                wave.addLine(to:p(w,h)); wave.addLine(to:p(0,h)); wave.closeSubpath()
                let colors = layer==0 ? [reefColor(0x68e7da)] : [reefColor(0x10d5dd),reefColor(0x0087cb),reefColor(0x135292)]
                g.fill(wave,with:.linearGradient(Gradient(colors:colors),startPoint:p(0,level),endPoint:p(0,h)))
                g.stroke(edge,with:.color(.white.opacity(0.78)),lineWidth:max(0.8,unit*0.015))
            }
            for side in [1.0,-1.0] {
                for j in -1...1 {
                    let x = (side>0 ? 0:w)+side*unit*0.13
                    let dx = Double(j)*unit*0.105
                    let top = h-unit*(j==0 ? 0.42:0.28)+side*unit*0.045
                    var leaf = Path()
                    leaf.move(to:p(x,h))
                    leaf.addCurve(to:p(x+dx,top),control1:p(x+dx-unit*0.1,h-unit*0.18),control2:p(x+dx+unit*0.04,top+unit*0.08))
                    leaf.addCurve(to:p(x,h),control1:p(x+dx+unit*0.13,top+unit*0.08),control2:p(x+dx,h-unit*0.11))
                    g.fill(leaf,with:.color(reefColor([0x00ad91,0x44e9a4,0xb1ee63][j+1])))
                }
            }
            let count = Int(w/unit*9)+1
            for i in 0...count {
                oval(w*Double(i)/Double(count),h-unit*0.016,unit*0.079,unit*(0.045+0.026*sin(Double(i)*4)),reefColor([0xffcf75,0xff9175,0xffe8b3,0x8ba6eb][i%4]))
            }
            let scale = min(unit*0.54,(h-level)*0.99)
            let phase = time*(0.66+progress*0.42)
            let x = w*0.48 + (w-scale)*0.26*sin(phase)
            let y = level+(h-level)*(0.45+sin(phase*2)*progress*0.096)
            for j in 0...2 {
                let f = (time*0.24+Double(j)*0.33).truncatingRemainder(dividingBy:1)
                let r = unit*(0.013+0.018*f)
                let a = x+scale*0.49+sin(f*9)*r
                let b = y-(y-level)*f
                g.stroke(Path(ellipseIn:CGRect(x:a-r,y:b-r,width:2*r,height:2*r)),with:.color(.white.opacity(0.86)),lineWidth:max(0.7,r*0.28))
            }
            g.translateBy(x:x,y:y)
            g.scaleBy(x:scale/100,y:scale/100)
            let paint = reefColor(paints[fish])
            var tail = Path()
            let flap = 5*sin(time*4)
            tail.move(to:p(-17,0))
            tail.addQuadCurve(to:p(-51+flap,-21),control:p(-54+flap,-35))
            tail.addQuadCurve(to:p(-51+flap,21),control:p(-44+flap,0))
            tail.addQuadCurve(to:p(-17,0),control:p(-54+flap,35))
            g.fill(tail,with:.color(paint))
            oval(4,-21,14,10,paint)
            oval(8,0,36,26,cream)
            oval(18,-2,26,22,paint)
            oval(-18,-1,10,18,paint)
            oval(-2,6,11,7,reefColor(0xffbc52))
            oval(19,-6,6,7,ink)
            oval(21,-8,2,2,.white)
            oval(15,6,5,3,reefColor(0xff947e))
            var smile = Path()
            smile.move(to:p(24,5))
            smile.addQuadCurve(to:p(37,4-progress*4),control:p(31,7+progress*10))
            g.stroke(smile,with:.color(ink),style:StrokeStyle(lineWidth:3,lineCap:.round))
        }
    }
}
