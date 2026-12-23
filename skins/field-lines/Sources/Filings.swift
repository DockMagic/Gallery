import SwiftUI

struct Scatter {
    var state: UInt64
    mutating func pick(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return a + (b-a) * CGFloat(state >> 32) / 4294967296
    }
}

// The longitudinal coordinate runs from red to blue on every Dock edge.
// Both halves use the same distance table so a grain keeps its length
// even on the steep return into a pole.
struct FluxArc {
    enum Rail: CaseIterable { case outer, inner, fan, spur }
    let length, band: CGFloat
    let rail: Rail
    let compact, side: Bool
    let points: [CGPoint]
    let half: CGFloat
    var local: Bool { rail == .fan || rail == .spur }

    static func shoulder(_ length: CGFloat) -> CGFloat {
        min(7,length*0.136)
    }

    func limit(_ x: CGFloat) -> CGFloat {
        guard compact else { return band }
        let k = min(1,abs(2*x/length-1))
        return band + Self.shoulder(length)*k*k
    }

    init(length: CGFloat, band: CGFloat, compact: Bool, side: Bool, rail: Rail) {
        self.length = length
        self.band = band
        self.compact = compact
        self.side = side
        self.rail = rail
        let local = rail == .fan || rail == .spur
        let inset: CGFloat
        switch rail {
        case .outer: inset = 2
        case .inner: inset = min(7,length * 0.105)
        case .fan: inset = side ? -1.0 : -1.8
        case .spur: inset = 0.4
        }
        let turn = min(length * 0.5, rail == .fan ? 51 : 32)
        let span = (local ? min(length * (rail == .fan ? 0.29 : 0.18),turn) : length/2) - inset
        let peak = min(band-0.7, rail == .inner ? max(3.1,band-4.5) : 3.55)
        var vertices: [CGPoint] = []
        var distances: [CGFloat] = []
        var total: CGFloat = 0
        for i in 0...80 {
            let t = CGFloat(i)/80
            let k = 1-t
            let x: CGFloat
            let y: CGFloat
            if local {
                // Shorter branches peel away from the outside of each pole.
                x = inset + span*t*(0.38+0.62*t)
                let top: CGFloat = rail == .fan ? 3.4 : (side ? 6.0 : 6.6)
                y = top + (band - top - 0.65) * k*k
            } else {
                x = inset + span*t
                let envelope = 0.72*k*k + 0.28*(1-sqrt(max(0,1-k*k)))
                y = peak + (band-0.78-peak)*envelope
            }
            let point: CGPoint
            if compact {
                let reach = Self.shoulder(length)
                let center = rail == .inner ? band-0.97 : 3.02
                let end = band - 0.98 + reach * (local ? 0.8 : rail == .inner ? 0.39 : 0.62)
                let crown = local ? 3.04 : center
                point = CGPoint(x:x,y:crown+(end-crown)*k*k)
            } else {
                point = CGPoint(x:x,y:y)
            }
            if let last = vertices.last { total += hypot(point.x-last.x,point.y-last.y) }
            vertices.append(point)
            distances.append(total)
        }
        half = total
        // Uniform arc-length samples make lookup constant time while moving.
        let steps = max(2,Int(ceil(total*2)))
        var table: [CGPoint] = []
        var j = 1
        for i in 0...steps {
            let d = total * CGFloat(i)/CGFloat(steps)
            while j < vertices.count-1 && distances[j] < d { j += 1 }
            let mix = (d-distances[j-1])/max(0.00001,distances[j]-distances[j-1])
            let a = vertices[j-1], b = vertices[j]
            table.append(CGPoint(x:a.x+(b.x-a.x)*mix,y:a.y+(b.y-a.y)*mix))
        }
        points = table
    }

    func point(_ distance: CGFloat, press: CGFloat = 0) -> CGPoint {
        let d = min(half,max(0,min(distance,2*half-distance)))
        let pull = min(4.9,half*0.163) * press * sin(.pi*d/half)
        let index = max(0,min(1,(d-pull)/half)) * CGFloat(points.count-1)
        let i = min(points.count-2,Int(index))
        let a = points[i], b = points[i+1]
        let t = index - CGFloat(i)
        let x = a.x + t*(b.x-a.x)
        let y = a.y+t*(b.y-a.y)
        let squeeze: CGFloat = local ? 0.09 : 0.24
        return CGPoint(x:distance > half ? length-x : x,y:y+press*squeeze*max(0,band-1-y))
    }
}

struct Sliver {
    let rest: CGPoint
    let angle, distance, size, width, pitch, offset: CGFloat
    let shade: Int
    var speck: Bool { pitch == 0 }

    func thickness(_ arc: FluxArc, _ field: CGFloat) -> CGFloat {
        let packed: CGFloat = arc.compact ? 0 : (arc.local ? 0.12 : (arc.rail == .outer ? 0.68 : 0.36))
        return width + (speck ? 0 : packed*field)
    }

