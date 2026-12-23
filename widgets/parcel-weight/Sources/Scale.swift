import SwiftUI

let ink = Color(red:0.035,green:0.16,blue:0.17)
let green = Color(red:0.08,green:0.31,blue:0.31)
let paper = Color(red:1,green:0.94,blue:0.79)
let brass = Color(red:1,green:0.75,blue:0.36)
let bronze = Color(red:0.61,green:0.31,blue:0.1)
let enamel = LinearGradient(colors:[green,ink],startPoint:.top,endPoint:.bottom)

struct Balance: View {
    let book:Ledger
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Instrument(tip:book.tip,left:book.left != nil,right:book.right != nil)
            .animation(reduce ? nil : .interpolatingSpring(mass:1,stiffness:185,damping:16,initialVelocity:0),value:book.tip)
    }
}

struct Instrument: View, Animatable {
    var tip:Double
    let left,right:Bool
    var animatableData:Double {
        get { tip }
        set { tip = newValue }
    }
    var body:some View {
        Canvas { g,s in
            let k = min(s.width/300,s.height/120)
            let small = k < 0.55
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:k,y:k)
            g.translateBy(x:-150,y:-60)
            let metal = GraphicsContext.Shading.linearGradient(Gradient(colors:[bronze,brass,paper,brass,bronze]),startPoint:.init(x:126,y:0),endPoint:.init(x:174,y:0))
            func bar(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Color,_ r:Double = 2) {
                g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(c))
            }
            func line(_ a:Double,_ b:Double,_ c:Double,_ d:Double,_ color:Color,_ width:Double) {
                var p = Path()
                p.move(to:.init(x:a,y:b))
                p.addLine(to:.init(x:c,y:d))
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            func disk(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(color))
            }
            g.fill(Path(roundedRect:CGRect(x:138,y:42,width:24,height:65),cornerRadius:4),with:metal)
            bar(112,98,76,13,brass,6)
            bar(97,106,106,11,bronze,5)
            bar(97,104,106,7,brass,4)
            if !small { bar(103,105,94,2,paper) }
            let dy = tip*21
            let dx = sqrt(max(0,10000-dy*dy))
            line(150-dx,35-dy,150+dx,35+dy,bronze,small ? 15 : 10)
            line(150-dx,33-dy,150+dx,33+dy,brass,small ? 12 : 6)
            for side in [-1.0,1.0] {
                let x = 150+side*dx, y = 34+side*dy
                disk(x,y,small ? 9 : 6,brass)
                for z in [-1.0,1.0] {
                    line(x,y,x+z*42,y+48,paper,small ? 6 : 2)
                }
                if side < 0 ? left : right {
                    bar(x-24,y+18,48,32,Color(red:0.88,green:0.45,blue:0.18),3)
                    bar(x-24,y+18,48,8,brass)
                    bar(x-5,y+18,10,32,paper)
                    if !small {
                        bar(x-20,y+32,12,8,paper,1)
                        for i in 0..<4 { bar(x-18+Double(i)*2,y+34,1,4,ink) }
                    }
                }
                var bowl = Path()
                bowl.move(to:.init(x:x-46,y:y+48))
                bowl.addCurve(to:.init(x:x+46,y:y+48),control1:.init(x:x-39,y:y+70),control2:.init(x:x+39,y:y+70))
                g.fill(bowl,with:.linearGradient(Gradient(colors:[brass,bronze]),startPoint:.init(x:x,y:y+48),endPoint:.init(x:x,y:y+65)))
                line(x-46,y+48,x+46,y+48,brass,small ? 9 : 5)
            }
            disk(150,39,37,bronze)
            disk(150,38,35,brass)
            disk(150,38,30,paper)
            if k > 0.42 {
                for i in -6...6 {
                    let a = Double(i)*0.23
                    let r:Double = i%3 == 0 ? 19 : 23
                    line(150+r*sin(a),38-r*cos(a),150+26*sin(a),38-26*cos(a),ink,1.8)
                }
            }
            line(150,44,150+tip*17,20,Color(red:0.85,green:0.18,blue:0.1),small ? 8 : 4)
            disk(150,44,small ? 8 : 5,ink)
        }
    }
}
