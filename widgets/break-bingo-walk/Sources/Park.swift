import SwiftUI

let ink = Color(red:0.035,green:0.20,blue:0.21)
let paper = Color(red:1,green:0.94,blue:0.79)
let rust = Color(red:0.69,green:0.235,blue:0.12)
let gold = Color(red:1,green:0.69,blue:0.28)

struct Park: View {
    let progress: Double
    var small = false
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            func p(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x*w,y:y*h) }
            func shape(_ color:Color,_ pts:[CGPoint]) {
                var path = Path()
                path.addLines(pts)
                path.closeSubpath()
                g.fill(path,with:.color(color))
            }
            func disc(_ color:Color,_ pos:CGPoint,_ r:Double) {
                g.fill(Path(ellipseIn:CGRect(x:pos.x-r,y:pos.y-r,width:r*2,height:r*2)),with:.color(color))
            }
            func line(_ color:Color,_ width:Double,_ a:CGPoint,_ b:CGPoint) {
                var path = Path()
                path.move(to:a)
                path.addLine(to:b)
                g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            let teal = Color(red:0.08,green:0.39,blue:0.39)
            let sky = Color(red:0.98,green:0.82,blue:0.57)
            shape(sky,[p(0,0),p(1,0),p(1,1),p(0,1)])
            disc(Color(red:0.91,green:0.33,blue:0.16),p(0.26,0.285),min(w*0.19,h*0.21))
            if !small {
                for (x,y) in [(0.04,0.24),(0.21,0.32),(0.72,0.16)] {
                    shape(paper,[p(x,y),p(x+0.07,y-0.024),p(x+0.12,y-0.017),p(x+0.19,y)])
                }
                for (x,y) in [(0.34,0.15),(0.38,0.10),(0.40,0.18)] {
                    line(ink,1.6,p(x-0.012,y-0.02),p(x,y))
                    line(ink,1.6,p(x,y),p(x+0.013,y-0.025))
                }
            }
            shape(Color(red:0.37,green:0.61,blue:0.54),[p(0,0.44),p(0.14,0.28),p(0.28,0.5),p(0.66,0.41),p(0.82,0.24),p(1,0.47),p(1,1),p(0,1)])
            shape(teal,[p(0,0.81),p(0.32,0.37),p(0.37,0.4),p(0.55,0.065),p(0.72,0.39),p(0.77,0.36),p(1,0.69),p(1,1),p(0,1)])
            shape(ink,[p(0.55,0.065),p(0.51,0.35),p(0.55,0.32),p(0.41,0.70),p(0.72,0.39)])
            shape(paper,[p(0.414,0.32),p(0.55,0.065),p(0.67,0.30),p(0.57,0.21),p(0.58,0.27),p(0.53,0.23),p(0.46,0.39),p(0.49,0.26)])
            shape(ink,[p(0,0.48),p(0.4,0.78),p(1,0.28),p(1,1),p(0,1)])
            func fir(_ x:Double,_ y:Double,_ s:Double) {
                for i in 0...2 {
                    let b = y-s*Double(i)*0.23
                    let r = s*h/w*(0.22-Double(i)*0.034)
                    shape(ink,[p(x-r,b),p(x,b-s*0.54),p(x+r,b)])
                }
            }
            if !small {
                for i in 0...19 {
                    let x = Double(i)*0.021
                    fir(x,0.54+x*0.75,0.11+Double(i*7%11)*0.014)
                }
            }
            shape(rust,[p(0,0.85),p(0.4,0.66),p(0.58,0.63),p(0.75,0.49),p(1,0.47),p(1,1),p(0,1)])
            shape(ink,[p(0,1),p(0.49,0.92),p(0.8,0.72),p(1,0.62),p(1,1)])
            fir(0.05,1,0.64)
            fir(0.955,0.79,0.54)
            if !small {
                fir(0.88,0.95,0.32)
                fir(0.14,1,0.29)
                fir(0.78,1,0.21)
            }
            shape(gold,[p(0.19,1),p(0.51,0.78),p(0.35,0.73),p(0.76,0.505),p(0.79,0.51),p(0.46,0.71),p(0.64,0.77),p(0.34,1)])
            shape(paper,[p(0.695,0.51),p(0.77,0.35),p(0.85,0.51)])
            shape(rust,[p(0.77,0.35),p(0.85,0.51),p(0.90,0.49),p(0.82,0.34)])
            shape(ink,[p(0.74,0.51),p(0.77,0.42),p(0.8,0.51)])
            let route = [p(0.36,0.91),p(0.57,0.775),p(0.41,0.72),p(0.665,0.57)]
            let t = progress*3
            let i = min(2,Int(t))
            let a = route[i], b = route[i+1]
            let unit = min(h,w)*(small ? 0.034 : 0.022)
            func boot(_ x:Double,_ y:Double)->CGPoint {
                CGPoint(x:a.x+(b.x-a.x)*(t-Double(i))+x*unit,y:a.y+(b.y-a.y)*(t-Double(i))+y*unit)
            }
            let stride = sin(progress*145)*0.65
            line(ink,unit*1.2,boot(0,-3.7),boot(-1.4-stride,0))
            line(ink,unit*1.2,boot(0,-3.7),boot(1.5+stride,-0.5))
            line(paper,unit*0.55,boot(3.3,-5),boot(2.7,0))
            line(gold,unit*3,boot(0,-4.2),boot(0.55,-6.5))
            line(ink,unit*1.6,boot(-1.65,-4.6),boot(-1.3,-7))
            line(gold,unit,boot(0.7,-6.3),boot(3.2,-4.5))
            disc(ink,boot(0.95,-8.15),unit*1.38)
            line(paper,unit,boot(-1,-8.95),boot(3,-8.95))
            line(paper,unit*1.6,boot(0.55,-9.7),boot(1.32,-9.7))
        }
    }
}
