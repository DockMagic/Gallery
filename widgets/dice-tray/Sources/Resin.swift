import SwiftUI
import simd

extension Color {
    init(ink: Int, alpha: Double = 1) {
        self.init(red: Double((ink>>16)&255)/255, green: Double((ink>>8)&255)/255, blue: Double(ink&255)/255, opacity: alpha)
    }
    static let cream = Color(ink:0xffefd1)
    static let brass = Color(ink:0xffd48a)
    static let blush = Color(ink:0xe9c1b8)
    static let wine = Color(ink:0x370f19)
}

func polygon(_ points: [CGPoint]) -> Path {
    Path { path in
        if let first = points.first {
            path.move(to:first)
            for p in points.dropFirst() { path.addLine(to:p) }
            path.closeSubpath()
        }
    }
}

typealias Vertex = SIMD3<Double>
struct Solid {
    static let library = Dictionary(uniqueKeysWithValues:kinds.map { ($0,Solid($0)) })
    let vertices: [Vertex]
    let faces: [[Int]]
    let normals: [Vertex]
    let colors: [Color]

    init(_ sides: Int) {
        let a = (1+sqrt(5.0))/2
        let signs = [-1.0,1.0]
        var v = [Vertex]()
        for x in signs {
            for y in signs {
                if [4,6,12].contains(sides) {
                    for z in signs where sides != 4 || x*y*z > 0 { v.append(Vertex(x,y,z)) }
                }
                if sides == 20 || sides == 12 || sides == 8 {
                    let b = sides == 12 ? 1/a : 1
                    let p = Vertex(0,x*b,y*a)
                    if sides != 8 { v += [p,Vertex(p.z,p.x,p.y),Vertex(p.y,p.z,p.x)] }
                }
            }
            if sides == 8 { v += [Vertex(x,0,0),Vertex(0,x,0),Vertex(0,0,x)] }
            if sides == 10 { v.append(Vertex(0,0,x*1.16)) }
        }
        if sides == 10 {
            let h = 1.16*(1-cos(Double.pi/5))/(1+cos(Double.pi/5))
            for i in 0..<10 {
                let angle = Double(i)*Double.pi/5
                v.append(Vertex(cos(angle),sin(angle),i%2 == 0 ? h : -h))
            }
        }
        let scale = v.map { simd_length($0) }.max()!
        v = v.map { $0/scale }
        // Each supporting plane gives one face, including non-triangular faces.
        var groups = [[Int]]()
        var ns = [Vertex]()
        for i in v.indices {
            for j in (i+1)..<v.count {
                for k in (j+1)..<v.count {
                    var n = simd_normalize(simd_cross(v[j]-v[i],v[k]-v[i]))
                    if simd_dot(n,v[i]) < 0 { n = -n }
                    let dots = v.map { simd_dot(n,$0-v[i]) }
                    guard !dots.contains(where: { $0 > 1e-6 }) else { continue }
                    let ids = v.indices.filter { abs(dots[$0]) < 1e-6 }
                    guard ids.count >= 3, !groups.contains(ids) else { continue }
                    groups.append(ids)
                    ns.append(n)
                }
            }
        }
        let front = simd_quatd(from:ns[0],to:Vertex(0,0,1))
        let axis = front.act(v[groups[0][0]])
        let adjust = sides == 6 ? -Double.pi/4 : -Double.pi/2
        let turn = simd_quatd(angle:adjust-atan2(axis.y,axis.x),axis:Vertex(0,0,1))*front
        let rest = sides == 6 ? simd_quatd(angle:0.42,axis:simd_normalize(Vertex(-1,-0.72,0))) * turn : turn
        vertices = v.map(rest.act)
        normals = ns.map(rest.act)
        for i in groups.indices {
            let indices = groups[i]
            let mid = indices.map { v[$0] }.reduce(Vertex.zero,+)/Double(indices.count)
            let u = simd_normalize(v[indices[0]]-mid)
            let w = simd_cross(ns[i],u)
            func angle(_ j: Int) -> Double { atan2(simd_dot(v[j]-mid,w),simd_dot(v[j]-mid,u)) }
            groups[i].sort { angle($0)<angle($1) }
        }
        faces = groups
        let palette: [Int]
        switch sides {
        case 4: palette = [0xafff9f,0x3fa556,0x105834,0x02221b]
        case 6: palette = [0x91edff,0x287edd,0x123c98,0x061642]
        case 8: palette = [0xffaba6,0xef405e,0xa50b38,0x450421]
        case 10: palette = [0x87fff0,0x12b9b1,0x02636f,0x042736]
        case 12: palette = [0xf6baff,0xa355ea,0x60229e,0x28084b]
        default: palette = [0xffed96,0xf89921,0xb04408,0x551807]
        }
        colors = palette.map { Color(ink:$0) }
    }
}

struct Jewel {
    let sides: Int
    var yaw = 0.0
    var tilt = Point.zero
    var label = ""
    var held = false
    var lift = 0.0
    var reveal = 1.0

