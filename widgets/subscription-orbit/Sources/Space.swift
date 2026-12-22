import SwiftUI
import DockMagicKit

extension Color {
    init(hex: UInt) {
        self.init(red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
    }
    static let ocean = Color(hex:0x04252C)
    static let deep = Color(hex:0x021C24)
    static let pool = Color(hex:0x10383E)
    static let rim = Color(hex:0x2B5155)
    static let foam = Color(hex:0xABCECA)
    static let ice = Color(hex:0xF1FFFA)
    static let tide = Color(hex:0x6DF2CD)
    static let gold = Color(hex:0xFFCB72)
}
extension Group {
    var color: Color {
        switch self {
        case .media: Color(hex:0xFF866B)
        case .tools: Color(hex:0xA899FF)
        case .health: Color(hex:0x62E2AA)
        case .learning: .gold
        case .home: Color(hex:0x95C7FF)
        case .storage: Color(hex:0x50D9F6)
        case .other: Color(hex:0xF893C2)
        }
    }
}
func oval(_ x: CGFloat,_ y: CGFloat,_ rx: CGFloat,_ ry: CGFloat) -> Path {
    Path(ellipseIn:CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2))
}

func stars(_ ctx: inout GraphicsContext,_ s: CGSize,_ time: Double) {
    for i in 0..<Int(s.width*s.height/1450)+5 {
        let x = CGFloat((i*83+11)%127)/127 * (s.width-10)+5
        let y = CGFloat((i*i*17+i*3+15)%97)/97 * (s.height-10)+5
        let a = 0.45 + 0.22*sin(time*0.9+Double(i))
        if i % 13 == 0 {
            let r: CGFloat = s.width > 120 ? 3.6 : 2
            var path = Path()
            path.move(to:.init(x:x,y:y-r))
            for j in 1...4 {
                let theta = CGFloat(j)*CGFloat.pi/2
                path.addQuadCurve(to:.init(x:x+r*sin(theta),y:y-r*cos(theta)),control:.init(x:x,y:y))
            }
            ctx.fill(path,with:.color(.ice.opacity(a+0.2)))
        } else {
            let r: CGFloat = i%3 == 0 ? 1 : 0.65
            ctx.fill(oval(x,y,r,r),with:.color(.foam.opacity(a)))
        }
    }
}

// Local coordinates give every planet its own cut-paper bands or craters.
func planet(_ ctx: GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ group: Group, ring: Bool = false, selected: Bool = false) {
    var g = ctx
    g.translateBy(x:p.x,y:p.y)
    g.rotate(by:.degrees(group == .tools ? 24 : -23))
    let color = group.color
    if selected {
        g.stroke(oval(0,0,r+5,r+5),with:.color(.ice),style:StrokeStyle(lineWidth:1.5,lineCap:.round,dash:[2,4]))
    }
    let disk = oval(0,0,r,r)
    let band = oval(0,0,1.48*r,0.29*r)
    let width = max(1.2,r*0.13)
    if ring { g.stroke(band,with:.color(.gold),lineWidth:width) }
    g.fill(disk,with:.color(color))
    if r >= 5 {
        var detail = g
        detail.clip(to:disk)
        if group == .health || group == .storage || group == .other {
            for (x,y,d) in [(-0.37,-0.38,0.25),(0.04,-0.58,0.11),(0.44,0.23,0.19),(-0.34,0.5,0.1)] {
                detail.fill(oval(r*x,r*y,r*d,r*d),with:.color(.deep.opacity(0.17)))
            }
        } else {
            for (y,h) in [(-0.56,0.19),(-0.27,0.07),(0.41,0.24)] {
                detail.fill(Path(CGRect(x:-r,y:r*y,width:2*r,height:r*h)),with:.color(.white.opacity(0.32)))
            }
        }
        detail.translateBy(x:-0.22*r,y:-0.22*r)
        var moon = disk
        moon.addPath(oval(r*0.22,r*0.22,r,r))
        detail.fill(moon,with:.color(.deep.opacity(0.16)),style:FillStyle(eoFill:true))
    }
    if ring {
        g.clip(to:Path(CGRect(x:-2*r,y:0,width:4*r,height:r)))
        g.stroke(band,with:.color(.gold),lineWidth:width)
    }
}

func wallet(_ ctx: GraphicsContext, _ p: CGPoint, _ w: CGFloat) {
    var g = ctx
    g.translateBy(x:p.x,y:p.y)
    g.scaleBy(x:w/50,y:w/50)
    func box(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ radius:CGFloat,_ color:Color) {
        g.fill(Path(roundedRect:CGRect(x:x,y:y,width:width,height:height),cornerRadius:radius),with:.color(color))
    }
    box(-25,-16,46,34,6,Color(hex:0x259787))
    g.rotate(by:.degrees(-17))
    box(-15,-18,33,19,3,.gold)
    g.rotate(by:.degrees(17))
    box(-25,-11,47,31,5,.tide)
    box(6,-6,20,19,5,Color(hex:0x136565))
    g.fill(oval(13,3,3,3),with:.color(.ice))
    box(-19,12,13,2,1,Color(hex:0x229880))
}

struct Emblem: View {
    let size: CGFloat
    var group: Group = .media
    var body: some View {
        Canvas { ctx,s in planet(ctx,.init(x:s.width/2,y:s.height/2),s.width*0.32,group,ring:group == .media) }
            .frame(width:size,height:size)
    }
}

