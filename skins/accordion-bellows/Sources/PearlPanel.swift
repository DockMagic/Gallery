import SwiftUI

struct PanelFit {
    let rect: CGRect
    let vertical, button: Bool
    let opening: Double
    var size: Double { min(rect.width, rect.height) }
    var pull: Double { max(0, opening) }
    var push: Double { max(0, -opening / 0.38) }
    var wide: Bool { !vertical && rect.width > rect.height * 1.35 }
    // The skin receives rectangles, not the type of content in each one.
    // Reserve a full-height face for compact bottom and shallow side slots.
    var fullHeight: Bool { !button && (vertical ? rect.height < rect.width * 0.90 : !wide) }
    var bezel: CGRect {
        if button { return rect.insetBy(dx: -0.25 - pull + push, dy: -0.25 - pull + push) }
        if fullHeight {
            let allowance = min(2.15, size * 0.04)
            let x = vertical ? min(5.45, rect.width * 0.077) : -allowance
            return rect.insetBy(dx: x, dy: vertical ? -allowance : -metal)
        }
        if vertical {
            return rect.insetBy(dx: min(4.8, size * 0.075), dy: min(3.6, size * 0.051))
        }
        return rect.insetBy(dx: -0.85, dy: min(4.2, size * 0.065))
    }
    var radius: Double {
        if button { return size / 2 }
        let shoulder = fullHeight ? 0.245 : 0.185
        return min(min(bezel.width,bezel.height) * 0.42, size * (shoulder + pull * 0.108))
    }
    var metal: Double {
        if button { return min(2.1, size * 0.102) }
        return fullHeight ? min(1.32, size * 0.027) : min(1.85, size * 0.036)
    }
    var band: Double { button ? 1.1 : min(6.9, size * (vertical ? 0.108 : wide ? 0.069 : 0.096)) }
    var plain: CGRect {
        if button { return bezel.insetBy(dx:metal+band, dy:metal+band) }
        let edge = fullHeight ? 0 : min(1.25, band * 0.28)
        return bezel.insetBy(dx: metal, dy: metal + edge)
    }
    var plainRadius: Double {
        if button { return max(1, radius * 0.6) }
        // Larger inner arcs leave crescent-shaped pockets of marbling at
        // the shoulders without taking space from the middle of any edge.
        let target = fullHeight ? radius + band * 1.25 : min(radius + band * 0.42, size * 0.215)
        return min(target, min(plain.width, plain.height) * 0.49)
    }
}

struct PearlPanel: View, Animatable {
    let rect: CGRect
    let vertical, button: Bool
    let seed: Int
    var opening: Double
    var animatableData: Double {
        get { opening }
        set { opening = newValue }
    }
    var body: some View {
        let m = PanelFit(rect: rect, vertical: vertical, button: button, opening: opening)
        Canvas { g, _ in
            g.translateBy(x: 8 - rect.minX, y: 8 - rect.minY)
            let r = m.bezel
            guard r.width > 5, r.height > 5 else { return }
            func rim(_ amount: Double, _ y: Double = 0) -> Path {
                Path(roundedRect: r.insetBy(dx:amount,dy:amount).offsetBy(dx:0,dy:y),
                     cornerRadius:max(0,m.radius-amount))
            }
            let a = CGPoint(x:r.midX,y:r.minY), b = CGPoint(x:r.midX,y:r.maxY)
            let dip = m.push
            g.fill(rim(-0.98,1.15-dip),with:.color(pigment(0x0a0610,0.69)))
            g.fill(rim(-0.65),with:.color(pigment(0x19131c)))
            g.fill(rim(0),with:ramp([0xfff8de,0x8b8780,0xf6fbff,0x525663,0x2c2931,0xa0a4aa,0xf0ece0],a,b))
            g.fill(rim(m.metal * 0.42),with:ramp([0x7e8389,0x292734,0xc0b4a6,0xf7f6f1,0x62616c,0x312d34],a,b))
            if !button { ferrules(&g, m) }
            let nacre = [0xd2ced9,0xffefd3,0xfffdf4,0xb4c9d9,0xfafbf6,0xe9cbd2,0xffefda,0xbdb7c7]
            let bed = m.plain
            let face = Path(roundedRect: bed, cornerRadius:m.plainRadius)
            g.fill(rim(m.metal),with:ramp(nacre,CGPoint(x:r.minX,y:r.minY),
                                           CGPoint(x:r.maxX,y:r.maxY)))
            g.clip(to: rim(m.metal))
            if !button {
                var edge = g
                edge.clip(to: face, options: .inverse)
                for side in 0..<4 {
                    var layer = edge
                    let horizontal = side % 2 == 0
                    let length = horizontal ? r.width : r.height
                    let near = (side == 0 || side == 3)
                    layer.translateBy(x: (near ? r.minX : r.maxX),y:(side < 2 ? r.minY : r.maxY))
                    layer.rotate(by:.degrees(Double(side)*90))
                    layer.translateBy(x:0,y:m.metal)
                    if horizontal || !m.wide { marble(&layer, length, m.band, side, m.pull) }
                }
            }
            if bed.width > 0, bed.height > 0 {
                let p = m.pull
                let pearl = Color(red: 1-0.174*p-0.12*dip,green:0.985-0.035*p-0.12*dip,blue:0.944+0.056*p-0.085*dip)
                let opal = Color(red:0.957-0.015*p-0.09*dip,green:0.945-0.095*p-0.11*dip,blue:0.92+0.076*p-0.08*dip)
                g.fill(face,with:.linearGradient(Gradient(colors:[pearl,opal]),
                      startPoint:CGPoint(x:bed.minX,y:bed.minY),endPoint:CGPoint(x:bed.maxX,y:bed.maxY)))
            }
        }
        .frame(width:rect.width+16,height:rect.height+16)
        .position(x:rect.midX,y:rect.midY)
    }

