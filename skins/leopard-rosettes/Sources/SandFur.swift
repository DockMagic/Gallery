import SwiftUI

struct SandFur: View {
    let side: Bool
    var body: some View {
        Canvas { g, size in
            let length = side ? size.height : size.width
            let breadth = side ? size.width : size.height
            if side {
                g.translateBy(x: size.width, y: 0)
                g.rotate(by: .degrees(90))
            }
            let bar = CGRect(x: 0, y: 0, width: length, height: breadth)
            g.fill(Path(bar), with: .linearGradient(
                Gradient(colors: [.pelt(0xffdd92), .pelt(0xe6a84f), .pelt(0xfac572),
                                  .pelt(0xffdc91), .pelt(0xe9a74d)]),
                startPoint: .zero, endPoint: CGPoint(x:0,y:breadth)))
            var rng = PeltRandom(625)
            var x: CGFloat = -30
            while x < length {
                let mid = CGPoint(x: x, y: rng.unit() * breadth)
                let shade: Color = rng.unit() > 0.55 ? .pelt(0xfff0bc) : .pelt(0xba5512)
                g.fill(Path(bar), with: .radialGradient(
                    Gradient(colors: [shade.opacity(0.42), .clear]), center: mid, startRadius: 0, endRadius: 48))
                x += 29 + 33 * rng.unit()
            }
            let scale = min(1.48, max(0.85, breadth / 66))
            let rows = max(3,Int((breadth / (17 * scale)).rounded()))
            for row in 0..<rows {
                var random = PeltRandom(9393 * row + 733)
                var cx = 9 + 11 * random.unit()
                while cx < length + 4 {
                    let radius = (7.1 + random.unit()*3.9) * scale
                    let fraction = CGFloat(row)/CGFloat(rows-1)
                    let cy = 5 + fraction * (breadth-10) + (random.unit()-0.5)*7
                    var spot = g
                    spot.translateBy(x: cx, y: cy)
                    spot.rotate(by: .radians(random.unit()*3.14159))
                    spot.scaleBy(x: radius, y: radius * (0.66 + 0.36*random.unit()))
                    mark(&spot, rng: &random)
                    cx += 2*radius + (7 + 13*random.unit()) * scale
                }
            }
        }
    }

    private func mark(_ g: inout GraphicsContext, rng: inout PeltRandom) {
        let phase = rng.unit()*6
        func point(_ a: CGFloat, _ r: CGFloat) -> CGPoint {
            let wobble = 1 + 0.15*cos(3*a+phase) + 0.09*sin(5*a-phase)
            return CGPoint(x:r*cos(a)*wobble, y:r*sin(a)*wobble)
        }
        var amber = Path()
        amber.addLines((0...42).map { point(CGFloat($0) * .pi / 21, 0.74) })
        g.fill(amber, with:.radialGradient(Gradient(colors:[.pelt(0xf39a2a), .pelt(0xb75b1e)]),
                                            center:.zero, startRadius:0, endRadius:0.84))
        let count = rng.unit() < 0.56 ? 2 : 3
        let cut = rng.unit() * 1.25
        let breaks: [CGFloat] = count == 2 ? [0,2.3+cut*1.6,2 * .pi] : [0,1.65+cut,4.0+cut*0.45,2 * .pi]
        for j in 0..<count {
            let from = breaks[j] + 0.08 + rng.unit()*0.33
            let to = breaks[j+1] - 0.12 - rng.unit()*0.35
            var outside = [CGPoint](), inside = [CGPoint]()
            let width = 0.228 + 0.111*rng.unit()
            for i in 0...32 {
                let f = CGFloat(i)/32
                let a = from+(to-from)*f
                let w = width * pow(sin(.pi*f),0.36) * (1+0.23*cos(4*a))
                let r = 0.69 + 0.07*sin(3*a-phase)
                outside.append(point(a, r+w+rng.unit()*0.092))
                inside.append(point(a, r-w+rng.unit()*0.073))
            }
            var arc = Path()
            arc.addLines(outside)
            for p in inside.reversed() { arc.addLine(to:p) }
            arc.closeSubpath()
            g.fill(arc, with:.linearGradient(Gradient(colors:[.pelt(0x412315), .pelt(0x150e0a), .pelt(0x24130c)]),
                                             startPoint:CGPoint(x:-1,y:-1),endPoint:CGPoint(x:1,y:1)))
        }
    }
}

struct FurLight: View {
    let side: Bool
    let tiles: [CGRect]

    // A small, seamless luminance map. Average along the nap and keep fine guard hairs.
    static let nap: CGImage? = {
        let n = 384
        var random = PeltRandom(1845)
        let noise = (0..<(n*n)).map { _ in random.unit() - 0.5 }
        var pixels = [UInt8](repeating: 0, count: n*n)
        for y in 0..<n {
            for x in 0..<n {
                let slope = 0.31 + 0.18*sin(CGFloat(x)*2 * .pi/CGFloat(n)) + 0.13*cos(CGFloat(y)*4 * .pi/CGFloat(n))
                var value = noise[y*n+x] * 37
                for i in 0..<9 {
                    let row = (y + n - Int((CGFloat(i) * slope).rounded())) % n
                    value += noise[row*n+(x+n-i)%n] * 74
                }
                pixels[y*n+x] = UInt8(clamping: Int(128+value))
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: n,height:n,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:n,
                       space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }()

    var body: some View {
        Canvas { g, size in
            let bar = CGRect(origin:.zero,size:size)
            var mask = Path(bar)
            for tile in tiles {
                let track = FurTrack(tile:tile,side:side,bar:size)
                mask.addRoundedRect(in:track.face,cornerSize:CGSize(width:track.faceRadius,height:track.faceRadius))
            }
            if let nap = Self.nap {
                var fur = g
                fur.clip(to:mask,style:FillStyle(eoFill:true))
                fur.opacity = 0.21
                let image = Image(decorative: nap,scale:2)
                for y in stride(from:CGFloat(0),to:size.height,by:192) {
                    for x in stride(from:CGFloat(0),to:size.width,by:192) {
                        fur.draw(image,in:CGRect(x:x,y:y,width:192,height:192))
                    }
                }
            }
            for i in 0..<3 {
                let inset = CGFloat(i)+0.5
                let path = Path(roundedRect:bar.insetBy(dx:inset,dy:inset),cornerRadius:13-inset)
                let light = Color.pelt(0xffedbc).opacity(0.40 / CGFloat(i+1))
                let dark = Color.pelt(0x451903).opacity(0.44 / CGFloat(i+1))
                g.stroke(path, with:.linearGradient(Gradient(colors:[light,.clear,dark]),
                    startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)),lineWidth:1.15)
            }
        }
    }
}
