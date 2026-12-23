import SwiftUI
import Foundation

// Small reusable glass sprites. The bore runs between the two flattened lips.
extension Glass {
    var pigment: (Double, Double, Double) {
        switch self {
        case .lagoon: (0.018, 0.815, 0.768)
        case .pool: (0.10, 0.93, 0.87)
        case .jade: (0.0, 0.68, 0.70)
        case .deep: (0.015, 0.25, 0.30)
        case .milk: (1, 0.98, 0.86)
        case .coral: (1, 0.31, 0.225)
        case .poppy: (1, 0.088, 0.11)
        case .ice: (0.43, 1, 0.93)
        case .amber: (1, 0.79, 0.095)
        }
    }

    func sprite(_ variant: Int, side: Bool) -> Image {
        let n = 40
        var data = [UInt8]()
        data.reserveCapacity(n*n*4)
        let (r,g,b) = pigment
        let shift = Double(variant) * 0.078 - 0.115
        func bell(_ x: Double, _ y: Double) -> Double { exp(-x*x-y*y) }
        for j in 0..<n {
            for i in 0..<n {
                let x = (Double(side ? j : i)+0.5)*2/Double(n)-1
                let y = (Double(side ? i : j)+0.5)*2/Double(n)-1
                let X = abs(x)
                let Y = abs(y)
                let rim = pow(X,2.6) + pow(Y,3.1)
                let alpha = max(0,min(1,(1-rim)*6.5))
                let cut = bell(x*2.68, (y+0.78)*5.1) + 0.82*bell(x*2.9, (y-0.81)*6.8)
                let light = 1.05 - 0.61*rim - 0.26*x - 0.18*y - 0.85*cut
                let lens = bell((x-0.61)*5.5,(y-0.27)*1.6)
                let line = bell((x+0.41+shift)*5.4, (y+0.20)*1.5)
                let spot = bell((x+0.39+shift)*5.9, (y+0.39-shift)*6)
                let lip = bell(x*1.45, (y+0.63+0.12*x*x)*11)
                let shine = 0.35*line + 0.79*spot + 0.26*lip + 0.28*lens
                func channel(_ pigment: Double) -> UInt8 {
                    let lit = pigment * (light + 0.53*lens) + shine
                    return UInt8(255 * alpha * max(0,min(1,lit)))
                }
                data.append(channel(r))
                data.append(channel(g))
                data.append(channel(b))
                data.append(UInt8(alpha*255))
            }
        }
        guard let provider = CGDataProvider(data: Data(data) as CFData),
              let cg = CGImage(width:n, height:n, bitsPerComponent:8, bitsPerPixel:32, bytesPerRow:n*4,
                               space:CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider:provider, decode:nil, shouldInterpolate:true, intent:.defaultIntent)
        else { return Image(systemName:"square.fill") }
        return Image(decorative:cg,scale:2)
    }
}

struct BeadBox {
    static let horizontal = BeadBox(side:false)
    static let vertical = BeadBox(side:true)
    let sprites: [Image]
    init(side: Bool) {
        sprites = Glass.allCases.flatMap { dye in (0..<4).map { dye.sprite($0,side:side) } }
    }

    func draw(_ seed: Seed, in context: GraphicsContext, color: Glass? = nil, amount: Double = 1, glint: Double? = nil) {
        var g = context
        g.translateBy(x:seed.point.x,y:seed.point.y)
        g.rotate(by:.radians(seed.angle))
        let w = seed.size.width
        let h = seed.size.height
        let rect = CGRect(x:-w/2,y:-h/2,width:w,height:h)
        g.opacity = amount
        g.draw(sprites[(color ?? seed.glass).rawValue*4+seed.variant],in:rect)
        if let t = glint {
            g.opacity = sin(t * .pi)
            g.clip(to:Path(roundedRect:rect,cornerRadius:min(w,h)*0.38))
            let x = (t-0.5)*w*0.66
            let y = (t-0.5)*h*0.44
            let p = CGPoint(x:x,y:y)
            let radius = min(w,h)*0.72
            let shine = Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2))
            g.fill(shine,with:.radialGradient(Gradient(colors:[.white,.white.opacity(0.86),.white.opacity(0)]),
                                               center:p,startRadius:0,endRadius:radius))
        }
    }
}

