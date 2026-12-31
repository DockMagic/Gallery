import SwiftUI

// Arc length keeps the highlights moving smoothly past both the long banks and tight bends.
struct Bank {
    var points: [CGPoint] = []
    var lengths: [Double] = []
    var length = 0.0

    init(_ path: Path) {
        var p = CGPoint.zero
        func add(_ q: CGPoint) {
            let step = hypot(q.x-p.x,q.y-p.y)
            if !points.isEmpty && step < 0.001 { return }
            if !points.isEmpty { length += step }
            points.append(q)
            lengths.append(length)
            p = q
        }
        func lerp(_ a: CGPoint,_ b: CGPoint,_ t: CGFloat) -> CGPoint {
            CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)
        }
        path.forEach { element in
            let a = p
            switch element {
            case let .move(to:q),let .line(to:q): add(q)
            case let .quadCurve(to:b, control:c):
                for i in 1...16 {
                    let t = CGFloat(i)/16
                    add(lerp(lerp(a,c,t),lerp(c,b,t),t))
                }
            case let .curve(to:b,control1:c,control2:d):
                for i in 1...24 {
                    let t = CGFloat(i)/24
                    let mid = lerp(c,d,t)
                    let first = lerp(lerp(a,c,t),mid,t)
                    let last = lerp(mid,lerp(d,b,t),t)
                    add(lerp(first,last,t))
                }
            case .closeSubpath: break
            }
        }
    }

    func point(_ laps: Double, _ depth: Double) -> CGPoint {
        guard points.count >= 2 else { return .zero }
        let pos = (laps-floor(laps))*length
        var lo = 0, hi = points.count-1
        while hi-lo>1 {
            let i = (lo+hi)/2
            if lengths[i] > pos { hi=i } else { lo=i }
        }
        let a=points[lo], b=points[hi]
        let dx=b.x-a.x, dy=b.y-a.y, span=lengths[hi]-lengths[lo]
        let t=(pos-lengths[lo])/span
        return CGPoint(x:a.x+dx*t-dy*depth/span,y:a.y+dy*t+dx*depth/span)
    }

    // Unroll a curled stroke along the inside of the meniscus. Both ends taper to a point.
    func current(_ phase: Double,_ span: Double,_ depth: Double,_ wave: Double) -> Path {
        var path = Path()
        for sign in [1.0,-1.0] {
            for i in 0...96 {
                let u = Double(sign>0 ? i : 96-i)/96
                let width = pow(sin(.pi*u),0.78)
                let bend = 0.44 + 0.19*cos(u*10+wave) + 0.17*u
                let y = 0.3 + depth*(bend+sign*width*0.305)
                let x = phase+span*(u-0.085*sin(2*Double.pi*u))
                let pt = point(x,y)
                if i==0 && sign>0 { path.move(to:pt) } else { path.addLine(to:pt) }
            }
        }
        path.closeSubpath()
        return path
    }
}

extension Bank {
    func eddy(_ phase: Double,_ depth: Double,_ wave: Double) -> Path {
        var curl = Path()
        for sign in [1.0,-1.0] {
            for i in 0...60 {
                let t = Double(sign>0 ? i:60-i)/60
                let angle = t*7.65+wave*0.18
                let radius = 1-t+sign*0.18*sin(.pi*t)
                let x = phase + (cos(angle)*depth*1.85*radius - 2*depth*pow(1-t,5))/length
                let y = (0.53+sin(angle)*0.43*radius)*depth
                let q = point(x,y)
                if sign>0 && i==0 { curl.move(to:q) } else { curl.addLine(to:q) }
            }
        }
        curl.closeSubpath()
        return curl
    }
}

struct Ink {
    let pool: Pool
    let bank: Bank
    init(pool: Pool) {
        self.pool=pool
        bank=Bank(pool.contour())
    }

    static func spread(_ time: Double) -> Double {
        let t = min(1,max(0,time/1.6))
        return 1-pow(1-t,1.52)
    }

    static func turns(_ time: Double) -> Double { time/18 }

    static func ripple(_ elapsed: Double, length: Double) -> Double {
        min(1,max(0,elapsed/0.4))*(length/2+13)
    }

