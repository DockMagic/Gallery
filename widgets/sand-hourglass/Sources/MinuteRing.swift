import SwiftUI

struct MinuteRing: View {
    let minutes: Int
    let editable: Bool
    let select: (Int) -> Void
    @State private var tracking = false
    static let center = CGPoint(x:165, y:165)
    static let radius = 147.0
    static func point(_ minute: Int, _ r: Double) -> CGPoint {
        let a = Dial.degrees(minute) * .pi/180
        return CGPoint(x:165+r*sin(a), y:165-r*cos(a))
    }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g, _ in
                func arc(_ end: Int) -> Path {
                    Path { p in
                        p.addArc(center:Self.center, radius:Self.radius, startAngle:.degrees(-225),
                                 endAngle:.degrees(Dial.degrees(end)-90),clockwise:false)
                    }
                }
                let track = arc(60)
                g.shine(track.applying(CGAffineTransform(translationX:0,y:1.5)), .white.opacity(0.92), 10)
                g.shine(track, Color(0x866c4b), 9)
                g.shine(track, Color(0xc9bba5), 7.5)
                g.shine(track, Color(0xe4d9c5), 4)
                if minutes > 1 {
                    let mark = arc(minutes)
                    g.shine(mark, Color(0x784115), 9)
                    g.stroke(mark, with:.linearGradient(Gradient(colors: MaterialArt.brass),
                               startPoint:CGPoint(x:0,y:250),endPoint:CGPoint(x:330,y:50)),
                             style:StrokeStyle(lineWidth:7.5,lineCap:.round))
                    g.shine(mark.applying(CGAffineTransform(translationX:0,y:-1)), Color(0xffedaa).opacity(0.72), 1.6)
                }
                for n in 1...60 {
                    let big = n == 1 || n%10 == 0
                    let tick = Path { p in
                        p.move(to:Self.point(n,136))
                        p.addLine(to:Self.point(n,big ? 126 : n%5 == 0 ? 129 : 132))
                    }
                    g.shine(tick, Color.walnut.opacity(big ? 1 : 0.66),big ? 1.7 : 1)
                    if big {
                        g.draw(Text(String(n)).font(.system(size:13,weight:.semibold,design:.rounded)).foregroundColor(.walnut),
                               at:Self.point(n,113))
                    }
                }
            }
            Circle()
                .fill(AngularGradient(colors: MaterialArt.brass,center:.center))
                .overlay(Circle().strokeBorder(Color(0x7f4d20),lineWidth:1))
                .overlay(Circle().fill(RadialGradient(colors:[Color(0xffedb4),Color(0xd59840),Color(0x71411b)],center:.topLeading,startRadius:2,endRadius:25)).padding(3))
                .overlay(Circle().strokeBorder(.white.opacity(0.63)).padding(3))
                .overlay(Circle().fill(Color(0x74491e)).frame(width:5,height:5).shadow(color:.white,radius:0.5,y:1))
                .frame(width:28,height:28)
                .shadow(color:.black.opacity(0.38),radius:2,y:2)
                .scaleEffect(tracking ? 1.12 : 1)
                .position(Self.point(minutes,Self.radius))
        }
        .frame(width:330,height:289)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0).onChanged { v in
            let x = v.startLocation.x-165, y = v.startLocation.y-165
            guard editable, hypot(x,y) > 112, abs(atan2(x,-y)) < 2.55 else { return }
            tracking = true
            select(Dial.minutes(x:v.location.x-165, y:v.location.y-165, previous:minutes))
        }.onEnded { _ in tracking = false })
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Timer duration")
        .accessibilityValue("\(minutes) minutes")
        .accessibilityAdjustableAction { direction in
            if editable { select(minutes + (direction == .increment ? 1 : -1)) }
        }
        .help(editable ? "Drag the brass ring to set 1 to 60 minutes" : "Reset the timer to change the duration")
    }
}