struct Spot {
    let plan: Plan
    let theta, radius, distance: CGFloat
    func center(_ size: CGSize,_ t: Double) -> CGPoint {
        let a = theta + 0.035*sin(t*0.47+theta)
        return .init(x:size.width/2 + (size.width/2-39)*distance*cos(a),
                     y:size.height/2 + (size.height/2-33)*distance*sin(a))
    }
    static func layout(_ plans: [Plan],peak: Int,today: Day,size: CGSize) -> [Spot] {
        var spots: [Spot] = []
        var crowded = false
        for (i,plan) in plans.enumerated() {
            let ratio = Double(plan.annual)/Double(max(1,peak))
            let radius = 8 + 15 * sqrt(ratio)
            let days = Double(max(0,today.until(plan.next(today))))
            let inner = max(0.46,min(0.72,52/(size.height/2-33)))
            let distance = inner + (1-inner) * days / (days+15)
            var best: Spot?
            var score = -Double.infinity
            for step in 0..<72 {
                let a = -0.68 + Double(i)*2.4 + Double(step)*Double.pi/36
                let spot = Spot(plan:plan,theta:a,radius:radius,distance:distance)
                let p = spot.center(size,0)
                var gap = hypot(p.x-size.width/2,p.y-size.height/2) - radius - 8
                for old in spots {
                    let q = old.center(size,0)
                    gap = min(gap,hypot(p.x-q.x,p.y-q.y) - old.radius - radius)
                }
                if gap > score { score = gap; best = spot }
                if gap > 33 { break }
            }
            if score < 23 { crowded = true }
            if let best { spots.append(best) }
        }
        guard crowded else { return spots }

        // With a cluster of near-identical dates, reserve four sectors above
        // and four below the wallet. Later plans take the wider outer slots.
        let inner = max(0.59,min(0.84,50/(size.height/2-33)))
        return plans.enumerated().map { i,plan in
            let days = Double(max(0,today.until(plan.next(today))))
            let distance = inner + (1-inner) * days / (days+15)
            let x = (i < 4 ? 0.26 : 0.78) * (i%2 == 0 ? 1.0 : -1.0)
            let theta = acos(x) * ([0,3,5,6].contains(i) ? -1.0 : 1.0)
            let radius = 7 + 11 * sqrt(Double(plan.annual)/Double(max(1,peak)))
            return Spot(plan:plan,theta:theta,radius:radius,distance:distance)
        }
    }
}

struct Sky: View {
    let c: PopupContext
    let plans: [Plan]
    let peak: Int
    let today: Day
    let selected: UUID?
    var choose: (UUID) -> Void
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let spots = Spot.layout(plans,peak:peak,today:today,size:size)
            DMAnimation(c,fps:10) { time in
                ZStack {
                    Canvas { ctx,s in
                        stars(&ctx,s,time)
                        let x = s.width/2, y = s.height/2
                        for d in [0.43,0.62,0.81,1.0] {
                            ctx.stroke(oval(x,y,(x-39)*d,(y-33)*d),with:.color(.foam.opacity(0.2)),lineWidth:1)
                        }
                        if let focus = spots.first(where:{ $0.plan.id == selected }) {
                            let d = focus.distance
                            ctx.stroke(oval(x,y,(x-39)*d,(y-33)*d),with:.color(focus.plan.group.color.opacity(0.58)),lineWidth:1.5)
                        }
                        wallet(ctx,.init(x:x,y:y),49)
                        for spot in spots {
                            planet(ctx,spot.center(s,time),spot.radius,spot.plan.group,ring:spot.plan.group == .media,selected:spot.plan.id == selected)
                        }
                    }
                    ForEach(spots,id:\.plan.id) { spot in
                        let width = max(30,spot.radius*2+6)
                        Button { choose(spot.plan.id) } label: {
                            Color.clear.frame(width:width,height:width).contentShape(Circle())
                        }.buttonStyle(.plain).accessibilityLabel(spot.plan.name).help(spot.plan.name)
                            .position(spot.center(size,time))
                    }
                }
            }
        }.background(Color.deep,in:RoundedRectangle(cornerRadius:20))
    }
}

struct WelcomeArt: View {
    let c: PopupContext
    var body: some View {
        DMAnimation(c,fps:10) { time in
            Canvas { ctx,s in
                stars(&ctx,s,time)
                ctx.translateBy(x:s.width/2,y:s.height/2)
                ctx.rotate(by:.degrees(-13))
                for d in [0.76,1.0] {
                    ctx.stroke(oval(0,0,166*d,74*d),with:.color(.foam.opacity(0.25)),lineWidth:1)
                }
                let a = 0.12*sin(time*0.4)
                planet(ctx,.init(x:166*cos(a-0.41),y:74*sin(a-0.41)),18,.tools)
                planet(ctx,.init(x:126*cos(a+3.8),y:56*sin(a+3.8)),13,.storage)
                planet(ctx,.init(x:166*cos(a+2.3),y:74*sin(a+2.3)),9,.health)
                ctx.rotate(by:.degrees(13))
                planet(ctx,.init(x:0,y:3*sin(time*0.55)),53,.media,ring:true)
            }
        }.frame(height:226)
    }
}
