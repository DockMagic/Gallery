import SwiftUI
let ink=Color(red:0.21,green:0.115,blue:0.09)
let gold=Color(red:1,green:0.77,blue:0.46)
let ivory=Color(red:1,green:0.94,blue:0.80)
let rust=Color(red:0.61,green:0.215,blue:0.12)
struct Wood:View {
    var body:some View {
        Canvas { g,s in
            for i in 0...Int(s.width/54) {
                let x=CGFloat(i*54)
                g.fill(Path(CGRect(x:x,y:0,width:54,height:s.height)),with:.linearGradient(Gradient(colors:[ink,Color(red:0.34,green:0.19,blue:0.14),ink]),startPoint:.init(x:x,y:0),endPoint:.init(x:x+65,y:0)))
                for j in 0..<11 {
                    var p=Path()
                    p.move(to:.init(x:x+CGFloat(j*5),y:0))
                    p.addQuadCurve(to:.init(x:x+CGFloat(j*5),y:s.height),control:.init(x:x+CGFloat(j*4)+sin(Double(j))*10,y:s.height*0.6))
                    g.stroke(p,with:.color(.black.opacity(0.11)),lineWidth:1)
                }
            }
        }.overlay(LinearGradient(colors:[.black.opacity(0.43),.clear,.black.opacity(0.39)],startPoint:.top,endPoint:.bottom))
    }
}
struct Rod:View {
    var body:some View {Capsule().fill(LinearGradient(colors:[ink,gold,.white,gold,rust,ink],startPoint:.top,endPoint:.bottom)).frame(height:8).shadow(radius:3,y:3)}
}
struct Outfit:View {
    var kind:Int
    var body:some View {
        Canvas {g,s in
            g.scaleBy(x:s.width/120,y:s.height/120)
            func stroke(_ a:[CGFloat],_ color:Color,_ w:CGFloat,fill:Color?=nil){
                var p=Path()
                for i in stride(from:0,to:a.count-1,by:2){
                    let pt=CGPoint(x:a[i],y:a[i+1])
                    if i==0 {p.move(to:pt)} else {p.addLine(to:pt)}
                }
                if let fill {p.closeSubpath();g.fill(p,with:.color(fill))}
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
            }
            var hook=Path()
            hook.addArc(center:.init(x:60,y:10),radius:7,startAngle:.degrees(163),endAngle:.degrees(450),clockwise:false)
            hook.addLine(to:.init(x:60,y:23))
            g.stroke(hook,with:.color(gold),lineWidth:3)
            stroke([60,22,12,44,108,44,60,22],gold,4)
            if kind<0 {return}
            if kind==1 {
                stroke([41,44,48,66,83,77,80,44],ivory,2)
                for i in 0...1 {
                    g.translateBy(x:i==0 ? 11:-10,y:i==0 ? 0:27)
                    stroke([13,74,16,52,32,57,46,47,72,63,95,68,98,78,14,78],ink,2,fill:i==0 ? rust : Color.orange)
                    stroke([13,72,46,72,65,75,98,71,98,80,15,80],ink,2,fill:ivory)
                    stroke([36,69,48,60,62,69],ink,4)
                    for j in 0...2 {let x=CGFloat(j*6);stroke([46+x,52+x*0.6,42+x,57+x*0.6],ivory,3)}
                }
                return
            }
            let coat=kind==0
            let base=coat ? Color(red:0.88,green:0.48,blue:0.24):Color(red:0.27,green:0.61,blue:0.58)
            let dark=coat ? rust:Color(red:0.08,green:0.32,blue:0.32)
            let h:CGFloat=coat ? 117:98
            stroke([45,23,75,23,99,35,115,91,99,97,85,58,92,h,28,h,35,58,21,97,5,91,21,35],ink,2,fill:base)
            stroke([34,55,29,h-1,39,h-1],dark,2,fill:dark)
            stroke([86,55,91,h-1,81,h-1],dark,2,fill:dark)
            if coat {
                stroke([44,23,76,23,60,63],ink,1,fill:ink)
                stroke([45,21,35,36,46,38,40,44,60,65,45,21],rust,2,fill:gold)
                stroke([75,21,85,36,74,38,80,44,56,67,75,21],rust,2,fill:gold)
                stroke([56,67,56,h],rust,2)
                for x:CGFloat in [49,68] {for y:CGFloat in [69,83,97] {stroke([x,y,x+0.1,y],ink,5)}}
                stroke([36,91,44,81],rust,3);stroke([84,91,76,81],rust,3)
            } else {
                stroke([45,24,51,33,60,36,69,33,75,24],dark,6)
                for y:CGFloat in [49,63,77]{stroke([36,y,84,y],ivory,7)}
                stroke([32,95,88,95],dark,7)
            }
        }.aspectRatio(1,contentMode:.fit).shadow(color:.black.opacity(0.4),radius:2,y:3)
    }
}
struct Paper:Shape {
    func path(in r:CGRect)->Path {
        var p=Path()
        let a=min(13,r.height*0.22)
        p.move(to:.init(x:a,y:0))
        for pt in [CGPoint(x:r.width-a,y:0),.init(x:r.width,y:a),.init(x:r.width,y:r.height),.init(x:0,y:r.height),.init(x:0,y:a)]{p.addLine(to:pt)}
        p.closeSubpath();return p
    }
}
struct Tag:View {
    var body:some View {
        Paper().fill(LinearGradient(colors:[ivory,Color(red:0.94,green:0.81,blue:0.63)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Paper().strokeBorderLike()).shadow(color:.black.opacity(0.4),radius:3,y:4)
    }
}
extension Paper {
    func strokeBorderLike()->some View {stroke(ink.opacity(0.36),style:StrokeStyle(lineWidth:1,dash:[3,2])).padding(3)}
}
struct Leather:ButtonStyle {
    var bright=true
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold)).padding(.horizontal,12).frame(height:30)
            .foregroundStyle(bright ? ink:ivory).background(bright ? gold:rust,in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:5).stroke(ink.opacity(0.45),style:StrokeStyle(lineWidth:1,dash:[3,2])).padding(3))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}

struct HangingPiece: View {
    let kind: Int
    let pulse: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        if reduce {
            Outfit(kind: kind)
        } else {
            Outfit(kind: kind)
                .keyframeAnimator(initialValue: 0.0, trigger: pulse) { garment, angle in
                    garment.rotationEffect(.degrees(angle), anchor: UnitPoint(x: 0.5, y: 0.05))
                } keyframes: { _ in
                    CubicKeyframe(6.0, duration: 0.12, endVelocity: 0)
                    CubicKeyframe(-3.5, duration: 0.19, endVelocity: 0)
                    CubicKeyframe(1.4, duration: 0.16, endVelocity: 0)
                    CubicKeyframe(0.0, duration: 0.13, endVelocity: 0)
                }
        }
    }
}
