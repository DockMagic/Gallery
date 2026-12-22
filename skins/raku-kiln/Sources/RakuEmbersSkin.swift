import DockMagicKit
import SwiftUI

struct RakuEmbersSkin: DockSkin {
    let id = "raku-embers"
    let name = "Raku Embers"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.08), text: .white, secondaryText: .white,
                   separator: .white.opacity(0.6))
    }
    func background(_ c: SkinContext) -> some View { Kiln(c: c) }
}

enum Firing {
    static func shift(_ t: Double) -> Double { 27 * sin(t * .pi / 17) }
    static func heat(_ age: Double) -> Double {
        let f = max(0, min(1, 1 - age / 1.65))
        return f*f*(3 - 2*f)
    }
    static func hash(_ x: Int, _ y: Int) -> Double {
        var n = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263)
        n = (n ^ (n >> 13)) &* 1274126177
        return Double(n ^ (n >> 16)) / 4294967296
    }
    static func noise(_ x: Double, _ y: Double) -> Double {
        let i = Int(floor(x)), j = Int(floor(y))
        var u = x-Double(i), v = y-Double(j)
        u *= u*(3-2*u)
        v *= v*(3-2*v)
        let a = hash(i,j)*(1-u) + hash(i+1,j)*u
        let b = hash(i,j+1)*(1-u) + hash(i+1,j+1)*u
        return a*(1-v)+b*v
    }
    // Difference between the two closest seed distances traces the glaze fractures.
    static func seam(_ x: Double, _ y: Double) -> Double {
        let a = Int(floor(x)), b = Int(floor(y))
        var first = 9.0, second = 9.0
        for j in b-1...b+1 {
            for i in a-1...a+1 {
                let dx = Double(i)+0.1+0.8*hash(i+33,j)-x
                let dy = Double(j)+0.1+0.8*hash(i,j+19)-y
                let r = dx*dx+dy*dy
                if r < first { second = first; first = r }
                else if r < second { second = r }
            }
        }
        return (sqrt(second)-sqrt(first))*9
    }

    typealias RGB = SIMD3<Double>
    static let metals: [RGB] = [
        .init(19,17,21), .init(44,32,39), .init(148,66,42), .init(255,178,101),
        .init(157,68,51), .init(103,53,140), .init(47,42,95), .init(20,138,145),
        .init(127,236,213), .init(24,91,96), .init(18,22,27), .init(25,22,28)
    ]
    static func glaze(_ value: Double) -> RGB {
        let p = max(0,min(10.999,value))
        let i = Int(p)
        return metals[i]+(metals[i+1]-metals[i])*(p-Double(i))
    }
    static func texture(_ size: CGSize) -> [CGImage] {
        let w = max(1,Int(ceil(size.width*2))), h = max(1,Int(ceil(size.height*2)))
        var cold = [UInt8](repeating:255,count:w*h*4)
        var hot = cold
        for j in 0..<h {
            for i in 0..<w {
                let x = Double(i)*0.5+64, y = Double(j)*0.5+95
                let grain = hash(i,j)-0.5
                let fine = noise(x/3,y/3)-0.5
                let curl = noise(x/13,y/13)-0.5
                let u = x+10*curl+fine*1.5
                let v = y+8*(noise(y/15,x/15)-0.5)+fine
                let d = seam(u/17,v/17)
                let field = noise(u/54,v/43)*12 + curl*2 + fine + grain*0.55
                let metal = glaze(field)
                let sheen = 0.72 + fine*0.32 + grain*0.25
                let base = metal*sheen + RGB(repeating: 6+grain*13)
                let line = min(1,d*1.9)
                let cool = base*(0.14+0.86*line) + RGB(repeating: max(0,1-abs(d-0.68)*3)*36)
                let fire = RGB(255,83,10) + RGB(0,127,82)*max(0,1-d*2)
                let warm = base*0.28 + fire*(0.23+0.83/(1+d*d*1.45))
                let k = (j*w+i)*4
                for channel in 0..<3 {
                    cold[k+channel] = UInt8(clamping:Int(cool[channel]))
                    hot[k+channel] = UInt8(clamping:Int(warm[channel]))
                }
            }
        }
        return [cold,hot].map { bytes in
            CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
                    space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                    provider:CGDataProvider(data:Data(bytes) as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
        }
    }
}

