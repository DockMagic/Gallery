import DockMagicKit
import SwiftUI

extension CGPoint {
    func distance(_ p: CGPoint) -> CGFloat { hypot(x - p.x, y - p.y) }
    func toward(_ p: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: x + (p.x - x) * t, y: y + (p.y - y) * t)
    }
}

struct Course {
    var points: [CGPoint] = []
    var lengths: [CGFloat] = []
    var length: CGFloat { lengths.last ?? 0 }

    mutating func add(_ p: CGPoint) {
        let distance = points.last?.distance(p) ?? 0
        if distance < 0.001 && !points.isEmpty { return }
        lengths.append(length + distance)
        points.append(p)
    }

    // Small fillets keep the glass moving continuously through each switch.
    init(_ vertices: [CGPoint], bend: CGFloat) {
        add(vertices[0])
        for i in 1..<(vertices.count - 1) {
            let a = vertices[i-1], p = vertices[i], b = vertices[i+1]
            let r = min(bend, 0.45 * min(a.distance(p), b.distance(p)))
            guard r > 0 else { add(p); continue }
            let inPoint = p.toward(a, r / p.distance(a))
            let outPoint = p.toward(b, r / p.distance(b))
            add(inPoint)
            for j in 1...5 {
                let t = CGFloat(j) / 5
                add(inPoint.toward(p, t).toward(p.toward(outPoint, t), t))
            }
        }
        add(vertices.last!)
    }

    func at(_ d: CGFloat) -> CGPoint {
        if d <= 0 { return points[0] }
        if d >= length { return points.last! }
        var lo = 0, hi = lengths.count - 1
        while hi - lo > 1 {
            let m = (lo + hi) / 2
            if d < lengths[m] { hi = m } else { lo = m }
        }
        return points[lo].toward(points[hi], (d - lengths[lo]) / (lengths[hi] - lengths[lo]))
    }

    var path: Path { Path { $0.addLines(points) } }
}

struct RailPlan {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let blocks: [CGRect]
    let stops: [CGFloat]
    let near: CGFloat
    let far: CGFloat
    let run: Course
    let head: CGPoint
    let foot: CGPoint
    let liftWidth: CGFloat
    var rack: [CGPoint] = []
    var breadth: CGFloat { side ? size.width : size.height }
    var trackWidth: CGFloat { min(near * 1.93, 6) }
    let count: Int
    var pitch: CGFloat { run.length / CGFloat(count) }
    var speed: CGFloat { min(36, max(19, pitch / 13)) }

    init(_ c: SkinContext) {
        self.init(c.size, side: c.edge != .bottom, tiles: c.tiles, buttons:
                    [c.addButton,c.settingsButton].compactMap { $0 }, pin: c.pinButton, divider: c.separator)
    }

    init(_ size: CGSize, side: Bool, tiles input: [CGRect], buttons: [CGRect], pin: CGRect?, divider: CGRect?) {
        self.size = size
        self.side = side
        let w = size.width, h = size.height
        let b = side ? w : h, end = side ? h : w
        // Only the routing coordinates change axes. The lift, grain and optics
        // are drawn in screen coordinates with light coming from upper left.
        func pt(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            side ? CGPoint(x:v, y:u) : CGPoint(x:u, y:v)
        }
        func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
        func finish(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
        let row = input.sorted { start($0) < start($1) }
        tiles = row
        blocks = row + buttons + [pin,divider].compactMap { $0 }
        let margin = (row + buttons).reduce(CGFloat(side ? 3 : 6)) { value, r in
            min(value, side ? min(r.minX,w-r.maxX) : min(r.minY,h-r.maxY))
        }
        let n = max(0.5, margin / 2), f = b - n
        near = n
        far = f
        let entry = buttons.map(start).min() ?? end - min(12,end/6)
        let fence = divider.map(start) ?? entry
        let first = pin.map(finish) ?? 0
        var gaps = [(first + (row.first.map(start) ?? fence)) / 2]
        for (a,z) in zip(row,row.dropFirst()) { gaps.append((finish(a)+start(z))/2) }
        if let last = row.last { gaps.append((finish(last)+fence)/2) }
        stops = gaps
        let space = w - (buttons.map(\.maxX).max() ?? (side ? w-14 : fence))
        let lw = min(side ? 15 : 24, space, b * 0.35)
        liftWidth = lw
        let x = w - lw/2
        let top = side ? max(fence + 1, h-50) : lw * 0.62 + 1
        let sill = h - (buttons.map(\.maxY).max() ?? h-10)
        let bottom = h - (side ? max(lw*0.46 + 1, sill / 2) : top)
        head = CGPoint(x:x, y:top)
        foot = CGPoint(x:x, y:bottom)

        var v = side ? f : n
        var vertices = [head]
        if side {
            vertices.append(pt(fence - 3,v))
        } else {
            vertices.append(pt(w-lw/2, v))
        }
        // Each gap carries traffic in one direction. The return trip uses
        // the opposite long edge of each tile.
        for u in gaps.dropFirst().dropLast().reversed() {
            vertices.append(pt(u,v))
            v = b-v
            vertices.append(pt(u,v))
        }
        vertices.append(pt(gaps[0],v))
        v = b-v
        vertices.append(pt(gaps[0],v))
        for u in gaps.dropFirst().dropLast() {
            vertices.append(pt(u,v))
            v = b-v
            vertices.append(pt(u,v))
        }
        if side {
            let left = (buttons.map(\.minX).min() ?? 12) / 2
            vertices += [pt(fence-3,v), pt(fence+5,left), pt(h-sill/2,left),pt(h-sill/2,x-lw*0.5)]
            if let p = pin {
                rack = [CGPoint(x:p.minX/2,y:(p.maxY/2)), CGPoint(x:(w+p.maxX)/2,y:(p.maxY/2))]
            }
        } else {
            vertices.append(pt(x,v))
            let mid = ((divider?.maxX ?? fence)+entry)/2
            if entry-fence > 12 {
                rack = [CGPoint(x:mid,y:h*0.33),CGPoint(x:mid,y:h*0.67)]
            }
        }
        vertices.append(foot)
        let course = Course(vertices,bend: min(6,n*2))
        run = course

        // Both directions feed the same crossover. Compare pass times at
        // the midpoint of each shared stretch before spacing out the balls.
        var crossings: [CGFloat] = []
        for i in 1..<course.points.count {
            let a = course.points[i-1], z = course.points[i]
            let cross = side ? abs(a.x-z.x) : abs(a.y-z.y)
            if cross > b*0.5 && (side ? a.y : a.x) < fence {
                crossings.append((course.lengths[i-1]+course.lengths[i])/2)
            }
        }
        let offsets = zip(crossings,crossings.reversed()).prefix(crossings.count/2).map { abs($0 - $1) }
        let desired = min(5,max(2,Int(course.length/540)+1))
        func penalty(_ number: Int) -> Double {
            let spacing = course.length/CGFloat(number)
            let closest = offsets.reduce(28.0) { min($0,abs($1.remainder(dividingBy:spacing))) }
            return max(0,24-closest) + Double(abs(number-desired))*2.8
        }
        count = (2...max(3,desired+1)).min { penalty($0) < penalty($1) } ?? desired
    }

    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
    }

