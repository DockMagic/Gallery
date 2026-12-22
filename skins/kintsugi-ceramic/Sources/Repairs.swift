import SwiftUI

// Work along the row of tiles (u) and across it (v). Only the seam
// coordinates change axes. The light on the ceramic always comes from above.
struct KilnAxis {
    let side: Bool
    let size: CGSize
    var length: CGFloat { side ? size.height : size.width }
    var depth: CGFloat { side ? size.width : size.height }
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x: v, y: u) : CGPoint(x: u, y: v)
    }
    func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
    func near(_ r: CGRect) -> CGFloat { side ? r.minX : r.minY }
    func far(_ r: CGRect) -> CGFloat { side ? r.maxX : r.maxY }
}

struct ClayRandom {
    var seed: UInt64
    mutating func unit() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 32) / 4294967296
    }
    mutating func signed() -> CGFloat { unit() * 2 - 1 }
}

struct GoldLine {
    let points: [CGPoint]
    let width: CGFloat
    var stroke: Path {
        var p = Path()
        p.addLines(points)
        return p
    }

    // A travelling reflection fades completely beyond both ends of the repair.
    static func phase(time: Double, index: Int) -> CGFloat {
        let cycle = time / 10 + Double(index) * 0.382
        return cycle - floor(cycle)
    }
    func light(at phase: CGFloat) -> (CGPoint, CGPoint)? {
        guard let a = points.first, let b = points.last else { return nil }
        let t = phase * 2.15 - 0.32
        guard t < 1.32 else { return nil }
        func sample(_ k: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x-a.x)*k, y: a.y + (b.y-a.y)*k)
        }
        return (sample(t-0.30), sample(t+0.30))
    }
}

struct RepairPlan {
    let axis: KilnAxis
    let tiles: [CGRect]
    let cuts: [GoldLine]
    let forks: [GoldLine]
    let ends: [GoldLine]
    let rim: [GoldLine]
    let active: Int?
    let rank: Int?