    func paint(_ g: inout GraphicsContext, time: Double, pulse: Double?, held: Bool) {
        let r = pool.rect
        let face = pool.contour()
        let t = Self.spread(time)
        let vertical = r.height > r.width
        let along = vertical ? r.height : r.width
        let across = vertical ? r.width : r.height
        func point(_ x: Double,_ y: Double) -> CGPoint {
            CGPoint(x:r.midX+(vertical ? y:x),y:r.midY+(vertical ? x:y))
        }

        // The clear centre changes colour evenly. Two bowed fronts advance along the banks.
        var ink = g
        ink.clip(to:face)
        let wet = Color(wood:held ? 0x002c31 : 0x004046)
        let depth = max(pool.channel.width,pool.channel.height) * (pool.side ? 1.10 : 1)
        ink.fill(face,with:.color(wet.opacity(min(1,t*1.25))))
        var annulus = face
        annulus.addPath(pool.contour(depth,channelEdge:true))
        ink.clip(to:annulus,style:FillStyle(eoFill:true))
        if let space = pool.gaugeSpace { ink.clip(to:Path(ellipseIn:space),options:.inverse) }
        let pressure = ink
        var frontEdge: Double?
        if t<1 {
            var front = Path()
            let extent = (0.5*along+across*0.12)*t
            frontEdge = extent - across*0.067*min(1,t*4)
            for sign in [1.0,-1.0] {
                for j in 0...24 {
                    let u = Double(j)/24-0.5
                    let bow = cos(u*6.28-0.85)*across*0.105*min(1,t*4)
                    let q = point(sign*(extent+bow),sign*u*across*1.2)
                    if j==0 && sign>0 { front.move(to:q) } else { front.addLine(to:q) }
                }
            }
            front.closeSubpath()
            ink.clip(to:front)
        }
        ink.fill(face,with:wash(r,[0x005052,0x002a32,0x004548]))
        ink.stroke(face,with:wash(r,[0x027c77,0x001d24,0x00292d]),lineWidth:3.8)
        let phase = Self.turns(time)
        for i in 0...1 {
            let shift = phase+Double(i)*0.50-0.073
            let wave = time*0.95+Double(i)*2.1
            let arc = bank.current(shift,0.39,depth,wave)
            ink.fill(arc,with:.color(Color(wood:0x25b9ad).opacity(0.78)))
            let fold = bank.current(shift+0.064,0.31,depth*0.71,wave+2.1)
            ink.fill(fold,with:.color(Color(wood:0x005054).opacity(0.79)))
            let curl = bank.eddy(shift+0.27,depth,wave)
            ink.fill(curl,with:.color(Color(wood:0x5cddc2)))
            let glint = bank.current(shift+0.048,0.18,depth*0.51,wave+1.4)
            ink.fill(glint,with:.color(Color(wood:0x8fffe1).opacity(0.83)))
        }
        if let tip = frontEdge {
            for sign in [1.0,-1.0] {
                let depthAtTip = vertical ? pool.channel.width : pool.channel.height
                let axis = (across-depthAtTip)/2
                let q = point(sign*tip,sign*axis)
                let strength = min(1,t*6) * min(1,(1-t)*6)
                let distance = min(14,depth*2.3)
                let color = Color(wood:0x57ead2)
                let plume = Gradient(colors:[color.opacity(0.1*strength),color.opacity(0.88*strength),
                                             color.opacity(0.20*strength),color.opacity(0)])
                ink.fill(face,with:.radialGradient(plume,center:q,startRadius:0,endRadius:distance))
                var turn = Path()
                for j in 0...40 {
                    let u = Double(j)/40
                    let angle = u*7.5+time*1.6
                    let x = tip-distance*0.47*(1+(1-u)*cos(angle))
                    let y = axis+depthAtTip*0.45*(1-u)*sin(angle)
                    let p = point(sign*x,sign*y)
                    if j==0 { turn.move(to:p) } else { turn.addLine(to:p) }
                }
                ink.stroke(turn,with:.color(Color(wood:0x082e37).opacity(strength)),
                           style:StrokeStyle(lineWidth:1.45,lineCap:.round))
            }
        }
        ink.stroke(face,with:.color(Color(wood:0x73ead1)),lineWidth:1.6)
        if let pulse, pulse >= 0 && pulse < 0.4 {
            let edge = Self.ripple(pulse,length:along)
            for sign in [1.0,-1.0] {
                let glow = Color(wood:0xa5ffeb)
                pressure.fill(face,with:.linearGradient(Gradient(colors:[glow.opacity(0),glow,glow.opacity(0)]),
                      startPoint:point(sign*(edge-13),0),endPoint:point(sign*(edge+3),0)))
            }
        }
        pool.gloss(&ink,true)
    }
}
