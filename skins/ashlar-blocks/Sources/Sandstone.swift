import SwiftUI

func sand(_ rgb: Int, _ a: Double = 1) -> Color {
    Color(.sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: a)
}

struct Quarry {
    var seed: UInt64
    init(_ i: Int) { seed = UInt64(truncatingIfNeeded: i &* 57373 &+ 31) }
    mutating func pick(_ lo: CGFloat = 0, _ hi: CGFloat = 1) -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return lo + (hi-lo) * CGFloat(seed >> 40) / 16777216
    }
}

// A single cached, seamless sheet of mineral flecks and shallow sediment beds.
private enum Grain {
    static let sheet: CGImage? = {
        let n = 512
        var rng = Quarry(124)
        var data = [UInt8](repeating: 0, count: n*n*4)
        var field = [CGFloat](repeating: 0, count: n*n)
        for (w,h,weight) in [(64,16,0.42), (16,8,0.30), (4,4,0.45), (2,2,0.54)] {
            let nx = n/w, ny = n/h
            let noise = (0..<(nx*ny)).map { _ in rng.pick(-1,1) }
            for j in 0..<n {
                let v = CGFloat(j % h)/CGFloat(h)
                let a = j/h*nx, b = (j/h+1)%ny*nx
                for i in 0..<n {
                    let u = CGFloat(i % w)/CGFloat(w)
                    let l = i/w, r = (l+1)%nx
                    let av = noise[a+l]*(1-u)+noise[a+r]*u
                    let bv = noise[b+l]*(1-u)+noise[b+r]*u
                    field[j*n+i] += (av*(1-v)+bv*v)*weight
                }
            }
        }
        for i in field.indices {
            let value = field[i] + rng.pick(-0.85,0.85)
            let a = UInt8(min(245, abs(value)*86))
            data[i*4] = value < 0 ? a/3 : a
            data[i*4+1] = value < 0 ? a/6 : a
            data[i*4+2] = value < 0 ? 0 : a - a/4
            data[i*4+3] = a
        }
        guard let src = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: n*4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: src, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()
}

func texture(_ g: GraphicsContext, _ r: CGRect, _ opacity: Double, _ seed: Int = 0) {
    guard let sheet = Grain.sheet else { return }
    var c = g
    c.opacity *= opacity
    c.clip(to: Path(r))
    let image = Image(decorative: sheet, scale: 2)
    var y = r.minY - CGFloat(seed*19 % 111)
    while y < r.maxY {
        var x = r.minX - CGFloat(seed*59 % 128)
        while x < r.maxX {
            c.draw(image, in: CGRect(x:x,y:y,width:256,height:256))
            x += 256
        }
        y += 256
    }
}

func polygon(_ coords: [(CGFloat,CGFloat)]) -> Path {
    Path { p in
        for (i,q) in coords.enumerated() {
            let v = CGPoint(x:q.0,y:q.1)
            if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
        }
        p.closeSubpath()
    }
}

func cut(_ r: CGRect, _ k: CGFloat) -> Path {
    let l = r.minX, t = r.minY, b = r.maxY, h = r.maxX
    let d = min(k, r.width/3, r.height/3)
    return polygon([(l+d,t),(h-d,t),(h,t+d),(h,b-d),(h-d,b),(l+d,b),(l,b-d),(l,t+d)])
}

func wash(_ g: inout GraphicsContext, _ r: CGRect, _ colors: [Int], _ radius: CGFloat = 0,
          across: Bool = false) {
    guard r.width > 0 && r.height > 0 else { return }
    let end = across ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)
    g.fill(radius > 0 ? cut(r,radius) : Path(r), with: .linearGradient(
        Gradient(colors: colors.map { sand($0) }),startPoint:r.origin,endPoint:end))
}

// Flutes are cut across the margin, in short groups made from one hand position.
// An asymmetrical spall at the end breaks up the otherwise parallel facets.
func toolBand(_ g: GraphicsContext, from a: CGPoint, to b: CGPoint,
              width: CGFloat, seed: Int, scale: CGFloat, light: Bool, cornerOnly: Bool = false) {
    let length = hypot(a.x-b.x,a.y-b.y)
    guard width > 1.7, length > 6 else { return }
    var c = g
    c.translateBy(x:a.x,y:a.y)
    c.rotate(by:.radians(atan2(b.y-a.y,b.x-a.x)))
    let vertical = abs(b.y-a.y) > abs(b.x-a.x)
    if vertical {
        c.translateBy(x:length,y:0)
        c.scaleBy(x:-1,y:1)
    }
    var rng = Quarry(seed)
    let unit = max(0.84,scale)
    var x = rng.pick(1,2.8)*unit
    var tilt = rng.pick(0.68,1.24)
    var remaining = 3
    while x < length {
        if remaining == 0 {
            tilt = rng.pick(0.5,1.2)
            remaining = Int(rng.pick(2,6))
            x += rng.pick(1.1,4.5)*unit
        }
        remaining -= 1
        let h = width*rng.pick(0.78,1)
        let pitch = rng.pick(7.5,13.2)*unit
        let w = pitch*rng.pick(0.65,0.94)
        let slant = h*tilt*rng.pick(0.8,1.25)
        if x+w+slant > length-0.65 { break }
        let u = x+slant, d = x+w, q = u+w
        let t = (width-h)*rng.pick(0.05,0.9)
        let end = h+t
        let shoulder = x+rng.pick(0.12,0.46)*w
        let heel = end-h*rng.pick(0.02,0.3)
        let start = u+w*rng.pick(0.3,0.62)
        let tone = rng.pick(0.64,0.99)
        defer { x += pitch }
        if cornerOnly && x < length*0.71 && q > length*0.29 { continue }
        let lip = polygon([(x-0.9,heel-0.5),(u-0.6,t),(start,t),(shoulder,end)])
        let floor = polygon([(u,t+0.23*h),(start,t),(q,t+0.09*h),
                             (d,heel),(shoulder,end),(x,heel)])
        let dark = light ? 0x834315 : 0x612808
        c.fill(lip,with:.color(sand(0xffefbd)))
        c.fill(floor,with:.linearGradient(Gradient(colors:[
            sand(dark,tone),sand(0xb9671d,tone*0.7),sand(0xffdc8c,0.28)]),
            startPoint:CGPoint(x:u,y:t),endPoint:CGPoint(x:d,y:end)))
        c.fill(polygon([(x,heel),(u,t+0.23*h),(start,t),(shoulder,end)]),
               with:.color(sand(dark,tone*0.76)))
        c.fill(polygon([(shoulder,end),(d,heel),(q,t+0.09*h),
                        (d+0.24*w,end),(shoulder,end)]),
               with:.color(sand(0xffebaf,light ? 0.73 : 0.54)))
    }
}