    func switchStop(_ index: Int) -> Int {
        side && index == 0 ? index+1 : index
    }

    func loop(_ index: Int) -> Course {
        let first = switchStop(index)
        let a = stops[first], z = stops[first == index ? index+1 : index], m = breadth * 0.5
        return Course([point(a,m),point(a,near),point(z,near),point(z,far),point(a,far),point(a,m)],
                      bend: min(6,near*2))
    }

    // The channels widen into scoops at the switches and the lift. Bound
    // the projected glass disc by the true distance to every exclusion.
    func clearance(_ p: CGPoint, limit: CGFloat = 10) -> CGFloat {
        var r = min(limit, p.x, size.width-p.x, p.y, size.height-p.y)
        for box in blocks {
            let dx = max(0,box.minX-p.x,p.x-box.maxX)
            if dx >= r { continue }
            let dy = max(0,box.minY-p.y,p.y-box.maxY)
            if dy < r { r = min(r,hypot(dx,dy)) }
        }
        return max(0, r - 0.12)
    }

    // A pair rolls gently in the end trough with room to spare at each stop.
    var sway: CGFloat {
        if side {
            let room = rack.first?.x ?? 0
            return min(4,max(0,room-11.2))
        }
        return min(8,max(0,breadth*0.33-7-stockRadius))
    }

    var stockRadius: CGFloat {
        if side { return min(9.8,max(0,(rack.first?.x ?? 0)-sway-1.3)) }
        return min(10.5,breadth*0.15)
    }

    func stock(_ i: Int, _ t: Double) -> (p: CGPoint,r: CGFloat,angle: Double) {
        let shift = sway*sin(t * 0.84)
        let p = point((side ? rack[i].y : rack[i].x),(side ? rack[i].x : rack[i].y) + shift)
        let r = clearance(p,limit:stockRadius)
        return (p,r,shift / max(1,r) + Double(i) * 1.9)
    }

    func rollingRadius(_ p: CGPoint) -> CGFloat {
        let transfer = min(1,min(p.distance(head),p.distance(foot))/14)
        return clearance(p,limit:liftWidth*0.39*(1-transfer)+9*transfer)
    }

    // A single bucket is traveling upward while the other balls roll.
    // The ball leaving the lift and the next one entering share endpoints.
    func location(_ i: Int, _ time: Double) -> (p: CGPoint, distance: Double, lifting: Bool) {
        let cycle = run.length + pitch
        let d = (time * speed + (CGFloat(i)+0.39)*pitch).truncatingRemainder(dividingBy: cycle)
        if d < pitch {
            let t = d / pitch
            let travel = t - 0.65 * sin(2 * .pi * t) / (2 * .pi)
            return (foot.toward(head,travel),0,true)
        }
        return (run.at(d-pitch),d-pitch,false)
    }
}

struct SwitchPhase {
    let open: Double
    let distance: Double
    init(age: Double, length: Double) {
        let t = max(0,min(1,age / 0.48))
        open = 0.13 + 0.87 * sin(t * .pi / 2)
        let duration = min(12,max(4,length / 48))
        let u = max(0,min(1,(age-0.25)/duration))
        distance = length * (u - 0.65 * sin(u * 2 * .pi) / (2 * .pi))
    }
}
