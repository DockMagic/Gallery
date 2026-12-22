import SwiftUI
import DockMagicKit

let beam = Color(red:0.32,green:1,blue:0.63)
let ice = Color(red:0.83,green:1,blue:0.88)
let dim = Color(red:0.54,green:0.76,blue:0.64)
let ink = Color(red:0.012,green:0.055,blue:0.042)
let amber = Color(red:1,green:0.82,blue:0.4)
func mono(_ s:Double,_ w:Font.Weight = .medium) -> Font { .system(size:s,weight:w,design:.monospaced) }

struct GlobeRotation {
    struct Coast {
        static let duration = 1.5
        let origin: PointLL
        let started: TimeInterval
        let velocity: CGSize
        let radius: Double

        var end: TimeInterval { started + Self.duration }
        func position(at time: TimeInterval) -> PointLL {
            // Integrate the release velocity as it falls quadratically to zero.
            let remaining = min(1, max(0, (end - time) / Self.duration))
            let travel = Self.duration * (1 - remaining * remaining * remaining) / 3
            return origin.moved(dx: velocity.width * travel, dy: velocity.height * travel, radius: radius)
        }
    }

    private(set) var manual: PointLL?
    private(set) var coast: Coast?
    private var anchor: PointLL?

    mutating func stop(at time: TimeInterval) {
        if let coast { manual = coast.position(at: time) }
        coast = nil
    }

    mutating func drag(from following: PointLL, by offset: CGSize, radius: Double, at time: TimeInterval) {
        if anchor == nil {
            stop(at: time)
            anchor = manual ?? following
        }
        guard let anchor, manual != nil || hypot(offset.width, offset.height) >= 2 else { return }
        manual = anchor.moved(dx: offset.width, dy: offset.height, radius: radius)
    }

    mutating func release(velocity: CGSize, radius: Double, at time: TimeInterval, reduceMotion: Bool) {
        defer { anchor = nil }
        let speed = hypot(velocity.width, velocity.height)
        guard let manual, anchor != nil, !reduceMotion, speed.isFinite, speed >= 55, radius > 0 else { return }
        // Bound a fast fling to about a third of a turn, independent of popup size.
        let scale = min(1, 3.5 * radius / speed)
        let limited = CGSize(width: velocity.width * scale, height: velocity.height * scale)
        let motion = Coast(origin: manual, started: time, velocity: limited, radius: radius)
        if motion.position(at: motion.end) != manual { coast = motion }
    }
}

