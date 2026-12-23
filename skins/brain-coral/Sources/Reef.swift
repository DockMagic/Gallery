import SwiftUI

// All geometry is built lengthwise, then transposed for a vertical Dock.
struct Channel {
    var points: [CGPoint]
    private(set) var distance: CGFloat = 0

    init(_ p: CGPoint) { points = [p] }
    mutating func append(_ p: CGPoint) {
        if let q = points.last {
            let step = hypot(p.x-q.x,p.y-q.y)
            if step < 0.01 { return }
            distance += step
        }
        points.append(p)
    }
    mutating func bend(_ a: CGPoint, _ b: CGPoint, _ end: CGPoint) {
        guard let start = points.last else { return }
        let steps = max(10,Int(hypot(end.x-start.x,end.y-start.y)/1.85))
        for k in 1...steps {
            let t = CGFloat(k)/CGFloat(steps), s = 1-t
            let w = s*s*s, u = 3*s*s*t, v = 3*s*t*t, z = t*t*t
            append(CGPoint(x:start.x*w+a.x*u+b.x*v+end.x*z,
                           y:start.y*w+a.y*u+b.y*v+end.y*z))
        }
    }
    mutating func join(_ other: Channel, reverse: Bool = false) {
        if reverse { for p in other.points.reversed() { append(p) } }
        else { for p in other.points { append(p) } }
    }
    var path: Path { Path { $0.addLines(points) } }
}

struct Tributary {
    let path: Path
    let reach: CGFloat
    let delay: CGFloat
    let seconds: CGFloat
    let pink: Bool
    let neighbour: Int?
    let fadeFrom: CGPoint
    let fadeTo: CGPoint
    func fraction(at time: CGFloat) -> CGFloat {
        min(1,max(0,(time-delay)/seconds))
    }
    func strength(at progress: CGFloat) -> Double {
        neighbour == nil ? 0.92 : Double(0.95-0.83*progress)
    }
}

struct Tide {
    var arms: [Channel] = []
    var branches: [Tributary] = []
    var duration: CGFloat {
        max(1.8,branches.map { $0.delay + $0.seconds }.max() ?? 0)
    }
    static func front(_ time: CGFloat) -> CGFloat { min(1,max(0,time/1.8)) }
    static func surge(_ press: CGFloat, on arm: Channel) -> CGFloat {
        min(1,24*press/max(1,arm.distance))
    }
    mutating func spill(_ route: Channel, delay: CGFloat, pink: Bool, neighbour: Int? = nil) {
        guard let origin = route.points.first, route.distance > 3 else { return }
        let fraction: CGFloat = neighbour == nil ? 1 : 0.78
        let path = route.path.trimmedPath(from:0,to:fraction)
        let destination = path.currentPoint ?? origin
        branches.append(Tributary(path:path,reach:route.distance*fraction,delay:delay,
                                  seconds:neighbour == nil ? 0.56 : 2, pink:pink,neighbour:neighbour,
                                  fadeFrom:origin,fadeTo:CGPoint(x:destination.x,y:origin.y)))
    }
}

struct Fold {
    var route: Channel
    var pockets: [(branch:Channel, junction:CGFloat)] = []
}

struct Bed {
    var shape: Path
    var rect: CGRect
}

struct Reef {
    var outline = Path()
    var beds: [Bed] = []
    var grooves = Path()
    var tides: [Tide] = []
    var controls: [Channel] = []
    let length, depth, scale: CGFloat
    let side: Bool
    var hollows = Path()
    var forks = Path()

