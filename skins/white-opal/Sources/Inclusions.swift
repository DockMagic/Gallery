import SwiftUI

extension GraphicsContext {
    func mist(_ site: Site, _ rx: CGFloat, _ ry: CGFloat, _ color: Color, _ power: CGFloat) {
        var g = self
        g.translateBy(x: site.p.x, y: site.p.y)
        g.rotate(by: .radians(site.angle))
        g.scaleBy(x: rx, y: ry)
        let oval = Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2))
        let gradient = Gradient(colors: [color.opacity(power), color.opacity(0.72*power),
                                         color.opacity(0.27*power), color.opacity(0)])
        g.fill(oval, with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: 1))
    }

    func spark(_ site: Site, _ strength: CGFloat) {
        mist(site, 4.5, 3.3, .white, 0.92*strength)
        let core = CGRect(x: site.p.x-1.05, y: site.p.y-1.05, width: 2.1, height: 2.1)
        fill(Path(ellipseIn: core), with: .color(.white.opacity(strength)))
    }

    // Each pocket contains overlapping fragments of adjacent colours.
    func opal(_ site: Site, _ diameter: CGFloat, _ fire: Fire, _ strength: CGFloat, _ key: CGFloat) {
        var g = self
        g.translateBy(x: site.p.x, y: site.p.y)
        g.rotate(by: .radians(site.angle + 0.42*sin(key)))
        let next = Fire.band(fire.rawValue + (cos(key*3) > 0 ? 1 : 2))
        let origin = Site(p: .zero, angle: 0)
        g.mist(origin, diameter*1.07, diameter*0.82, fire.tint, 0.72*strength)
        let offset = CGPoint(x: diameter*0.45, y: diameter*0.21*sin(key))
        g.mist(Site(p: offset, angle: 0), diameter*0.73, diameter*0.59, next.tint, 0.59*strength)
        g.fragment(.zero, diameter, fire.tint, strength, key)
        g.fragment(offset, diameter*(0.57+0.18*sin(key)), next.tint, strength*0.86, key+2.31)
        if cos(key*4.3) > -0.14 {
            let third = Fire.band(3 - fire.rawValue - next.rawValue)
            let tail = CGPoint(x: -0.45*diameter, y: diameter*0.23*cos(key))
            g.fragment(tail, diameter*0.45, third.tint, strength*0.76, key+0.83)
        }
    }

    private func fragment(_ point: CGPoint, _ size: CGFloat, _ color: Color,
                          _ power: CGFloat, _ key: CGFloat) {
        var g = self
        g.translateBy(x: point.x, y: point.y)
        g.rotate(by: .radians(1.3*cos(key*2.8)))
        g.scaleBy(x: size/2, y: size*(0.37+0.1*sin(key)))
        let a = 0.42*sin(7.93*key)
        let b = 0.32*cos(4.76*key)
        var chip = Path()
        chip.move(to: CGPoint(x:-1, y: b))
        chip.addLine(to: CGPoint(x:-0.26+a, y:-0.93))
        chip.addLine(to: CGPoint(x:0.63+b, y:-0.48+a))
        chip.addLine(to: CGPoint(x:0.97, y:0.46+b))
        chip.addLine(to: CGPoint(x:0.23-a, y:0.51-b))
        chip.addLine(to: CGPoint(x:-0.56+b, y:0.83))
        chip.closeSubpath()
        let sheen = Gradient(colors: [color.opacity(0.1), color.opacity(0.82),
                                      color.opacity(0.56), .white.opacity(0.28), color.opacity(0.16)])
        g.opacity *= power
        g.fill(chip, with: .linearGradient(sheen, startPoint: CGPoint(x:-1,y:-0.3),
                                           endPoint: CGPoint(x:1,y:0.58)))
    }
}
