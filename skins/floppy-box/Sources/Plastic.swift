import SwiftUI

func ink(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: opacity)
}
func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: max(0,w), height: max(0,h)), cornerRadius: r)
}
func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
    var path = Path()
    path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
    path.closeSubpath()
    return path
}
extension GraphicsContext {
    func paint(_ p: Path, _ c: Color) { fill(p, with: .color(c)) }
    func ramp(_ p: Path, _ colors: [Int], along: Bool = false, tilt: CGFloat = 0) {
        let b = p.boundingRect
        let end = CGPoint(x: along ? b.maxX : b.minX + b.width * tilt,
                          y: along ? b.minY + tilt * b.width : b.maxY)
        fill(p, with: .linearGradient(Gradient(colors: colors.map { ink($0) }),
                                     startPoint: b.origin, endPoint: end))
    }
    func rim(_ p: Path, _ color: Color, _ width: CGFloat = 0.7) {
        stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineJoin: .round))
    }
}

struct Tray {
    let g: GraphicsContext
    let w, h: CGFloat
    let side: Bool
    var s: CGFloat { min(1.6, h / 77) }
    func base() {
        let surface = box(0, 0, w, h, 6)
        g.ramp(surface, [0xece9de,0xc5c2b9,0xaaa89f,0x8e8b84,0x696861])
        g.ramp(box(1.3, 1.3, w-2.6, h-4, 5), [0xdedcd3,0xb8b6ac,0xcac7bd,0xb4b1a7])
        g.rim(box(1,1,w-2,h-3,5), ink(0xffffff,0.53), 0.85)
        g.rim(box(0.45,0.45,w-0.9,h-0.9,6), ink(0x36342e,0.48))
    }
    func slot(_ f: CGRect) {
        let lip: CGFloat = side ? 0.6 : 2.4
        let slot = box(f.minX-lip, 3.8*s, f.width+2*lip, h-6.8*s, 2.3*s)
        g.ramp(slot, [0x66635c,0x827f77,0x9c988e,0x44433e])
        g.rim(slot, ink(0xfaf7ea,0.8), 0.85)
        let recess = box(f.minX-lip+0.65, 4.6*s, f.width+2*lip-1.3, h-8.7*s, 1.7*s)
        g.ramp(recess, [0x514f49,0x9c9a90,0x76746b,0x33322e])
        g.paint(box(f.minX, h-7.5*s, f.width, 2.75*s, 0.7), ink(0x080805,0.48))
    }
    // Molded separator cards sit in the same guides as the disks.
    func divider(from a: CGFloat, to b: CGFloat, index i: Int) {
        let gap = b-a
        guard gap > 3 else { return }
        let d = min((side ? 7.2 : 8.9)*s, gap + (side ? 2 : -0.35))
        let x = a+(gap-d)/2 + (side ? 0.8 : 0)
        let y = [1.3,0.8,2.7,1.9][i%4] * s
        let card = box(x, y, d, h - y - 1.5*s, min(d*0.22,2))
        g.ramp(card, [0x817e76,0xfbf9ee,0xd5d2c9,0xc3c0b7,0xa19f95,0x6e6b64], along:true)
        g.rim(card,ink(0x45433d,0.68))
        let cap = box(x-0.5, y, d+1, (i%2 == 0 ? 23 : 27)*s, 1.4*s)
        g.ramp(cap, [0xfffdf3,0xcccac0,0xaca99f])
        g.rim(cap,ink(0x66635c))
        var y0 = y+1.6*s
        for j in 0..<3 {
            let z = CGFloat((i+j)%3)
            let rh = (i%2 == 0 ? 5.55 : 6.6) * s + z * 0.32*s
            let skew = (z-1)*0.36*s
            let rib = polygon([(x,y0+skew),(x+d,y0),(x+d,y0+rh),(x,y0+rh+skew)])
            g.ramp(rib,[0xfffef8,0xe5e2d8,0xc8c5bb,0x7c786e,0x58564f])
            y0 += rh + (0.62+z*0.16)*s
        }
    }
    func partition(_ r: CGRect) {
        let d = min(10*s, side ? 6 : 10)
        let face = box(r.midX-d/2,1.5*s,d,h-3*s,2)
        g.ramp(face,[0x757269,0xfffdf2,0xd2d0c5,0xbbb8ac,0x79766c],along:true)
        g.rim(face,ink(0x635f56,0.65))
        // Rounded shoulders lock the divider into the two rails.
        let space = min(r.minY,h-r.maxY)
        if space > 8 {
            for y in [2*s,h-space+0.8*s] {
                let stop = box(r.midX-d*0.62,y,d*1.24,space-2.8*s,1.5*s)
                g.ramp(stop,[0xfdfcf4,0xd6d3ca,0xaaa89f,0x746f65])
                g.rim(stop,ink(0x6b6961))
            }
        }
    }
    // Pairs of broad flutes are molded into the spare plastic beside the keys.
    func shoulders(_ keys: CGRect) {
        let flank = min(h-keys.maxY,keys.minY)
        let reach = min(flank-6*s,16*s)
        guard reach > 7*s else { return }
        let d = min(7.4*s, (keys.width-1.8*s)/2)
        for i in 0...1 {
            let x = keys.midX + (i == 0 ? -d-0.8*s : 0.8*s)
            for y in [3*s,h-3*s-reach] {
                let ridge = box(x,y,d,reach,1.55*s)
                g.ramp(ridge,[0x99978e,0xeeeae0,0xd9d6cc,0xbab7ad,0x8f8b81],along:true)
                g.rim(ridge,ink(0x736f66,0.45),0.65*s)
            }
        }
    }
    func keyBank(_ keys: CGRect, after divider: CGFloat) {
        let lip = box(keys.minX-4*s,keys.minY-3*s,keys.width+8*s,keys.height+6*s,6*s)
        g.ramp(lip,[0x69665e,0xb5b2a8,0xf7f5e9])
        g.rim(lip,ink(0x726f66,0.68))
        let pad = box(keys.minX-2.5*s,keys.minY-1.8*s,keys.width+5*s,keys.height+3.6*s,5*s)
        g.ramp(pad,[0xa5a295,0xdcd9ce,0x8e8a81])
        for bounds in [(divider+8*s,keys.minX-6*s),(keys.maxX+6*s,w-3*s)] {
            let width = min(14*s,bounds.1-bounds.0)
            guard width > 5*s else { continue }
            let x = (bounds.0+bounds.1-width)/2
            let channel = box(x-0.7*s,h/2-18*s,width+1.4*s,36*s,2*s)
            g.ramp(channel,[0x636159,0x928e83,0xd6d4c9])
            for i in 0..<4 {
                let flute = box(x,h/2-16.8*s+CGFloat(i)*8.6*s,width,7.5*s,1.3*s)
                g.ramp(flute,[0xf9f7eb,0xdcd8cc,0xbbb7ad,0x817e73])
            }
        }
    }
    func key(_ r: CGRect, _ hover: Bool, _ down: Bool) {
        let radius = min(5, r.height * 0.17)
        let well = r.insetBy(dx:-1.5,dy:-1.5)
        let bezel = Path(roundedRect:well,cornerRadius:radius+1)
        g.ramp(bezel,[0x53514a,0x918e84,0xf7f5ec])
        let key = Path(roundedRect:r.offsetBy(dx:0,dy:down ? 0.7 : -0.4),cornerRadius:radius)
        g.ramp(key,down ? [0x9d9a91,0xc4c1b8] : hover ? [0xfffdf3,0xe6e3d8,0xcecbc1] : [0xece9df,0xd3d0c6,0xc3c0b6])
        g.rim(key,ink(0x55534d,0.75))
        if !down {
            g.rim(Path(roundedRect:r.insetBy(dx:0.7,dy:0.7).offsetBy(dx:0,dy:-0.45),cornerRadius:radius-0.45),ink(0xffffff,0.53))
        }
    }
}
