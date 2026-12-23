import SwiftUI
import AppKit

extension Color {
    static func dye(_ rgb: Int) -> Color {
        Color(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = dye(0x382016)
    static let cream = dye(0xffedc5)
    static let brass = dye(0xe6af54)
    static let lake = dye(0x793421)
}
extension Tincture {
    var color: Color {
        switch self {
        case .gules: .dye(0xc72637)
        case .azure: .dye(0x174f9f)
        case .vert: .dye(0x057354)
        case .sable: .dye(0x1a1921)
        case .purpure: .dye(0x76358e)
        case .or: .dye(0xffc532)
        case .argent: .dye(0xfffcf0)
        }
    }
}

func polygon(_ points: [(CGFloat,CGFloat)], close: Bool = true) -> Path {
    Path { p in
        for (i,pt) in points.enumerated() {
            let point = CGPoint(x: pt.0, y: pt.1)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        if close { p.closeSubpath() }
    }
}

struct Heater: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            CGPoint(x:r.minX + r.width*x/100, y:r.minY + r.height*y/116)
        }
        return Path { p in
            p.move(to:pt(50,0))
            p.addQuadCurve(to:pt(100,6), control:pt(77,6))
            p.addLine(to:pt(100,39))
            p.addCurve(to:pt(50,116),control1:pt(100,78),control2:pt(81,99))
            p.addCurve(to:pt(0,39),control1:pt(19,99),control2:pt(0,78))
            p.addLine(to:pt(0,6))
            p.addQuadCurve(to:pt(50,0),control:pt(23,6))
            p.closeSubpath()
        }
    }
}

extension Charge {
    // Unit silhouettes, centred at the origin. The tower's openings let the
    // underlying tincture show through, even over a divided field.
    var silhouette: Path {
        switch self {
        case .none: return Path()
        case .star:
            return polygon((0..<10).map { i -> (CGFloat, CGFloat) in
                let a = CGFloat(i) * .pi / 5
                let r: CGFloat = i.isMultiple(of: 2) ? 0.54 : 0.225
                return (sin(a)*r, -cos(a)*r + 0.045)
            })
        case .crescent:
            return Path { p in
                p.move(to: CGPoint(x:-0.404,y:-0.41))
                p.addCurve(to:CGPoint(x:0,y:0.46),control1:CGPoint(x:-0.66,y:0),control2:CGPoint(x:-0.4,y:0.46))
                p.addCurve(to:CGPoint(x:0.404,y:-0.41),control1:CGPoint(x:0.4,y:0.46),control2:CGPoint(x:0.66,y:0))
                p.addCurve(to:CGPoint(x:-0.404,y:-0.41),control1:CGPoint(x:0.4,y:0.25),control2:CGPoint(x:-0.4,y:0.25))
                p.closeSubpath()
            }
        case .tower:
            var path = polygon([(-0.44,-0.49),(-0.25,-0.49),(-0.25,-0.33),(-0.1,-0.33),(-0.1,-0.49),(0.1,-0.49),(0.1,-0.33),(0.25,-0.33),(0.25,-0.49),(0.44,-0.49),(0.44,-0.19),(0.34,-0.13),(0.39,0.38),(0.45,0.38),(0.45,0.49),(0.13,0.49),(0.13,0.24)],close:false)
            path.addCurve(to:CGPoint(x:-0.13,y:0.24),control1:CGPoint(x:0.13,y:0.05),control2:CGPoint(x:-0.13,y:0.05))
            for (x,y) in [(-0.13,0.49),(-0.45,0.49),(-0.45,0.38),(-0.39,0.38),(-0.34,-0.13),(-0.44,-0.19)] {
                path.addLine(to: CGPoint(x:x,y:y))
            }
            path.closeSubpath()
            for x in [-0.23,0.135] {
                path.addRect(CGRect(x:x,y:-0.1,width:0.095,height:0.15))
            }
            return path
        }
    }
}

extension Arms {
    var partition: Path {
        var p = Path()
        switch division {
        case .plain: break
        case .pale: p.addRect(CGRect(x:50,y:0,width:50,height:116))
        case .fess: p.addRect(CGRect(x:0,y:51,width:100,height:65))
        case .quarterly:
            p.addRect(CGRect(x:50,y:0,width:50,height:51))
            p.addRect(CGRect(x:0,y:51,width:50,height:65))
        }
        return p
    }
    var bandPath: Path {
        switch ordinary {
        case .none: Path()
        case .fess: Path(CGRect(x:0,y:34,width:100,height:34))
        case .bend: polygon([(-26,0),(0,-26),(126,100),(100,126)])
        case .chevron: polygon([(-5,60),(50,18),(105,60),(105,99),(50,57),(-5,99)])
        }
    }
    var marks: [Path] {
        guard charge != .none else { return [] }
        let positions: [(CGFloat, CGFloat)]
        let side: CGFloat
        var rotation: CGFloat = 0
        switch ordinary {
        case .none:
            positions = count == 1 ? [(50,49)] : count == 2 ? [(29,48),(71,48)] : [(29,31),(71,31),(50,75)]
            side = count == 1 ? 65 : count == 2 ? 35 : 32
        case .fess:
            positions = count == 1 ? [(50,51)] : count == 2 ? [(30,51),(70,51)] : [(20,51),(50,51),(80,51)]
            side = count == 3 ? 24 : 27
        case .bend:
            positions = count == 1 ? [(50,50)] : count == 2 ? [(30,30),(69,69)] : [(25,25),(49,49),(72,72)]
            side = count == 1 ? 28 : 24
            rotation = -.pi / 4
        case .chevron:
            positions = count == 1 ? [(50,40)] : count == 2 ? [(25,57),(75,57)] : [(22,59),(50,40),(78,59)]
            side = charge == .tower ? 20 : 24
        }
        return positions.map { x,y in
            charge.silhouette.applying(CGAffineTransform(translationX:x,y:y).rotated(by:rotation).scaledBy(x:side,y:side))
        }
    }
}

