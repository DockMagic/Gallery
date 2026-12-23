import SwiftUI

// Figure dimensions use the same 200 by 440 coordinate space as the engraving.
struct Pigment {
    let diameter: CGFloat
    let red, green, blue, density: Double
    var color: Color { Color(red:red,green:green,blue:blue) }

    static func pain(_ score: Int) -> Self {
        let t = Double(min(10,max(0,score))) / 10
        return Self(diameter:84+78*t,red:0.94-0.24*t,green:0.37-0.34*t,
                    blue:0.095+0.04*t,density:0.57+0.35*t)
    }
    static let pending = Pigment(diameter:108,red:0.91,green:0.34,blue:0.13,density:0.52)
    static func heat(_ days: Int) -> Self {
        let d = Double(min(15,max(0,days)))
        let warm = min(1,max(0,(d-2)/5))
        let deep = max(0,(d-7)/8)
        return Self(diameter:d == 0 ? 0 : 20+8.6*d,
                    red:0.88 - 0.025*warm - 0.31*deep,
                    green:0.565 - 0.37*warm - 0.19*deep,
                    blue:0.048 + 0.04*warm + 0.065*deep,
                    density:0.40 + 0.033*d + 0.09*warm)
    }

    // Keep the wash centered on the joint. Near a page edge it wicks along
    // the margin and pools a little farther inward instead of clipping.
    func bounds(at p: CGPoint, in size: CGSize, scale: CGFloat) -> CGRect {
        let miniature = scale < 0.3
        let extent = miniature ? max(8,diameter*scale*1.11) : diameter*scale
        func axis(_ mid: CGFloat, _ span: CGFloat) -> (CGFloat,CGFloat) {
            let bleed: CGFloat = miniature ? 1 : 0
            let room = max(0,min(mid,span-mid)+bleed)
            let length = min(extent,span+2*bleed,room*3.0)
            return (max(-bleed,min(span+bleed-length,mid-length/2)),length)
        }
        let (x,w) = axis(p.x,size.width)
        let (y,h) = axis(p.y,size.height)
        return CGRect(x:x,y:y,width:w,height:h)
    }
}

// Make the paper texture once. All visible frames reuse these three alpha masks.
private struct WashPaper {
    static let shared = WashPaper()
    let water, sediment, reflection: CGImage?

