import SwiftUI
import DockMagicKit

func eased(_ x: Double) -> Double {
    let u = min(1, max(0, x))
    return u * u * (3 - 2 * u)
}

extension CGPoint {
    func toward(_ other: CGPoint, _ t: Double) -> CGPoint {
        CGPoint(x: x + (other.x - x) * t, y: y + (other.y - y) * t)
    }

    func offset(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
        CGPoint(x: x + dx, y: y + dy)
    }
}

func polygon(_ points: [CGPoint]) -> Path {
    Path { p in
        p.addLines(points)
        p.closeSubpath()
    }
}

struct SwarmPose {
    var angle: Double = 0
    var height: Double = 0
    var slide: Double = 0
    var engagement: Double = 0

    static func rim(_ progress: Double, distance: Double, press: Double, key: Double = 0.5) -> Self {
        let t = progress - 0.4 * distance
        let turn = eased(t / 0.3)
        let up = eased((t - 0.3) / 0.3)
        let fold = eased((press - 0.23 * key) / 0.77) * turn
        return Self(angle: .pi * (turn - fold * (0.24 + key * 0.16)),
                    height: up * (4 - press * 3),
                    slide: up * (1 - press * 0.75), engagement: turn)
    }

    static func wave(_ phase: Double) -> Self {
        let turn = eased(1 - abs(phase))
        return Self(angle: .pi * turn, height: 0, slide: 0)
    }
}

// A scale turns about its median. The two base corners trade places
// while the tip stays on the spindle. All transforms stay inside the strip.
struct Flake {
    let a, b, tip: CGPoint
    let along: Bool
    let rail: CGRect
    let key: Double
    let owner, neighbor: Int
    let across: Bool
    var center: CGPoint { a.toward(b, 0.5).toward(tip, 1.0/3) }
    var home: Path { polygon([a,b,tip]) }

    func distance(in tile: CGRect) -> Double {
        let d = abs(center.x - tile.midX) / max(1,tile.width / 2)
        return min(1, 0.88 * d + 0.12 * key)
    }

    // A joint is shared. Its outer normal depends on which plate lifts it.
    func facing(_ index: Int) -> Self {
        if along || across == (owner == index) { return self }
        return Flake(a:a, b:b, tip:tip, along:false, rail:rail, key:key,
                     owner:owner, neighbor:neighbor, across:owner == index)
    }

    var depth: Double { along ? rail.height : rail.width }
    var span: Double { along ? rail.width : rail.height }
    var field: Bool { owner < 0 && neighbor < 0 }
    var reserve: Double { field ? 0 : (along ? SwarmGrid.margin(depth) : min(3.5,depth * 0.45)) }
    var outward: CGFloat { across ? 1 : -1 }
    var innerBase: Bool { (along ? a.y - tip.y : a.x - tip.x) * outward < 0 }

    func displace(_ p: CGPoint, out: Double, slide: Double = 0) -> CGPoint {
        along ? p.offset(slide, out * outward) : p.offset(out * outward, slide)
    }

    func wallDepth(_ pose: SwarmPose) -> Double {
        min(3.75,depth * 0.64) * pose.height / 4
    }

    // The inner foot stays on the same boundary. Only the outer edge
    // advances, using the reserved margin or the other half of a joint.
    func project(_ p: CGPoint, _ pose: SwarmPose) -> CGPoint {
        let u = along ? p.x - rail.minX : p.y - rail.minY
        let phase = Double(u) * 2 * Double.pi / max(1,span)
        let shift = min(5,span * 0.067) * sin(phase) * pose.slide
        let pos = along ? p.y - rail.minY : p.x - rail.minX
        let z = across ? depth - pos : pos
        let v = min(1,max(0,z / depth))
        let lip = (1 - v) * reserve * (1 - pose.height / 4) * (along ? 1 : pose.engagement)
        return displace(p, out:wallDepth(pose) * min(1,v / 0.82) - lip, slide:shift)
    }

    func vertices(_ pose: SwarmPose) -> (CGPoint, CGPoint, CGPoint) {
        let turn = cos(pose.angle)
        let hinge = a.toward(b,0.5)
        let wing = a.toward(b, 0.5 - 0.48 * turn)
        let tail = b.toward(a, 0.5 - 0.48 * turn)
        return (project(wing,pose),project(tail,pose),project(tip.toward(hinge,0.02),pose))
    }

    func standing(_ progress: Double, tile: CGRect) -> Double {
        // Catch individual vanes on the moving front. A few stay cocked
        // at its last position, even while the pointer is stationary.
        let d = abs(center.x - tile.midX) / max(1,tile.width / 2)
        let front = min(0.84,max(0,(progress - 0.28) * 1.52))
        let width = min(0.32,max(0.11,25 / Double(tile.width)))
        let offset = along ? Double(d) : 0.80 + 0.23 * (key - 0.5)
        let enabled = along || (key > 0.36 && key < 0.77)
        return enabled ? eased(1.46 - abs(offset - front) / width) : 0
    }
}

