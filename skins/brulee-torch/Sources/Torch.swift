import SwiftUI

struct Heat {
    var elapsed: Double
    var cool: Double
    var impact: Double

    static func duration(_ mould: Mould) -> Double {
        min(4.8, 1.65 + mould.length/252)
    }

    func coverage(_ mould: Mould) -> Double {
        unit(elapsed / Self.duration(mould)) * mould.length
    }
    func age(_ d: Double, _ mould: Mould) -> Double {
        elapsed - d/mould.length * Self.duration(mould)
    }
}

extension Mould {
    // Wide tiles have type close to both ends. Keep the toast mainly on
    // the two long edges there, and let the flames follow the outside lip.
    var wide: Bool { !side && face.width > 1.4*face.height }
    var short: Bool { side && face.height < 0.78*face.width }

    // A small meniscus of molten sugar climbs the inner porcelain wall.
    func climb(_ p: RimPoint) -> Double {
        min(2.15, 0.27 * (lipX*p.nx*p.nx + lipY*p.ny*p.ny))
    }
    func hotPoint(_ d: Double) -> RimPoint {
        var p = point(d)
        let q = p.offset(climb(p))
        p.x = q.x
        p.y = q.y
        return p
    }
    func depth(_ p: RimPoint) -> Double {
        let vertical = side ? (short ? 1.65:5.9) : (wide ? 5.8:2.35)
        let horizontal = side ? 3.6 : (wide ? -0.18:3.55)
        let turn = 2*abs(p.nx*p.ny)
        let corner = 2.3 * turn * (wide ? turn*turn : 1)
        let allowed = horizontal*p.nx*p.nx + vertical*p.ny*p.ny + corner
        return climb(p) + min(radius*0.61,allowed)
    }