    // The binding wraps around the four shoulders into the nickel lip.
    // Finish these joints before laying down any of the celluloid.
    func ferrules(_ g: inout GraphicsContext, _ m: PanelFit) {
        let r = m.bezel
        let reach = min(6.5, m.size * 0.091)
        for left in [true,false] {
            for top in [true,false] {
                func at(_ u: Double, _ v: Double) -> CGPoint {
                    let x = vertical ? v : u
                    let y = vertical ? u : v
                    return CGPoint(x:left ? r.minX+x : r.maxX-x, y:top ? r.minY+y : r.maxY-y)
                }
                let shoulder = m.radius * 0.45
                let lip = m.radius * 0.17
                let tip = shoulder + reach * (m.pull * 0.92 - 0.32 - m.push * 0.44)
                let back = max(lip-reach, vertical ? -2 : -3)
                let metal = polygon([at(tip-reach*0.38,back), at(tip+reach*0.54,back),
                    at(shoulder+reach*0.82,lip+0.6),at(shoulder,lip+reach*0.57),
                    at(shoulder-reach*0.53,lip+reach*0.41)])
                g.stroke(metal,with:.color(pigment(0x201a24)),lineWidth:1.35)
                let light = [0x3c404c,0xa4a6a9,0xfff7dc,0x717684,0x353746,0xf1efdf]
                g.fill(metal,with:ramp(light,at(tip,back),at(shoulder,lip+reach*0.45)))
            }
        }
    }

    func marble(_ g: inout GraphicsContext, _ length: Double, _ w: Double, _ side: Int, _ pull: Double) {
        let nacre = [0xfffef8,0x797fa9,0xffcc9a,0xfffdf7,0x64aab0,0xfff8e6,0xc687ad,0xfffffa]
        var x = -w * 2
        var k = 0
        while x < length {
            let n = Double(k*3 + side*17 + seed*23)
            let width = w * (2.95 + 1.38 * sin(n*2.7))
            let curl = w * (0.55 + 0.4 * cos(n*1.8))
            let l = x + w * (2.35 * pull - 1.0)
            var vein = Path()
            vein.move(to:CGPoint(x:l-w,y:w))
            vein.addCurve(to:CGPoint(x:l+width,y:-0.2),control1:CGPoint(x:l+w,y:w-curl*0.4),
                          control2:CGPoint(x:l+width*0.46,y:curl))
            vein.addLine(to:CGPoint(x:l+width+w*1.7,y:-0.2))
            vein.addQuadCurve(to:CGPoint(x:l+w,y:w),control:CGPoint(x:l+width*1.2,y:curl))
            vein.closeSubpath()
            let index = (k*3 + side + seed) % nacre.count
            g.fill(vein, with:ramp([nacre[index],nacre[(index+1)%8],nacre[(index+3)%8]],
                      CGPoint(x:l+width*0.60,y:w),CGPoint(x:l+width+w*1.45,y:0)))
            x += width
            k += 1
        }
    }
}
