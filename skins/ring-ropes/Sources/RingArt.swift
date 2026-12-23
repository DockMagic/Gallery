import SwiftUI

enum Cord {
    case red, blue, linen, graphite
    var shades: [Color] {
        let rgb: [Int]
        switch self {
        case .red: rgb = [0x62141e, 0xac1722, 0xea3030, 0xff8270]
        case .blue: rgb = [0x0b2454, 0x153d91, 0x1760ca, 0x71b5ff]
        case .linen: rgb = [0x493932, 0x937c61, 0xefe6d1, 0xfffef4]
        case .graphite: rgb = [0x12131c, 0x32323c, 0x55515a, 0x958c8a]
        }
        return rgb.map(ink)
    }
}

enum RingArt {
    static func draw(_ g: inout GraphicsContext, _ ring: RingLayout, _ amount: CGFloat) {
        let r = ring.rim
        for i in 0..<4 {
            let across = i % 2 == 0
            let length = across ? r.width : r.height
            let colored = across != ring.side
            let cord: Cord = colored ? (i == 0 || i == 3 ? .red : .blue) : .linen
            var local = g
            local.translateBy(x: i == 0 || i == 3 ? r.minX : r.maxX,
                              y: i < 2 ? r.minY : r.maxY)
            local.rotate(by: .degrees(Double(i)*90))
            let w = (colored ? ring.thickness : ring.endWidth) * (1 - max(0,amount)*0.16)
            strand(&local, length, w, ring.bow(i, amount), cord, i, ring.scale,
                   ring.bindingLength(length, amount, linen: !colored), colored && !ring.compact)
        }
        for i in 0..<4 {
            var local = g
            let r = ring.posts
            local.translateBy(x: i == 0 || i == 3 ? r.minX : r.maxX, y: i < 2 ? r.minY : r.maxY)
            local.rotate(by: .degrees(i % 2 == 0 ? -45 : 45))
            local.scaleBy(x: ring.scale, y: ring.scale)
            pad(&local, i % 2 == 0 ? .red : .blue)
        }
    }

    // A quadratic through the moving midpoint. Each piece of tape uses
    // the derivative at its cut, so even a short binding follows the bend.
    static func strand(_ g: inout GraphicsContext, _ length: CGFloat, _ w: CGFloat,
                       _ bow: CGFloat, _ cord: Cord, _ i: Int, _ scale: CGFloat,
                       _ cuff: CGFloat, _ castShadow: Bool) {
        func curve(_ a: CGFloat, _ b: CGFloat, _ dy: CGFloat) -> Path {
            let u = a/length
            let v = b/length
            let y = dy - 4 * bow * u * (1-u)
            var p = Path()
            p.move(to: CGPoint(x:a,y:y))
            p.addQuadCurve(to: CGPoint(x:b,y:dy-4*bow*v*(1-v)),
                           control: CGPoint(x:(a+b)*0.5,y:y-2*bow*(v-u)*(1-2*u)))
            return p
        }
        let light: CGFloat = i == 0 || i == 3 ? -1 : 1
        func cover(_ a: CGFloat, _ b: CGFloat, _ material: Cord, _ d: CGFloat) {
            let colors = material.shades
            g.stroke(curve(a,b,0), with:.color(colors[0]), lineWidth:d)
            g.stroke(curve(a,b,light*d*0.05), with:.color(colors[1]), lineWidth:d*0.77)
            g.stroke(curve(a,b,light*d*0.14), with:.color(colors[2]), lineWidth:d*0.54)
            g.stroke(curve(a,b,light*d*0.24), with:.color(colors[3]), lineWidth:d*0.22)
        }
        if cord == .linen {
            g.stroke(curve(1,length-1,w*0.18),with:.color(ink(0x473224).opacity(0.42)),lineWidth:w*1.04)
        } else if castShadow {
            g.stroke(curve(2,length-2,w*0.25),with:.color(ink(0x301d13).opacity(0.27)),lineWidth:w)
        }
        cover(0,length,cord,w)
        for end in [false,true] {
            let a = end ? length-cuff : 0
            cover(a,a+cuff,.graphite,w*1.15)
            let band = min(2.9*scale, cuff*0.48)
            let b = end ? a+0.7 : a+cuff-band-0.7
            cover(b,b+band,.linen,w*1.15)
        }
        if length > 96*scale || (cord != .linen && length > 50*scale) {
            let n = max(1,Int(length/(89*scale)))
            for j in 1...n {
                let x = length*(CGFloat(j) + 0.15*sin(CGFloat(j*5+i*3)))/CGFloat(n+1)
                let d = scale * (j%2 == 0 || length < 90 ? 5 : 7.4)
                cover(x-d, x+d, .linen, w*1.08)
                cover(x-d*0.35,x-d*0.19,.graphite,w*1.08)
            }
        }
        var x = 21*scale
        var j = i
        var folds = Path()
        while x < length-18*scale {
            let t = x/length
            let y = -4*bow*t*(1-t)
            let slope = -4*bow*(1-2*t)/length
            let lean = w * (0.21 + 0.08*sin(CGFloat(j)))
            let h = w*0.44 + slope*lean
            folds.move(to:CGPoint(x:x-lean,y:y-h))
            folds.addQuadCurve(to:CGPoint(x:x+lean,y:y+h),control:CGPoint(x:x+lean,y:y))
            x += scale * (12.2 + 3.1*cos(CGFloat(j)*3.9))
            j += 1
        }
        g.stroke(folds,with:.color(ink(0x230f12).opacity(0.36)),lineWidth:1.25*scale)
        g.translateBy(x:scale*0.94,y:0)
        g.stroke(folds,with:.color(.white.opacity(0.30)),lineWidth:0.85*scale)
    }

    static func pad(_ g: inout GraphicsContext, _ cord: Cord) {
        let colors = cord.shades
        let r = CGRect(x:-7.7,y:-5.35,width:15.4,height:10.7)
        let face = Path(roundedRect:r,cornerRadius:3.7)
        g.fill(Path(roundedRect:r.offsetBy(dx:0,dy:1.55),cornerRadius:4),with:.color(ink(0x321f18).opacity(0.45)))
        g.fill(face,with:.color(colors[0]))
        g.fill(Path(roundedRect:r.insetBy(dx:0.75,dy:1).offsetBy(dx:0,dy:-0.47),cornerRadius:3.2),
               with:.linearGradient(Gradient(colors:[colors[3],colors[2],colors[2],colors[1],colors[0]]),
                                    startPoint:CGPoint(x:-1,y:-4.8),endPoint:CGPoint(x:1,y:5.1)))
        var seam = Path()
        seam.move(to:CGPoint(x:-5.6,y:1.7))
        seam.addQuadCurve(to:CGPoint(x:5.7,y:1.6),control:CGPoint(x:0,y:3.4))
        g.stroke(seam,with:.color(colors[0].opacity(0.6)),lineWidth:0.85)
        for x: CGFloat in [-5.2,5.2] {
            let piping = Path(roundedRect:CGRect(x:x-0.52,y:-3.0,width:1.04,height:5.8),cornerRadius:0.5)
            g.fill(piping, with:.color(colors[0].opacity(0.52)))
        }
        g.fill(Path(roundedRect:CGRect(x:-4.8,y:-3.7,width:7.1,height:1.35),cornerRadius:0.7),with:.color(.white.opacity(0.48)))
    }
}
