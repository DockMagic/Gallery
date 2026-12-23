import SwiftUI

extension Color {
    static let ink = Color(red:0.075,green:0.175,blue:0.26)
    static let sea = Color(red:0.035,green:0.405,blue:0.405)
    static let vermilion = Color(red:0.74,green:0.205,blue:0.15)
    static let paper = Color(red:1,green:0.966,blue:0.87)
    static let kraft = Color(red:0.845,green:0.745,blue:0.578)
    static let blueMail = Color(red:0.07,green:0.305,blue:0.54)
    static let coral = Color(red:1,green:0.565,blue:0.407)
    static let desk = LinearGradient(colors:[Color(red:0.13,green:0.285,blue:0.38),.ink,Color(red:0.045,green:0.1,blue:0.18)],startPoint:.topLeading,endPoint:.bottomTrailing)
}
extension Status {
    var color: Color {
        switch self {
        case .waiting: .blueMail
        case .rejected: .vermilion
        case .accepted: .sea
        case .withdrawn: .ink
        }
    }
}
func serif(_ size: CGFloat) -> Font { .system(size:size,weight:.bold,design:.serif) }
func type(_ size: CGFloat) -> Font { .system(size:size,weight:.semibold,design:.monospaced) }
func polygon(_ pts: [CGPoint]) -> Path {
    Path { p in p.addLines(pts); p.closeSubpath() }
}
func stripes(_ g: inout GraphicsContext, width: CGFloat, depth: CGFloat, step: CGFloat) {
    for i in -1...Int(width/step)+1 {
        let x = CGFloat(i)*step
        g.fill(polygon([CGPoint(x:x,y:depth),CGPoint(x:x+step*0.65,y:depth),
                        CGPoint(x:x+step*0.65+depth*0.65,y:0),CGPoint(x:x+depth*0.65,y:0)]),
               with:.color(i.isMultiple(of:2) ? .vermilion : .blueMail))
    }
}
struct BorderTape: View {
    var body: some View {
        Canvas { g,s in stripes(&g,width:s.width,depth:s.height,step:17) }.clipped()
    }
}
let inks: [Color] = [.ink,.vermilion,.sea,.blueMail,Color(red:0.96,green:0.61,blue:0.12)]
func paintStamp(_ g: inout GraphicsContext, stamp: Stamp?, miniature: Bool) {
    // Square postage with punched margins and a recessed image.
    var edge = Path(CGRect(x:0,y:0,width:100,height:100))
    if !miniature {
        for i in 0..<9 {
            let v = CGFloat(i)*11+6
            for pt in [CGPoint(x:v,y:0),CGPoint(x:v,y:100),CGPoint(x:0,y:v),CGPoint(x:100,y:v)] {
                edge.addEllipse(in:CGRect(x:pt.x-3,y:pt.y-3,width:6,height:6))
            }
        }
    }
    g.clip(to:Path(CGRect(x:0,y:0,width:100,height:100)))
    g.fill(edge,with:.color(.paper),style:FillStyle(eoFill:true))
    g.stroke(edge,with:.color(.kraft),lineWidth:1)
    let frame = CGRect(x:9,y:9,width:82,height:82)
    g.clip(to:Path(frame))
    if let stamp {
        g.fill(Path(frame),with:.color(.white.opacity(0.55)))
        g.stroke(Path(frame),with:.color(.blueMail.opacity(0.55)),lineWidth:2)
        for s in stamp.strokes {
            let pts = s.points.map { CGPoint(x:9+82*$0.x,y:9+82*$0.y) }
            let color = inks.indices.contains(s.color) ? inks[s.color] : .ink
            if let a = pts.first {
                g.fill(Path(ellipseIn:CGRect(x:a.x-1.5,y:a.y-1.5,width:3,height:3)),with:.color(color))
                g.stroke(Path { $0.addLines(pts) },with:.color(color),style:StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
            }
        }
    } else {
        g.fill(Path(frame),with:.color(.coral))
        g.fill(Path(ellipseIn:CGRect(x:46,y:19,width:34,height:34)),with:.color(.paper))
        g.fill(polygon([.init(x:5,y:70),.init(x:37,y:34),.init(x:66,y:69),.init(x:92,y:45),.init(x:93,y:92),.init(x:5,y:92)]),with:.color(.sea))
        g.fill(polygon([.init(x:2,y:54),.init(x:46,y:80),.init(x:91,y:59),.init(x:91,y:91),.init(x:2,y:91)]),with:.color(.ink))
        g.fill(polygon([.init(x:27,y:45),.init(x:37,y:34),.init(x:46,y:45),.init(x:38,y:42),.init(x:34,y:46)]),with:.color(.paper))
    }
}
struct Postage: View {
    var stamp: Stamp?
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/100,y:s.height/100)
            paintStamp(&g,stamp:stamp,miniature:false)
        }.aspectRatio(1,contentMode:.fit).shadow(color:.ink.opacity(0.25),radius:1,y:2)
    }
}

