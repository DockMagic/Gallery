import SwiftUI

struct Quarry {
    var seed: UInt64
    mutating func unit() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
    mutating func signed() -> CGFloat { 2 * unit() - 1 }
}

func sand(_ hex: Int, _ shift: CGFloat = 0) -> Color {
    func channel(_ x: Int) -> Double { Double(min(255, max(0, CGFloat(x & 255) + shift))) / 255 }
    return Color(red: channel(hex >> 16), green: channel(hex >> 8), blue: channel(hex))
}

extension CGPoint {
    func toward(_ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: x + (b.x - x) * t, y: y + (b.y - y) * t)
    }
    func distance(_ b: CGPoint) -> CGFloat { hypot(x - b.x, y - b.y) }
}

func polygon(_ points: [CGPoint]) -> Path {
    Path { p in
        p.addLines(points)
        p.closeSubpath()
    }
}

// Corresponding vertices of the bedding, shoulder and polished face.
// Work in screen coordinates so the sun always comes from upper left.
struct Stone {
    let box: CGRect
    var layoutID: [CGFloat] { [box.minX,box.minY,box.width,box.height] }
    let foot, face: [CGPoint]
    let flag: Bool
    let tint: Int
    let light: CGFloat
    let reserve: CGFloat

    init(_ r: CGRect, seed: Int, flag: Bool = false, button: Bool = false,
         narrowX: Bool = false, narrowY: Bool = false, courseSide: Bool? = nil) {
        var q = Quarry(seed: UInt64(seed) &* 7193)
        self.flag = flag
        box = r
        let w = r.width, h = r.height
        let size = min(w, h)
        let colors = [0xD9B287,0xEBCE9F,0xC2AE96,0xF5DFB9,0xB89878,0xE4BE87,0xCCAE8B,0xF5DFB7]
        tint = flag ? 0xF4E3C5 : button ? 0xEED5AD : colors[Int(q.unit() * CGFloat(colors.count))]
        light = q.signed() * (flag ? 4.5 : 6)
        let radius = min(size * 0.24, flag ? 10 : 6)
        let rx = flag ? (narrowX ? 1.15 : 2.35) : min(2.5,size * 0.21)
        let ry = flag ? (narrowY ? 0.65 : 3.4) : min(2.3,size * 0.21)
        var outer = [CGPoint](), inner = [CGPoint]()
        let corners = [CGPoint(x:r.minX,y:r.minY), CGPoint(x:r.maxX,y:r.minY),
                       CGPoint(x:r.maxX,y:r.maxY), CGPoint(x:r.minX,y:r.maxY)]
        let cuts = corners.map { _ in radius * (0.59 + 0.52 * q.unit()) }
        for i in 0..<4 {
            let j = (i+1)%4
            let a = corners[i], b = corners[j]
            let horizontal = i%2 == 0
            let len = horizontal ? w : h
            let normal = CGPoint(x: i == 1 ? -1 : i == 3 ? 1 : 0, y: i == 0 ? 1 : i == 2 ? -1 : 0)
            let depth = horizontal ? ry : rx
            let wobble = flag ? min(depth * 0.37, 1.15) : min(size * 0.077,1.05)
            let n = max(1,Int(((len-cuts[i]-cuts[j])/(flag ? 10 : 9)).rounded()))
            for k in 0...n {
                let t = (CGFloat(k) + (k == 0 || k == n ? 0 : q.signed()*0.24)) / CGFloat(n)
                let along = cuts[i] + (len-cuts[i]-cuts[j]) * t
                let p = a.toward(b,along/len)
                let edge = q.signed() * wobble
                let bevel = depth * (1 + q.signed() * 0.48)
                func offset(_ d: CGFloat) -> CGPoint {
                    CGPoint(x:p.x+normal.x*d,y:p.y+normal.y*d)
                }
                if k == 0 {
                    let signX: CGFloat = a.x == r.minX ? 1 : -1
                    let signY: CGFloat = a.y == r.minY ? 1 : -1
                    let knee = cuts[i] * (0.18 + 0.22*q.unit())
                    outer.append(CGPoint(x:a.x+signX*knee, y:a.y+signY*knee))
                    inner.append(CGPoint(x:a.x+signX*(knee+rx*0.78), y:a.y+signY*(knee+ry*0.78)))
                }
                outer.append(offset(edge))
                inner.append(offset(edge + bevel))
            }
        }
        // Round off the cut corners without losing the hand-set angles.
        func roundOff(_ points: [CGPoint]) -> [CGPoint] {
            var result = [CGPoint]()
            for i in points.indices {
                let p = points[i], b = points[(i+1)%points.count]
                result.append(p.toward(b,0.21))
                result.append(p.toward(b,0.79))
            }
            return result
        }
        func slant(_ p: CGPoint) -> CGPoint {
            guard let vertical = courseSide else { return p }
            let u = vertical ? p.y : p.x
            let v = vertical ? (p.x-r.midX) : (p.y-r.midY)
            let shear = min(4,max(-4,v))*0.43*sin(u*0.159)
            return CGPoint(x:p.x+(vertical ? 0 : shear),y:p.y+(vertical ? shear : 0))
        }
        // A compact slot may contain a circular gauge. Bow the two shoulders
        // outward to keep an uninterrupted disc clear, even in a shallow course.
        let compact = flag && (narrowY ? h < w*1.32 : w < h*1.47)
        let safe: CGFloat
        if compact && narrowY {
            let halfBar = w/2 + r.minX
            if halfBar < 35 {
                safe = min(h/2-0.43,halfBar-5.9)
            } else {
                safe = min(h/2-0.62,w/2-1.92)
            }
        } else if compact {
            safe = min(w/2-0.76,h/2+r.minY-6.52)
        } else { safe = 0 }
        reserve = safe
        func crown(_ p: CGPoint, _ rise: CGFloat) -> CGPoint {
            guard safe > 0 else { return slant(p) }
            let dx = abs(p.x-r.midX), dy = abs(p.y-r.midY)
            let d = max(0.1,pow(dx*dx*dx+dy*dy*dy,1.0/3))
            let center = CGPoint(x:r.midX,y:r.midY)
            return center.toward(p,max(1,(safe+rise)/d))
        }
        let rise: CGFloat = narrowY ? min(0.62,h/2-safe) : 0.91
        foot = roundOff(roundOff(outer)).map { crown($0,rise) }
        face = roundOff(roundOff(inner)).map { crown($0,0.10) }
    }

