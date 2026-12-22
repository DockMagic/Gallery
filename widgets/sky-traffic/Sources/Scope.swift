import SwiftUI
import DockMagicKit

extension Color {
    static let phosphor = Color(red:1,green:0.69,blue:0.20)
    static let bright = Color(red:1,green:0.86,blue:0.55)
    static let paper = Color(red:1,green:0.947,blue:0.83)
    static let subdued = Color(red:0.79,green:0.715,blue:0.60)
    static let panel = Color(red:0.085,green:0.071,blue:0.055)
    static let wash = Color.phosphor.opacity(0.095)
}

struct ScopeGeometry {
    let center: CGPoint
    let radius: Double
    let big: Bool
    init(_ s: CGSize, big: Bool) {
        center = CGPoint(x:s.width/2,y:s.height/2)
        self.big = big
        radius = max(2,min(s.width,s.height)/2 - (big ? 29 : 1.5))
    }
    func pos(_ angle: Double, _ r: Double) -> CGPoint {
        CGPoint(x:center.x + r * cos(angle),y:center.y + r * sin(angle))
    }
    func location(_ offset: CGPoint, range: Double) -> CGPoint {
        let scale = (radius - (big ? 4 : 1.5)) / range
        return CGPoint(x:center.x + offset.x * scale, y:center.y + offset.y * scale)
    }
    func circle(_ r: Double) -> Path { disk(center,r) }
    func disk(_ p: CGPoint,_ r: Double) -> Path {
        Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r))
    }
    func line(_ a: CGPoint,_ b: CGPoint) -> Path {
        Path { $0.move(to:a); $0.addLine(to:b) }
    }
}

struct Dial: View {
    var big = true
    var body: some View {
        Canvas { ctx, size in
            let g = ScopeGeometry(size,big:big)
            let r = g.radius
            ctx.fill(g.circle(r),with:.radialGradient(Gradient(colors:[
                Color(red:0.225,green:0.147,blue:0.048),Color(red:0.119,green:0.084,blue:0.036),
                Color(red:0.16,green:0.105,blue:0.04)]),center:g.center,startRadius:0,endRadius:r))
            ctx.stroke(g.circle(r),with:.color(.phosphor.opacity(0.78)),lineWidth:big ? 1.3 : 1)
            let rings = big ? 4 : (r > 16 ? 3 : 2)
            for i in 1..<rings {
                ctx.stroke(g.circle(Double(i)*r/Double(rings)),with:.color(.phosphor.opacity(big ? 0.32 : 0.4)),lineWidth:0.8)
            }
            for i in 0..<(big ? 8 : 4) {
                let a = Double(i) * .pi / (big ? 4 : 2)
                ctx.stroke(g.line(g.pos(a,big ? 8 : 1),g.pos(a,r)),with:.color(.phosphor.opacity(0.24)),
                           style:StrokeStyle(lineWidth:0.8,dash:big && i%2 != 0 ? [3,5] : []))
            }
            if big {
                for i in 0..<120 {
                    let a = Double(i) * .pi / 60
                    let major = i % 5 == 0
                    ctx.stroke(g.line(g.pos(a,r+3),g.pos(a,r+(major ? 10 : 6))),
                               with:.color(.phosphor.opacity(major ? 0.8 : 0.4)),lineWidth:major ? 1.45 : 0.8)
                }
                for (i,s) in ["E","S","W","N"].enumerated() {
                    ctx.draw(Text(s).font(.system(size:12,weight:.bold,design:.monospaced))
                             .foregroundColor(i == 3 ? .bright : .subdued),at:g.pos(Double(i) * .pi / 2, r+20))
                }
                ctx.stroke(g.circle(5),with:.color(.bright),lineWidth:1.3)
            } else if r >= 16 {
                for i in 0..<12 {
                    let a = Double(i) * .pi / 6
                    ctx.stroke(g.line(g.pos(a,r-2),g.pos(a,r)),with:.color(.phosphor),lineWidth:1)
                }
            }
            ctx.fill(g.circle(big ? 1.8 : 1.2),with:.color(.bright))
        }
    }
}