    func torch(_ context: GraphicsContext, _ heat: Heat) {
        let reach = heat.coverage(self)
        let strength = 1 - heat.cool
        guard reach > 0, strength > 0 else { return }
        var g = context
        g.opacity = unit(strength*2)
        let phase = Double(seed)
        let intervals = Int(ceil(reach/1.35))
        var edgePoints = [(RimPoint, Double)]()
        for i in 0...intervals {
            let d = min(reach,1.35*Double(i))
            let p = hotPoint(d)
            let wave = 0.78 + 0.11*sin(0.17*d+phase) + 0.08*cos(0.49*d) + 0.06*sin(1.38*d)
            let time = heat.age(d,self)
            let pop = unit(time/0.2) * unit((0.55-time)/0.35)
            let spread = 0.37 + 0.63*unit(time/0.19)
            let width = depth(p) * min(1,wave+0.16*pop+0.12*heat.impact)
            edgePoints.append((p, width*spread*strength))
        }
        func ribbon(_ from: Double,_ to: Double) -> Path {
            var band = Path()
            for (i,pair) in edgePoints.enumerated() {
                let pos = pair.0.offset(-from*pair.1)
                if i == 0 { band.move(to:pos) } else { band.addLine(to:pos) }
            }
            for (p,width) in edgePoints.reversed() { band.addLine(to:p.offset(-to*width)) }
            band.closeSubpath()
            return band
        }
        func syrup(_ from: Double,_ to: Double,_ color: Color) {
            g.fill(ribbon(from,to),with:.color(color))
        }
        let crust = ribbon(-0.07,1.04)
        g.fill(crust,with:.color(cc(0xffbc35)))
        syrup(-0.05,0.84,cc(0xf28309))
        syrup(-0.04,0.65,cc(0xe45a04))
        syrup(-0.04,0.33,cc(0xae3202))
        syrup(-0.08,0.07,cc(0x782308))
        syrup(0.83,0.94,cc(0xffef95,0.62))

        var rng = Grain(seed:UInt64(seed+580))
        var d = 1.0
        while d < reach {
            let p = hotPoint(d)
            let age = heat.age(d,self)
            let width = depth(p)*strength
            let sample = rng.next()
            let size = 0.19+sample*(0.26+0.55*sample)
            let lift = unit(age/0.19) * unit((0.54-age)/0.35)
            let hardened = unit((age-0.21)/0.42)
            let rx = min(7.1, width*0.96)*size*(0.25+1.04*lift+0.63*hardened)
            let ry = min(rx*(0.44+rng.next()*0.39),width*0.42)
            let y = (0.39+rng.next()*0.14)*width
            let angle = atan2(p.nx,-p.ny) + (rng.next()-0.5)*0.65
            let dark = rng.next() > 0.48
            let reflection = rng.next()
            if width > 1.7 {
                var sugar = g
                let center = p.offset(-y)
                sugar.translateBy(x:center.x,y:center.y)
                sugar.rotate(by:.radians(angle))
                let blob = Path(ellipseIn:CGRect(x:-rx,y:-ry,width:2*rx,height:2*ry))
                let top = CGPoint(x:0,y:-ry), base = CGPoint(x:0,y:ry)
                sugar.fill(blob,with:.linearGradient(ramp([(0,0x9c2c00),(0.47,0xf98100),(1,0xffdb42)]),
                                                       startPoint:top,endPoint:base))
                sugar.opacity *= hardened
                sugar.fill(blob,with:.linearGradient(ramp([(0,dark ? 0x3c0f06:0x9b2a01),
                                 (0.53,dark ? 0x742003:0xe55700),(1,dark ? 0xd85100:0xffad16)]),
                                                      startPoint:top,endPoint:base))
                sugar.opacity = g.opacity
                if ry > 0.85 && (lift > 0 || reflection > 0.47) {
                    let q = CGPoint(x:rx*(0.18-0.64*reflection),y:-ry*0.34)
                    let spot = min(1.95,ry*0.78)
                    let lens = CGRect(x:q.x-spot,y:q.y-spot,width:2*spot,height:2*spot)
                    let light = Gradient(colors:[cc(0xfffeed,0.92),cc(0xffefc6,0.44),cc(0xffefc6,0)])
                    sugar.fill(Path(ellipseIn:lens),with:.radialGradient(light,center:q,startRadius:0,endRadius:spot))
                }
            }
            d += 2.7 + rng.next()*6.8
        }
        // Reflections span patches of set sugar, independent of the individual bubbles.
        var setSugar = g
        setSugar.clip(to:crust)
        var glass = Grain(seed:UInt64(seed+197))
        var start = 7 + glass.next()*14
        while start < reach {
            let span = 17+glass.next()*21
            let depthFraction = 0.25+0.27*glass.next()
            let steps = Int(ceil(span/1.5))
            var streak = Path()
            for i in 0...steps {
                let t = Double(i)/Double(steps)
                let at = start+t*span
                let p = hotPoint(at)
                let mid = depth(p)*strength*(depthFraction+0.08*t)
                let light = unit((heat.age(at,self)-0.25)/0.35)
                let width = min(1.48,depth(p)*0.2)*light*sin(t * .pi)*strength
                let a = p.offset(-mid-width)
                if i == 0 { streak.move(to:a) } else { streak.addLine(to:a) }
            }
            for i in (0...steps).reversed() {
                let t = Double(i)/Double(steps)
                let p = hotPoint(start+t*span)
                streak.addLine(to:p.offset(-depth(p)*strength*(depthFraction+0.08*t)))
            }
            streak.closeSubpath()
            setSugar.fill(streak,with:.color(cc(0xfff8de,0.57)))
            start += span + 43 + glass.next()*53
        }
        for (i,s) in corners.enumerated() {
            let grow = unit((heat.age(s,self)-0.29)/0.36)
            if grow > 0 || heat.impact > 0 {
                fracture(setSugar,s,i,max(grow,heat.impact)*strength,heat.impact)
            }
        }
        if reach < length && heat.cool == 0 {
            flame(g,reach,heat.elapsed)
        }
    }

    func crackSpan(_ id: Int, _ impact: Double) -> Double {
        let run = side ? face.height : face.width
        let variation = Double((seed+id*13)%11)
        return min(run*(0.32+0.1*impact),29+variation+13*impact)
    }

