import SwiftUI

extension Glass {
    func seat(_ g: inout GraphicsContext) {
        let outline = box.round(radius)
        g.line(outline.offsetBy(dx:0,dy:1.2),ink(0x05070a,0.63),4.4)
        g.line(outline,ink(0x080f12),2.6)
        g.wash(outline,[ink(0x52616a),ink(0x1a323c),ink(0x8eacb1)],box.top,box.foot)
        g.wash(cavity,[ink(0x121e27),ink(0x0b151c),ink(0x0c141a)],well.top,well.foot)
    }

    static func wave(_ x: Double, _ time: Double, _ phase: Double, _ heat: Double) -> Double {
        let slow = 0.63*sin(x/17 + phase - time * .pi/3)
        if heat <= 0 { return slow }
        let swirl = 1.32*sin((x-20*time)*(.pi/48)+phase)
        return slow + (swirl-slow)*min(1,heat*2.6)
    }

    static func tilt(_ u: Double, time: Double, phase: Double, heat: Double) -> Double {
        (2*u-1)*sin(time*1.8+phase)*min(1,heat*2.6)*0.93
    }

    // The stops are measured from the centre outwards on each half of the rim.
    static func dyeStops(_ heat: Double) -> [Double] {
        let feather = min(0.16,heat*0.85,(1-heat)*0.85)
        let left = (1-heat)*0.5
        let outer = left-feather*0.5, inner = left+feather*0.5
        return [outer,left,inner,1-inner,1-left,1-outer]
    }

    static func ripple(_ x: Double, _ progress: Double, _ width: Double) -> Double {
        guard progress >= 0 && progress < 1 else { return 0 }
        let dx = abs(x)-min(width*0.36,20)*progress
        return 3.2*cos(dx/3)*exp(-dx*dx/86)*min(1,(1-progress)*6)
    }

    private func airBubble(_ g: inout GraphicsContext, x: Double, y: Double, diameter d: Double, strength: Double) {
        guard d > 0.65, strength > 0 else { return }
        let line = min(0.9,d*0.24)
        let bounds = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
        let p = Path(ellipseIn:bounds.pad(line/2))
        // Transmitted light keeps the dye visible, even across the moving colour front.
        var lens = g
        lens.opacity *= strength
        var transmitted = lens
        transmitted.blendMode = .multiply
        transmitted.wash(p,[ink(0x2344af,0.72),ink(0x405ab4,0.50),.clear],bounds.top,bounds.foot)
        lens.wash(p,[.clear,.clear,ink(0xc3ffff,0.65)],bounds.top,bounds.foot)
        let rim = Gradient(colors:[.white,ink(0xddffff,0.36),ink(0xf7ffff,0.98)])
        lens.stroke(p,with:.linearGradient(rim,startPoint:bounds.top,endPoint:bounds.foot),lineWidth:line)
        let glintSize = max(1.05,d*0.39)
        let glint = CGRect(x:x-d*0.35,y:y-d*0.34,width:glintSize,height:glintSize*0.84)
        lens.fill(Path(ellipseIn:glint),with:.color(.white))
    }

    func surfaceDepth(_ proposed: Double) -> Double {
        let band = well.minY-box.minY
        let deepest = gauge ? band-4.35 : max(6.5,band)-0.6
        return min(deepest,max(0.45,proposed))
    }

