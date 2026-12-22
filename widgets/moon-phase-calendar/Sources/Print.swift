import SwiftUI

enum Emulsion {
    static let plate: CGImage = {
        let n = 320
        var seed: UInt64 = 713
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            return Double(seed >> 32) / 4294967296
        }
        var pixels = [Double](repeating: 0, count: n*n)
        let seas: [(Double,Double,Double,Double)] = [
            (-0.31,-0.40,0.35,0.3),(-0.68,-0.09,0.24,0.44),
            (-0.43,0.22,0.24,0.16),(0.26,-0.31,0.19,0.19),
            (0.44,-0.06,0.24,0.17),(0.58,0.14,0.15,0.18),
            (0.73,-0.31,0.12,0.14),(0.02,0.09,0.14,0.14)]
        for i in pixels.indices {
            let x = Double(i%n)/160-1, y = Double(i/n)/160-1
            var field = 0.0
            for (u,v,w,h) in seas {
                let dx = (x-u)/w, dy = (y-v)/h
                field = max(field,1-dx*dx-dy*dy)
            }
            var noise = 0.0
            for scale in [12.0,27.0,59.0,125.0,240.0] {
                noise += sin(x*scale+sin(y*scale))*cos(y*scale*1.1+cos(x*scale))*0.23
            }
            let sea = min(1,max(0,(field+noise-0.1)*2))
            let limb = sqrt(max(0,1-x*x-y*y))
            pixels[i] = 161 + 65*limb - 80*sea + noise*74 + (random()-0.5)*53
        }
        for j in 0..<2300 {
            let u = j == 0 ? 128 : Int(random()*Double(n))
            let v = j == 0 ? 263 : Int(random()*Double(n))
            let r = j == 0 ? 8 : 0.7 + pow(random(),6)*6
            let span = Int(1.5*r)+1
            for y in max(0,v-span)...min(n-1,v+span) {
                for x in max(0,u-span)...min(n-1,u+span) {
                    let dx = Double(x-u)/r, dy = Double(y-v)/r
                    let distance = hypot(dx,dy)
                    let relief = distance < 0.88 ? -38 + 70*(dx+dy) : 50 - 38*(dx+dy)
                    pixels[y*n+x] += relief * min(1,max(0,(1.34-distance)*2))
                }
            }
        }
        let data = Data(pixels.map { UInt8(clamping: Int($0)) })
        return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:n,
            space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),
            provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    }()
}

struct Light: Shape {
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let sign = sin(phase*2*Double.pi) >= 0 ? 1.0 : -1.0
        let k = cos(phase*2*Double.pi)
        var path = Path()
        for i in 0...128 {
            let angle = Double(i)*Double.pi/64
            let x = abs(sin(angle))*sign*(i <= 64 ? 1 : k)
            let point = CGPoint(x:rect.midX+x*rect.width/2,y:rect.midY-cos(angle)*rect.height/2)
            if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
        }
        path.closeSubpath()
        return path
    }
}

struct PrintMoon: View {
    let phase: Double
    let diameter: CGFloat
    var body: some View {
        let photo = Image(decorative:Emulsion.plate,scale:2).resizable()
        ZStack {
            Circle().fill(.black)
            photo.opacity(0.21)
            photo.mask(Light(phase:phase))
            Circle().strokeBorder(.white.opacity(0.38),lineWidth:0.65)
        }
        .frame(width:diameter,height:diameter)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

// Keep the tile's texture and rim inside one disk, without an outer shadow.
struct TileMoon: View {
    let phase: Double

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin:.zero,size:size)
            let disk = Path(ellipseIn:rect)
            let photo = Image(decorative:Emulsion.plate,scale:2)
            context.clip(to:disk)
            context.fill(disk,with:.color(.black))
            var dark = context
            dark.opacity = 0.21
            dark.draw(photo,in:rect)
            var lit = context
            lit.clip(to:Light(phase:phase).path(in:rect))
            lit.draw(photo,in:rect)
            context.stroke(disk,with:.color(.white.opacity(0.38)),lineWidth:1.3)
        }
        .accessibilityHidden(true)
    }
}