struct Vector {
    let x,y,z: Double
    init(_ p: PointLL) {
        let a=p.lat * .pi/180, b=p.lon * .pi/180
        x=cos(a)*sin(b); y=sin(a); z=cos(a)*cos(b)
    }
}
struct Lens {
    let center: CGPoint
    let radius, ca, sa, cb, sb: Double
    init(_ focus:PointLL, _ size:CGSize, small:Bool = false) {
        let a=focus.lat * .pi/180, b=focus.lon * .pi/180
        ca=cos(a); sa=sin(a); cb=cos(b); sb=sin(b)
        center=CGPoint(x:size.width/2,y:size.height/2)
        radius=min(size.width,size.height)/2 * (small ? 0.85:0.875)
    }
    func project(_ v:Vector) -> CGPoint? {
        let depth=v.z*cb+v.x*sb
        guard depth*ca+v.y*sa >= -0.00001 else {return nil}
        return CGPoint(x:center.x+radius*(v.x*cb-v.z*sb),y:center.y+radius*(depth*sa-v.y*ca))
    }
    func polar(_ angle:Double,_ r:Double) -> CGPoint {
        CGPoint(x:center.x+cos(angle)*r,y:center.y+sin(angle)*r)
    }
    func path(_ lines:[[Vector]]) -> Path {
        Path { p in
            for line in lines {
                var pen=false
                for v in line {
                    guard let pt=project(v) else {pen=false;continue}
                    if pen {p.addLine(to:pt)} else {p.move(to:pt)}
                    pen=true
                }
            }
        }
    }
}
enum Atlas {
    static func grid(_ d:Int) -> [[Vector]] {
        var lines=[[Vector]]()
        for x in stride(from:-180,to:180,by:d) {
            lines.append(stride(from:-90,through:90,by:3).map {Vector(PointLL(Double($0),Double(x)))})
        }
        for y in stride(from:-90+d,to:90,by:d) {
            lines.append(stride(from:-180,through:180,by:3).map {Vector(PointLL(Double(y),Double($0)))})
        }
        return lines
    }
    static let coarse = grid(30)
    static let fine = grid(15)
    static let land = parse(DMResources.data("Coasts.json") ?? Data())
    static func parse(_ data: Data) -> (edges:[[Vector]],dots:[Vector]) {
        var edges=[[Vector]](),dots=[Vector]()
        for row in ((try? JSONDecoder().decode([String].self,from:data)) ?? []) {
            let points = row.split(separator:" ").compactMap { pair -> PointLL? in
                let field=pair.split(separator:",")
                guard field.count==2, let x=Double(field[0]),let y=Double(field[1]) else {return nil}
                return PointLL(y,x)
            }
            guard let first=points.first else {continue}
            let segments=zip(points,points.dropFirst()+[first])
            var line=[Vector]()
            for (a,b) in segments {
                let n=max(1,Int(max(abs(a.lon-b.lon),abs(a.lat-b.lat))))
                for i in 0..<n {
                    let t=Double(i)/Double(n)
                    line.append(Vector(PointLL(a.lat+t*(b.lat-a.lat),a.lon+t*(b.lon-a.lon))))
                }
            }
            edges.append(line+[Vector(first)])
            for y in stride(from:-56.0,to:84,by:1.65) {
                let hits=segments.compactMap { a,b -> Double? in
                    guard (a.lat>y) != (b.lat>y) else {return nil}
                    return a.lon+(y-a.lat)*(b.lon-a.lon)/(b.lat-a.lat)
                }.sorted()
                let step=1.65/cos(y * .pi/180)
                for i in stride(from:1,to:hits.count,by:2) {
                    for x in stride(from:ceil(hits[i-1]/step)*step,to:hits[i],by:step) {
                        dots.append(Vector(PointLL(y,x)))
                    }
                }
            }
        }
        return (edges,dots)
    }
}
func circle(_ c:CGPoint,_ r:Double) -> Path {
    Path(ellipseIn:CGRect(x:c.x-r,y:c.y-r,width:r*2,height:r*2))
}
func line(_ p:CGPoint,_ q:CGPoint) -> Path {
    Path { $0.move(to:p);$0.addLine(to:q) }
}

