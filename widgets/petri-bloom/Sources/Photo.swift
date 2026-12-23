import SwiftUI

extension Stain {
    // Backlit gel, midtone, dense growth and specular crest.
    var ramp: [Int] {
        switch self {
        case .carmine: [0x400d21,0x9f1834,0xff6940,0xffcf79,0xfff8ca]
        case .jade: [0x052b31,0x056158,0x10d999,0xb4ff9d,0xffffd8]
        case .amber: [0x3c170b,0x9d420b,0xf79117,0xffde79,0xfffed1]
        case .azure: [0x081e46,0x153f94,0x219eea,0x73f9ff,0xeaffff]
        case .iris: [0x210e45,0x581a88,0xaa56ff,0xffaceb,0xfff3ff]
        case .rose: [0x410f35,0x99225d,0xff5089,0xffbfbb,0xfffaea]
        }
    }
    var light: Color { Color(rgb:ramp[3]) }
    var tone: Color { Color(rgb:ramp[2]) }
}

extension Color {
    init(rgb: Int) {
        self.init(red:Double(rgb>>16 & 255)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255)
    }
}

enum Photo {
    static func bitmap(_ bytes: [UInt8], _ n: Int) -> CGImage? {
        guard let source = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:source,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }

    static let grain: CGImage? = {
        var bytes = [UInt8]()
        var seed: UInt32 = 312
        for _ in 0..<(720*720) {
            seed = seed &* 1664525 &+ 1013904223
            let v = UInt8(seed >> 24)
            bytes.append(v)
            bytes.append(v)
            bytes.append(v)
            bytes.append(255)
        }
        return bitmap(bytes,720)
    }()

    static func field(_ dish: Culture) -> CGImage? {
        // Interpolate the concentrations before staining to retain a crisp contour.
        let n = Culture.n*2, ramp = dish.stain.ramp
        var bytes = [UInt8](repeating:255,count:n*n*4)
        var b = [Float](repeating:0,count:n*n)
        for y in 0..<n {
            let row = y/2*Culture.n
            let other = min(Culture.n-1,max(0,y/2+(y%2 == 0 ? -1 : 1)))*Culture.n
            for x in 0..<n {
                let u = x/2, v = min(Culture.n-1,max(0,u+(x%2 == 0 ? -1 : 1)))
                let a = dish.b[row+u]*3 + dish.b[row+v]
                let c = dish.b[other+u]*3 + dish.b[other+v]
                b[y*n+x] = (a*3+c)*0.0625
            }
        }
        for i in b.indices {
            let dx = b[min(i+1,b.count-1)] - b[max(0,i-1)]
            let dy = b[min(i+n,b.count-1)] - b[max(0,i-n)]
            let bevel = min(1.35,max(-1.35,6.8*(dx+dy)))
            let density = max(0, b[i]-0.11)
            let level = min(3.6,density*16) + bevel + b[i]*0.6 + 0.15
            let v = min(3.999,max(0,level))
            let j = Int(v), t = v - Float(j)
            for ch in 0..<3 {
                let shift = 16 - 8*ch
                let lo = Float((ramp[j] >> shift) & 255)
                let hi = Float((ramp[j+1] >> shift) & 255)
                bytes[4*i+ch] = UInt8(clamping:Int(lo + t*(hi-lo)))
            }
        }
        return bitmap(bytes,n)
    }
}

