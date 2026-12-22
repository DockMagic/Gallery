import SwiftUI

extension Path {
    mutating func rule(_ x: Double, _ y: Double, _ u: Double, _ v: Double) {
        move(to: CGPoint(x:x, y:y))
        addLine(to: CGPoint(x:u, y:v))
    }
}

extension Chart {
    func sky(_ g: inout GraphicsContext) {
        let area = CGRect(x:0, y:0, width:length, height:depth)
        g.fill(Path(area), with:.linearGradient(Gradient(colors:[Atlas.dusk, Atlas.ink, Atlas.dusk]),
                                               startPoint:.zero, endPoint:CGPoint(x:0,y:depth)))
        for x in stride(from:depth * 0.6, to:length + depth, by:depth * 4.8) {
            let light = Color(red:0.11, green:0.36, blue:0.66)
            g.fill(Path(area), with:.radialGradient(Gradient(colors:[light.opacity(0.32),light.opacity(0)]),
                                                   center:CGPoint(x:x, y:depth*0.23), startRadius:0, endRadius:depth*2.1))
        }
        grid(&g)
        for i in 0..<Int(length*depth/125) {
            let x = Atlas.sample(i*4) * length
            let y = Atlas.sample(i*4+1) * depth
            let magnitude = Atlas.sample(i*4+2)
            let color = [Atlas.blue, Atlas.ivory, Atlas.gold, Atlas.ivory][i%4]
            let p = CGPoint(x:x,y:y)
            if y > depth-4 || dishes.contains(where: { $0.insetBy(dx:-2,dy:-2).contains(p) }) { continue }
            let inside = obstacles.contains(where: { $0.insetBy(dx:-1,dy:-1).contains(p) })
            let radius = 0.37 + pow(magnitude,4) * (inside ? 0.82 : 1.36)
            let alpha = (inside ? 0.13 : 0.51) + magnitude * (inside ? 0.20 : 0.48)
            star(&g, p, radius, color.opacity(alpha), rays:radius > 1.39)
        }
        for i in tiles.indices {
            let shape = figure(i)
            for (p, radius) in zip(shape.stars, shape.radii) {
                star(&g, p, radius * 0.61, Atlas.ivory.opacity(radius > 2 ? 0.85 : 0.48), rays: false)
            }
        }
    }

    // Bend the two coordinate families together, including the divisions of each major parallel.
    func grid(_ g: inout GraphicsContext) {
        let scale = max(34,depth)
        let spacing = scale * 0.31
        func height(_ x: Double, _ row: Int) -> Double {
            let a = x * 1.55 / scale - 0.7
            return depth * 0.5 + scale * 0.45 * sin(a) + Double(row)*spacing*(1 + 0.15*cos(a))
        }
        var fine = Path(), major = Path(), ticks = Path()
        for row in -4...4 {
            var arc = Path()
            arc.move(to:CGPoint(x:0,y:height(0,row)))
            for x in stride(from:5.0, through:length+5, by:5) {
                arc.addLine(to:CGPoint(x:x,y:height(x,row)))
            }
            if row % 3 == 0 {
                major.addPath(arc)
                for x in stride(from:0.0, to:length, by:6) {
                    let y = height(x,row)
                    let slope = height(x+0.5,row)-height(x-0.5,row)
                    let d = Int(x)%30 == 0 ? 2.6 : 1.1
                    ticks.rule(x,y,x-slope*d,y+d)
                }
            } else { fine.addPath(arc) }
        }
        for x in stride(from:-scale*0.65, through:length+scale, by:scale*0.55) {
            let slope = -0.62*cos(x*1.55/scale - 0.7)
            fine.move(to: CGPoint(x:x-slope*depth/2,y:0))
            fine.addQuadCurve(to:CGPoint(x:x+slope*depth/2,y:depth),
                              control:CGPoint(x:x+scale*0.09,y:depth/2))
        }
        g.stroke(fine, with:.color(Atlas.blue.opacity(0.23)), lineWidth:0.66)
        g.stroke(major, with:.color(Atlas.blue.opacity(0.36)), lineWidth:0.76)
        g.stroke(ticks, with:.color(Atlas.gold.opacity(0.48)), lineWidth:0.67)
    }

    func star(_ g: inout GraphicsContext, _ p: CGPoint, _ radius: Double, _ color: Color, rays: Bool) {
        if rays {
            var cross = Path()
            cross.rule(p.x-radius*2.3,p.y,p.x+radius*2.3,p.y)
            cross.rule(p.x,p.y-radius*2,p.x,p.y+radius*2)
            g.stroke(cross,with:.color(color.opacity(0.75)),lineWidth:0.62)
        }
        g.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.color(color))
    }
}