struct SwarmGrid {
    let side: Bool
    let length, breadth: CGFloat
    var tiles: [CGRect]
    var facets: [Flake] = []
    var hull = Path()
    var restingHull = Path()
    private var teeth: [CGPoint] = []
    private var seated: [CGPoint] = []

    func movingHull(_ tile: CGRect, motion: Double, press: Double) -> Path {
        let points = teeth.indices.map { i in
            let x = Double(abs(teeth[i].x - tile.midX))
            let end = Double(tile.width) / 2
            let falloff = eased((end + 14 - x) / 9)
            let d = min(1,x / max(1,end))
            let lift = SwarmPose.rim(motion,distance:d,press:press).height / 4
            return seated[i].toward(teeth[i],lift * falloff)
        }
        return polygon(points)
    }

    static func margin(_ depth: Double) -> Double {
        min(3.5,max(0,depth - 6.4))
    }
    private var seed: UInt64 = 3791

    init(size: CGSize, side: Bool, frames: [CGRect]) {
        self.side = side
        length = side ? size.height : size.width
        breadth = side ? size.width : size.height
        tiles = frames.map { r in
            side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
        }
        guard length > 0, breadth > 0 else { return }
        silhouette()
        var last: CGFloat = 0
        var previous = -1
        let order = tiles.indices.sorted { tiles[$0].minX < tiles[$1].minX }
        func narrow(_ r: CGRect) -> Bool { r.width < r.height * 0.88 }
        for (n,i) in order.enumerated() {
            let tile = tiles[i]
            let small = tile.width <= tile.height * 1.16
            // A side gauge can sit within 6.5 pt of its short ends.
            let relief: CGFloat = side ? (narrow(tile) ? 2.3 : -3.3) : 0
            // Give the narrow gauge extra room by taking the joint's
            // width from the unused end of the taller neighboring plate.
            let share = side && !narrow(tile)
            let before = share && n > 0 && narrow(tiles[order[n-1]])
            let after = share && n+1 < order.count && narrow(tiles[order[n+1]])
            let start = max(last, tile.minX - relief + (before ? 3.1 : 0))
            let end = min(length,tile.maxX + relief - (after ? 3.1 : 0))
            joint(last,start,previous,i)
            let sideDepth = min(6.8, max(2,tile.height * 0.21 - 8))
            let inset: CGFloat = side ? sideDepth : (small ? 0 : min(6.4,tile.height * 0.105))
            let low = tile.minY + inset
            let high = tile.maxY - inset
            let pitch = side ? min(21,max(13,breadth * 0.224)) : min(19,max(11,breadth * 0.19))
            strip(CGRect(x:start,y:0,width:end-start,height:low),
                  true,pitch,i,-1, false, flared: small && !side)
            strip(CGRect(x:start,y:high,width:end-start,height:breadth-high),
                  true,pitch,i,-1, true, flared: small && !side)
            previous = i
            last = end
        }
        joint(last,length,previous,-1)
    }