    init(size: CGSize, vertical: Bool, tiles: [CGRect], buttons: [CGRect], divider: CGRect?) {
        side = vertical
        length = vertical ? size.height : size.width
        depth = vertical ? size.width : size.height
        scale = max(0.48,depth/77)
        func local(_ r: CGRect) -> CGRect {
            vertical ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
        }
        let faces = tiles.map(local)
        let keys = buttons.map(local)
        guard depth > 1, length > 1 else { return }
        outline = shell()
        let unit = scale
        var ends: [CGFloat] = []
        for (i,r) in faces.enumerated() {
            let square = r.width <= depth*0.92
            let inset = side ? (square ? 6.8 : 8.5)*unit : (square ? -0.6 : 9.4)*unit
            let lip: CGFloat = square ? (side ? 1.2 : 0.7) : (side ? 0.2 : 0.6)
            let bed = r.insetBy(dx:-lip*unit,
                                dy:min(r.height*0.18,inset))
            addBed(bed, radius: min(min(bed.width,bed.height)*0.49,(square ? (side ? 19 : 34) : (side ? 16 : 13))*unit))
            if i == 0 { ends.append(max(4.8*unit,r.minX - (side ? 2.6 : 5)*unit)) }
            if i+1 < faces.count { ends.append((r.maxX + faces[i+1].minX)/2) }
            else { ends.append(min(length-4.8*unit,r.maxX + (side ? 3 : 5)*unit)) }
        }
        let center = depth/2
        let lane = (side ? 5.85 : 8.2)*unit
        var dividers: [[Channel]] = []
        var junctions = Array(repeating:[(Channel,CGFloat)?](repeating:nil,count:2),count:ends.count)
        for (index,x) in ends.enumerated() {
            var pair: [Channel] = []
            for h in 0...1 {
                let sign: CGFloat = h == 0 ? 1 : -1
                let w = (side ? 0.85 : 2.48)*unit
                let d: CGFloat = (index+h)%2 == 0 ? 1 : -1
                func p(_ a: CGFloat,_ t: CGFloat) -> CGPoint {
                    CGPoint(x:x+a*w*d,y:center+(lane-center)*t*sign)
                }
                var channel = Channel(p(0,0))
                let amplitude = 0.77+0.21*cos(CGFloat(index*7+h))
                channel.bend(p(-1.4,0.19),p(1.4,0.24),p(amplitude,0.45))
                channel.bend(p(0.42,0.66),p(-1.14,0.58),p(-0.8,0.77))
                let start = channel.distance
                let base = p(-0.8,0.77)
                let to = (index+h)%2 == 0 ? 1.0 : -1.0
                let u = to*unit
                let v = sign*unit
                var groove = Channel(base)
                if side {
                    groove.bend(CGPoint(x:x+u*0.3,y:base.y-v*3.9),
                                CGPoint(x:x+u*3.6,y:base.y-v*6.1),
                                CGPoint(x:x+u*6.55,y:base.y-v*4.35))
                } else {
                    groove.bend(CGPoint(x:x+u*0.7,y:base.y-v*3.8),
                                CGPoint(x:x+u*5.5,y:base.y-v*3),
                                CGPoint(x:x+u*6.1,y:base.y+v*0.2))
                }
                if (index > 0 && index < ends.count-1) || (index == 0 && to > 0) {
                    forks.addPath(groove.path)
                    junctions[index][h] = (groove,start)
                }
                channel.bend(p(-0.4,0.93),p(0.35,0.84),p(0,1))
                pair.append(channel)
                grooves.addPath(channel.path)
            }
            dividers.append(pair)
        }
        var rails: [[Fold]] = []
        for (i,face) in faces.enumerated() {
            var pair: [Fold] = []
            for h in 0...1 {
                let rail = folded(from:ends[i],to:ends[i+1],lane:lane,lower:h == 1,
                                  seed:CGFloat(16*i+7*h+13),compact:face.width <= depth*0.92)
                grooves.addPath(rail.route.path)
                for pocket in rail.pockets { forks.addPath(pocket.branch.path) }
                pair.append(rail)
            }
            rails.append(pair)
        }
        // A single centreline drives the carved channel, both directions
        // of flow, and the launch time of each pocket along its bank.
        let caps = endCaps(keys,divider:divider.map(local),ends:ends,lane:lane)
        for i in faces.indices {
            var tide = Tide()
            for h in 0...1 {
                let rail = rails[i][h]
                var arm = dividers[i][h]
                let start = arm.distance
                arm.join(rail.route)
                let end = arm.distance
                arm.join(dividers[i+1][h],reverse:true)
                tide.arms.append(arm)
                let rate = 1.8/max(1,arm.distance)
                let pink = h == 0
                if let (spur,distance) = junctions[i][h] {
                    tide.spill(spur,delay:distance*rate,pink:pink)
                }
                if let (spur,distance) = junctions[i+1][h] {
                    tide.spill(spur,delay:(arm.distance-distance)*rate,pink:pink)
                }
                for pocket in rail.pockets {
                    tide.spill(pocket.branch,delay:(start+pocket.junction)*rate,pink:pink)
                }
                if i > 0 {
                    var back = Channel(CGPoint(x:ends[i],y:h == 0 ? lane : depth-lane))
                    back.join(rails[i-1][h].route,reverse:true)
                    tide.spill(back,delay:start*rate,pink:pink,neighbour:i-1)
                } else if let run = caps.start[h] {
                    tide.spill(run,delay:start*rate,pink:pink)
                }
                if i+1 < faces.count {
                    tide.spill(rails[i+1][h].route,delay:end*rate,pink:pink,neighbour:i+1)
                } else if let run = caps.end[h] {
                    tide.spill(run,delay:end*rate,pink:pink)
                }
            }
            tides.append(tide)
        }
    }