    func pose(_ arc: FluxArc, _ field: CGFloat, _ press: CGFloat) -> (CGPoint, CGFloat, CGFloat) {
        // Adjacent grains share their endpoints even under compression.
        let a = arc.point(distance-pitch/2,press:press)
        let b = arc.point(distance+pitch/2,press:press)
        let delta = CGPoint(x:b.x-a.x,y:b.y-a.y)
        let target = atan2(delta.y,delta.x)
        let turn = target-angle
        var theta = angle + turn * field
        let extent = speck ? size : size + (hypot(delta.x,delta.y)+0.23-size)*field
        if arc.compact && arc.band < 6.5 && !speck {
            let center = rest.x + ((a.x+b.x)/2-rest.x)*field
            let tilt = max(0.04,(arc.limit(center)-2.45-width)/5.8)
            theta = max(-tilt,min(tilt,theta))
        }
        let travel = field + field*field*(1-field)
        let x = rest.x + ((a.x+b.x)/2-rest.x)*travel
        let y = rest.y + ((a.y+b.y)/2+offset-rest.y)*travel
        let width = thickness(arc,field)
        let h = speck ? width/2 : (abs(sin(theta))*extent + abs(cos(theta))*width)/2
        let w = speck ? extent/2 : (abs(cos(theta))*extent + abs(sin(theta))*width)/2
        let margin: CGFloat = arc.side ? 2.25 : 4.0
        let cx = max(w-margin,min(arc.length+margin-w,x))
        let towardCenter = cx < arc.length/2 ? min(arc.length/2,cx+w) : max(arc.length/2,cx-w)
        let cy = max(2.25+h,min(arc.limit(towardCenter)-h-0.24,y))
        return (CGPoint(x:cx,y:cy),theta,extent)
    }
}

// Batch the grains by shade. Their squared, broken ends catch a fine
// shadow, with no per-particle gradients or separate animation clocks.
struct Iron {
    private var paths = [Path(),Path(),Path(),Path()]

    mutating func add(_ p: CGPoint,_ angle: CGFloat,_ size: CGFloat,_ width: CGFloat,_ shade: Int) {
        if size < 1.6 {
            paths[shade].addEllipse(in:CGRect(x:p.x-size/2,y:p.y-width/2,width:size,height:width))
            return
        }
        let c = cos(angle), s = sin(angle)
        let dx = size*c/2, dy = size*s/2
        let u = -width*s/2, v = width*c/2
        paths[shade].move(to:CGPoint(x:p.x-dx-u,y:p.y-dy-v))
        paths[shade].addLine(to:CGPoint(x:p.x+dx-u*0.81,y:p.y+dy-v*0.81))
        paths[shade].addLine(to:CGPoint(x:p.x+dx+u,y:p.y+dy+v))
        paths[shade].addLine(to:CGPoint(x:p.x-dx+u*0.78,y:p.y-dy+v*0.78))
        paths[shade].closeSubpath()
    }

    func draw(_ g: inout GraphicsContext) {
        for path in paths {
            g.fill(path.offsetBy(dx:0.16,dy:0.34),with:.color(.black.opacity(0.15)))
        }
        for i in paths.indices.reversed() {
            g.fill(paths[i],with:.color(Color(white:[0.06,0.16,0.29,0.44][i])))
        }
    }
}

struct Chain {
    let arc: FluxArc
    let filings: [Sliver]

    init(length: CGFloat, band: CGFloat, compact: Bool, side: Bool, rail: FluxArc.Rail, random: inout Scatter) {
        let line = FluxArc(length:length,band:band,compact:compact,side:side,rail:rail)
        arc = line
        var parts: [Sliver] = []
        // The two branches terminate separately at the table midpoint.
        // Keep their last endpoints on their own side of that boundary.
        let run = line.local ? line.half-0.001 : 2*line.half
        for pass in 0..<(line.local ? 2 : 1) {
            var cursor: CGFloat = 0
            while cursor < run-0.1 {
                let left = run-cursor
                let pitch = left < 5.4 ? left : min(left-2.7,random.pick(3.1,4.75))
                let center = cursor+pitch/2
                let d = pass == 0 ? center : 2*line.half-center
                cursor += pitch
                let target = line.point(d)
                let a = line.point(d-pitch/2), b = line.point(d+pitch/2)
                let tangent = atan2(b.y-a.y,b.x-a.x)
                let dust = random.pick(0,1) > 0.4 ? 2 : 1
                for i in 0...dust {
                    let grain = i == 0
                    let size = grain ? random.pick(3,5) : random.pick(0.6,1.28)
                    let width = grain ? random.pick(0.84,1.24) : size*random.pick(0.68,1)
                    var x = target.x + random.pick(6,18)*(random.pick(0,1)>0.5 ? 1 : -1)
                    if x < 0 || x > length { x = 2*target.x-x }
                    if line.local && !grain && min(target.x,length-target.x)<15 {
                        let near = random.pick(0,1)
                        x = (pass == 0 ? 0 : length) + (pass == 0 ? 1 : -1)*near*near*min(16,length*0.32)
                    }
                    let r = random.pick(0,1)
                    let y = 3 + (line.limit(x)-3.8)*pow(r,1.6)
                    let angle = (grain ? tangent : 0)+random.pick(-1.55,1.55)
                    let spread: CGFloat = line.local ? 0.48 : 0.78
                    let jitter = grain ? 0 : random.pick(-spread,spread)
                    let shade = Int(random.pick(0,grain ? 2.8 : 3.99))
                    parts.append(Sliver(rest:CGPoint(x:x,y:y),angle:angle,
                        distance:grain ? d : d+random.pick(-0.45,0.45)*pitch,
                        size:size,width:width,pitch:grain ? pitch : 0,offset:jitter,shade:shade))
                }
            }
        }
        filings = parts
    }

    func collect(_ iron: inout Iron,_ field: CGFloat,_ pressure: CGFloat) {
        for part in filings {
            let (p,theta,size) = part.pose(arc,field,pressure)
            let thickness = part.thickness(arc,field)
            iron.add(p,theta,size,thickness,part.shade)
        }
    }
}