@MainActor
private enum Surface {
    static var last = CGSize.zero
    static var images: [CGImage] = []
    static func get(_ size: CGSize) -> [CGImage] {
        if last != size || images.isEmpty {
            images = Firing.texture(size)
            last = size
        }
        return images
    }
}

private struct Kiln: View {
    let c: SkinContext
    @State private var cooling: [Int:Double] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduce
    var active: Int? {
        if let i = c.pressedIndex ?? c.hoveredIndex { return i }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return -1
        case .settings: return -2
        case .pin: return -3
        default: return nil
        }
    }
    // Vary the inner lip independently along each side of the clay.
    func lip(_ rect: CGRect, radius: CGFloat) -> Path {
        var p = Path()
        let corners = [CGPoint(x:rect.minX,y:rect.minY), CGPoint(x:rect.maxX,y:rect.minY),
                       CGPoint(x:rect.maxX,y:rect.maxY), CGPoint(x:rect.minX,y:rect.maxY)]
        for side in 0..<4 {
            let a = corners[side], b = corners[(side+1)%4]
            let length = hypot(b.x-a.x,b.y-a.y)
            let dx = (b.x-a.x)/length, dy = (b.y-a.y)/length
            let start = CGPoint(x:a.x+dx*radius,y:a.y+dy*radius)
            if side == 0 { p.move(to:start) }
            else { p.addQuadCurve(to:start,control:a) }
            for t in stride(from:radius+3,to:length-radius,by:3) {
                let wobble = 1.55*(Firing.noise(t/11,Double(side)+6)-0.5)
                p.addLine(to:CGPoint(x:a.x+dx*t-dy*wobble,y:a.y+dy*t+dx*wobble))
            }
            p.addLine(to:CGPoint(x:b.x-dx*radius,y:b.y-dy*radius))
        }
        p.addQuadCurve(to:CGPoint(x:rect.minX+radius,y:rect.minY),control:corners[0])
        p.closeSubpath()
        return p
    }

    var body: some View {
        let images = Surface.get(c.size)
        let bounds = CGRect(origin:.zero,size:c.size)
        let radius = min(c.size.width,c.size.height)*0.22
        let rim = lip(bounds.insetBy(dx:1,dy:1),radius:radius)
        var slots = Dictionary(uniqueKeysWithValues:c.tiles.enumerated().map { ($0.offset,$0.element) })
        let _ = slots[-1] = c.addButton
        let _ = slots[-2] = c.settingsButton
        let _ = slots[-3] = c.pinButton
        let frames = slots
        let current = active
        let fading = cooling
        return DMAnimation(c,fps:6) { t in
            Canvas { g,_ in
                g.clip(to:rim)
                var clay = g
                clay.addFilter(.hueRotation(.degrees(Firing.shift(t))))
                clay.draw(Image(decorative:images[0],scale:2),in:bounds)
                let now = Date.timeIntervalSinceReferenceDate
                for (i,r) in frames {
                    let power = i == current ? 1 : Firing.heat(now-(fading[i] ?? 0))
                    let corner = min(r.width,r.height)*0.21
                    if power > 0 {
                        var glow = g
                        glow.opacity = power
                        glow.clip(to:Path(roundedRect:r.insetBy(dx:-3,dy:-3),cornerRadius:corner+3))
                        glow.draw(Image(decorative:images[1],scale:2),in:bounds)
                    }
                }
                for (i,r) in frames {
                    let power = i == current ? 1 : Firing.heat(now-(fading[i] ?? 0))
                    let corner = min(r.width,r.height)*0.21
                    let plate = Path(roundedRect:r,cornerRadius:corner)
                    g.fill(plate,with:.color(.black.opacity(0.68-power*0.09)))
                    if power > 0 {
                        g.stroke(plate,with:.color(.orange.opacity(power*0.6)),lineWidth:1)
                    }
                }
                if let s = c.separator {
                    g.fill(Path(s.insetBy(dx:-1,dy:-1)),with:.color(.black.opacity(0.8)))
                }
                g.stroke(rim,with:.color(Color(white:0.035)),lineWidth:3.5)
            }
        }
        .onChange(of:current) { old,_ in
            let now = Date.timeIntervalSinceReferenceDate
            cooling = cooling.filter { now-$0.value < 1.65 }
            if let old, !reduce { cooling[old] = now }
        }
    }
}
