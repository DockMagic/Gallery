import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct WirelessSetSkin: DockSkin {
    let id = "wireless-set"
    let name = "Wireless Set"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: ink(0xffad43).opacity(0.025),
                   pressed: ink(0xffbd59).opacity(0.11), selected: ink(0xffad43).opacity(0.08),
                   text: ink(0xfff6d9), secondaryText: ink(0xffe1ac), separator: ink(0xe1ad69))
    }
    func background(_ c: SkinContext) -> some View { Cabinet(c: c) }
}

private extension GraphicsContext {
    func enamel(_ rect: CGRect, _ radius: CGFloat, _ stops: [Int], across: Bool = false) {
        let p = Path(roundedRect: rect, cornerRadius: radius)
        fill(p, with: .linearGradient(Gradient(colors: stops.map(ink)), startPoint: rect.origin,
            endPoint: CGPoint(x: across ? rect.maxX : rect.minX, y: across ? rect.minY : rect.maxY)))
    }
}

// A repeating sheet of resin with folded, multi-scale pigment clouds.
private enum Resin {
    static let sheet: CGImage? = {
        let w = 768, h = 256
        var bytes = [UInt8]()
        bytes.reserveCapacity(w*h*4)
        func noise(_ x: Double, _ y: Double, _ period: Int) -> Double {
            let a = Int(floor(x)), b = Int(floor(y))
            func sample(_ i: Int, _ j: Int) -> Double {
                var n = (i + period*8) % period + j * 157
                n = (n << 13) ^ n
                let v = n &* (n &* n &* 15731 &+ 789221) &+ 1376312589
                return Double(v & 65535)/32768 - 1
            }
            func mix(_ p: Double, _ q: Double, _ t: Double) -> Double { p + (q-p)*t*t*(3-2*t) }
            let u = x-Double(a)
            return mix(mix(sample(a,b),sample(a+1,b),u), mix(sample(a,b+1),sample(a+1,b+1),u), y-Double(b))
        }
        for j in 0..<h {
            for i in 0..<w {
                let x = Double(i)/24, y = Double(j)/16
                let warp = noise(x,y,32) + 0.28*noise(x*3,y*3,96)
                let u = x + warp*0.55, v = y + warp*0.82
                let m = noise(u,v,32) + 0.46*noise(u*3,v*3,96) + 0.18*noise(u*9,v*9,288)
                let t = min(1,max(0,0.46 + m*0.62))
                bytes.append(UInt8(46+101*t))
                bytes.append(UInt8(17+53*t))
                bytes.append(UInt8(10+26*t))
                bytes.append(255)
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()
}

private struct Cabinet: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let depth = side ? c.size.width : c.size.height
        let s = depth/50
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                let box = CGRect(x: 0, y: 0, width: length, height: depth)
                g.clip(to: Path(roundedRect: box, cornerRadius: 14))
                g.fill(Path(box), with: .color(ink(0x602916)))
                if let sheet = Resin.sheet {
                    let image = Image(decorative: sheet, scale: 1)
                    let span = max(384,depth*3)
                    for x in stride(from: CGFloat.zero, to: length, by: span) {
                        g.draw(image, in: CGRect(x:x,y:0,width:span,height:span/3))
                    }
                }
                let gloss = Gradient(stops: [
                    .init(color: .black.opacity(0.65),location:0),
                    .init(color: ink(0xffdbb3).opacity(0.72),location:0.036),
                    .init(color: ink(0xffba81).opacity(0.2),location:0.10),
                    .init(color: .clear,location:0.27),
                    .init(color: .black.opacity(0.24),location:0.76),
                    .init(color: ink(0xffb379).opacity(0.22),location:0.92),
                    .init(color: .black.opacity(0.86),location:1)])
                g.fill(Path(box),with:.linearGradient(gloss,startPoint:.zero,endPoint:CGPoint(x:0,y:depth)))
                for end in [false,true] {
                    var ribs = g
                    if end { ribs.translateBy(x:length,y:0); ribs.scaleBy(x:-1,y:1) }
                    // Split the moulding around the pin on vertical bars.
                    if side && !end, let pin = c.pinButton {
                        let a = max(0,depth-pin.maxX)
                        let b = min(depth,depth-pin.minX)
                        ribs.clip(to: Path(CGRect(x:0,y:a,width:length,height:b-a)),style:FillStyle(),options:.inverse)
                    }
                    let clearance = c.occupied.filter { $0 != c.pinButton }.map { r in
                        end ? length - (side ? r.maxY : r.maxX) : (side ? r.minY : r.minX)
                    }.min() ?? 10
                    let pitch = min(5*s, max(2.6,(clearance-0.5)/2))
                    for k in 0..<2 {
                        let x = CGFloat(k)*pitch
                        let inset = (k == 0 ? 9.0 : 6.0)*s
                        ribs.enamel(CGRect(x:x,y:inset,width:pitch,height:depth-2*inset),pitch/2,
                            [0x301008,0x985036,0xe9a576,0x7a361d,0x481708,0x200905],across:true)
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let w = side ? r.height : r.width
                let h = side ? r.width : r.height
                Dial(active: c.hoveredIndex == i || c.pressedIndex == i, pressed: c.pressedIndex == i,
                     animate: c.dockVisible && !reduce, margin: (depth-h)/2, scale:s, side:side)
                    .frame(width:w+6,height:depth)
                    .position(x:side ? r.midY : r.midX,y:depth/2)
            }
        }
        .frame(width:length,height:depth)
        .rotationEffect(.degrees(side ? 90 : 0))
        .frame(width:c.size.width,height:c.size.height)
    }
}

enum Tuning {
    static func ease(_ t: Double) -> Double { t*t*(3-2*t) }
    static func needle(_ heat: Double) -> Double { 0.09 + 0.67*heat }
    static func steps(heating: Bool) -> Int { heating ? 14 : 22 }
    static func divisions(span: CGFloat, scale: CGFloat) -> Int {
        max(4,Int((span/(12*scale)).rounded())*4)
    }
}

private struct Dial: View {
    let active: Bool
    let pressed: Bool
    let animate: Bool
    let margin: CGFloat
    let scale: CGFloat
    let side: Bool
    @State private var warmth: Double?
    var body: some View {
        let target = active ? 1.0 : 0.0
        let heat = animate ? (warmth ?? target) : target
        Canvas { g, size in
            let s = scale
            let w = size.width, h = size.height
            let face = CGRect(x:3,y:margin,width:w-6,height:h-2*margin)
            let radius = min(face.width*0.27,12*s)
            let lip = side ? 0.9 : 1.85
            let rim = CGRect(x:3-lip,y:1.6,width:face.width+2*lip,height:h-4.3)
            g.enamel(rim,radius+2,[0x210b04,0x0f0502,0x360f05,0xffbd7c])
            g.enamel(rim.insetBy(dx:0.65,dy:0.65),radius+1,[0xffe7ae,0xc4813c,0x603010,0x8f5124,0xffc777,0x492009])
            let glass = rim.insetBy(dx:lip+0.12,dy:1.5)
            g.enamel(glass,radius,[0x100501,0x392009,0x432107,0x381903,0x301302,0x1b0a02,0x53280d])
            var lamp = g
            lamp.opacity = heat
            lamp.enamel(glass,radius,[0xffb625,0x853504,0x642502,0x702802,0xff9616])
            let halo = Path(roundedRect:rim,cornerRadius:radius+2)
            lamp.stroke(halo,with:.color(ink(0xff8320).opacity(0.48)),lineWidth:3.4*s)
            let start = glass.minX + radius*0.82
            let span = max(1,w-2*start)
            let count = Tuning.divisions(span: span, scale: s)
            for i in 0...count {
                let x = start + span*CGFloat(i)/CGFloat(count)
                let major = i%4 == 0
                let y = glass.minY-0.25
                let mark = CGRect(x:x-0.5*s,y:y,width:(major ? 1.25 : 0.75)*s,height:(major ? 3.6 : 1.9)*s)
                g.fill(Path(mark),with:.color(ink(major ? 0xffedb3 : 0xe9af5a)))
            }
            let x = start + span*Tuning.needle(heat)
            let y = glass.minY
            let pointer = CGRect(x:x-s,y:y-1.5,width:2*s,height:5.8*s)
            g.fill(Path(pointer.insetBy(dx:0.55,dy:0).offsetBy(dx:s,dy:0)),with:.color(.black.opacity(0.75)))
            g.fill(Path(pointer),with:.color(ink(pressed ? 0xffed94 : 0xff2718)))
        }
        .task(id: [active,animate]) {
            guard animate, let from = warmth, from != target else { warmth = target; return }
            let steps = Tuning.steps(heating: active)
            for i in 1...steps {
                do { try await Task.sleep(for:.milliseconds(80)) } catch { return }
                guard !Task.isCancelled else { return }
                warmth = from + (target-from)*Tuning.ease(Double(i)/Double(steps))
            }
        }
    }
}
