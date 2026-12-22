import SwiftUI

extension Garden {
    func paintNight(_ g: inout GraphicsContext) {
        let frame = CGRect(origin:.zero,size:size)
        g.fill(Path(frame),with:.linearGradient(Gradient(colors:[ink(0x092437),ink(0x061527),ink(0x033a39)]),
                                             startPoint:.zero,endPoint:point(0,breadth)))
        let u = min(1.45,breadth/77)
        guard u > 0 else { return }
        for x in stride(from:0.0,through:length,by:147*u) {
            let pos = point(x,breadth * (0.5 + 0.38*sin(x)))
            g.haze(pos,110*u,0x0b9390,0.34)
        }
        for opposite in [false,true] {
            vine(&g,opposite,u)
        }
        // Turn the two stems in around the end of the button cluster.
        let last = buttons.map(end).max() ?? length
        let space = length - last
        if space > 5*u {
            let middle = breadth/2
            var arch = Path()
            arch.move(to:point(last,4*u))
            arch.addCurve(to:point(last,breadth-4*u),
                          control1:point(length+space*0.12,middle*0.32),
                          control2:point(length+space*0.12,breadth-middle*0.32))
            g.stroke(arch,with:.color(ink(0x55bd9e)),lineWidth:1.3*u)
            for direction in [-1.0,1.0] {
                leaf(&g, point(length-0.21*space,middle),
                     point(last+0.28*space,middle+direction*14*u), direction, false)
            }
        }
        if moonRadius > 3 {
            var sky = g
            sky.translateBy(x:moon.x,y:moon.y)
            sky.haze(.zero, moonRadius * 2.6, 0x7bdbfc, 0.48)
            sky.scaleBy(x:moonRadius,y:moonRadius)
            sky.rotate(by:.degrees(-28))
            var arc = Path()
            arc.addArc(center:.zero,radius:0.92,startAngle:.degrees(57),endAngle:.degrees(303),clockwise:false)
            arc.addCurve(to:CGPoint(x:0.501,y:0.772),control1:CGPoint(x:-0.71,y:-0.8),control2:CGPoint(x:-0.71,y:0.8))
            sky.fill(arc,with:.color(ink(0xfff8d4)))
            var glint = Path()
            for i in 0..<8 {
                let a = Double(i) * .pi/4
                let r = i%2 == 0 ? 0.235 : 0.079
                let p = CGPoint(x:0.36+r*cos(a),y:r*sin(a))
                if i == 0 { glint.move(to:p) } else { glint.addLine(to:p) }
            }
            sky.fill(glint,with:.color(.white))
        }
    }

    func vine(_ g: inout GraphicsContext, _ opposite: Bool, _ u: CGFloat) {
        let phase = opposite ? 1.67 : 0.0
        let period = 94*u
        func vertex(_ x: CGFloat, _ depth: CGFloat) -> CGPoint {
            point(x,opposite ? breadth-depth : depth)
        }
        func stem(_ x: CGFloat, _ layer: Int) -> CGPoint {
            let wave = sin(x * 2 * .pi / period + phase + Double(layer)*2.7)
            let slow = cos(x * 3.2 / period - phase)
            var inset = layer == 0 ? 11 + 8.5*wave + 1.4*slow : 3.9 + 2*wave + 0.7*slow
            if let divider {
                let distance = abs(start(divider) - x)
                inset = min(inset, 8 + 0.36 * distance / u)
            }
            return vertex(x,inset*u)
        }
        for layer in 0...1 {
            var line = Path()
            line.move(to:stem(0,layer))
            for x in stride(from:2*u, through:length+2*u, by:2*u) {
                line.addLine(to:stem(x,layer))
            }
            g.stroke(line,with:.color(ink(0x021b22)),lineWidth:(layer == 0 ? 3 : 2.1)*u)
            g.stroke(line,with:.color(ink(layer == 0 ? 0x28877a : 0x68ceb1)),lineWidth:(layer == 0 ? 1.75 : 1.2)*u)
        }
        for i in 0..<Int(length/(24*u)) {
            let a = Double(i)*24 + 8 + 4*sin(phase+Double(i)*2.1)
            let x = a*u
            let dir: CGFloat = (i/3)%2 == 0 ? 1 : -1
            let root = stem(x,1)
            let leafLength = 17 + 5*cos(a*0.19)
            let tip = vertex(x+dir*leafLength*u,(12+7*cos(a*0.15))*u)
            leaf(&g,root,tip,dir, i%3 == 0)
            let tip2 = vertex(x-dir*11*u, (7.2+2*sin(a))*u)
            leaf(&g,root,tip2,-dir,i%3 != 0)
            if i%3 == 1, x + 31*u < length,
               divider.map({ abs(start($0) - x - 14*u) > 19*u }) ?? true {
                let bud = stem(x,0)
                leaf(&g,bud,vertex(x+dir*19*u, 28*u),dir,false)
                var curl = Path()
                curl.move(to:root)
                curl.addCurve(to:vertex(x+17*u,20*u),control1:vertex(x+19*u,2*u),control2:vertex(x+31*u,20*u))
                curl.addCurve(to:vertex(x+19*u,15*u),control1:vertex(x+7*u,20*u),control2:vertex(x+15*u,9*u))
                g.stroke(curl,with:.color(ink(0x7dc199,0.79)),lineWidth:1.15*u)
            }
        }
    }