    // The bends are drawn in units of the free space *outside* the bed.
    // A hairpin turns through its shoulder before returning into the next
    // opening. Longer openings also have a blind channel along the other bank.
    func folded(from a: CGFloat, to b: CGFloat, lane: CGFloat, lower: Bool,
                seed: CGFloat, compact: Bool = false) -> Fold {
        let span = b-a
        func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
            CGPoint(x:x,y:lower ? depth-y : y)
        }
        var cut = Fold(route:Channel(point(a,lane)))
        func noise(_ i:Int) -> CGFloat {
            sin(seed*2.79 + CGFloat(i)*10.91 + 1.27*sin(CGFloat(i)*3.73))
        }
        if compact && !side {
            func q(_ t:CGFloat,_ d:CGFloat) -> CGPoint { point(a+span*t,d*scale) }
            cut.route.bend(q(0.07,9),q(0.014,16),q(0.095,15.3))
            cut.route.bend(q(0.17,14.5),q(0.055,4.8),q(0.21,4.2))
            cut.route.bend(q(0.31,3.4),q(0.33,5.3),q(0.43,3.7))
            cut.route.bend(q(0.58,2.3),q(0.64,5.5),q(0.76,4.7))
            cut.route.bend(q(0.88,3.7),q(0.81,14.9),q(0.895,14))
            cut.route.bend(q(0.97,13.2),q(0.91,7.4),point(b,lane))
            return cut
        }
        let count = max(1,Int((span/((side ? 27 : 34)*scale)).rounded()))
        let base = side && compact ? 5.36*scale : lane
        let wave = (side ? (compact ? 1.74 : 2.25) : 3.96)*scale
        var x = a
        var sign: CGFloat = noise(13) > 0 ? 1 : -1
        var split = false
        for i in 0..<count {
            let z = i*13
            let stop = i+1 == count ? b : a+span*(CGFloat(i+1)+0.29*noise(z+8))/CGFloat(count)
            let w = stop-x
            let bias = noise(z+4)*0.068
            let rise = 0.92+noise(z+7)*0.125
            let fall = 0.9+noise(z+2)*0.15
            let lean = 0.08*noise(z+5)
            func q(_ u:CGFloat,_ v:CGFloat) -> CGPoint {
                let dx = u + 4*u*(1-u)*(bias+lean*v)
                let offset = wave*sign*v*(v < 0 ? rise : fall)
                let neck = side ? max(0,1-min(x+w*dx-a,b-x-w*dx)/(10*scale)) : 0
                return point(x+w*dx,base+offset+neck*max(0,offset)*0.92)
            }
            let to = point(stop,i+1 == count ? lane : base+wave*0.42*noise(z+10))
            let broad = w > (side ? 29 : 32)*scale
            split = broad && (!split || noise(z+1) > 0.87)
            if split {
                // Split around a long finger. One branch hooks back,
                // leaving its rounded end just short of the junction.
                cut.route.bend(q(0.06,-0.89),q(0.15,-1.27),q(0.29,-0.94))
                cut.route.bend(q(0.5,-0.41),q(0.57,-0.75),q(0.66,-0.91))
                let junction = cut.route.distance
                var pocket = Channel(q(0.66,-0.91))
                pocket.bend(q(0.88,-1.26),q(0.84,0.94),q(0.65,0.99))
                pocket.bend(q(0.45,1.06),q(0.39,0.32),q(0.22,0.92))
                cut.pockets.append((pocket,junction))
                cut.route.bend(q(0.88,-1.36),q(0.91,-0.46),to)
            } else if !side && w > 23*scale && noise(z+11) > -0.4 {
                cut.route.bend(q(0.16,-0.96),q(0.29,-1.12),q(0.48,-1))
                cut.route.bend(q(0.69,-0.87),q(0.64,0.18),q(0.43,0.03))
                cut.route.bend(q(0.26,-0.08),q(0.28,1.12),q(0.47,1))
                cut.route.bend(q(0.66,0.92),q(0.82,0.57),to)
            } else {
                cut.route.bend(q(0.08,-0.64),q(0.26,-1.25),q(0.43,-0.9))
                cut.route.bend(q(0.79,-0.18),q(0.18,0.55),q(0.53,0.97))
                cut.route.bend(q(0.75,1.23),q(0.85,0.53),to)
            }
            if !split { sign = -sign }
            x = stop
        }
        return cut
    }

    mutating func addBed(_ rect: CGRect, radius: CGFloat) {
        let shape = Path(roundedRect:rect,cornerRadius:radius,style:.continuous)
        beds.append(Bed(shape:shape,rect:rect))
        hollows.addPath(shape)
    }

    func shell() -> Path {
        let r = min(17*scale,length/3)
        let n = max(1,Int((length-2*r)/(24*scale)))
        var loop = Channel(CGPoint(x:r,y:scale))
        for k in 0...1 {
            func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                k == 0 ? CGPoint(x:x,y:y) : CGPoint(x:length-x,y:depth-y)
            }
            var x = r, y = scale
            for i in 1...n {
                let phase = CGFloat(i+k*27)
                let dx = i == n ? 0 : 0.19*sin(4.9*phase)
                let xx = r+(length-2*r)*(CGFloat(i)+dx)/CGFloat(n)
                let yy = i == n ? scale : scale*(1.57+0.67*sin(phase*2.4))
                let crest = scale*(0.35+0.31*cos(phase*3.5))
                loop.bend(p(x+(xx-x)*0.28,y),p(x+(xx-x)*0.15,crest),p(x+(xx-x)*0.53,crest))
                loop.bend(p(x+(xx-x)*0.82,crest),p(x+(xx-x)*0.84,yy),p(xx,yy))
                x = xx
                y = yy
            }
            loop.bend(p(length-0.18*r,y),p(length-0.14*r,r*0.36),p(length-scale,r))
            loop.bend(p(length+scale,r*1.7),p(length-0.31*r,depth*0.42),p(length-0.12*r,depth*0.55))
            loop.bend(p(length+scale,depth*0.69),p(length-scale,depth*0.76),p(length-0.1*r,depth-r))
            loop.bend(p(length-0.11*r,depth-0.19*r),p(length-r*0.45,depth-scale),p(length-r,depth-scale))
        }
        var result = loop.path
        result.closeSubpath()
        return result
    }

    mutating func endCaps(_ keys: [CGRect], divider: CGRect?, ends: [CGFloat], lane: CGFloat) -> (start:[Channel?],end:[Channel?]) {
        var leading = [Channel?](repeating:nil,count:2)
        var trailing = leading
        // On an empty Dock keep a continuous reef between the controls.
        let start = ends.first ?? length*0.5
        let last = ends.last ?? start
        let unit = scale
        if ends.isEmpty, length > 36*unit {
            let span = depth/3
            for i in 1...2 {
                let run = folded(from:7*unit,to:length-7*unit,lane:CGFloat(i)*span,lower:false,seed:CGFloat(i)*7.3)
                grooves.addPath(run.route.path)
            }
        }
        for (i,rect) in keys.enumerated() {
            let radius = min(rect.width,rect.height)*0.49
            addBed(rect,radius:radius)
            let box = rect.insetBy(dx:-2.3*unit,dy:-2.3*unit)
            var loop = Channel(CGPoint(x:box.minX,y:box.midY))
            for k in 1...80 {
                let t = CGFloat(k)*2*CGFloat.pi/80
                let wave = unit*0.87*sin(4*t+CGFloat(i))
                loop.append(CGPoint(x:box.midX-(box.width/2+wave)*cos(t),y:box.midY-(box.height/2+wave)*sin(t)))
            }
            controls.append(loop)
            grooves.addPath(loop.path)
        }
        for h in 0...1 {
            let far = h == 1
            if start > 15*unit {
                func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                    CGPoint(x:x*unit,y:far ? depth-y*unit : y*unit)
                }
                var curl = Channel(p(7,8))
                curl.bend(p(1,22),p(16,26),p(15,17))
                forks.addPath(curl.path)
                let run = folded(from:6*unit,to:start,lane:lane,lower:far,seed:9+CGFloat(h))
                var back = Channel(CGPoint(x:start,y:far ? depth-lane : lane))
                back.join(run.route,reverse:true)
                leading[h] = back
                grooves.addPath(run.route.path)
            }
            if length-last > 15*unit {
                func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                    CGPoint(x:length-x*unit,y:far ? depth-y*unit : y*unit)
                }
                var curl = Channel(p(9,8))
                curl.bend(p(3,20),p(6,29),p(11,25))
                curl.bend(p(16,21),p(10,17),p(16,14))
                forks.addPath(curl.path)
                let run = folded(from:last,to:length-8*unit,lane:lane,lower:far,seed:1+CGFloat(h))
                trailing[h] = run.route
                grooves.addPath(run.route.path)
                for pocket in run.pockets { forks.addPath(pocket.branch.path) }
            }
        }
        if length-last > 33*unit {
            // Fold back across the unused space between the two sockets.
            func local(_ u:CGFloat,_ v:CGFloat) -> CGPoint {
                CGPoint(x:length-unit*u,y:depth/2+unit*v)
            }
            var lip = Channel(local(9,side ? -12 : -15))
            lip.bend(local(5,-9),local(6,-1),local(12,-3))
            lip.bend(local(16,-4),local(18,-10),local(24,-7))
            lip.bend(local(30,-4),local(18,3),local(14,4))
            lip.bend(local(8,5),local(7,8),local(8,14))
            forks.addPath(lip.path)
        }
        if !side, let bar = divider {
            for h in 0...1 {
                let d: CGFloat = h == 0 ? 1 : -1
                func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                    CGPoint(x:bar.midX+unit*x,y:depth/2+d*y*unit)
                }
                var furrow = Channel(p(0,29))
                furrow.bend(p(14,32),p(3,17),p(10,16))
                furrow.bend(p(19,15),p(11,8),p(8,7))
                furrow.bend(p(4,6),p(6,-2),p(13,0))
                furrow.bend(p(16,1),p(23,4),p(24,10))
                forks.addPath(furrow.path)
            }
        }
        if let bar = divider {
            addBed(bar.insetBy(dx:-2*unit,dy:-unit),radius:2*unit)
        }
        return (leading,trailing)
    }
}
