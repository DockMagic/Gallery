import SwiftUI
import simd

func line(_ values: [CGFloat], closed: Bool = false) -> Path {
    Path { p in
        for i in stride(from:0,to:values.count,by:2) {
            let v = CGPoint(x:values[i],y:values[i+1])
            if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
        }
        if closed { p.closeSubpath() }
    }
}

func drawPawn(_ context: inout GraphicsContext, _ seat: CGPoint, _ height: CGFloat, _ side: Bool) {
    var g = context
    g.translateBy(x:seat.x,y:seat.y + (side ? height * 0.49 : 0))
    g.scaleBy(x:height/20,y:height/20)
    g.fill(Path(ellipseIn:CGRect(x:-8,y:-1.6,width:16,height:3.2)),with:.color(ink(0x522307,0.38)))
    let head = Path(ellipseIn:CGRect(x:-5.5,y:-20,width:11,height:10.8))
    var body = Path()
    body.move(to:CGPoint(x:-7,y:-1))
    body.addCurve(to:CGPoint(x:-3,y:-10),control1:CGPoint(x:-7,y:-6),control2:CGPoint(x:-3,y:-4))
    body.addLine(to:CGPoint(x:3,y:-10))
    body.addCurve(to:CGPoint(x:7,y:-1),control1:CGPoint(x:3,y:-4),control2:CGPoint(x:7,y:-6))
    body.addQuadCurve(to:CGPoint(x:-7,y:-1),control:CGPoint(x:0,y:0.5))
    body.closeSubpath()
    let foot = Path(roundedRect:CGRect(x:-7.5,y:-3.8,width:15,height:4),cornerRadius:1.9)
    for p in [head,body,foot] { g.stroke(p,with:.color(ink(0xffedbb)),lineWidth:3.1) }
    for p in [body,foot,head] {
        let b = p.boundingRect
        g.fill(p,with:.linearGradient(Gradient(colors:[ink(0xa51210),ink(0xff5740),ink(0xd31514),ink(0x890912)]),
            startPoint:CGPoint(x:b.minX,y:0),endPoint:CGPoint(x:b.maxX,y:0)))
        g.stroke(p,with:.color(ink(0x681613)),lineWidth:1.2)
    }
    g.fill(Path(ellipseIn:CGRect(x:-3.4,y:-18,width:3.3,height:2.5)),with:.color(ink(0xffd097)))
    g.stroke(line([-4,-9.4,0,-8.9,4,-9.4]),with:.color(ink(0xffca52)),lineWidth:1.65)
}

func turn(_ seconds: Double) -> Double {
    let t = seconds.truncatingRemainder(dividingBy: 21)
    guard t > 5 && t < 6.65 else { return 0 }
    let p = (t - 5) / 1.65
    return 2 * .pi * p * p * (3 - 2*p)
}

enum Icosahedron {
    typealias V = SIMD3<Double>
    static let vertices: [V] = {
        var points = [V(0,0,1),V(0,0,-1)]
        for i in 0..<10 {
            let a = Double(i) * .pi / 5
            points.append(V(2*cos(a),2*sin(a),i%2 == 0 ? 1 : -1) / sqrt(5))
        }
        let n = simd_normalize(points[0] + points[2] + points[4])
        let up = simd_normalize(points[0] - n * simd_dot(n,points[0]))
        let right = simd_cross(up,n)
        return points.map { V(simd_dot($0,right), -simd_dot($0,up), simd_dot($0,n)) }
    }()
    static let triangles: [[Int]] = (0..<10).flatMap { i in
        let a = i + 2, b = (i+1)%10+2, c = (i+2)%10+2
        return [[i%2,a,c],[a,b,c]]
    }
    static func rotated(_ angle: Double) -> [V] {
        let q = simd_quatd(angle: angle,axis: simd_normalize(V(1,0.68,0.41)))
        return vertices.map { q.act($0) }
    }
}

func drawDie(_ context: inout GraphicsContext, _ r: CGRect, _ angle: Double) {
    var g = context
    g.translateBy(x:r.midX,y:r.midY)
    g.scaleBy(x:r.width/2,y:r.height/2)
    let points = Icosahedron.rotated(angle)
    g.fill(Path(ellipseIn:CGRect(x:-0.86,y:-0.65,width:1.74,height:1.65)),with:.color(ink(0x4c2108,0.29)))
    for face in Icosahedron.triangles {
        let a = points[face[0]], b = points[face[1]], c = points[face[2]]
        let n = simd_normalize(a+b+c)
        if n.z <= 0 { continue }
        let shade = simd_dot(n, SIMD3(-0.38,-0.6,0.35))
        let fill = shade > 0.6 ? 0x57a699 : shade > 0.42 ? 0x2c8078 : shade > 0.2 ? 0x145654 : shade > 0 ? 0x134649 : 0x082d39
        let p = line([a.x,a.y,b.x,b.y,c.x,c.y], closed:true)
        g.fill(p,with:.color(ink(fill)))
        g.stroke(p,with:.color(ink(0xffe4a0)),lineWidth:0.072)
    }
    if angle == 0 {
        g.scaleBy(x:0.052,y:0.052)
        g.draw(Text(r.width < 19 ? "8" : "20").font(.system(size:12,weight:.black,design:.rounded)).foregroundColor(ink(0xfff3c5)),
               at:CGPoint(x:0,y:0.1))
    }
}

// Stable between trips and rolls. Identical samples leave the canvas untouched.
struct Pieces: View, Equatable {
    let die: CGRect?
    let angle: Double
    let base: CGPoint
    let height: CGFloat
    let side: Bool
    let tiles: [CGRect]

    var body: some View {
        Canvas { g, _ in
            if let die { drawDie(&g,die,angle) }
            if height >= 9 {
                let bounds = CGRect(x:base.x-height/2,y:base.y-height*(side ? 0.6 : 1.1),
                                    width:height,height:height*1.2)
                let nearby = tiles.filter { bounds.intersects($0.insetBy(dx:4,dy:4)) }
                if nearby.isEmpty {
                    drawPawn(&g,base,height,side)
                } else {
                    g.drawLayer { layer in
                        drawPawn(&layer,base,height,side)
                        layer.blendMode = .sourceAtop
                        for rect in nearby {
                            for margin in [4.0,5.5,7] {
                                let mask = Path(roundedRect:rect.insetBy(dx:margin,dy:margin),cornerRadius:6)
                                layer.fill(mask,with:.color(ink(0xffefc9,0.26)))
                            }
                        }
                    }
                }
            }
        }
    }
}