enum Paint {
    static let shape = Heater().path(in: CGRect(x:0,y:0,width:100,height:116))
    static func layer(_ arms: Arms?, in context: GraphicsContext, proof: Bool = false) {
        var c = context
        c.clip(to:shape)
        guard let arms else {
            c.fill(shape, with:.linearGradient(Gradient(colors:[.dye(0xf1d5a4),.dye(0xc59864)]), startPoint:.zero,endPoint:CGPoint(x:90,y:116)))
            for i in 1...25 {
                let x = CGFloat(i)*4
                var line = Path()
                line.move(to:CGPoint(x:x,y:0))
                line.addCurve(to:CGPoint(x:x,y:116),control1:CGPoint(x:x+sin(x)*4,y:32),control2:CGPoint(x:x-3,y:74))
                c.stroke(line,with:.color(.ink.opacity(0.1)),lineWidth:0.6)
            }
            return
        }
        c.fill(shape, with:.color(arms.field.color))
        c.fill(arms.partition,with:.color(arms.second.color))
        c.fill(arms.bandPath,with:.color(arms.band.color))
        for mark in arms.marks {
            c.fill(mark,with:.color(arms.pigment.color),style:FillStyle(eoFill:true))
        }
        if !proof {
            c.fill(shape,with:.linearGradient(Gradient(colors:[.white.opacity(0.10),.clear,.black.opacity(0.13)]),startPoint:.zero,endPoint:CGPoint(x:50,y:115)))
            c.fill(polygon([(50,0),(100,0),(100,116),(50,116)]),with:.color(.black.opacity(0.055)))
        }
    }

    static func rim(in c: GraphicsContext, scale: CGFloat) {
        let stroke: CGFloat = scale < 0.35 ? 8 : 5
        c.stroke(shape,with:.color(.dye(0x36190f)),style:StrokeStyle(lineWidth:stroke+2,lineJoin:.round))
        c.stroke(shape,with:.linearGradient(Gradient(colors:[.dye(0xffe2a0),.dye(0xc48031),.dye(0xffdf8b),.dye(0x995624),.dye(0xffcf74)]),startPoint:.zero,endPoint:CGPoint(x:75,y:110)),style:StrokeStyle(lineWidth:stroke,lineJoin:.round))
        guard scale > 0.65 else { return }
        c.stroke(shape,with:.color(.cream.opacity(0.8)),lineWidth:0.52)
        for (x,y) in [(0,6),(100,6),(0,38),(100,38),(50,115),(50,0)] {
            let box = CGRect(x:CGFloat(x)-1.65,y:CGFloat(y)-1.65,width:3.3,height:3.3)
            c.fill(Path(ellipseIn:box),with:.color(.ink))
            c.fill(Path(ellipseIn:box.insetBy(dx:0.3,dy:0.3)),with:.linearGradient(Gradient(colors:[.cream,.brass,.ink]),startPoint:box.origin,endPoint:CGPoint(x:box.midX,y:box.maxY)))
        }
    }
    static func sweep(_ progress: CGFloat) -> Path {
        let x = 114*progress - 7
        var points: [(CGFloat, CGFloat)] = [(-10,-1)]
        for i in 0...60 {
            let t = CGFloat(i)
            let edge = x + sin(t*3.19)*1.55 + sin(t*0.47)*2.15 + cos(t*1.91)
            points.append((edge,2*t))
        }
        points.append((-10,120))
        return polygon(points)
    }
}

struct FlatArms: View {
    let arms: Arms
    var body: some View {
        Canvas { c,s in
            let scale = min(s.width/104,s.height/120)
            c.translateBy(x:s.width/2-50*scale,y:s.height/2-58*scale)
            c.scaleBy(x:scale,y:scale)
            Paint.layer(arms,in:c,proof:true)
            c.stroke(Paint.shape,with:.color(.ink),lineWidth:1.2)
        }
    }
    @MainActor static func png(_ arms: Arms) -> Data? {
        let renderer = ImageRenderer(content:FlatArms(arms:arms).frame(width:520,height:600))
        renderer.scale = 3
        guard let cg = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
    }
}