    func draw(in g: inout GraphicsContext) {
        let base = polygon(foot)
        let a = CGPoint(x:box.minX, y:box.minY)
        let b = CGPoint(x:box.maxX, y:box.maxY)
        var shadow = g
        shadow.translateBy(x:0.48,y:1.05)
        shadow.fill(base, with:.color(sand(0x3B2417).opacity(0.64)))
        // Worn bevel. Off-centre layers make the south edge thicker.
        g.fill(base,with:.linearGradient(Gradient(colors:[sand(0xFFEDC8),sand(tint,-47),sand(tint,-85)]), startPoint:a,endPoint:b))
        for (amount, lift, value) in [(0.38,0.45,-32.0),(0.71,0.40,-14.0)] {
            let rim = zip(foot,face).map { p,f in
                let s = p.toward(f,amount)
                return CGPoint(x:s.x-lift*0.6, y:s.y-lift)
            }
            g.fill(polygon(rim),with:.linearGradient(Gradient(colors:[sand(tint,light+25),sand(tint,light+value)]),startPoint:a,endPoint:b))
        }
        let flat = polygon(face)
        let d: CGFloat = flag ? 5 : 13
        g.fill(flat,with:.linearGradient(Gradient(colors:[sand(tint,light+d),sand(tint,light-d)]),startPoint:CGPoint(x:box.midX,y:a.y),endPoint:CGPoint(x:box.midX,y:b.y)))
        // Broken planes along the lip, lit according to the normal of each facet.
        var sun = Path(), shade = Path(), chips = Path()
        var q = Quarry(seed: UInt64(abs(box.midX*194+box.midY*43)))
        for i in foot.indices {
            let j = (i+1)%foot.count
            let p = foot[i], b = foot[j]
            let incidence = ((b.x-p.x)*0.85 - (b.y-p.y)*0.52) / max(0.01,p.distance(b))
            let factor = 0.33 + 0.63*q.unit()
            let piece = [p,b,b.toward(face[j], factor),p.toward(face[i],factor)]
            if incidence > 0.22 {
                sun.addLines(piece)
                sun.closeSubpath()
            } else if incidence < -0.2 {
                shade.addLines(piece)
                shade.closeSubpath()
            }
            if q.unit() < 0.19 {
                chips.addLines([p, b, face[i].toward(face[j],0.38)])
                chips.closeSubpath()
            }
        }
        g.fill(sun,with:.color(sand(0xFFFADE).opacity(0.81)))
        g.fill(shade,with:.color(sand(0x583821).opacity(0.43)))
        g.fill(chips,with:.color(sand(0xA07144).opacity(0.33)))
        if let dust = LimestoneGrain.tile {
            g.fill(base,with:.tiledImage(dust, scale:0.5))
            if flag {
                var calm = g
                calm.opacity = 0.85
                calm.fill(flat,with:.linearGradient(Gradient(colors:[sand(tint,light+6),sand(tint,light-6)]),startPoint:CGPoint(x:box.midX,y:a.y),endPoint:CGPoint(x:box.midX,y:b.y)))
            }
        }
    }
}

enum LimestoneGrain {
    // Fine pores and broader mineral clouds, generated once, shared by all stones.
    static let tile: Image? = {
        let n = 256
        var q = Quarry(seed: 943)
        var noise = [CGFloat](repeating:0,count:n*n)
        for step in [2, 5, 16, 32] {
            let count = n / step
            let field = (0..<(count*count)).map { _ in q.signed() }
            for y in 0..<n {
                let v = CGFloat(y*count)/CGFloat(n)
                for x in 0..<n {
                    let u = CGFloat(x*count)/CGFloat(n)
                    let ix = Int(u), iy = Int(v)
                    let fx = u - CGFloat(ix), fy = v - CGFloat(iy)
                    func row(_ j: Int) -> CGFloat {
                        let k = (j%count)*count
                        return field[k+ix]*(1-fx) + field[k+(ix+1)%count]*fx
                    }
                    noise[y*n+x] += (row(iy)*(1-fy)+row(iy+1)*fy) * 0.10
                }
            }
        }
        var bytes = [UInt8]()
        for v in noise {
            let z = v + q.signed()*0.16
            let alpha = min(1,abs(z)*(z > 0 ? 1.8 : 0.92))
            let rgb = z > 0 ? [255,251,221] : [93,54,28]
            for k in rgb { bytes.append(UInt8(CGFloat(k)*alpha)) }
            bytes.append(UInt8(255*alpha))
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cg = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                               space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return nil }
        return Image(decorative:cg, scale:1)
    }()
}