    init(axis a: KilnAxis, tiles: [CGRect], controls: [CGRect], active: Int?) {
        axis = a
        self.tiles = tiles
        self.active = active.flatMap { tiles.indices.contains($0) ? $0 : nil }
        let d = a.depth
        var veins = [GoldLine]()
        var branches = [GoldLine]()
        var lips = [GoldLine]()
        var ends = [GoldLine]()
        var rng = ClayRandom(seed: 1945)
        let ordered = tiles.sorted { a.start($0) < a.start($1) }
        let focus = self.active.flatMap { ordered.firstIndex(of: tiles[$0]) }
        self.rank = focus
        let scale = min(1.3, max(0.62, d / 72))

        if let first = ordered.first, let last = ordered.last {
            let leading = controls.map(a.end).filter { $0 <= a.start(first) }.max() ?? 0
            let trailing = controls.map(a.start).filter { $0 >= a.end(last) }.min() ?? a.length
            // A large empty end must not stretch the hovered shard.
            let head = max(leading, a.start(first) - 14)
            let tail = min(trailing, a.end(last) + 14)
            let margin = min(ordered.map(a.near).min() ?? 0, d - (ordered.map(a.far).max() ?? d))
            let inset = max(0.8, min(3.4, margin * 0.51))
            for i in 0...ordered.count {
                let lo = i == 0 ? head : a.end(ordered[i-1])
                let hi = i == ordered.count ? tail : a.start(ordered[i])
                let center = (lo+hi)/2
                let gap = max(0, hi-lo)
                let weight = min(3.25*scale, gap*0.48)
                let drift = max(0, (gap-weight)*0.45)
                var path = [CGPoint]()
                let sign: CGFloat = rng.unit() > 0.5 ? 1 : -1
                let bends: [CGFloat]
                switch i % 3 {
                case 0: bends = [-1,-0.12,0.84,0.52,0.99,-0.71,-0.32,-0.9,0.18,0.95]
                case 1: bends = [0.85,-0.84,-0.25,-0.97,-0.52,0.68,1,0.63,0.84,-1]
                default: bends = [-0.73,0.8,0.34,-1,-0.76,0.03,-0.19,0.4,1,0.61]
                }
                for (j,b) in bends.enumerated() {
                    let u = center + drift * (b*sign*0.76 + rng.signed()*0.24)
                    let v = j == 0 ? inset : j == 9 ? d-inset : d * (CGFloat(j) + rng.signed()*0.35)/9
                    path.append(a.point(u,v))
                }
                veins.append(GoldLine(points:path, width:weight))
                // Gilded chips branch from a fracture into the free lip of the dish.
                for edge in 0...1 {
                    var direction: CGFloat = rng.unit() < 0.5 ? -1 : 1
                    if i == 0 { direction = 1 }
                    if i == ordered.count { direction = -1 }
                    let neighbor = ordered[direction > 0 ? i : i-1]
                    let run = min((a.end(neighbor)-a.start(neighbor))*0.45, d*(0.26+0.43*rng.unit()))
                    let k = edge == 0 ? 1 : 8
                    let u = center + direction * (gap*0.36)
                    func lip(_ f: CGFloat, _ h: CGFloat) -> CGPoint {
                        a.point(u + direction*run*f, edge == 0 ? h : d-h)
                    }
                    let reach = min(margin*0.74, inset*1.6)
                    if run > 5 && margin >= 2 {
                        let twig = [path[k],lip(0,reach),lip(0.22,inset),lip(0.36,reach),
                                    lip(0.72,inset*0.68),lip(0.81,inset*0.84),lip(1,0)]
                        branches.append(GoldLine(points:twig, width:min(weight*0.73,margin*0.52)))
                    }
                }
            }

            if let i = focus {
                for edge in 0...1 {
                    let p = edge == 0 ? veins[i].points.first! : veins[i].points.last!
                    let q = edge == 0 ? veins[i+1].points.first! : veins[i+1].points.last!
                    let span = a.side ? q.y-p.y : q.x-p.x
                    let n = max(5, Int(span/9))
                    var line = [p]
                    for j in 1..<n {
                        let t = (CGFloat(j)+rng.signed()*0.27)/CGFloat(n)
                        let h = inset * (1 + rng.signed()*0.42)
                        line.append(a.point((a.side ? p.y : p.x) + t*span,edge == 0 ? h : d-h))
                    }
                    line.append(q)
                    lips.append(GoldLine(points:line,width:min(2.75*scale,margin*0.72)))
                }
            }
        }
        // Repair one corner beside the pin. At the opposite end, continue
        // around the controls using just the free strip beyond the buttons.
        let buttons = controls.filter { min($0.width,$0.height) > 3 }
        let split = ordered.first.map(a.start) ?? (a.side ? a.length*0.5 : 0)
        if let pin = buttons.first(where: { a.end($0) <= split }) {
            let space = a.near(pin)
            if space > 8 {
                func corner(_ f: CGFloat, _ h: CGFloat) -> CGPoint {
                    a.point(a.end(pin)*f,space*h)
                }
                let joint = corner(0.64,0.47)
                ends.append(GoldLine(points:[corner(0,0.76),corner(0.34,0.71),corner(0.42,0.55),
                                             joint,corner(0.73,0.29),corner(0.97,0)],width:2.4*scale))
                if let start = veins.first?.points[2], a.near(pin) > d*0.31 {
                    ends.append(GoldLine(points:[joint,corner(0.78,0.65),corner(0.92,0.62),start],width:1.65*scale))
                }
            }
        }
        let tailButtons = buttons.filter { a.start($0) >= split }
        if let first = tailButtons.first {
            let box = tailButtons.reduce(first) { $0.union($1) }
            let free = a.length-a.end(box)
            if free > 3 {
                func spot(_ f: CGFloat,_ h: CGFloat) -> CGPoint { a.point(a.length-free*f,h*d) }
                let joint = spot(0.52,0.37)
                ends.append(GoldLine(points:[spot(0.76,0.035),spot(0.65,0.18),spot(0.74,0.23),
                                             joint,spot(0.58,0.46),spot(0.28,0.51),spot(0,0.68)],
                                     width:min(2.6*scale,free*0.38)))
                ends.append(GoldLine(points:[joint,spot(0.74,0.56),spot(0.62,0.72),spot(0.77,0.96)],
                                     width:min(1.64*scale,free*0.29)))
            }
            let space = d-a.far(box)
            if space > 6 {
                func chip(_ t: CGFloat,_ h: CGFloat) -> CGPoint {
                    a.point(a.start(box) + (a.end(box)-a.start(box))*t,d-space*h)
                }
                ends.append(GoldLine(points:[chip(0,0),chip(0.27,0.48),chip(0.49,0.56),chip(0.58,0.79),
                                             chip(0.76,0.68),chip(0.94,0.71)],width:min(2*scale,space*0.29)))
            }
        }
        self.ends = ends
        self.cuts = veins
        self.rim = lips
        self.forks = branches
    }

    func isHot(_ i: Int) -> Bool {
        guard let rank else { return false }
        return i == rank || i == rank+1
    }

    var shard: Path? {
        guard let rank else { return nil }
        var p = Path()
        p.addLines(rim[0].points + cuts[rank+1].points + rim[1].points.reversed() + cuts[rank].points.reversed())
        p.closeSubpath()
        return p
    }
}
