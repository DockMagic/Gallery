import SwiftUI

// All distances, including the lathe pitch, are in Dock points.
struct Turning: Equatable {
    let face: CGRect
    let radius: Double
    let width: Double
    let control: Bool
    let lean: Double

    init(_ r: CGRect, side: Bool, control: Bool = false) {
        self.control = control
        let short = min(r.width, r.height)
        let square = r.width < r.height * 1.3
        let dx: Double
        let dy: Double
        if control {
            dx = 0
            dy = 0
        } else if side {
            dx = max(0, min(6, (r.width - 57) / 2))
            dy = min(5.5, max(-2.4, (r.height - 57) / 2))
        } else {
            dx = square ? min(-1.5, max(-2.45, short*0.125 - 8)) : -0.6
            dy = square ? dx : min(4, max(0, (r.height - 35) * 0.2))
        }
        face = r.insetBy(dx: dx, dy: dy)
        radius = control ? short * 0.49 : min(0.23 * min(face.width, face.height), square ? 14 : 10)
        width = control ? 4 : (side ? 8.4 : 7.7)
        lean = sin(r.midX * 0.23 + r.midY * 0.12) * 0.43
    }

    func distance(_ x: Double, _ y: Double) -> Double {
        let a = abs(x - face.midX) - face.width * 0.5 + radius
        let b = abs(y - face.midY) - face.height * 0.5 + radius
        return (min(a,b) > 0 ? sqrt(a*a + b*b) : max(a,b)) - radius
    }

    func contour(_ offset: Double) -> Path {
        Path(roundedRect: face.insetBy(dx: -offset, dy: -offset),
             cornerRadius: radius + offset, style: .circular)
    }
}

struct Blank: Equatable {
    let size: CGSize
    let side: Bool
    let plates: [Turning]
    let seats: [Turning]

    var length: Double { side ? size.height : size.width }
    var breadth: Double { side ? size.width : size.height }
    var corner: Double { min(14, breadth * 0.2) }
}

private struct Hammer {
    let x, y, depth, ax, ay, bx, by: Double
    init(_ x: Double, _ y: Double, _ r: Double, _ angle: Double, _ depth: Double) {
        self.x = x
        self.y = y
        self.depth = depth
        ax = cos(angle) / r
        ay = sin(angle) / r
        bx = -sin(angle) / (r * 0.71)
        by = cos(angle) / (r * 0.71)
    }

    // Concave shallow cap with an irregular lip. A blow changes the reflected
    // light on both slopes, but the cutter still runs across the depression.
    func slope(_ px: Double, _ py: Double) -> Double {
        let dx = px - x, dy = py - y
        let u = ax*dx + ay*dy
        let v = bx*dx + by*dy
        let s = u*u + v*v + 0.19*u*v*v
        if s >= 1 { return 0 }
        let rim = min(1, (1-s)*5)
        return depth * rim * ((dx*0.11 + dy*0.18) * (1.25 - 0.45*s) - 0.07)
    }
}

private struct AlloyGrain {
    var seed: UInt64 = 5738
    mutating func sample() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 40) / 16777216
    }
}

private func unit(_ n: Double) -> Double { min(1, max(0, n)) }

struct Bronze {
    let blank: Blank
    private let blows: [[Hammer]]
    private let cols: Int
    private let parts: [[Turning]]

    init(_ shape: Blank) {
        blank = shape
        // Bin the impressions so each pixel only samples nearby hammer blows.
        let nx = Int(shape.size.width / 12) + 1
        let ny = Int(shape.size.height / 12) + 1
        cols = nx
        var grid = Array(repeating: [Hammer](), count: nx*ny)
        var gen = AlloyGrain()
        for row in 0..<ny {
            for col in 0..<nx {
                let x = (Double(col) + gen.sample()) * 12
                let y = (Double(row) + gen.sample()) * 12
                let h = Hammer(x,y, 5.3 + gen.sample()*3.6, gen.sample()*3.14, 0.22 + gen.sample()*0.24)
                for i in max(0,row-1)...min(row+1,ny-1) {
                    for j in max(0,col-1)...min(col+1,nx-1) {
                        grid[i*nx+j].append(h)
                    }
                }
            }
        }
        blows = grid
        let all = shape.plates + shape.seats
        parts = (0...Int(shape.length/12)).map { index in
            let a = Double(index*12)
            return all.filter { p in
                let r = p.face
                return shape.side ? r.minY <= a+21 && r.maxY >= a-9 : r.minX <= a+21 && r.maxX >= a-9
            }
        }
    }

    // Tone ramp from the warm dark valley to the pale specular edge.
    private func metal(_ v: Double) -> SIMD3<Double> {
        let t = unit(v)
        let low = SIMD3<Double>(53, 21, 6)
        let middle = SIMD3<Double>(212, 139, 47)
        let light = SIMD3<Double>(255, 241, 170)
        return low + (middle-low)*min(1,t*1.82) + (light-middle)*max(0,(t-0.55)/0.45)
    }