struct Envelope: View {
    var stamp: Stamp?
    var status: Status = .waiting
    var spread: CGFloat = 1
    var overdue = false
    var body: some View {
        Canvas { g,s in
            let tiny = s.width < 40
            g.scaleBy(x:s.width/150,y:s.height/100)
            let shape = Path(roundedRect:CGRect(x:1,y:1,width:148,height:96),cornerRadius:6)
            g.fill(Path(roundedRect:CGRect(x:1,y:4,width:148,height:96),cornerRadius:6),with:.color(.kraft))
            g.clip(to:shape)
            g.fill(shape,with:.linearGradient(Gradient(colors:[.paper,.kraft]),startPoint:.zero,endPoint:.init(x:0,y:95)))
            if s.width < 23 && status == .waiting && !overdue {
                // Keep the flap, two broad stripes and a solid postage square at 1x.
                g.fill(Path(CGRect(x:0,y:0,width:150,height:97)),with:.color(.paper))
                for i in 0..<4 {
                    let x = CGFloat(i)*39
                    g.fill(polygon([.init(x:x,y:95),.init(x:x+24,y:95),.init(x:x+33,y:79),.init(x:x+9,y:79)]),
                           with:.color(i.isMultiple(of:2) ? .blueMail : .vermilion))
                }
                var crease = Path()
                crease.addLines([.init(x:0,y:6),.init(x:75,y:61),.init(x:150,y:6)])
                g.stroke(crease,with:.color(.ink.opacity(0.83)),lineWidth:13)
                g.fill(Path(CGRect(x:101,y:6,width:39,height:39)),with:.color(.vermilion))
                return
            }
            let bottom = polygon([.init(x:0,y:97),.init(x:75,y:35),.init(x:150,y:97)])
            g.fill(bottom,with:.color(.paper))
            g.stroke(bottom,with:.color(.ink.opacity(0.28)),lineWidth:tiny ? 4 : 1.6)
            var flap = Path()
            flap.move(to:.zero)
            flap.addLine(to:.init(x:67,y:57))
            flap.addQuadCurve(to:.init(x:83,y:57),control:.init(x:75,y:64))
            flap.addLine(to:.init(x:150,y:0))
            flap.closeSubpath()
            g.stroke(flap,with:.color(.ink.opacity(0.36)),style:StrokeStyle(lineWidth:tiny ? 12 : 6,lineJoin:.round))
            g.fill(flap,with:.linearGradient(Gradient(colors:[.white,.paper,Color(red:0.94,green:0.85,blue:0.69)]),startPoint:.zero,endPoint:.init(x:30,y:70)))
            for i in 0..<4 {
                var rail = g
                rail.translateBy(x:[0,150,150,0][i],y:[0,0,97,97][i])
                rail.rotate(by:.degrees(Double(i)*90))
                let depth: CGFloat = tiny ? 10 : 6.5
                let w: CGFloat = i.isMultiple(of:2) ? 150 : 97
                rail.fill(Path(CGRect(x:0,y:0,width:w,height:depth)),with:.color(.paper))
                stripes(&rail,width:w,depth:depth,step:tiny ? 26 : 16)
            }
            var detail = g
            detail.translateBy(x:tiny ? 96 : 102,y:10)
            detail.rotate(by:.degrees(5))
            let scale: CGFloat = tiny ? 0.44 : 0.38
            detail.scaleBy(x:scale,y:scale)
            detail.fill(Path(CGRect(x:-2,y:1,width:104,height:104)),with:.color(.ink.opacity(0.4)))
            paintStamp(&detail,stamp:stamp,miniature:tiny)
            if !tiny || overdue || status != .waiting {
                g.translateBy(x:40,y:39)
                g.rotate(by:.degrees(-13))
                let color: Color = overdue ? .vermilion : status.color
                // Most ink lies inside the double ring, then the waves reach the stamp.
                let radius = 82 * spread * spread
                g.clip(to:Path(ellipseIn:CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius)))
                for r: CGFloat in [18,24] {
                    g.stroke(Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r)),with:.color(color.opacity(0.86)),lineWidth:tiny ? 5 : 2.8)
                }
                if !tiny {
                    for y: CGFloat in [-9,0,9] {
                        var wave = Path()
                        wave.move(to:.init(x:27,y:y))
                        wave.addCurve(to:.init(x:79,y:y),control1:.init(x:44,y:y-14),control2:.init(x:61,y:y+14))
                        g.stroke(wave,with:.color(color.opacity(0.7)),lineWidth:2.8)
                    }
                }
                let icon = overdue ? "!" : status == .accepted ? "✓" : status == .rejected ? "×" : status == .withdrawn ? "↩" : "★"
                g.draw(Text(icon).font(.system(size:26,weight:.heavy)).foregroundColor(color),at:.zero)
            }
        }.aspectRatio(1.5,contentMode:.fit)
    }
}
struct MailStack: View {
    let letters: [Letter]
    let stamp: Stamp?
    var urgent = false
    var body: some View {
        ZStack {
            if letters.count >= 3 {
                Envelope().rotationEffect(.degrees(10)).offset(y:-2)
            }
            if letters.count >= 2 {
                Envelope().rotationEffect(.degrees(2)).shadow(color:.black.opacity(0.4),radius:1,y:1)
            }
            Envelope(stamp:stamp,overdue:urgent).rotationEffect(.degrees(-8)).shadow(color:.black.opacity(0.4),radius:1,y:2)
        }
        .aspectRatio(1.5,contentMode:.fit)
    }
}