struct Globe: View {
    let focus:PointLL
    var track:Track?
    var home:City?
    var small=false
    var age=0
    var body: some View {
        Canvas { g, size in
            let l=Lens(focus,size,small:small), r=l.radius, c=l.center
            let disk=circle(c,r)
            if !small {
                for i in 0..<125 {
                    let pt=CGPoint(x:Double((i*127+39)%241)/241*size.width,y:Double((i*i*31+3)%263)/263*size.height)
                    g.fill(circle(pt,i%7==0 ? 1:0.6),with:.color(beam.opacity(i%3==0 ? 0.5:0.22)))
                }
                for i in 0..<120 {
                    let a=Double(i) * .pi/60, major=i%10==0
                    g.stroke(line(l.polar(a,r+6),l.polar(a,r+(major ? 12:8.5))),with:.color(beam.opacity(major ? 0.7:0.32)),lineWidth:major ? 1.4:0.7)
                }
                for i in 0..<4 {
                    let a=Double(i) * .pi/2
                    g.stroke(line(l.polar(a,r-5),l.polar(a,r+10)),with:.color(beam),lineWidth:1.3)
                }
                g.stroke(disk,with:.color(beam.opacity(0.06)),lineWidth:10)
            }
            g.fill(disk,with:.radialGradient(Gradient(colors:[ink,Color(red:0.018,green:0.13,blue:0.092),Color(red:0.02,green:0.23,blue:0.14)]),center:c,startRadius:0,endRadius:r))
            if !small {
                let land=Atlas.land
                var dots=Path()
                for v in land.dots {
                    if let pt=l.project(v) {dots.addEllipse(in:CGRect(x:pt.x-0.76,y:pt.y-0.76,width:1.52,height:1.52))}
                }
                g.fill(dots,with:.color(beam.opacity(0.55)))
                g.stroke(l.path(land.edges),with:.color(beam.opacity(0.83)),lineWidth:1.05)
            }
            g.stroke(l.path(small ? Atlas.coarse:Atlas.fine),with:.color(beam.opacity(small ? 0.75:0.31)),lineWidth:small ? 0.75:0.58)
            g.stroke(disk,with:.color(beam.opacity(0.9)),lineWidth:small ? 1:1.25)
            guard !small else {return}
            if let track {
                for (a,b) in zip(track.fixes,track.fixes.dropFirst()) {
                    let brightness=exp(-Double(track.latest.timestamp-b.timestamp+min(age,1200))/465)
                    let delta=(b.longitude-a.longitude+540).truncatingRemainder(dividingBy:360)-180
                    let pts=(0...6).map { i -> Vector in
                        let f=Double(i)/6
                        return Vector(PointLL(a.latitude+(b.latitude-a.latitude)*f,a.longitude+delta*f))
                    }
                    let path=l.path([pts])
                    for width in [10.0,5,2.2] {
                        g.stroke(path,with:.color((width<3 ? ice:beam).opacity(brightness*(width<3 ? 1:0.16))),style:StrokeStyle(lineWidth:width,lineCap:.round))
                    }
                    if let pt=l.project(Vector(a.point)) {
                        g.fill(circle(pt,2.2),with:.color(ice.opacity(brightness)))
                    }
                }
            }
            if let home,let p=l.project(Vector(home.point)) {
                let mark=Path { path in
                    path.move(to:CGPoint(x:p.x,y:p.y-5))
                    path.addLine(to:CGPoint(x:p.x+5,y:p.y))
                    path.addLine(to:CGPoint(x:p.x,y:p.y+5))
                    path.addLine(to:CGPoint(x:p.x-5,y:p.y))
                    path.closeSubpath()
                }
                g.fill(mark,with:.color(ink))
                g.stroke(mark,with:.color(amber),lineWidth:1.8)
            }
        }
    }
}

struct Pulse:View {
    let t: Double
    var near=false
    var stale=false
    var body:some View {
        Canvas { g,s in
            let p=CGPoint(x:s.width/2,y:s.height/2),r=s.width/2
            let f=(0.5+0.5*cos(t*3.2)), color=stale ? amber:beam
            g.fill(circle(p,r),with:.radialGradient(Gradient(colors:[color.opacity(0.85),color.opacity(0)]),center:p,startRadius:0,endRadius:r))
            g.stroke(circle(p,r*(0.55+0.15*f)),with:.color(color.opacity(0.95-0.52*f)),lineWidth:1.2)
            g.fill(circle(p,r*0.36+0.5),with:.color(ink))
            g.fill(circle(p,r*(0.29+0.055*f)),with:.color((stale ? amber:ice).opacity(0.76+f*0.24)))
            g.fill(circle(p,r*0.19),with:.color(ice))
            if near {
                for i in 0..<12 {
                    let a=Double(i) * .pi/6
                    let d=r*(0.65+0.15*f)
                    let q=CGPoint(x:p.x+d*cos(a),y:p.y+d*sin(a))
                    g.stroke(line(q,CGPoint(x:q.x+4*cos(a),y:q.y+4*sin(a))),with:.color(amber),lineWidth:1.7)
                }
            }
        }
    }
}