    func pour(_ context: inout GraphicsContext, time: Double, heat: Double, impulse: Double, down: Bool) {
        var g = context
        g.clip(to:channel,style:FillStyle(eoFill:true))
        let b = box, x = b.minX, y = b.minY, w = b.width
        let band = gauge ? well.minY-y : max(6.5,well.minY-y)
        let cold = ink(0x06efd3), hot = down ? ink(0xf169ff) : ink(0xc046ff)
        let dye: GraphicsContext.Shading
        if heat > 0 && heat < 1 {
            let blue = ink(0x6651ff)
            let stops = zip([cold,blue,hot,hot,blue,cold],Self.dyeStops(heat)).map {
                Gradient.Stop(color:$0.0,location:$0.1)
            }
            dye = .linearGradient(Gradient(stops:stops),startPoint:b.origin,endPoint:CGPoint(x:b.maxX,y:y))
        } else {
            dye = .color(heat == 0 ? cold : hot)
        }
        var liquid = Path()
        let n = max(12,Int(ceil(w/(heat == 0 ? 6 : 3.4))))
        var previous = b.origin
        for k in 0...n {
            let u = Double(k)*w/Double(n)
            let capillary = exp(-pow((min(u,w-u)-radius*0.5)/5,2))
            let wave = Self.wave(u,time,phase,heat) + Self.tilt(u/w,time:time,phase:phase,heat:heat)
            let ripple = Self.ripple(u-w/2, impulse, w)
            let level = gauge ? band*0.24 : band*0.38
            let depth = surfaceDepth(level + wave - 2.5*capillary + ripple)
            let point = CGPoint(x:x+u,y:y+depth)
            if k == 0 {
                liquid.move(to:point)
            } else {
                let mid = CGPoint(x:(previous.x+point.x)/2,y:(previous.y+point.y)/2)
                liquid.addQuadCurve(to:mid,control:previous)
                if k == n { liquid.addLine(to:point) }
            }
            previous = point
        }
        let meniscus = liquid
        liquid.addLine(to:CGPoint(x:b.maxX,y:b.maxY))
        liquid.addLine(to:CGPoint(x:x,y:b.maxY))
        liquid.closeSubpath()
        g.fill(liquid,with:dye)
        g.line(meniscus,ink(0xe4ffff,0.83),gauge ? 0.85 : 1.45)
        g.line(meniscus.offsetBy(dx:0,dy:gauge ? 0.9 : 1.75),ink(0x002744,0.48),gauge ? 0.7 : 1.75)
        // The thick base collects a caustic with a darker blue band above it.
        let floor = CGRect(x:x,y:b.maxY-band,width:w,height:band)
        if gauge {
            // Let the darker foot taper up around the round well, without a seam.
            let foot = floor.insetBy(dx:0,dy:-band*0.55)
            g.wash(Path(foot),[.clear,ink(0x03408f,0.48),.clear,ink(0xcaffee,0.52),ink(0x071027,0.64)],foot.top,floor.foot)
        } else {
            g.wash(Path(floor),[ink(0x06173b,0.58),ink(0x044099,0.43),.clear,ink(0xcaffee,0.49),ink(0x071027,0.64)],floor.top,floor.foot)
        }
        // Air held under the lip follows the resting meniscus.
        if heat < 0.28 && band >= 5.8 {
            let offset = radius+1.5+min(0.14*w,22)*(1+sin(phase))*0.5
            let lift = Self.wave(w-offset,time,phase,heat)
            let size = min(6.4,band*0.71)
            let hold = 1-heat/0.28
            airBubble(&g,x:b.maxX-offset,y:y+band*0.58+lift,diameter:size,strength:hold)
            if w > 85 {
                airBubble(&g,x:b.maxX-offset-8.5,y:y+band*0.66+lift,diameter:size*0.57,strength:hold)
            }
        }
        if heat > 0 {
            let strength = min(1,heat*4)
            // Broad translucent lenses ride below the surface. Each end tapers
            // to clear liquid, with no drawn outlines or self-crossing paths.
            var water = g
            water.clip(to: liquid)
            let count = w > 114 ? 2 : 1
            for j in 0..<count {
                let length = min(70,w*0.44)
                let centre = x + w*(Double(j)+0.5)/Double(count)
                let drift = sin(time*Double.pi/3 + phase + Double(j)*2.6)*min(21,w*0.18)
                let mid = centre+drift
                let lift = Self.wave(mid-x,time,phase,heat)
                let level = y+band*0.66+lift*0.48
                let a = CGPoint(x:mid-length/2,y:level+1.65)
                let b = CGPoint(x:mid+length/2,y:level-1.6)
                var lens = Path()
                lens.move(to:a)
                lens.addCurve(to:b,control1:CGPoint(x:mid-6,y:level+1.2),control2:CGPoint(x:mid-1,y:level-4.2))
                lens.addCurve(to:a,control1:CGPoint(x:mid+7,y:level+1.5),control2:CGPoint(x:mid-1,y:level+3.2))
                lens.closeSubpath()
                water.wash(lens,[.clear,ink(0xc9faff,0.68*strength),.clear],a,b)
            }
        }
        if impulse >= 0 && impulse < 1 {
            let run = min(w*0.36,20)*impulse
            for sign in [-1.0,1.0] {
                let cx = b.midX+sign*run
                let ring = b.pad(2.3).round(radius-2.3)
                let flash = Gradient(colors:[ink(0xffe2fe),ink(0xff64ef,0.83),.clear])
                for edge in [b.minY+3,b.maxY-3] {
                    g.stroke(ring,with:.radialGradient(flash,center:CGPoint(x:cx,y:edge),startRadius:0,endRadius:11),lineWidth:4)
                }
            }
        }
    }

    struct Bubble {
        let x,y,diameter,opacity: Double
    }

    func bubble(wall: Int, index: Int, time: Double) -> Bubble {
        let gap = well.minX-box.minX
        let axis = wall == 0 ? box.minX+gap/2 : box.maxX-gap/2
        let travel = min(36,box.height-radius*1.75)
        let period = wall == 0 ? 1.56 : 1.91
        // Uneven release intervals keep a small satellite near a larger bubble.
        let offsets = wall == 0 ? [0.0,0.15,0.53,0.73] : [0.0,0.17,0.49,0.84]
        let cycle = time/period+offsets[index]+0.53+0.12*sin(phase)+Double(wall)*0.075
        let f = cycle-floor(cycle)
        let sizes = wall == 0 ? [5.0,2.05,3.6,2.6] : [3.25,2.35,5.0,2.05]
        let diameter = min(sizes[index],gap-0.48,travel*0.21)
        let room = min(2.8,(gap-diameter)/2-0.1)
        let lane = [0.48,-0.84,0.76,-0.44][index]
        let drift = 0.36*sin(7*f+phase+Double(index)*1.8)
        let displacement = room*max(-1,min(1,lane+drift))
        return Bubble(x:axis+(wall == 0 ? displacement : -displacement),
                      y:box.midY+travel*(0.5-f),diameter:diameter,
                      opacity:min(1,min(f,1-f)*10))
    }