struct Echoes: View {
    let face: Face
    var big = true
    let seconds: Double
    var body: some View {
        Canvas { ctx,size in
            let g = ScopeGeometry(size,big:big)
            let r = g.radius
            let angle = (seconds.truncatingRemainder(dividingBy:10) * .pi / 5) - 0.87
            let sweep = Path { path in
                path.move(to:g.center)
                path.addArc(center:g.center,radius:r,startAngle:.radians(angle - 1.25),
                            endAngle:.radians(angle),clockwise:false)
                path.closeSubpath()
            }
            ctx.fill(sweep,with:.conicGradient(Gradient(stops:[
                .init(color:.clear,location:0),.init(color:.phosphor.opacity(0.12),location:0.12),
                .init(color:.phosphor.opacity(0.46),location:0.2),.init(color:.clear,location:1)]),
                center:g.center,angle:.radians(angle-1.25)))
            let beam = g.line(g.center,g.pos(angle,r))
            ctx.stroke(beam,with:.color(.phosphor.opacity(0.24)),lineWidth:big ? 4 : 2.5)
            ctx.stroke(beam,with:.color(.bright),lineWidth:big ? 1.6 : 1.2)
            guard let town = face.book.town, let planes = face.book.report?.planes else { return }
            let now = face.old || face.preview ? face.book.report!.time : face.now
            let range = face.book.radius
            func draw(_ plane: Aircraft, selected: Bool) {
                let xy = plane.projected(from:town.point,now:now,radius:range)
                let point = g.location(xy,range:range)
                let lag = (angle - atan2(xy.y,xy.x) + 4 * .pi).truncatingRemainder(dividingBy:2 * .pi)
                let flash = max(0, 1 - lag/1.8)
                let color: Color = selected || flash > 0.5 ? .paper : .phosphor
                let dot = min(2.4,max(0.75,r*0.106))
                if !big {
                    if r > 9 { ctx.fill(g.disk(point,dot*1.65),with:.color(.phosphor.opacity(0.21+flash*0.3))) }
                    ctx.fill(g.disk(point,dot),with:.color(.bright))
                    return
                }
                if selected {
                    let trail = face.book.trails[plane.id] ?? []
                    var last: CGPoint?
                    for (index,p) in trail.enumerated() {
                        let mark = g.location(town.point.project(p),range:range)
                        let ink = Color.bright.opacity(0.25+0.7*Double(index+1)/Double(trail.count))
                        if let last { ctx.stroke(g.line(last,mark),with:.color(ink),lineWidth:1.8) }
                        ctx.fill(g.disk(mark,2.35),with:.color(ink))
                        last = mark
                    }
                    if let last {
                        ctx.stroke(g.line(last,point),with:.color(.bright),style:StrokeStyle(lineWidth:1.5,dash:[3,3]))
                    }
                    ctx.stroke(g.disk(point,11),with:.color(.bright),lineWidth:1.5)
                }
                ctx.fill(g.disk(point,10),with:.radialGradient(Gradient(colors:[.phosphor.opacity(0.28+flash*0.46),.clear]),
                                                            center:point,startRadius:2,endRadius:10))
                if let track = plane.track {
                    let a = track * Point.rad - .pi/2
                    func vertex(_ offset: Double, _ length: Double) -> CGPoint {
                        CGPoint(x:point.x+cos(a+offset)*length, y:point.y+sin(a+offset)*length)
                    }
                    let arrow = Path { p in
                        p.move(to:vertex(0,8))
                        p.addLine(to:vertex(2.42,7))
                        p.addLine(to:vertex(.pi,2))
                        p.addLine(to:vertex(-2.42,7))
                        p.closeSubpath()
                    }
                    ctx.stroke(arrow,with:.color(.panel),lineWidth:2)
                    ctx.fill(arrow,with:.color(color))
                } else {
                    ctx.fill(g.disk(point,3.8),with:.color(color))
                }
            }
            let followed = face.book.following
            for p in planes where p.id != followed { draw(p,selected:false) }
            if let followed, let p = planes.first(where:{$0.id == followed}) { draw(p,selected:true) }
        }
    }
}
