import SwiftUI

let ink = Color(red:0.09,green:0.105,blue:0.075)
let ivory = Color(red:0.97,green:0.90,blue:0.72)
let amber = Color(red:1,green:0.71,blue:0.32)
let olive = Color(red:0.36,green:0.395,blue:0.266)
let steel = LinearGradient(colors:[.gray,.white,Color(white:0.54),Color(white:0.26),.gray],startPoint:.leading,endPoint:.trailing)

extension View {
    func metal(_ r: CGFloat) -> some View {
        background(LinearGradient(colors:[olive,Color(red:0.205,green:0.23,blue:0.15)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius:r))
            .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(LinearGradient(colors:[.white.opacity(0.36),.black.opacity(0.65)],startPoint:.top,endPoint:.bottom),lineWidth:1.2))
    }
    func well(_ color: Color = ink) -> some View {
        background(color,in:RoundedRectangle(cornerRadius:4))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(.black.opacity(0.7),lineWidth:1.5))
            .shadow(color:.white.opacity(0.23),radius:0,y:1)
    }
}
struct Screw: View {
    var body: some View {
        Circle().fill(steel).overlay(Rectangle().fill(ink).frame(height:2).padding(1))
            .frame(width:10,height:10).rotationEffect(.degrees(-38)).shadow(color:.black,radius:1,y:1)
    }
}
struct Lamp: View {
    let color: Color
    var body: some View {
        Circle().fill(RadialGradient(colors:[.white,color,color.opacity(0.55)],center:UnitPoint(x:0.36,y:0.28),startRadius:0,endRadius:8))
            .background(ink,in:Circle()).shadow(color:color,radius:3)
            .overlay(Circle().stroke(ink,lineWidth:2)).frame(width:11,height:11)
    }
}
struct Meter: View {
    let fraction: Double
    var body: some View {
        Canvas { g,s in
            let x = s.width/2, y = s.height-5
            func point(_ t: Double,_ r: Double) -> CGPoint {
                let a = (t-0.5)*1.86
                return CGPoint(x:x+sin(a)*r,y:y-cos(a)*r)
            }
            for i in 0...30 {
                let t = Double(i)/30
                var tick = Path()
                tick.move(to:point(t,y-4))
                tick.addLine(to:point(t,y-(i%5 == 0 ? 13 : 8)))
                g.stroke(tick,with:.color(i>=25 ? .red : ink),lineWidth:i%5 == 0 ? 2 : 1)
            }
            for (t,label) in [(0.0,"0"),(0.5,"50"),(1.0,"100")] {
                g.draw(Text(label).font(.system(size:10,weight:.bold,design:.monospaced)).foregroundColor(ink),at:point(t,y-20))
            }
            var needle = Path()
            needle.move(to:point(0,0))
            needle.addLine(to:point(fraction,y-5))
            g.stroke(needle,with:.color(Color(red:0.77,green:0.12,blue:0.04)),lineWidth:2)
            g.fill(Path(ellipseIn:CGRect(x:x-5,y:y-5,width:10,height:10)),with:.color(ink))
        }
        .background(LinearGradient(colors:[ivory.opacity(0.67),ivory,ivory],startPoint:.top,endPoint:.bottom))
        .well().padding(3).background(ink,in:RoundedRectangle(cornerRadius:7))
    }
}
struct Lever: View {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack {
            Circle().fill(steel).frame(width:33,height:33).shadow(color:.black,radius:2,y:2)
            Circle().fill(ink).frame(width:25,height:25)
            Capsule().fill(steel).frame(width:11,height:25).offset(y:on ? -8 : 8)
            RoundedRectangle(cornerRadius:6).fill(steel).frame(width:18,height:22)
                .overlay(Circle().fill(Color(white:0.24)).overlay(Circle().stroke(.white.opacity(0.55))).padding(2))
                .shadow(color:.black.opacity(0.65),radius:2,y:3).offset(y:on ? -18 : 18)
        }.frame(width:42,height:66).contentShape(Rectangle())
            .animation(reduce ? nil : .spring(response:0.18,dampingFraction:0.66),value:on)
    }
}
