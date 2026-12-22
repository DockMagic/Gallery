import SwiftUI

extension Color {
    init(clay rgb: Int) {
        self.init(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
}

enum Porcelain {
    static let ink = 0x25211F
    static let secondary = 0x52483F
    static let cream = 0xFFFAED
    static let honey = 0xFFDA89

    // Split the clear glaze into unequal cells. Each cell is bounded by
    // the perpendicular bisectors between its seed and nearby seeds.
    static func crackle(_ size: CGSize, pitch: CGFloat) -> Path {
        var random = ClayRandom(seed: 86)
        var path = Path()
        func seed(_ x: Int, _ y: Int) -> CGPoint {
            var r = ClayRandom(seed: UInt64(truncatingIfNeeded: x &* 17383 &+ y &* 738551))
            return CGPoint(x: (CGFloat(x)+0.47*r.signed())*pitch, y:(CGFloat(y)+0.46*r.signed())*pitch)
        }
        for x in 0...Int(ceil(size.width/pitch)) {
            for y in 0...Int(ceil(size.height/pitch)) {
                let s = seed(x,y)
                let reach = pitch*1.65
                var cell = [CGPoint(x:-reach,y:-reach),CGPoint(x:reach,y:-reach),
                            CGPoint(x:reach,y:reach),CGPoint(x:-reach,y:reach)]
                for i in x-2...x+2 {
                    for j in y-2...y+2 where i != x || j != y {
                        let p = seed(i,j)
                        let dx = p.x-s.x, dy = p.y-s.y
                        let limit = (dx*dx+dy*dy)/2
                        func distance(_ q: CGPoint) -> CGFloat { q.x*dx+q.y*dy-limit }
                        guard cell.contains(where: { distance($0) > 0 }), var a = cell.last else { continue }
                        var next = [CGPoint]()
                        for b in cell {
                            let da = distance(a), db = distance(b)
                            if (da > 0) != (db > 0) {
                                let t = da/(da-db)
                                next.append(CGPoint(x:a.x+t*(b.x-a.x),y:a.y+t*(b.y-a.y)))
                            }
                            if db <= 0 { next.append(b) }
                            a = b
                        }
                        cell = next
                    }
                }
                guard var a = cell.last else { continue }
                for b in cell {
                    // Draw a shared edge once with a slight kink in the fired surface.
                    if b.y > a.y {
                        let bend = 0.092*random.signed()
                        path.move(to: CGPoint(x:s.x+a.x,y:s.y+a.y))
                        path.addLine(to: CGPoint(x:s.x+(a.x+b.x)/2 + (b.y-a.y)*bend,
                                                 y:s.y+(a.y+b.y)/2 - (b.x-a.x)*bend))
                        path.addLine(to: CGPoint(x:s.x+b.x,y:s.y+b.y))
                    }
                    a = b
                }
            }
        }
        return path
    }

    static func wash(_ g: inout GraphicsContext, _ path: Path, _ colors: [Int], from: CGPoint, to: CGPoint) {
        g.fill(path, with:.linearGradient(Gradient(colors:colors.map(Color.init(clay:))),startPoint:from,endPoint:to))
    }

    static func glaze(_ g: inout GraphicsContext, plan: RepairPlan, buttons: [CGRect], radius: CGFloat, pressed: Bool) {
        let axis = plan.axis, size = axis.size
        let bounds = CGRect(origin:.zero,size:size)
        let plate = Path(roundedRect:bounds,cornerRadius:radius)
        wash(&g,plate,[0xD1C4AE,0xFFFEF7,0xFFF9EB,0xF2EBDB,0xEDE2CE,0xBEB2A0],
             from:.zero,to:CGPoint(x:0,y:size.height))
        let heart = bounds.insetBy(dx:2.1,dy:2.1)
        let inner = Path(roundedRect:heart,cornerRadius:radius-2)
        wash(&g,inner,[0xF3EAD7,0xFFFDF4,0xFBF3E2,0xEEE5D2],from:.zero,to:CGPoint(x:0,y:size.height))
        var random = ClayRandom(seed:365)
        for i in 0...Int(axis.length/axis.depth*1.7) {
            let at = axis.point(CGFloat(i)*axis.depth*0.59, random.unit()*axis.depth)
            let tint = Color(clay:i % 3 == 0 ? 0xA1BBAE : 0xE4BC7F)
            g.fill(plate,with:.radialGradient(Gradient(colors:[tint.opacity(0.30),tint.opacity(0)]),
                                             center:at,startRadius:0,endRadius:axis.depth*0.88))
        }
        let lines = crackle(size,pitch:min(30,max(17,axis.depth*0.34)))
        var enamel = g
        enamel.clip(to:inner)
        enamel.stroke(lines.offsetBy(dx:0.5,dy:0.8),with:.color(.white.opacity(0.85)),lineWidth:1.1)
        enamel.stroke(lines,with:.color(Color(clay:0x78512E).opacity(0.24)),lineWidth:0.82)
        for (i,frame) in plan.tiles.enumerated() where i != plan.active {
            let p = Path(roundedRect:frame,cornerRadius:min(9,axis.depth*0.14))
            g.fill(p,with:.color(Color(clay:cream).opacity(0.48)))
        }
        if let shard = plan.shard {
            g.fill(shard,with:.color(Color(clay:honey).opacity(pressed ? 0.76 : 0.44)))
            var warm = g
            warm.clip(to:shard)
            for i in 1...6 {
                let width = min(38,axis.depth*0.55)*CGFloat(i)/6
                warm.stroke(shard,with:.color(Color(clay:0xFFB825).opacity(0.084)),
                            style:StrokeStyle(lineWidth:width,lineJoin:.round))
            }
        }
        for frame in buttons {
            g.fill(Path(roundedRect:frame,cornerRadius:5),with:.color(Color(clay:cream).opacity(0.60)))
        }
        g.stroke(inner,with:.color(Color(clay:0x93734D).opacity(0.21)),lineWidth:1)
        let edge = Path(roundedRect:bounds.insetBy(dx:0.9,dy:0.9),cornerRadius:radius-0.9)
        g.stroke(edge,with:.linearGradient(Gradient(colors:[.white,Color.white.opacity(0.2),Color(clay:0x8B7660).opacity(0.6)]),
                                          startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)),lineWidth:1.8)
        let shine = Path(roundedRect:bounds.insetBy(dx:3.6,dy:3.6),cornerRadius:radius-3.6)
        g.stroke(shine,with:.linearGradient(Gradient(colors:[.white,.white.opacity(0.19),.white.opacity(0.56)]),
                                           startPoint:.zero,endPoint:CGPoint(x:1,y:size.height)),lineWidth:2.5)
    }

    static func metal(_ line: GoldLine, _ g: inout GraphicsContext, hot: Bool = false) {
        guard let a = line.points.first, let b = line.points.last, line.width > 0 else { return }
        let p = line.stroke
        let width = line.width * (hot ? 1.25 : 1)
        func trace(_ path: Path,_ color: Color,_ w: CGFloat) {
            g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
        }
        if hot {
            for k in [4.8,3.2,2.0] { trace(p,Color(clay:0xFFA000).opacity(0.15),width*k) }
        }
        trace(p.offsetBy(dx:0.35,dy:0.6),Color(clay:0x6A4118).opacity(0.22),width+1)
        trace(p,Color(clay:hot ? 0xB86509 : 0x82501E),width+0.55)
        let shades = hot ? [0xFFA30B,0xFFFFAE,0xFFBA0F,0xFFF894,0xFFA913] :
            [0xAA6816,0xF2BD37,0xFFF19C,0xBD7914,0xE6A228,0xFFDF67,0xA16114]
        g.stroke(p,with:.linearGradient(Gradient(colors:shades.map(Color.init(clay:))),startPoint:a,endPoint:b),
                 style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
        trace(p.offsetBy(dx:-width*0.18,dy:-width*0.19),Color(clay:0xFFFAAE).opacity(hot ? 0.95 : 0.65),width*0.29)
    }
}