struct Textile: View, Equatable {
    let loom: Loom
    var body: some View {
        Canvas { g, _ in
            let box = loom.side ? BeadBox.vertical : BeadBox.horizontal
            warp(in:&g)
            let start = loom.fringe + 0.65
            let bed = CGRect(origin:loom.point(start,0.85),
                             size:loom.side ? CGSize(width:loom.width-1.7,height:loom.length-2*start)
                                            : CGSize(width:loom.length-2*start,height:loom.width-1.7))
            g.fill(Path(roundedRect:bed,cornerRadius:3),with:.color(Color(red:0.025,green:0.13,blue:0.14)))
            for k in 1..<loom.courses {
                let v = Double(k)*loom.step+0.5
                var cord = Path()
                cord.move(to:loom.point(start,v))
                cord.addLine(to:loom.point(loom.length-start,v))
                g.stroke(cord,with:.color(Color(red:0.53,green:0.56,blue:0.43).opacity(0.48)),lineWidth:0.7)
            }
            for hole in loom.openings {
                let r = hole.rect
                let face = loom.side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
                let pad = hole.control ? 2.7 * loom.scale : 1.7
                let path = Path(roundedRect:face.insetBy(dx:-pad,dy:-pad),
                                cornerRadius:hole.control ? face.height*0.57 : 6*loom.scale)
                let suede = Gradient(colors:[Color(red:0.055,green:0.048,blue:0.059),
                                             Color(red:0.163,green:0.131,blue:0.132),
                                             Color(red:0.128,green:0.102,blue:0.107),
                                             Color(red:0.079,green:0.055,blue:0.059)])
                g.fill(path,with:.linearGradient(suede,startPoint:CGPoint(x:0,y:face.minY-2),
                                                 endPoint:CGPoint(x:0,y:face.maxY+3)))
                var nap = g
                nap.clip(to:path)
                nap.opacity = 0.04
                nap.draw(Self.suede,in:face.insetBy(dx:-pad,dy:-pad))
            }
            let seeds = loom.seeds()
            var shade = Path()
            for s in seeds {
                let rect = CGRect(x:s.point.x-s.size.width/2+0.12,y:s.point.y-s.size.height/2+0.34,
                                  width:s.size.width,height:s.size.height)
                shade.addRoundedRect(in:rect,cornerSize:CGSize(width:1.8,height:1.8))
            }
            g.fill(shade,with:.color(.black.opacity(0.64)))
            for s in seeds { box.draw(s,in:g) }
        }
    }

    // Very shallow, static tonal variation in the nap of the suede.
    private static let suede: Image = {
        let width = 448
        let height = 124
        var noise = [UInt8]()
        var seed: UInt32 = 58
        for _ in 0..<(width*height) {
            seed = seed &* 1664525 &+ 1013904223
            noise.append(UInt8(seed >> 24))
        }
        guard let provider = CGDataProvider(data:Data(noise) as CFData),
              let cg = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:8,
                               bytesPerRow:width,space:CGColorSpaceCreateDeviceGray(),
                               bitmapInfo:[],provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
        else { return Image(systemName:"square.fill") }
        return Image(decorative:cg,scale:2)
    }()

    func warp(in g: inout GraphicsContext) {
        let length = loom.fringe
        guard length > 1 else { return }
        for end in [false,true] {
            for i in 0..<loom.courses {
                let v = 0.5 + loom.step * (Double(i)+0.5)
                let wave = sin(Double(i)*7.8 + (end ? 3 : 0))
                func p(_ u: Double, _ d: Double) -> CGPoint { loom.point(end ? loom.length-u : u,v+d) }
                for strand in [-1.0,0.0,1.0] {
                    let tip = 1.05 + length*(0.12+0.09*wave+0.055*strand)
                    let bend = wave*0.57 + strand*1.05
                    var thread = Path()
                    thread.move(to:p(length+2,strand*0.36))
                    thread.addQuadCurve(to:p(tip,bend),control:p(length*0.51,0.75*strand-wave*0.31))
                    g.stroke(thread,with:.color(Color(red:0.25,green:0.15,blue:0.09)),style:StrokeStyle(lineWidth:1.64,lineCap:.round))
                    g.stroke(thread,with:.color(Color(red:0.95,green:0.80,blue:0.55)),style:StrokeStyle(lineWidth:1.04,lineCap:.round))
                }
            }
        }
    }
}