    private func shade(_ x: Double, _ y: Double, _ grain: Double) -> SIMD3<Double> {
        let side = blank.side
        let a = side ? y : x, b = side ? x : y
        var near: Turning?
        var d = 10.0
        for p in parts[Int(a/12)] {
            let gap = p.distance(x,y)
            if gap < d {
                d = gap
                near = p
            }
        }

        if let p = near, d <= 0 {
            let t = (y-p.face.minY) / p.face.height
            let brush = 1.7*sin(9.4*y + sin(y*6.8)) + 3.8*grain
            let warmth = 5*cos(t*4 - 0.8) + 4*cos(x*0.083 + y*0.026) + brush
            let silk = SIMD3<Double>(248,217,152) + SIMD3<Double>(0.4,1,1.4)*warmth
            let toe = unit(1 + d / (p.control ? 1.6 : 2.6))
            return silk - SIMD3<Double>(10,24,35)*(toe*toe)
        }

        var dent = 0.0
        for h in blows[Int(y/12)*cols+Int(x/12)] {
            dent += h.slope(x,y)
        }
        // A round lathe centre just inside the control end. Along the long
        // rails the tool follows nested contours of the same bronze blank.
        let u = a - (blank.length - min(blank.length*0.44, blank.breadth*0.87))
        let v = b - blank.breadth * 0.46
        let r = sqrt(u*u + v*v)
        let phi = atan2(v,u)
        let flash = pow(abs(cos(phi*2 + 0.53)), 6)
        let rad = blank.breadth * 0.49
        let da = max(0,abs(a-blank.length*0.5)-blank.length*0.5+rad)
        let db = b-blank.breadth*0.5
        let run = sqrt(da*da + db*db)
        let cross = unit((-u - 26) / 48)
        let wave = r*1.54 + 0.45*sin(r*0.79) + dent*0.8
        let circles = 0.105*cos(wave) + 0.084*sin(2*wave) + 0.048*cos(4*wave + 0.6)
        let track = run*1.47 + 0.34*sin(run*0.83) + dent*0.8
        let cut = circles*(1-cross) + cross*(0.105*sin(track) + 0.065*sin(track*2+1.1))
        let base = 0.43 + 0.096*sin(0.040*a + b*0.048) + 0.095*cos(0.028*a-b*0.096)
        var tone = base + 0.21*flash + cut + dent*0.91
        if let p = near, d < p.width {
            let ax = x - p.face.midX, ay = y - p.face.midY
            let tx = max(0,abs(ax) - p.face.width*0.5 + p.radius)
            let ty = max(0,abs(ay) - p.face.height*0.5 + p.radius)
            let ny = (ay < 0 ? -ty : ty) / (p.radius + d)
            let nx = (ax < 0 ? -tx : tx) / (p.radius + d)
            let light = -0.49*nx - 0.86*ny
            let angle = atan2(ay,ax) + p.lean
            let sheen = pow(abs(cos(2*angle + 0.73)), 5)
            let q = d / p.width
            let phase = q * 12.56637
            let turning = 0.285*sin(phase - 1.23) + 0.057*sin(2*phase - 0.84)
            let flat = 0.425 + 0.235*sheen + 0.113*cos(3*angle + 0.7) + 0.076*sin(a*0.067)
            let bank = flat + turning + 0.12*light*cos(phase-1.8) + 0.10*light
            let join = unit((q-0.775)*4.45)
            tone = bank*(1-join) + tone*join + dent*(1-join)*q*1.0
        }
        let cx = abs(x-blank.size.width*0.5) - blank.size.width*0.5 + blank.corner
        let cy = abs(y-blank.size.height*0.5) - blank.size.height*0.5 + blank.corner
        let edge = blank.corner - (min(cx,cy) > 0 ? sqrt(cx*cx + cy*cy) : max(cx,cy))
        if edge < 2.4 {
            let horizontal = (x < blank.size.width*0.5 ? 1.0 : -1.0) * max(0,cx)
            let vertical = (y < blank.size.height*0.5 ? 1.0 : -1.0) * max(0,cy)
            let shine = 0.045 + 0.2*(horizontal + vertical)/max(1,blank.corner-edge)
            tone += shine * unit((2.4-edge)*0.9) + 0.125*cos(edge*3.7+1.2) - 0.21*unit(1-edge)
        }
        return metal(tone + grain*0.067)
    }

    func render() -> CGImage? {
        let w = max(1, Int(ceil(blank.size.width*2)))
        let h = max(1, Int(ceil(blank.size.height*2)))
        var pixels = [UInt8]()
        pixels.reserveCapacity(w*h*4)
        var noise = AlloyGrain()
        for row in 0..<h {
            let y = (Double(row)+0.5)*blank.size.height/Double(h)
            for col in 0..<w {
                let x = (Double(col)+0.5)*blank.size.width/Double(w)
                let rgb = shade(x, y, noise.sample()-0.5)
                pixels.append(UInt8(clamping:Int(rgb.x)))
                pixels.append(UInt8(clamping:Int(rgb.y)))
                pixels.append(UInt8(clamping:Int(rgb.z)))
                pixels.append(255)
            }
        }
        guard let source = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width:w, height:h, bitsPerComponent:8, bitsPerPixel:32, bytesPerRow:4*w,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:source, decode:nil, shouldInterpolate:true, intent:.defaultIntent)
    }
}
