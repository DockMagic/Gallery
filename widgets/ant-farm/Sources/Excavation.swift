import SwiftUI

typealias Pt = CGPoint
func p(_ x: Double, _ y: Double) -> Pt { Pt(x: x, y: y) }

struct Trail {
    var points: [Pt] = []
    var distances: [Double] = []
    var length: Double { distances.last ?? 0 }
    init(_ nodes: [Pt]) {
        points = [nodes[0]]
        distances = [0]
        for i in 1..<nodes.count {
            let a = nodes[max(0,i-2)], b = nodes[i-1], c = nodes[i], d = nodes[min(i+1,nodes.count-1)]
            for j in 1...12 {
                let t = Double(j)/12
                let h = t*t*(3-2*t)
                let u = 0.5*t*(1-t)*(1-t)
                let v = 0.5*t*t*(t-1)
                let x = b.x*(1-h) + c.x*h + (c.x-a.x)*u + (d.x-b.x)*v
                let y = b.y*(1-h) + c.y*h + (c.y-a.y)*u + (d.y-b.y)*v
                let last = points.last!
                distances.append(length + hypot(x-last.x, y-last.y))
                points.append(p(x,y))
            }
        }
    }

    func at(_ distance: Double) -> Pt {
        let s = min(length, max(0,distance))
        var lo = 0, hi = points.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi)/2
            if distances[mid] > s { hi = mid } else { lo = mid }
        }
        let t = (s-distances[lo])/max(0.00001,distances[hi]-distances[lo])
        return p(points[lo].x*(1-t)+points[hi].x*t, points[lo].y*(1-t)+points[hi].y*t)
    }

    func path(_ fraction: Double) -> Path {
        var line = Path()
        line.move(to: points[0])
        let end = length * fraction
        for i in 1..<points.count where distances[i] < end { line.addLine(to: points[i]) }
        line.addLine(to: at(end))
        return line
    }
}

struct Room {
    let center: Pt
    let rx, ry, seed: Double
    func shape(_ offset: Double) -> Path {
        var path = Path()
        for i in 0...60 {
            let a = Double(i)*Double.pi/30
            let f = 1 + 0.04*sin(3*a+seed) + 0.035*sin(5*a-seed) + 0.013*cos(9*a+seed)
            let pt = p(center.x + (rx+offset)*cos(a)*f, center.y + (ry+offset)*sin(a)*f)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }
}

struct Nest {
    var tunnels: [(Trail,Double)] = []
    var rooms: [Room] = []
    var active: (Trail,Double)?
    let level: Int
    let total: Int
    let stores: Int
    let progress: Double
    let last: Int
    static let queen = p(254,226)
    static let gate = p(215,64)
    static let trunk = Trail([gate,p(222,90),p(204,124),p(225,157),p(220,186),p(236,208),queen])
    static let west = Trail([p(204,124),p(161,120),p(132,139),p(86,146)])
    static let east = Trail([p(222,90),p(267,111),p(310,101),p(343,112),p(394,117)])
    static let additions = [
        Trail([p(86,146),p(59,183),p(75,217),p(65,251)]),
        Trail([p(394,117),p(444,148),p(431,187),p(398,199),p(410,236)]),
        Trail([p(236,208),p(276,192),p(297,162),p(330,159)]),
        Trail([p(75,217),p(114,233),p(142,207),p(165,202)])
    ]

    init(_ farm: Colony, _ now: Double, _ floor: Int) {
        level = floor
        total = farm.count(now)
        stores = farm.settled(at: now).stored
        progress = farm.progress(now)
        last = farm.depth(now)
        if floor == 0 {
            tunnels = [(Self.trunk,1),(Self.west,1),(Self.east,1)]
            rooms = [Room(center: Self.queen,rx:56,ry:32,seed:4),
                     Room(center:p(86,146),rx:36,ry:22,seed:1),
                     Room(center:p(394,117),rx:35,ry:21,seed:2)]
            for (i, trail) in Self.additions.enumerated() {
                branch(trail, number: 4+i)
            }
        } else {
            let start = 7 + (floor-1)*6
            let offset = Double(floor)
            let mid = 250+sin(offset*3.7)*30
            let junction = p(mid,48)
            let heart = p(mid-14,149)
            let base = p(mid+16,245)
            let spine = Trail([p(250,-6),junction,p(mid+11,88),heart,p(mid-27,192),base])
            let dug = min(1,0.30+(Double(total-start)+progress)*0.18)
            tunnels = [(spine,dug)]
            for i in 0..<6 {
                let y = Double(i/2)*96 + 54
                let origin = [junction,heart,base][i/2]
                let side = (i+floor)%2 == 0 ? 1.0 : -1.0
                let jitter = sin(offset*8+Double(i)*2.1)
                let x = 250+side*(148+36*jitter)
                let trail = Trail([origin,p(mid+side*55,y+12*jitter),p(x-side*45,y-23*jitter),p(x,y+10*jitter)])
                branch(trail, number: start+i+1)
            }
        }
        if floor < last {
            let origin = floor == 0 ? p(238,244) : tunnels[0].0.at(tunnels[0].0.length)
            tunnels.append((Trail([origin,p(262,274),p(250,306)]),1))
        }
    }

    mutating func branch(_ trail: Trail, number: Int) {
        let amount = total >= number ? 1.0 : (total == number-1 ? progress : 0)
        if amount <= 0 { return }
        let reached = min(1,amount/0.8)
        tunnels.append((trail,reached))
        if amount < 1 { active = (trail,reached) }
        if amount > 0.8 {
            let size = (amount-0.8)*5
            rooms.append(Room(center:trail.at(trail.length),rx:10+size*23,ry:10+size*10,seed:Double(number)))
        }
    }
}
