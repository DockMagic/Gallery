import SwiftUI

extension Lagoon {
    // Fixed sampling keeps the glints in place as the Dock grows.
    func seed(_ i: Int) -> Double { unit(sin(Double(i)*63.713 + 1.25)*8353.72) }

    func water(_ g: inout GraphicsContext) {
        let w = area.width, h = area.height
        let depth = min(w,h)
        let field = Path(area)
        g.wash(field, .zero, CGPoint(0,h), [.sea(0x107598), .sea(0x084379),
                                               .sea(0x092961), .sea(0x041439)])
        if side {
            g.wash(field, .zero, CGPoint(w,0), [.sea(0x020b38,0.54), .sea(0x083563,0.02), .sea(0x030f39,0.44)])
        }
        let length = max(w,h)
        let count = max(1, Int(ceil(length/(depth*3.3))))
        for j in 0...count {
            let offset = (Double(j)+0.34)*length/Double(count)
            let x = side ? (mirror ? w*0.08 : w*0.92) : offset
            let y = side ? (j == 0 ? 0 : offset - depth*1.2) : 0
            let source = CGPoint(x,y)
            let aqua = j%3 == 0 ? 0x40ffef : 0x3cc9ff
            g.fill(field, with: .radialGradient(Gradient(colors: [.sea(aqua,0.32),.sea(aqua,0)]),
                                                center: source, startRadius: 0, endRadius: depth*1.85))
            for i in 0..<8 {
                let s = j*10 + i
                let u = (Double(i) + 0.62*seed(s+42))/8
                let a = x + depth * (u-0.5)*(side ? 1 : 2.35)
                let breadth = (0.025 + seed(s)*0.23)*depth
                let slant = ((u-0.5)*0.59 + 0.25*seed(j+326) + (side && mirror ? 0.68 : -0.68))*depth
                let end = y + depth*(side ? 2.45 : 1.22)
                var beam = Path()
                beam.move(to: CGPoint(a,y))
                beam.addLine(to: CGPoint(a+breadth,y))
                beam.addLine(to: CGPoint(a+slant+breadth*1.7,end))
                beam.addLine(to: CGPoint(a+slant-breadth*0.3,end))
                beam.closeSubpath()
                let light = Color.sea(0x83faff,0.055 + 0.245*seed(s+63))
                g.wash(beam, CGPoint(0,y), CGPoint(0,end), [y > 0 ? .clear : light, light.opacity(0.67), .clear])
            }
        }
        // A lace of intersecting wavelets along the surface.
        var ripple = Path()
        var x = 0.0
        for j in 0...Int(w/6) {
            let step = 6 + seed(j+13)*depth*0.59
            let crest = depth*(0.045+seed(j)*0.09)
            ripple.move(to: CGPoint(x-step*0.35,-1))
            ripple.addQuadCurve(to: CGPoint(x+step,0), control: CGPoint(x+step*0.7,crest))
            x += step*0.65
            if x > w+step { break }
        }
        g.ink(ripple,0xa0ffff,0.85,0.39)
        // Refracted slivers along the underside of the surface.
        for i in 0...Int(w/5) {
            let x = seed(i)*w, y = seed(i+11)*depth*0.105
            let r = CGRect(x:x, y:y, width: 2+seed(i+9)*depth*0.34, height: 0.6+seed(i+57))
            g.paint(Path(ellipseIn:r), 0x96e4ff, 0.09+0.29*seed(i+439))
        }
        for layer in 0..<3 {
            let step = depth*(1.26+Double(layer)*0.54)
            let base = h-depth*(0.29-Double(layer)*0.095)
            var ridge = Path()
            ridge.move(to: CGPoint(-step,h))
            for i in -1...Int(w/step)+1 {
                let x = Double(i)*step
                let y = base - depth*seed(i+layer*18)*0.17
                ridge.addQuadCurve(to: CGPoint(x+step,base), control: CGPoint(x+0.5*step,y))
            }
            ridge.addLine(to: CGPoint(w+step,h))
            ridge.closeSubpath()
            g.paint(ridge,[0x154b91,0x102c6c,0x020f35][layer], 0.78)
        }
        // Distant reef shelves, always rooted at the sides of a vertical channel.
        if side {
            for j in 0...Int(h/(depth*1.35)) {
                let bottom = h - Double(j)*depth*1.35
                let sign = (j%2 == 0) == mirror ? -1.0 : 1.0
                let x = sign > 0 ? 0.0 : w
                var shelf = Path()
                shelf.move(to: CGPoint(x,bottom-depth*2.2))
                shelf.addCurve(to: CGPoint(x+sign*depth*0.25,bottom-depth*0.53),
                               control1: CGPoint(x+sign*depth*0.02,bottom-depth),
                               control2: CGPoint(x+sign*depth*0.34,bottom-depth*1.15))
                shelf.addLine(to: CGPoint(x,bottom+depth*0.65))
                shelf.closeSubpath()
                g.paint(shelf,0x061a50,0.57)
            }
        }
        g.ink(Path(roundedRect:area.pad(-0.5),cornerRadius:depth*0.2),0x71dafa,0.22,0.2)
    }

    func snow(_ g: inout GraphicsContext, _ t: Double) {
        let w = lane.width, h = lane.height
        guard w>4, h>4 else { return }
        let count = min(110,Int((w*h)/510)+6)
        for i in 0..<count {
            let y = unit(seed(i+59)-t*(1.1 + 1.75*seed(i+35))/h)
            let x = lane.minX+2 + seed(i+85)*(w-4)
            let sway = min(3,min(x-lane.minX-2,lane.maxX-x-2))
            let p = CGPoint(x + sway*sin(0.42*t+Double(i)), lane.minY+2+y*(h-4))
            let alpha = smooth(y*9)*smooth((1-y)*9)*(0.29 + seed(i+73)*0.38)
            if i%9 == 0 {
                g.ink(Path(ellipseIn: CGRect(origin:p,size:.zero).pad(1.35)),0xb8ffff,0.73,alpha)
            } else {
                g.dot(p,0.45+seed(i+31)*0.65,0xbaffff,alpha)
            }
        }
    }
}