    private mutating func noise() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 32) / 4294967296
    }

    private mutating func silhouette() {
        var outline: [CGPoint] = []
        
        func inset(_ p: CGPoint) -> CGPoint {
            let distance = tiles.filter { $0.width <= $0.height * 1.16 }
                .map { max(0,abs(p.x - $0.midX) - $0.width / 2) }.min() ?? 30
            let margin = side ? Self.margin(breadth * 0.128) : 3.5 * eased(distance / 8)
            let dy = margin * min(1,max(-1,(breadth * 0.5 - p.y) / max(1,breadth * 0.34)))
            return p.offset(0,dy)
        }
        let r = min(9,breadth * 0.13,length * 0.13)
        let turns = [CGPoint(x:r,y:0),CGPoint(x:length-r,y:0),
                     CGPoint(x:length,y:r),CGPoint(x:length,y:breadth-r),
                     CGPoint(x:length-r,y:breadth),CGPoint(x:r,y:breadth),
                     CGPoint(x:0,y:breadth-r),CGPoint(x:0,y:r)]
        for i in stride(from:0,to:8,by:2) {
            let a = turns[i], b = turns[i+1]
            let count = max(1,Int((hypot(b.x-a.x,b.y-a.y)/11).rounded()))
            let dx = [0.0,-1,0,1][i/2], dy = [1.0,0,-1,0][i/2]
            for j in 0..<count {
                let point = a.toward(b, Double(j)/Double(count))
                let notch = 1.0 + 1.15 * noise()
                outline.append(point.offset(dx * 0.3,dy * 0.3))
                let u = (Double(j) + 0.22 + 0.58 * noise()) / Double(count)
                outline.append(a.toward(b,u).offset(dx * notch,dy * notch))
            }
            outline.append(b.offset(dx * 0.3,dy * 0.3))
        }
        teeth = outline
        seated = outline.map(inset)
        hull = polygon(teeth)
        restingHull = polygon(seated)
    }

    private mutating func joint(_ start: CGFloat, _ end: CGFloat, _ first: Int, _ second: Int) {
        let width = end - start
        guard width > 1 else { return }
        let edge = min(width,side ? 11.5 : 10.5)
        let field = width > edge + 9
        let left = field && first == -1 ? end-edge : start
        let area = CGRect(x:left,y:0,width:field ? edge : width,height:breadth)
        strip(area,false,side ? 15 : 13,first,second,first != -1)
        if field {
            let x = first == -1 ? start : start+edge
            controlField(CGRect(x:x,y:0,width:width-edge,height:breadth))
        }
    }

    // Triangulate between shared rows. A vertex on the bottom of one
    // course is the exact top vertex of the next, including the divider.
    private mutating func controlField(_ rect: CGRect) {
        let rows = max(1,Int((rect.height / 10).rounded()))
        let cols = max(1,Int((rect.width / 14).rounded()))
        let dx = rect.width / Double(cols)
        let dy = rect.height / Double(rows)
        var previous: [CGPoint] = []
        for row in 0...rows {
            let y = rect.minY + Double(row) * dy
            let staggered = row % 2 == 1
            var points = [CGPoint(x:rect.minX,y:y)]
            let count = staggered ? cols : cols-1
            for n in 0..<count {
                let u = Double(n) + (staggered ? 0.5 : 1.0)
                let offset = (noise() - 0.5) * 0.35
                let jitter = row == 0 || row == rows ? 0 : (noise() - 0.5) * 0.34
                points.append(CGPoint(x:rect.minX + (u+offset)*dx,y:y+jitter*dy))
            }
            points.append(CGPoint(x:rect.maxX,y:y))
            if row > 0 {
                let short = staggered ? previous : points
                let long = staggered ? points : previous
                let band = CGRect(x:rect.minX,y:y-dy,width:rect.width,height:dy)
                for k in short.indices {
                    let key = noise()
                    facets.append(Flake(a:long[k],b:long[k+1],tip:short[k],along:true,
                                        rail:band,key:key,owner:-1,neighbor:-1,across:false))
                    if k < cols {
                        let key = noise()
                        facets.append(Flake(a:short[k],b:short[k+1],tip:long[k+1],along:true,
                                            rail:band,key:key,owner:-1,neighbor:-1,across:false))
                    }
                }
            }
            previous = points
        }
    }

    // Two staggered courses meet at shared vertices, including the ends.
    private mutating func strip(_ r: CGRect, _ along: Bool, _ pitch: CGFloat,
                                _ i: Int, _ j: Int, _ flip: Bool, flared: Bool = false) {
        let span = along ? r.width : r.height
        let depth = along ? r.height : r.width
        guard span > 1, depth > 1 else { return }
        let count = max(1,Int((span / pitch).rounded()))
        let step = span / Double(count)
        func point(_ x: Double, _ y: Double) -> CGPoint {
            let v = flip ? depth-y : y
            return along ? CGPoint(x:r.minX+x,y:r.minY+v) : CGPoint(x:r.minX+v,y:r.minY+x)
        }
        var outer = [point(0,0)]
        // Leave the middle of a compact plate open for the gauge.
        let corner: CGFloat = along ? (flared ? 6 : 4.2) : 0
        var inner = [point(0,depth + corner)]
        for n in 0..<count {
            let u = Double(n)
            let x = n == count-1 ? span : step * (u + 0.78 + noise()*0.44)
            let y = step * (u + 0.24 + 0.52 * noise())
            outer.append(point(x, depth * 0.07 * noise()))
            let flare = flared ? 4.8 * eased((abs(y/span - 0.5) - 0.17) / 0.22) : 0
            inner.append(point(y,depth * (0.87 + 0.13 * noise()) + flare))
        }
        inner.append(point(span,depth + corner))
        for k in 0...count {
            let key = noise()
            facets.append(Flake(a:inner[k],b:inner[k+1],tip:outer[k],along:along,
                                rail:r,key:key,owner:i,neighbor:j,across:flip))
            if k < count {
                let key = noise()
                facets.append(Flake(a:outer[k],b:outer[k+1],tip:inner[k+1],along:along,
                                    rail:r,key:key,owner:i,neighbor:j,across:flip))
            }
        }
    }
}