    func bubbles(_ context: inout GraphicsContext, time: Double, heat: Double) {
        var g = context
        g.clip(to:channel,style:FillStyle(eoFill:true))
        for wall in 0...1 {
            for j in 0..<4 {
                let air = bubble(wall:wall,index:j,time:time)
                airBubble(&g,x:air.x,y:air.y,diameter:air.diameter,strength:air.opacity*min(1,heat*4))
            }
        }
    }

    func polish(_ context: inout GraphicsContext, heat: Double = 0) {
        var g = context
        let b = box, x = b.minX, y = b.minY, a = b.maxX, z = b.maxY
        g.clip(to:channel,style:FillStyle(eoFill:true))
        let p = b.round(radius)
        // Light refracted through the shoulders and the sloping foot of each cell.
        let reflection = Gradient(colors:[ink(0x021e3c,0.23),ink(0x004371,0.12),.clear,ink(0xefffff,0.33),.clear,ink(0x012349,0.19)])
        let diagonal = b.width*0.15
        g.fill(p,with:.linearGradient(reflection,startPoint:CGPoint(x:x,y:y+radius),endPoint:CGPoint(x:x+diagonal,y:z-3)))
        if gauge {
            let refracted = Gradient(colors:[ink(0x004887,0.64),.clear,ink(0x00608e,0.39)])
            g.fill(p,with:.radialGradient(refracted,center:CGPoint(x:b.midX,y:b.midY),
                                        startRadius:innerRadius,endRadius:innerRadius+13))
            g.line(cavity,ink(0x053142,0.82),1.8)
            g.line(Path(ellipseIn:well.pad(-0.72)),ink(0xeeffff,0.94),0.88)
        } else {
            g.line(cavity,ink(0x02202f,0.72),2.9)
            g.line(cavity.offsetBy(dx:0,dy:-0.8),ink(0xecffff,0.57),1.18)
        }
        g.line(b.pad(1.53).round(radius-1.53),ink(0x061737,0.50),gauge ? 0.72 : 1.3)
        g.stroke(p,with:.linearGradient(Gradient(colors:[ink(0xdfeff2),ink(0x73929e),ink(0x47616a),ink(0xbad4d9)]),startPoint:b.top,endPoint:b.foot),lineWidth:2.15)
        // Short oblique glints on the thick, polished lower wall.
        let pool = b.width*(0.31+0.08*cos(phase))
        var gleam = Path()
        gleam.move(to:CGPoint(x:x+radius-3,y:z-3.4))
        gleam.addQuadCurve(to:CGPoint(x:x+pool,y:z-3.8),control:CGPoint(x:x+pool*0.6,y:z-6))
        g.line(gleam,ink(0xe2ffff,0.78),1.85)
        // Reflection of a broad light source, wrapping around two opposite elbows.
        let r = radius
        for mirror in [false,true] {
            var light = g
            if mirror {
                light.translateBy(x:a+x,y:z+y)
                light.rotate(by:.degrees(180))
                light.opacity = 0.7
            }
            var shine = Path()
            shine.move(to:CGPoint(x:x+2.8,y:y+r+1))
            shine.addQuadCurve(to:CGPoint(x:x+r+6,y:y+1.8),control:CGPoint(x:x+2.8,y:y+1.8))
            light.line(shine,ink(0xf3ffff,0.94),2.45)
            light.line(poly([CGPoint(x:x+r+10,y:y+1.7),CGPoint(x:x+r+min(27,b.width*0.28),y:y+1.7)]),ink(0xffffff,0.95),1.7)
        }
        if heat > 0 && !gauge {
            // Deepen the liquid across each wall so the moving glints stand out.
            let shade = ink(0x063875,min(1,heat*3)*0.33)
            let wall = well.minX-x
            for edge in [x,a-wall] {
                let strip = CGRect(x:edge,y:y,width:wall,height:b.height)
                g.wash(Path(strip),[.clear,shade,shade,.clear],strip.top,strip.foot)
            }
        }
        g.opacity = 1-min(1,heat*3.0)*0.69
        let spacing = min(9.0,b.height*0.135)
        let pairs = max(1,min(3,Int((b.height-2*r+10)/(2*spacing))))
        for j in -pairs...pairs {
            let cy = b.midY+Double(j)*spacing
            let len = min(7.8,well.minX-x)*(j.isMultiple(of:2) ? 1.04 : 0.62)
            let mark = poly([CGPoint(x:x+0.6,y:cy),CGPoint(x:x+len,y:cy)])
            g.line(mark.offsetBy(dx:0,dy:1.2),ink(0x041f34,0.85),2.6)
            g.line(mark,.white,2.45)
        }
    }
}