    private static func random(_ x: Int, _ y: Int) -> Double {
        var bits = UInt32(truncatingIfNeeded:x) &* 374761393 &+ UInt32(truncatingIfNeeded:y) &* 668265263
        bits = (bits ^ (bits >> 13)) &* 1274126177
        return Double(bits ^ (bits >> 16)) / Double(UInt32.max)
    }
    private static func noise(_ x: Double, _ y: Double) -> Double {
        let i = Int(floor(x)), j = Int(floor(y))
        let u = x-Double(i), v = y-Double(j)
        let a = u*u*(3-2*u), b = v*v*(3-2*v)
        let top = random(i,j)*(1-a) + random(i+1,j)*a
        let bottom = random(i,j+1)*(1-a) + random(i+1,j+1)*a
        return top*(1-b) + bottom*b - 0.5
    }
    private static func mask(_ bytes: [UInt8], side: Int) -> CGImage? {
        guard let source = CGDataProvider(data:Data(bytes) as CFData) else { return nil }
        return CGImage(width:side,height:side,bitsPerComponent:8,bitsPerPixel:32,
                       bytesPerRow:side*4,space:CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider:source,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }
    private init() {
        let n = 192
        var wet = [UInt8](), dry = [UInt8](), gloss = [UInt8]()
        wet.reserveCapacity(n*n*4)
        dry.reserveCapacity(n*n*4)
        gloss.reserveCapacity(n*n*4)
        func clamp(_ x: Double) -> Double { min(1,max(0,x)) }
        func deposit(_ alpha: Double, into bytes: inout [UInt8]) {
            let a = UInt8(255*clamp(alpha))
            bytes.append(a)
            bytes.append(a)
            bytes.append(a)
            bytes.append(a)
        }
        for j in 0..<n {
            for i in 0..<n {
                let x = (Double(i)+0.5)*2/Double(n)-1
                let y = (Double(j)+0.5)*2/Double(n)-1
                let radius = hypot(x,y)
                let tide = Self.noise(3*x+3,3*y-1)
                let fleck = Self.noise(12*x,12*y+8)
                let fiber = Self.noise(34*x,34*y)
                let speck = Self.random(i,j)-0.5
                let cloud = Self.noise(4*x+29,4*y+8)
                let margin = clamp((0.993-radius)*10)
                let edge = radius + 0.37*tide + 0.16*fleck + 0.10*fiber + 0.034*speck
                let damp = clamp((0.93-edge)*3.7)*margin
                let pool = clamp((0.80-edge)*9)*margin
                let fringe = clamp(1-abs(edge-0.69)*15)*margin
                let body = 0.49 + 0.31*cloud + 0.16*fleck - 0.20*radius
                let grain = 0.28*fiber + 0.26*speck
                let ragged = fringe*clamp(0.32 + 0.85*cloud - 0.46*fleck)
                deposit(damp*(0.67+0.29*cloud),into:&wet)
                deposit(pool*(body+grain) + ragged,into:&dry)
                // Broken reflections follow the wet paper's ridges.
                let line = y+0.28-0.18*x+0.15*tide+0.03*fiber
                let sheen = clamp(1-abs(line)*7)*clamp(1-abs(x+0.18)*1.9)
                let glints = clamp(1-abs(line-0.17)*32)*clamp(1-abs(x-0.21)*4)
                deposit(damp*(sheen+glints)*clamp(0.94+1.2*fleck),into:&gloss)
            }
        }
        water = Self.mask(wet,side:n)
        sediment = Self.mask(dry,side:n)
        reflection = Self.mask(gloss,side:n)
    }
}

struct Wash: View {
    let pigment: Pigment
    var animate = false
    var origin: UnitPoint = .center
    var variant = 0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var started = false
    static let spreadTime = 0.54
    static let dryingTime = 1.0

    @ViewBuilder private func layer(_ mask: CGImage?, _ color: Color) -> some View {
        if let mask {
            Image(decorative:mask,scale:1).renderingMode(.template)
                .resizable().interpolation(.high).foregroundStyle(color)
                .scaleEffect(x:variant & 1 == 0 ? 1 : -1,y:variant & 2 == 0 ? 1 : -1)
        }
    }
    var body: some View {
        let paper = WashPaper.shared
        let moving = animate && !reduced
        let done = !moving || started
        let spread = Animation.easeOut(duration:Self.spreadTime)
        let drying = Animation.easeInOut(duration:Self.dryingTime).delay(0.29)
        ZStack {
            layer(paper.water,pigment.color)
                .opacity(done ? 0.46*pigment.density : 0.31)
                .animation(moving ? drying : nil,value:started)
                .scaleEffect(done ? 1 : 0.09,anchor:origin)
                .animation(moving ? spread : nil,value:started)
                .blendMode(.multiply)
            layer(paper.sediment,pigment.color)
                .opacity(done ? pigment.density : 0)
                .animation(moving ? drying : nil,value:started)
                .scaleEffect(done ? 1 : 0.12,anchor:origin)
                .animation(moving ? .easeOut(duration:0.88) : nil,value:started)
                .blendMode(.multiply)
            if moving {
                layer(paper.reflection,.white)
                    .opacity(started ? 0 : 0.85)
                    .animation(drying,value:started)
                    .scaleEffect(started ? 1 : 0.09,anchor:origin)
                    .animation(spread,value:started)
            }
        }
        .task {
            guard moving && !started else { return }
            await Task.yield()
            if !Task.isCancelled { started = true }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct HeatKey: View {
    var body: some View {
        HStack(spacing:0) {
            ForEach([2,7,15],id:\.self) { d in
                if d != 2 { Spacer(minLength:3) }
                let paint = Pigment.heat(d)
                let diameter = 11 + 0.215*paint.diameter
                HStack(spacing:2) {
                    Wash(pigment:paint,variant:d).frame(width:diameter,height:diameter)
                    Text(d == 15 ? "15+ days" : "\(d) days").font(type(14,true)).fixedSize()
                }
            }
        }.frame(height:42)
    }
}
