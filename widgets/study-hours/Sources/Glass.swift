import SwiftUI

let mint = Color(red:0.35,green:0.91,blue:0.85)
let gold = Color(red:1,green:0.77,blue:0.32)
let coral = Color(red:1,green:0.48,blue:0.4)
let ink = Color(red:0.035,green:0.105,blue:0.145)
let sea = Color(red:0.08,green:0.23,blue:0.26)
let pearl = Color(red:0.77,green:0.91,blue:0.91)

func polygon(_ p:[CGPoint])->Path {
    var a = Path()
    a.addLines(p)
    a.closeSubpath()
    return a
}
func token(_ k:Skill,_ ctx:GraphicsContext) {
    var g = ctx
    let c = k.color
    let dark = ink.opacity(0.65)
    func fill(_ p:Path,_ colors:[Color]) {
        g.fill(p,with:.linearGradient(Gradient(colors:colors), startPoint:CGPoint(x:3,y:0),endPoint:CGPoint(x:14,y:20)))
    }
    func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ w:CGFloat = 1){
        var p = Path()
        p.move(to:a)
        p.addLine(to:b)
        g.stroke(p,with:.color(color),lineWidth:w)
    }
    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->Path {
        Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
    }
    switch k {
    case .listening:
        fill(oval(6,15,8,4),[c,.brown])
        for i in -3...3 {
            var r = g
            r.translateBy(x:10,y:17)
            r.rotate(by:.degrees(Double(i)*17))
            let h = CGFloat(16-abs(i)*2)
            r.fill(oval(-2.6,-h,5.2,h+1),with:.linearGradient(Gradient(colors:[.white,c,c,.brown]),startPoint:CGPoint(x:-3,y:-h),endPoint:CGPoint(x:2,y:0)))
            var ridge = Path()
            ridge.move(to:CGPoint(x:0,y:-2))
            ridge.addLine(to:CGPoint(x:-0.8,y:2-h))
            r.stroke(ridge,with:.color(.white.opacity(0.63)),lineWidth:0.85)
        }
    case .speaking:
        fill(oval(8,0,4,6),[.white,c])
        var p = Path()
        p.move(to:.init(x:1,y:16))
        p.addCurve(to:.init(x:10,y:3),control1:.init(x:6,y:12),control2:.init(x:1,y:4))
        p.addCurve(to:.init(x:19,y:16),control1:.init(x:19,y:4),control2:.init(x:14,y:12))
        fill(p,[.white,c,.orange,.brown])
        g.fill(oval(1,14,18,4),with:.color(.brown))
        g.stroke(oval(1,14,18,4),with:.color(c),lineWidth:1.4)
        fill(oval(8,15,4,5),[.white,c])
        line(.init(x:7,y:6),.init(x:6,y:11),.white.opacity(0.85),1.6)
    case .reading:
        func fold(_ pts:[CGPoint],_ colors:[Color]){fill(polygon(pts),colors)}
        fold([.init(x:6,y:13),.init(x:12,y:1),.init(x:12,y:16)],[.white,c,.teal])
        fold([.init(x:10,y:16),.init(x:17,y:4),.init(x:20,y:7),.init(x:17,y:6),.init(x:15,y:15)],[c,.white,c])
        fold([.init(x:0,y:3),.init(x:15,y:12),.init(x:9,y:18)],[.white,c,.teal])
        fold([.init(x:0,y:3),.init(x:9,y:18),.init(x:1,y:10)],[c,.teal])
        line(.init(x:1,y:5),.init(x:10,y:16),dark,0.7)
    case .writing:
        g.translateBy(x:10,y:10)
        g.rotate(by:.degrees(37))
        g.translateBy(x:-10,y:-10)
        fill(polygon([.init(x:6,y:13),.init(x:14,y:13),.init(x:10,y:21)]),[.white,gold])
        line(.init(x:10,y:18),.init(x:10,y:20),ink,2)
        g.fill(Path(roundedRect:CGRect(x:6,y:0,width:8,height:14),cornerRadius:1),with:.linearGradient(Gradient(colors:[.white,c,c,.purple]),startPoint:.init(x:6,y:0),endPoint:.init(x:14,y:0)))
        line(.init(x:6,y:4),.init(x:14,y:4),pearl,2)
        line(.init(x:6,y:5),.init(x:14,y:5),dark)
    }
}
struct Charm:View {
    let skill:Skill
    var body:some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/20,y:s.height/20)
            token(skill,g)
        }
    }
}
struct Falling:View {
    let s:Session
    let size:CGFloat
    let distance:CGFloat
    let active:Bool
    let tilt:Double
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let falling = active && !reduced && phase == 0
        Charm(skill:s.skill).frame(width:size,height:size)
            .rotationEffect(.degrees(falling ? tilt-225 : phase == 1 ? tilt+24 : tilt))
            .offset(y:falling ? -distance : phase == 2 ? -size*0.4 : 0)
            .task(id:active){
                guard active && !reduced else {return}
                do {
                    try await Task.sleep(for:.milliseconds(35))
                    withAnimation(.easeIn(duration:0.42)){phase = 1}
                    try await Task.sleep(for:.milliseconds(420))
                    withAnimation(.easeOut(duration:0.13)){phase = 2}
                    try await Task.sleep(for:.milliseconds(130))
                    withAnimation(.easeIn(duration:0.16)){phase = 3}
                } catch {phase = 3}
            }
    }
}
struct Jar:View {
    let entries:[Session]
    var last:UUID? = nil
    var body:some View {
        GeometryReader { proxy in
            let u = min(proxy.size.width/100,proxy.size.height/150)
            let tiny = u < 0.29
            let pile = tiny ? [] : Resting.pile(entries)
            let sum = CGFloat(entries.reduce(0){$0+$1.minutes})
            let level = min(94,14+sqrt(sum)*3+CGFloat(entries.count)*3)
            ZStack(alignment:.topLeading){
                Canvas { g,_ in
                    g.scaleBy(x:u,y:u)
                    func band(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ colors:[Color]){
                        g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:radius),with:.linearGradient(Gradient(colors:colors),startPoint:.init(x:x,y:y),endPoint:.init(x:x+w,y:y)))
                    }
                    let glass:[Color] = [mint,pearl.opacity(0.55),mint.opacity(0.17),mint.opacity(0.05),mint.opacity(0.22),sea,mint]
                    band(16,13,68,20,5,glass)
                    band(4,24,92,122,17,glass)
                    band(8,29,84,111,14,[sea,ink.opacity(0.6),sea])
                    if tiny && sum > 0 {
                        var bottom:CGFloat = 138-level
                        for k in Skill.allCases {
                            let minutes = entries.filter{$0.skill == k}.reduce(0){$0+$1.minutes}
                            guard minutes > 0 else {continue}
                            var layer = Path()
                            layer.move(to:.init(x:9,y:bottom+12))
                            layer.addQuadCurve(to:.init(x:91,y:bottom+10),control:.init(x:53,y:bottom-16))
                            layer.addLine(to:.init(x:91,y:bottom+level+16))
                            layer.addLine(to:.init(x:9,y:bottom+level+16))
                            layer.closeSubpath()
                            bottom += level*CGFloat(minutes)/sum
                            var fill = g
                            fill.clip(to:Path(roundedRect:CGRect(x:9,y:30,width:82,height:109),cornerRadius:11))
                            fill.fill(layer,with:.linearGradient(Gradient(colors:[k.color.opacity(0.5),k.color,k.color.opacity(0.72)]),startPoint:.init(x:9,y:0),endPoint:.init(x:91,y:0)))
                        }
                    }
                    band(9,135,82,9,5,glass)
                    band(11,36,5,64,3,[.white.opacity(0.8),mint.opacity(0.12)])
                    band(85,64,3,61,2,[mint.opacity(0.12),.white.opacity(0.54)])
                    band(15,3,70,15,5,[.brown,gold,.yellow.opacity(0.9),gold,.brown])
                    for x in stride(from:20,through:80,by:5){
                        band(CGFloat(x),6,1.6,9,1,[ink.opacity(0.35),.clear])
                    }
                    band(12,16,76,8,4,[mint,.white,mint,sea,pearl])
                }
                Canvas { g,_ in
                    g.scaleBy(x:u,y:u)
                    for item in pile where item.session.id != last {
                        var piece = g
                        piece.translateBy(x:item.x,y:item.y)
                        piece.rotate(by:.degrees(item.tilt))
                        piece.scaleBy(x:item.size/20,y:item.size/20)
                        piece.translateBy(x:-10,y:-10)
                        token(item.session.skill,piece)
                    }
                }
                if let item = pile.first(where:{$0.session.id == last}) {
                    Falling(s:item.session,size:item.size*u,distance:max(14,item.y-21)*u,active:true,tilt:item.tilt)
                        .id(item.session.id).position(x:item.x*u,y:item.y*u)
                } else if tiny,let s = entries.last,s.id == last {
                    Falling(s:s,size:44*u,distance:max(30,112-level)*u,active:true,tilt:18)
                        .id(s.id).position(x:50*u,y:(131-level*0.78)*u)
                }
            }.frame(width:100*u,height:150*u).position(x:proxy.size.width/2,y:proxy.size.height/2)
        }
    }
}