struct Plate: View {
    let stain: Stain
    let field: CGImage?
    var small = false
    var shine: Double = 0

    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width,g.size.height)
            let inner = d * (small ? 0.84 : 0.912)
            ZStack {
                Circle().fill(Color(rgb:0x09080c))
                ZStack {
                    Circle().fill(Color(rgb:stain.ramp[0]))
                    if let field {
                        Image(decorative:field,scale:1).resizable().interpolation(.high)
                    }
                    RadialGradient(colors:[stain.tone.opacity(0.2),.clear,.black.opacity(0.13)],
                                   center:UnitPoint(x:0.38,y:0.29),startRadius:0,endRadius:inner*0.63)
                    Circle().fill(RadialGradient(stops:[
                        .init(color:.clear,location:0.78),.init(color:stain.tone.opacity(0.28),location:0.94),
                        .init(color:stain.light.opacity(0.46),location:0.975),.init(color:.black.opacity(0.52),location:1)
                    ],center:.center,startRadius:0,endRadius:inner/2))
                    if (!small || d > 80), let grain = Photo.grain {
                        Image(decorative:grain,scale:1).resizable().blendMode(.overlay).opacity(0.23)
                        Dew()
                    }
                }.frame(width:inner,height:inner).clipShape(Circle())
                Glass(stain:stain, small:small)
                Canvas { ctx,size in
                    let r = size.width * (small ? 0.461 : 0.481)
                    if !small || d > 80 {
                        for (angle,length) in [(197.0,59.0),(34,33),(295,12),(128,7)] {
                            var p = Path()
                            let centre = CGPoint(x:d/2,y:d/2)
                            p.addArc(center:centre,radius:d*(small ? 0.418 : 0.452),startAngle:.degrees(angle),endAngle:.degrees(angle+length),clockwise:false)
                            p.addQuadCurve(to:CGPoint(x:d/2+d*(small ? 0.418 : 0.452)*cos(angle * .pi/180),
                                                     y:d/2+d*(small ? 0.418 : 0.452)*sin(angle * .pi/180)),
                                           control:CGPoint(x:d/2+0.45*d*cos((angle+length/2) * .pi/180),
                                                           y:d/2+0.45*d*sin((angle+length/2) * .pi/180)))
                            ctx.fill(p,with:.color(.white.opacity(0.21)))
                        }
                    }
                    for (angle,length,width,opacity) in [(202.0,36.0,0.009,0.97),(241,9,0.007,0.85),(36,25,0.006,0.84),(68,5,0.005,0.9)] {
                        var p = Path()
                        p.addArc(center:CGPoint(x:d/2,y:d/2),radius:r,startAngle:.degrees(angle),
                                 endAngle:.degrees(angle+length),clockwise:false)
                        ctx.stroke(p,with:.color(.white.opacity(opacity)),style:StrokeStyle(lineWidth:max(small ? 1.3 : 1,width*d),lineCap:.round))
                    }
                }.rotationEffect(.degrees(shine))
            }.frame(width:d,height:d)
        }.aspectRatio(1,contentMode:.fit)
    }
}

private struct Dew: View {
    var body: some View {
        Canvas { ctx,size in
            let d = size.width
            var state: UInt32 = 127
            func next() -> Double {
                state = state &* 1664525 &+ 1013904223
                return Double(state)/Double(UInt32.max)
            }
            for i in 0..<290 {
                let a = next()*2*Double.pi, radius = d*0.48*sqrt(next())
                let x = d/2+radius*cos(a), y = d/2+radius*sin(a)
                let r = (i%15 == 0 ? 0.0035 : 0.0006)*d*(0.5+next()*2)
                let p = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
                ctx.fill(p,with:.color(.white.opacity(0.12+0.24*next())))
                if i%15 == 0 {
                    ctx.stroke(p,with:.linearGradient(Gradient(colors:[.white.opacity(0.85),.black.opacity(0.4),.white.opacity(0.6)]),
                                startPoint:CGPoint(x:x-r,y:y-r), endPoint:CGPoint(x:x+r,y:y+r)),lineWidth:d*0.0024)
                }
            }
        }
    }
}

private struct Glass: View {
    let stain: Stain
    let small: Bool
    var body: some View {
        Canvas { ctx,size in
            let d = size.width
            let colors = [Color.white,Color(rgb:0x64606b),.white,.black,stain.light,.white,Color(rgb:0x716168),.black,.white,stain.tone,.white]
            func wall(_ radius: Double,_ thickness: Double,_ angle: Double,_ alpha: Double) {
                let inset = d*(0.5-radius)
                let circle = Path(ellipseIn:CGRect(x:inset,y:inset,width:d-2*inset,height:d-2*inset))
                ctx.opacity = alpha
                ctx.stroke(circle,with:.conicGradient(Gradient(colors:colors),center:CGPoint(x:d/2,y:d/2),angle:.degrees(angle)),lineWidth:d*thickness)
            }
            if small {
                wall(0.456,0.082,215,0.82)
                wall(0.434,0.023,38,0.92)
                wall(0.485,0.022,200,1)
            } else {
                wall(0.477,0.044,216,0.62)
                wall(0.496,0.005,30,1)
                wall(0.490,0.008,212,0.72)
                wall(0.484,0.004,212,0.97)
                wall(0.476,0.009,78,0.5)
                wall(0.469,0.003,135,1)
                wall(0.460,0.012,42,0.77)
                wall(0.455,0.003,210,0.95)
                wall(0.448,0.003,44,0.5)
            }
        }
    }
}