    func leaf(_ g: inout GraphicsContext, _ base: CGPoint, _ tip: CGPoint, _ direction: Double, _ light: Bool) {
        let limits = CGRect(origin:.zero,size:size)
        guard limits.contains(tip) else { return }
        let area = CGRect(origin:base,size:.zero).union(CGRect(origin:tip,size:.zero)).insetBy(dx:-3,dy:-3)
        if let divider, area.intersects(divider) { return }
        var leaf = g
        let dx = tip.x-base.x
        let dy = tip.y-base.y
        let length = hypot(dx,dy)
        leaf.translateBy(x:base.x,y:base.y)
        leaf.rotate(by:.radians(atan2(dy,dx)))
        leaf.scaleBy(x:length,y:length*direction)
        var blade = Path()
        blade.move(to:.zero)
        blade.addCurve(to:CGPoint(x:1,y:0),control1:CGPoint(x:0.16,y:-0.47),control2:CGPoint(x:0.55,y:-0.12))
        blade.addCurve(to:.zero,control1:CGPoint(x:0.61,y:0.03),control2:CGPoint(x:0.33,y:0.44))
        leaf.fill(blade,with:.color(ink(light ? 0x53c694 : 0x16816d)))
        var fold = Path()
        fold.move(to:.zero)
        fold.addCurve(to:CGPoint(x:1,y:0),control1:CGPoint(x:0.16,y:-0.47),control2:CGPoint(x:0.55,y:-0.12))
        fold.addQuadCurve(to:.zero,control:CGPoint(x:0.34,y:-0.08))
        leaf.fill(fold,with:.color(ink(light ? 0x94de9e : 0x43b398)))
    }

    func lightLeaves(_ g: inout GraphicsContext, _ flower: Bloom) {
        let p = flower.center
        let along = side ? p.y : p.x
        let far = (side ? p.x : p.y) > breadth/2
        let u = min(breadth/77,1.45)
        let tip = point(along+21*u,far ? breadth-3*u : 3*u)
        let root = point(along+4*u,far ? breadth-7*u : 7*u)
        leaf(&g,root,tip,far ? -1 : 1,true)
    }

    func plate(_ g: inout GraphicsContext, _ frame: CGRect, _ lit: Bool, _ down: Bool, small: Bool = false) {
        let radius = small ? min(frame.width,frame.height)*0.34 : rounding(frame)
        let shape = Path(roundedRect:frame,cornerRadius:radius)
        let shades = lit ? [ink(0x177573,0.93),ink(0x15445d,0.91),ink(0x0f5c60,0.94)] :
                           [ink(0x031c2a,0.74),ink(0x031526,0.62),ink(0x032326,0.74)]
        if small { g.fill(shape,with:.color(ink(0x052330))) }
        g.fill(shape,with:.linearGradient(Gradient(colors:shades),startPoint:CGPoint(x:frame.minX,y:frame.minY),
                                         endPoint:CGPoint(x:frame.maxX,y:frame.maxY)))
        if down { g.fill(shape,with:.color(ink(0x001327,0.32))) }
        if lit {
            g.stroke(shape,with:.color(ink(0x77f8dc,0.19)),lineWidth:small ? 3 : 5)
            g.stroke(shape,with:.linearGradient(Gradient(colors:[.white,ink(0x6fe7bc),ink(0xa4eeff)]),
                     startPoint:frame.origin,endPoint:CGPoint(x:frame.maxX,y:frame.maxY)),lineWidth:small ? 1.2 : 1.9)
        } else {
            g.stroke(shape,with:.color(ink(0x9de4cd,0.23)),lineWidth:0.8)
        }
    }
}