    func draw(_ context: GraphicsContext, at center: CGPoint, radius r: CGFloat) {
        guard let mesh = Solid.library[sides] else { return }
        var c = context
        c.translateBy(x:center.x,y:center.y)
        let q = simd_quatd(angle:yaw,axis:Vertex(0,0,1)) * simd_quatd(angle:tilt.y,axis:Vertex(0,1,0)) * simd_quatd(angle:tilt.x,axis:Vertex(1,0,0))
        let scale = r * (sides == 6 ? 1.14 : sides == 4 ? 1.06 : 1)
        let points = mesh.vertices.map { p -> CGPoint in
            let v = q.act(p)
            return CGPoint(x:scale*v.x,y:scale*v.y)
        }
        let tones = mesh.colors
        func pt(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x*r,y:y*r) }
        let shadow = CGRect(x:-r,y:-r*0.72+lift,width:2*r,height:r*1.88)
        c.fill(Path(ellipseIn:shadow), with:.radialGradient(Gradient(colors:[.black.opacity(0.86),.black.opacity(0.52),.clear]),center:pt(0,0.19+lift/r),startRadius:0,endRadius:r))
        var outline = Path()
        var planes = [(Path,Vertex)]()
        for i in mesh.faces.indices {
            let n = q.act(mesh.normals[i])
            if n.z < 0.00001 { continue }
            let path = polygon(mesh.faces[i].map { points[$0] })
            outline.addPath(path)
            planes.append((path,n))
        }
        c.fill(outline,with:.linearGradient(Gradient(colors:tones),startPoint:pt(-0.58,-0.88),endPoint:pt(0.46,0.95)))
        var glass = c
        glass.clip(to:outline)
        // Curled resin ribbons, with fine strands of suspended gold.
        let count = r > 25 ? 14 : 6
        glass.rotate(by:.radians(yaw + sin(tilt.y)*0.6 + Double(sides)*0.64))
        for i in 0..<count {
            let d = Double(i)/Double(count)
            let y = -1.28+2.56*d
            var swirl = Path()
            swirl.move(to:pt(-1.25,y))
            swirl.addCurve(to:pt(1.25,y-0.25),control1:pt(0.72,y+1.46-1.58*d),control2:pt(-0.95,y-0.3-1.3*d))
            let tint = i%3 == 0 ? tones[3] : tones[0]
            glass.stroke(swirl,with:.color(tint.opacity(0.33)),lineWidth:r*(i%3 == 1 ? 0.088 : 0.027))
            glass.stroke(swirl,with:.color(Color.cream.opacity(i%3 == 2 ? 0.55 : 0.21)),lineWidth:max(0.4,r*0.012))
        }
        if r > 25 {
            for i in 0..<27 {
                let a = Double(i)*2.4
                let d = 0.42+0.47*abs(sin(a*5))
                let size = (i%4 == 0 ? 1.55 : 0.85)
                glass.fill(Path(ellipseIn:CGRect(origin:pt(cos(a)*d,sin(a)*d),size:CGSize(width:size,height:size))),with:.color(.brass.opacity(0.76)))
            }
        }
        for (path,n) in planes {
            let l = -0.54*n.x-0.80*n.y+0.16*n.z
            let shade = l > 0 ? Color.white.opacity(l*0.43) : tones[3].opacity(-l*0.89)
            c.fill(path,with:.color(shade))
            c.stroke(path,with:.color(tones[3].opacity(0.62)),style:StrokeStyle(lineWidth:r*0.042,lineJoin:.round))
            c.stroke(path,with:.linearGradient(Gradient(colors:[.white,tones[0].opacity(0.85),.brass.opacity(0.45)]),startPoint:pt(0,-0.9),endPoint:pt(0,0.8)),style:StrokeStyle(lineWidth:max(0.65,r*0.021),lineJoin:.round))
        }
        if !label.isEmpty {
            c.opacity = reveal
            let isType = label.hasPrefix("d")
            let fontSize = max(11,r * (isType ? 0.41 : (label.count == 1 ? 0.63 : 0.51)))
            let y = sides == 6 ? r*0.11 : 0
            let x = sides == 6 ? -r*0.08 : 0
            let spot = CGPoint(x:x,y:y)
            var core = c
            core.clip(to:outline)
            let focus = Gradient(stops:[.init(color:tones[2],location:0),.init(color:tones[2],location:0.60),.init(color:tones[2].opacity(0),location:1)])
            core.fill(Path(CGRect(x:-r,y:-r,width:r*2,height:r*2)),with:.radialGradient(focus,center:spot,startRadius:0,endRadius:0.68*r))
            let number = Text(label).font(.system(size:fontSize,weight:.bold,design:.rounded))
            c.draw(number.foregroundColor(tones[3]),at:CGPoint(x:x,y:y+1.3))
            c.draw(number.foregroundColor(.white),at:spot)
        }
        if held {
            let spot = pt(0.59,0.56)
            let badge = Path(ellipseIn:CGRect(x:spot.x-10,y:spot.y-10,width:20,height:20))
            c.fill(badge,with:.color(.brass))
            c.stroke(badge,with:.color(.wine),lineWidth:1.5)
            c.draw(Text(Image(systemName:"lock.fill")).font(.system(size:11,weight:.bold)).foregroundColor(.wine),at:spot)
        }
    }
}

struct Gem: View {
    let sides: Int
    var body: some View {
        Canvas { c,s in
            Jewel(sides:sides,yaw:-0.16).draw(c,at:CGPoint(x:s.width/2,y:s.height/2),radius:min(s.width,s.height)*0.467)
        }
    }
}
