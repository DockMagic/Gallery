import SwiftUI
import DockMagicKit

let ink = Color(red:0.065,green:0.059,blue:0.19)
let dusk = Color(red:0.23,green:0.21,blue:0.48)
let gold = Color(red:1,green:0.78,blue:0.46)
let lilac = Color(red:0.79,green:0.79,blue:0.96)

struct Paper: View, Animatable {
    var animatableData: Double {
        get { light }
        set { light = newValue }
    }
    var light: Double
    var body: some View {
        Canvas { g,s in
            let a = min(s.width/84,s.height/110)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:a,y:a)
            func bar(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Color) {
                g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:1.8),with:.color(c))
            }
            let trim = light == 0 ? lilac : gold
            bar(-1,-55,2,20,trim)
            bar(-1,34,2,12,trim)
            bar(-3,42,6,12,trim)
            let shell = Path(roundedRect:CGRect(x:-34,y:-39,width:68,height:78),cornerSize:CGSize(width:29,height:32))
            g.fill(shell,with:.linearGradient(Gradient(colors:[dusk,ink]),startPoint:.zero,endPoint:CGPoint(x:0,y:40)))
            g.fill(shell,with:.radialGradient(Gradient(colors:[Color(red:1,green:1,blue:0.83).opacity(light),gold.opacity(light),Color.orange.opacity(light),Color.red.opacity(light)]),center:CGPoint(x:0,y:3),startRadius:2,endRadius:51))
            g.stroke(shell,with:.color(trim.opacity(0.8)),lineWidth:1.4)
            for y in stride(from:-30.0,through:30,by:8) {
                let x = 34 - max(0,abs(y)-8)*max(0,abs(y)-8)/55
                var p = Path()
                p.move(to:CGPoint(x:-x,y:y))
                p.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:0,y:y+5))
                g.stroke(p,with:.color(light == 0 ? lilac.opacity(0.18):Color.brown.opacity(0.36)),lineWidth:1.3)
            }
            for y in [-43.0,37] {
                bar(-17,y,34,6,ink)
                bar(-15,y+2,30,2,trim)
            }
        }.shadow(color:.orange.opacity(light*0.62),radius:light*10)
    }
}

struct Sky: View {
    let count:Int
    let t:Double
    var body: some View {
        Canvas { g,s in
            for i in 0..<(19+count*24) {
                let x = Double((i*137+71)%389)+7
                let y = Double((i*83+i*i*13)%168)+6
                if x < 245 && y < 90 { continue }
                if hypot(x-329,y-43)<34 { continue }
                let r = i%5 == 0 ? 3.6:1.3
                var p = Path()
                for j in 0..<8 {
                    let d = j%2 == 0 ? r:r*0.32
                    let point = CGPoint(x:x+d*cos(Double(j)*Double.pi/4),y:y+d*sin(Double(j)*Double.pi/4))
                    if j == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                p.closeSubpath()
                g.fill(p,with:.color(gold.opacity(0.74+0.26*sin(t+Double(i)))))
            }
            var moon = Path()
            moon.move(to:CGPoint(x:336,y:18))
            moon.addCurve(to:CGPoint(x:351,y:55),control1:CGPoint(x:297,y:12),control2:CGPoint(x:306,y:81))
            moon.addCurve(to:CGPoint(x:336,y:18),control1:CGPoint(x:327,y:58),control2:CGPoint(x:320,y:31))
            g.fill(moon,with:.color(Color(red:1,green:0.9,blue:0.68)))
            for j in 0..<3 {
                var p = Path()
                p.move(to:CGPoint(x:0,y:s.height))
                for x in stride(from:0.0,through:412,by:4) {
                    let y = 161+Double(j)*20+17*sin(x/55+Double(j)*3)+5*sin(x/21+Double(j))
                    p.addLine(to:CGPoint(x:x,y:y))
                }
                p.addLine(to:CGPoint(x:412,y:s.height))
                g.fill(p,with:.color([dusk,Color(red:0.14,green:0.13,blue:0.34),ink][j]))
            }
        }.background(LinearGradient(colors:[ink,dusk,Color(red:0.74,green:0.42,blue:0.51)],startPoint:.top,endPoint:.bottom))
    }
}
