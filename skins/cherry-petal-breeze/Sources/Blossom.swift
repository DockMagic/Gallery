import SwiftUI

struct Canopy: View {
    let garden: Garden
    let far: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    // Keep the root fixed as just the nearer spray springs back.
    var target: CGRect? {
        guard !still, let r = garden.focus else { return nil }
        return garden.bounces(far: far) ? r : nil
    }

    var body: some View {
        let side = garden.side
        let mirror = side ? (far != garden.right) : far
        let length = garden.branchLength
        let w = side ? garden.breadth : length
        let h = side ? length : garden.breadth
        let root = UnitPoint(x:mirror ? 1 : 0,y:side && far ? 1 : 0)
        Canvas { g, size in
            if mirror {
                g.translateBy(x:size.width,y:0)
                g.scaleBy(x:-1,y:1)
            }
            if side {
                if far { g.translateBy(x:0,y:size.height) }
                g.scaleBy(x:garden.unit, y:max(length/109, garden.unit*0.84))
                vertical(g, lower:far)
            } else {
                g.scaleBy(x:max(length/166, garden.unit*0.84),y:garden.unit)
                overhead(g)
            }
        }
        .frame(width:w,height:h)
        .keyframeAnimator(initialValue: 0.0, trigger:target) { content, angle in
            content.rotationEffect(.degrees(angle),anchor:root)
        } keyframes: { _ in
            let direction = mirror != (side && !far) ? -1.0 : 1.0
            let a = target == nil ? 0 : direction * (side ? 1.9 : 1.3)
            CubicKeyframe(a, duration:0.28)
            CubicKeyframe(-0.42*a, duration:0.36)
            CubicKeyframe(0.14*a, duration:0.30)
            CubicKeyframe(0, duration:0.32)
        }
        .position(x:mirror ? garden.size.width-w/2 : w/2, y:side && far ? garden.size.height-h/2 : h/2)
        .mask {
            Canvas { g, size in
                g.fill(Path(CGRect(origin:.zero,size:size)),with:.color(.white))
                g.blendMode = .destinationOut
                for r in garden.occupied {
                    for step in 0...3 {
                        let inset = CGFloat(step) * garden.unit
                        let box = r.insetBy(dx:inset,dy:inset)
                        if box.width > 0 && box.height > 0 {
                            g.fill(Path(roundedRect:box,cornerRadius:4*garden.unit),with:.color(.black.opacity(step == 0 ? 0.14 : 0.52)))
                        }
                    }
                }
            }
        }
    }

    func overhead(_ g: GraphicsContext) {
        twig(g, 4.8, [(-4,26),(5,13),(16,7),(39,2.5),(60,4),(87,2),(104,3.5),(132,2),(155,5)])
        twig(g, 2.4, [(4,14),(8,18),(6,30),(13,38)])
        twig(g, 1.9, [(13,9),(20,1),(34,-3)])
        twig(g, 1.2, [(34,4),(47,9),(59,10)])
        twig(g, 1.6, [(58,5),(73,0),(82,-4)])
        twig(g, 1.1, [(81,3),(87,7),(104,10)])
        twig(g, 1, [(117,3),(132,8),(140,7)])
        let flowers: [(CGFloat,CGFloat,CGFloat)] = [
            (3,8,5.9),(11,11,4.4),(17,4,6.6),(24,7,4.1),(4,24,5.5),(8,30,4),(12,36,3),
            (34,2,3.6),(44,6,5.6),(52,9,4.8),(58,6,3.6),(69,2,5.1),(78,5,3),
            (87,6,4.1),(95,7,6.1),(102,3,3.9),(118,3,3),(132,6,4.6),(138,8,3.7),(150,4,2.9)]
        spray(g,flowers)
    }

