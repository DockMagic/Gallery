import SwiftUI

struct Hook: View {
    var body: some View {
        Canvas { g,_ in
            let metal = GraphicsContext.Shading.linearGradient(Gradient(colors:[ivory,gold,.brown]),startPoint:CGPoint(x:6,y:1),endPoint:CGPoint(x:10,y:9))
            g.fill(Path(ellipseIn:CGRect(x:4,y:0,width:8,height:8)),with:metal)
            var hook = Path()
            hook.move(to:CGPoint(x:8,y:4))
            hook.addCurve(to:CGPoint(x:13,y:4),control1:CGPoint(x:7,y:13),control2:CGPoint(x:14,y:12))
            g.stroke(hook,with:.color(ink),lineWidth:3.6)
            g.stroke(hook,with:.color(gold),lineWidth:2.2)
            g.fill(Path(ellipseIn:CGRect(x:11.4,y:2.5,width:3.2,height:3.2)),with:.color(ivory))
        }.frame(width:16,height:12)
    }
}

struct RoomKey: View {
    let number: Int
    var body: some View {
        Canvas { g,_ in
            let metal = GraphicsContext.Shading.linearGradient(Gradient(colors:[gold,ivory,gold,.brown,gold]),startPoint:CGPoint(x:4,y:7),endPoint:CGPoint(x:32,y:46))
            g.stroke(Path(ellipseIn:CGRect(x:13,y:4,width:10,height:12)),with:.color(gold),lineWidth:1.6)
            var shaft = Path(CGRect(x:16,y:30,width:4,height:24))
            shaft.addRect(CGRect(x:9,y:50,width:8,height:4))
            shaft.addRect(CGRect(x:11,y:44,width:6,height:3))
            shaft.addRect(CGRect(x:14,y:36,width:8,height:2))
            g.fill(shaft,with:metal)
            g.fill(Path(CGRect(x:17,y:34,width:1,height:19)),with:.color(ivory.opacity(0.7)))
            let face = Path(roundedRect:CGRect(x:2,y:12,width:32,height:22),cornerRadius:10)
            g.fill(face.offsetBy(dx:1,dy:2),with:.color(.black.opacity(0.55)))
            g.fill(face,with:metal)
            g.stroke(Path(roundedRect:CGRect(x:4,y:14,width:28,height:18),cornerRadius:8),with:.color(ink.opacity(0.43)),lineWidth:0.6)
            g.draw(Text(String(number)).font(.system(size:13,weight:.heavy,design:.serif)).foregroundColor(ink),at:CGPoint(x:18,y:23))
        }.frame(width:36,height:56)
    }
}

struct Journey {
    let origin: CGPoint
    static let destination = CGPoint(x:68,y:534)
    func pose(_ t:Double) -> (point:CGPoint, scale:Double, angle:Double) {
        let end = Self.destination
        guard t < 1 else { return (end,2.4,0) }
        if t < 0.1 {
            let lift = sin(t * 5 * .pi)
            return (CGPoint(x:origin.x,y:origin.y-15*lift),1+0.12*lift,0)
        }
        let u = min(1,(t-0.1)/0.32)
        let f = u*u*(3-2*u)
        let p = CGPoint(x:origin.x+(end.x-origin.x)*f,y:origin.y-15+(end.y-origin.y+15)*f)
        let v = max(0,(t-0.42)/0.58)
        return (p,1.12+1.28*f,13*sin(4 * .pi*v)*(1-v))
    }
}

struct Flight: ViewModifier, Animatable {
    let path: Journey
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    func body(content: Content) -> some View {
        let pose = path.pose(progress)
        let peg = UnitPoint(x:0.5,y:5.0/56)
        content.scaleEffect(pose.scale,anchor:peg)
            .rotationEffect(.degrees(pose.angle),anchor:peg)
            .position(x:pose.point.x,y:pose.point.y+23)
    }
}