struct FlyingLetter: View, Animatable {
    let flight: Delivery
    let start, end: CGPoint
    let width, lift: CGFloat
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        let p = min(1,max(0,progress/0.7))
        let distance = p*p*(3-2*p)
        let t = flight.incoming ? 1-distance : distance
        let arc = sin(.pi*t)
        let spread = min(1,max(0,(progress-0.7)/0.3))
        Envelope(stamp:flight.stamp,status:flight.status,spread:spread)
            .frame(width:width,height:width/1.5)
            .shadow(color:.black.opacity(0.35),radius:1,y:1)
            .rotationEffect(.degrees(-8 - 21*arc + 14*t))
            .scaleEffect(1 - 0.38*t)
            .position(x:start.x+(end.x-start.x)*t,y:start.y+(end.y-start.y)*t-lift*arc)
    }
}
struct MailFlight: View {
    let flight: Delivery
    let start,end: CGPoint
    let width,lift: CGFloat
    @State private var elapsed: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        FlyingLetter(flight:flight,start:start,end:end,width:width,lift:lift,progress:reduce ? 1 : elapsed)
            .task {
                if !reduce { withAnimation(.linear(duration:1)) { elapsed = 1 } }
                try? await Task.sleep(for:.milliseconds(reduce ? 650 : flight.incoming ? 1300 : 720))
                if !Task.isCancelled && PostOffice.shared.flight?.id == flight.id {
                    PostOffice.shared.flight = nil
                }
            }
            .allowsHitTesting(false)
    }
}