    func vertical(_ g: GraphicsContext, lower: Bool) {
        if lower {
            twig(g,4.4,[(-2,-3),(6,-13),(7,-24),(2,-43),(4,-63),(2,-80),(4,-101)])
            twig(g,2.3,[(3,-11),(19,-15),(29,-23),(43,-25)])
            twig(g,1.6,[(4,-40),(10,-55),(16,-60)])
            twig(g,1.3,[(6,-65),(1,-76),(-2,-89)])
            spray(g,[(6,-19,5),(13,-14,4.5),(20,-17,5.6),(30,-23,4.1),(39,-25,5),
                     (4,-33,6),(6,-43,4.2),(12,-56,5.4),(5,-60,4.1),(3,-73,5.5),(5,-81,4),(5,-96,3.1)])
        } else {
            twig(g,4.5,[(-3,29),(7,12),(19,5),(36,3),(45,8),(55,8)])
            twig(g,2.9,[(7,12),(3,29),(4,40),(1.7,61),(4,79),(3,101)])
            twig(g,1.6,[(6,38),(10,46),(16,48)])
            twig(g,1.2,[(4,65),(10,72),(10,80)])
            twig(g,1.2,[(42,6),(51,16),(52,31),(56,42)])
            spray(g,[(3,21,5.3),(9,14,6.6),(14,6,5),(20,9,4.3),(34,2,3.4),(41,6,5.2),
                     (48,12,6.1),(53,22,4.3),(51,31,3.4),(4,34,4.2),(6,41,5.8),(13,47,4),
                     (3,55,3.7),(4,65,5.5),(9,74,4),(4,80,4.9),(4,96,3.4)])
        }
    }

    // Taper each internode along the branch and pick out its sunlit edge.
    func twig(_ context: GraphicsContext, _ width: CGFloat, _ nodes: [(CGFloat,CGFloat)]) {
        var g = context
        let points = nodes.map { CGPoint(x:$0.0,y:$0.1) }
        for i in 1..<points.count {
            let a = points[i-1], b = points[i]
            let length = hypot(b.x-a.x,b.y-a.y)
            let step = (width-0.68)/CGFloat(points.count-1)
            let tip = (width-step*CGFloat(i))/2
            let base = tip + step/2
            g = context
            g.translateBy(x:a.x,y:a.y)
            g.rotate(by:.radians(atan2(b.y-a.y,b.x-a.x)))
            var wood = Path()
            wood.move(to:CGPoint(x:-0.5,y:-base))
            wood.addQuadCurve(to:CGPoint(x:length+0.4,y:-tip),control:CGPoint(x:length*0.6,y:0.32-base))
            wood.addLine(to:CGPoint(x:length+0.4,y:tip))
            wood.addQuadCurve(to:CGPoint(x:-0.5,y:base),control:CGPoint(x:length*0.48,y:0.63+tip))
            wood.closeSubpath()
            g.fill(wood,with:.linearGradient(Gradient(colors:[ink(0x995052),ink(0x532739),ink(0x351828)]),
                                            startPoint:CGPoint(x:0,y:-base),endPoint:CGPoint(x:0,y:base)))
        }
    }

    func spray(_ context: GraphicsContext, _ blooms: [(CGFloat,CGFloat,CGFloat)]) {
        for (i,b) in blooms.enumerated() {
            var g = context
            let r = b.2 * 1.12
            g.translateBy(x:b.0,y:b.1)
            g.rotate(by:.radians(Double(i)*2.38 + (far ? 0.75 : 0)))
            g.scaleBy(x:r,y:r * (i%3 == 1 ? 0.81 : 1))
            if i%2 == 0 {
                petal(g,at:CGPoint(x:0.95,y:-0.61),length:0.91,angle:-0.7,fold:0.64,color:0xb44561,alpha:1)
                petal(g,at:CGPoint(x:1.15,y:-0.77),length:0.56,angle:-0.7,fold:0.84,color:0xff98aa,alpha:1)
            }
            let petals = Gradient(colors:[ink(0xdf4165),ink(i%3 == 0 ? 0xffa6bc : 0xffc6d2),ink(0xfff5ed)])
            for j in 0..<5 {
                var p = g
                p.rotate(by:.radians(Double(j) * 2 * .pi/5))
                p.translateBy(x:0.51,y:0)
                p.scaleBy(x:1,y:1.16)
                p.fill(petalPath,with:.linearGradient(petals,startPoint:CGPoint(x:-0.43,y:0),endPoint:CGPoint(x:0.45,y:0)))
                p.stroke(petalPath,with:.color(ink(0xe34e78,0.75)),lineWidth:0.058)
                p.fill(Path(ellipseIn:CGRect(x:-0.34,y:-0.065,width:0.13,height:0.13)),with:.color(ink(0xffdf83)))
            }
            g.fill(Path(ellipseIn:CGRect(x:-0.14,y:-0.14,width:0.28,height:0.28)),with:.color(ink(0xa5224a)))
        }
    }
}