    func fracture(_ g: GraphicsContext,_ d: Double,_ id: Int,_ amount: Double,_ impact: Double) {
        // Forks follow the long edge of the crust. Depth is a fraction of the
        // local caramel band so the hairlines taper with it around each corner.
        let dir = (id % 2 == 0 ? -1.0:1.0)*(side ? -1:1)
        let span = crackSpan(id,impact)*amount
        let flip = (seed+id)%2 == 0
        let split = 0.3 + Double((seed+id*7)%9)*0.014
        func crack(_ samples: [(Double,Double)], _ weight: Double) {
            var lip = Path(), cut = Path()
            for (i,xy) in samples.enumerated() {
                let p = hotPoint(d+dir*xy.0*span)
                let fraction = flip ? 0.85-xy.1 : xy.1
                let y = depth(p)*fraction*amount
                let crease = p.offset(-y)
                let bevel = p.offset(-y-min(1.0,depth(p)*0.17)*amount,0.24*dir)
                if i == 0 {
                    cut.move(to:crease)
                    lip.move(to:bevel)
                } else {
                    cut.addLine(to:crease)
                    lip.addLine(to:bevel)
                }
            }
            let style = StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round)
            g.stroke(lip,with:.color(cc(0xfff5c8,0.93)),style:style)
            g.stroke(cut,with:.color(cc(0x491801,0.91)),style:style)
        }
        crack([(0,0.10),(0.14,0.32),(split,0.42),(0.50,0.35),(0.61,0.47),(0.82,0.51),(1,0.71)],0.9)
        crack([(0.14,0.32),(0.13,0.48),(0.04,0.74)],0.64)
        crack([(split,0.42),(split+0.04,0.28),(0.57,0.05)],0.67)
        crack([(0.61,0.47),(0.68,0.68),(0.81,0.80)],0.52)
        if impact > 0 {
            crack([(0.82,0.51),(0.87,0.18),(0.96,0.06)],0.64)
            crack([(split,0.42),(split-0.08,0.67),(split-0.07,0.83)],0.57)
        }
    }

    // Place each cross-section of the flame in the space between the
    // scalloped rim and the caramel. Bend the tail around the plate too.
    struct FlameSlice {
        let inner,outer: CGPoint

        func at(_ offset: Double) -> CGPoint {
            let t = unit(0.5 + offset*0.5)
            return CGPoint(x:inner.x+(outer.x-inner.x)*t,y:inner.y+(outer.y-inner.y)*t)
        }
    }

    func flameSlice(_ distance: Double) -> FlameSlice {
        let p = point(distance)
        return FlameSlice(inner:p.offset(-max(0,depth(p)-climb(p))),outer:edge(p,0.96))
    }

    func flame(_ g: GraphicsContext,_ d: Double,_ time: Double) {
        let span = 41+2.6*sin(10*time)
        let flicker = sin(time*8)
        let front = point(d)
        var light = g
        light.clip(to:round())
        let q = front.offset(-1.4)
        let glow = Gradient(colors:[cc(0xfffce1,0.81),cc(0xffe898,0.39),cc(0xffcd48,0)])
        light.fill(Path(ellipseIn:CGRect(x:q.x-13,y:q.y-13,width:26,height:26)),
                   with:.radialGradient(glow,center:q,startRadius:0,endRadius:13))

        // Nested, translucent plumes feather the sides without blurring the
        // entire canvas. Each fades to transparent along its own trailing tip.
        func plume(_ tail: Double,_ tip: Double,_ width: Double,_ drift: Double,
                   _ color: Int,_ hot: Int,_ opacity: Double) {
            let start = d + tail*span
            let end = d + tip*span
            let gas = Gradient(stops:[
                .init(color:cc(color,0),location:0),
                .init(color:cc(color,opacity*0.42),location:0.27),
                .init(color:cc(hot,opacity),location:0.64),
                .init(color:cc(color,opacity*0.84),location:0.84),
                .init(color:cc(color,0),location:1)])
            let tint = GraphicsContext.Shading.linearGradient(gas,startPoint:flameSlice(start).at(0),
                                                              endPoint:flameSlice(end).at(0))
            var sections = [(FlameSlice,Double,Double)]()
            sections.reserveCapacity(25)
            for i in 0...24 {
                let u = Double(i)/24
                let v = 1-u
                let axis = drift*v + (0.22+0.11*flicker)*sin(9*u-time*10)*v
                let r = width*4*u*v*(0.39+1.13*u)
                sections.append((flameSlice(start+(end-start)*u),axis,r))
            }
            for scale in [1.0,0.84,0.66,0.47,0.28] {
                var path = Path()
                path.move(to:sections[0].0.at(sections[0].1))
                for (slice,axis,r) in sections {
                    path.addLine(to:slice.at(axis+r*scale))
                }
                for (slice,axis,r) in sections.reversed() {
                    path.addLine(to:slice.at(axis-r*scale))
                }
                path.closeSubpath()
                g.fill(path,with:tint)
            }
        }
        plume(-0.73,0.51,0.92,0.04,0x0067ff,0x008dff,0.34)
        plume(-0.82,0.18,0.42,0.94+0.10*flicker,0x098aff,0x00aeff,0.22)
        plume(-0.55,0.25,0.38,-0.78,0x006fff,0x18cdff,0.20)
        plume(-0.52,0.38,0.62,-0.06,0x00c6ff,0x51efff,0.36)
        plume(-0.39,0.23,0.4,-0.12,0xd6fdff,0xffffff,0.95)
    }
}
