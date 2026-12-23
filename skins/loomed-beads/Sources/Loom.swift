import SwiftUI
import DockMagicKit

// Loom coordinates run along the warp (u) and across it (v).
struct Opening: Equatable {
    var rect: CGRect
    var small: Bool
    var control: Bool
}

enum Glass: Int, CaseIterable {
    case lagoon, pool, jade, deep, milk, coral, poppy, ice, amber
}

struct Seed {
    var point: CGPoint
    var size: CGSize
    var angle: Double
    var glass: Glass
    var variant: Int
    var row: Int
}

struct Stitch {
    var seed: Seed
    var phase: Double
    var lane: Int
}

struct Loom: Equatable {
    var size: CGSize
    var side: Bool
    var tiles: [CGRect]
    var controls: [CGRect]
    var length: Double { side ? size.height : size.width }
    var width: Double { side ? size.width : size.height }
    var scale: Double { min(1.42, width / 77) }
    var fringe: Double { min(length * 0.035, (side ? 5.4 : 7.25) * scale) }
    var pitch: Double { (side ? 7.65 : 7.0) * max(0.7,scale) }
    var courses: Int { max(7, Int((width / (5.65 * max(0.7,scale)) / 2).rounded(.down)) * 2 + 1) }
    var step: Double { (width - 1) / Double(courses) }

    init(_ c: SkinContext) {
        self.init(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
                  controls: [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 })
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) {
        self.size = size
        self.side = side
        func convert(_ r: CGRect) -> CGRect {
            side ? CGRect(x:r.minY, y:r.minX, width:r.height, height:r.width) : r
        }
        self.tiles = tiles.map(convert)
        self.controls = controls.map(convert)
    }

    func point(_ u: Double, _ v: Double) -> CGPoint {
        side ? CGPoint(x:v, y:u) : CGPoint(x:u, y:v)
    }

    var openings: [Opening] {
        tiles.enumerated().map { index, tile in
            let small = tile.width <= width * (side ? 0.805 : 1.08)
            let endSpace = side ? (small ? -2.15 : min(10.8 * scale, tile.width * 0.145))
                                : (small ? -1.4 : min(1,scale))
            let band = side ? min(8.15 * scale, step * 3) : (small ? step : min(step * 3, 0.206 * width))
            // Two compact side tiles share the weft in the gap. Preserve the whole
            // gap instead of extending both faces into the same few points.
            func inset(toward adjacent: Int) -> Double {
                if side && small && tiles.indices.contains(adjacent) && tiles[adjacent].width <= width * 0.805 {
                    return 0
                }
                return endSpace
            }
            let head = inset(toward:index-1)
            let tail = inset(toward:index+1)
            return Opening(rect: CGRect(x:tile.minX + head, y:band + 0.5,
                                        width:tile.width - head - tail, height:width - 2 * band - 1),
                           small:small, control:false)
        } + controls.map { Opening(rect:$0, small:true, control:true) }
    }

    // A hand-set stepped chevron. Each stripe has two shoulders and a narrower tip.
    func dye(_ column: Int, _ course: Int, _ speck: Double) -> Glass {
        let d = min(course, courses - 1 - course)
        let group = column / 20
        let n = abs(column % 20 - 10)
        if d < 3 {
            let bend = (group % 3 == 1 ? 1 : 0)
            let border = 2 - d
            let k = n - 2 * border - bend
            if k == 0 || k == 1 || k == 2 { return speck < 0.28 ? .poppy : .coral }
            if k == 3 || k == -1 { return .milk }
            if k == 4 || k == -2 { return .deep }
        }
        if speck < 0.19 { return .pool }
        if speck > 0.75 { return .jade }
        return .lagoon
    }

    func seeds() -> [Seed] {
        let holes = openings
        let start = fringe + 0.5
        let finish = length - start
        var result = [Seed]()
        var column = 0
        var state: UInt64 = 9032
        func random() -> Double {
            state = state &* 6364136223846793005 &+ 1
            return Double(state >> 40) / 16777216
        }
        func bead(_ u: Double, _ v: Double, _ w: Double, _ h: Double, _ row: Int, _ dyeOverride: Glass? = nil) {
            let tint = dyeOverride ?? dye(column, row, random())
            let center = point(u + (random()-0.5)*w*0.062, v + (random()-0.5)*h*0.062)
            let a = (random()-0.5)*0.202
            let x = w * (0.884 + random()*0.086)
            let y = h * (0.906 + random()*0.079)
            result.append(Seed(point:center, size:CGSize(width:side ? y : x,height:side ? x : y),
                               angle:a, glass:tint, variant:Int(random()*4), row:row))
        }

        func weave(_ a: Double, _ b: Double, _ hole: Opening? = nil) {
            let span = b - a
            guard span > 2.3 else { return }
            var count = max(1,Int((span/pitch).rounded()))
            if hole == nil && span > 9 * scale && span < 19 * scale { count = 3 }
            let dx = span / Double(count)
            for j in 0..<count {
                let u = a + (Double(j)+0.5)*dx
                defer { column += 1 }
                if let hole {
                    let edge = min(j, count - 1 - j)
                    var depth = hole.rect.minY - 0.5
                    var rows = 3
                    if !side && hole.small {
                        rows = edge == 0 ? 3 : (edge == 1 ? 2 : 1)
                        depth = Double(rows) * step
                    } else if side {
                        let distance = abs(u - hole.rect.midX) - dx / 2
                        let safe = (hole.small ? 20.0 : 23.0) * scale
                        depth += min(5 * scale, max(0, distance - safe) * 0.75)
                    }
                    for i in 0..<rows {
                        let dv = depth / Double(rows)
                        let v = 0.5 + (Double(i)+0.5) * dv
                        bead(u,v,dx,dv,i)
                        bead(u,width-v,dx,dv,courses-1-i)
                    }
                } else {
                    for i in 0..<courses {
                        let v = 0.5 + (Double(i)+0.5)*step
                        let blocked = controls.contains { r in
                            let x = max(0,abs(u-r.midX)-dx*0.39)
                            let y = max(0,abs(v-r.midY)-step*0.39)
                            return hypot(x,y) < min(r.width,r.height)*0.49
                        }
                        if blocked { continue }
                        var trim: Glass?
                        if side && i >= 3 && i < courses-3 && count >= 3 && count <= 5 {
                            let d = abs(i - courses/2)
                            let center = (count-1)/2
                            let s = abs(j-center)
                            if d+s == 2 { trim = .deep }
                            if d+s == 1 { trim = .milk }
                            if d+s == 0 { trim = .coral }
                        } else if i >= 3 && i < courses-3 && count == 3 {
                            let d = abs(i - courses/2)
                            if d == 0 { trim = j == 1 ? .coral : .milk }
                            if d == 1 { trim = j == 1 ? .milk : .deep }
                        }
                        bead(u,v,dx,step,i,trim)
                    }
                }
            }
        }
        var cursor = start
        for hole in holes where !hole.control {
            let lo = max(cursor, min(finish,hole.rect.minX))
            let hi = max(lo,min(finish,hole.rect.maxX))
            weave(cursor,lo)
            weave(lo,hi,hole)
            cursor = hi
        }
        weave(cursor,finish)
        return result
    }

    // Project each row onto the perimeter so the wave keeps a constant speed through turns.
    func stitches(_ hole: Opening, seeds: [Seed]) -> [Stitch] {
        let r = hole.rect
        let offset = (hole.control ? 5.0 : 6.0) * scale
        let a = r.width/2 + offset
        let b = r.height/2 + offset
        return seeds.compactMap { seed in
            let x = (side ? seed.point.y : seed.point.x) - r.midX
            let y = (side ? seed.point.x : seed.point.y) - r.midY
            let dx = abs(x) - r.width/2

            if hole.control {
                guard hypot(x,y) < min(r.width,r.height)*0.5 + 11*scale else { return nil }
            } else {
                guard dx < 15.8*scale else { return nil }
                if dx > 0 && tiles.contains(where: {
                    !($0.contains(CGPoint(x:r.midX,y:r.midY))) &&
                    x + r.midX > $0.minX + (side ? 9*scale : 1) &&
                    x + r.midX < $0.maxX - (side ? 9*scale : 1)
                }) { return nil }
            }
            let along = max(0.001, max(abs(x)/a,abs(y)/b))
            let u = x / along
            let v = y / along
            let arc: Double
            if abs(y)/b > abs(x)/a {
                arc = y < 0 ? b+a+u : 3*b+3*a-u
            } else {
                arc = x > 0 ? 2*b+2*a+v : (v <= 0 ? -v : 4*(a+b)-v)
            }
            let t = arc/(4*(a+b))
            let layer = min(seed.row,courses-1-seed.row)
            // At the end of the loom there may be just one column between
            // the suede and the warp tails. It is the outside row.
            let endColumn = (x < 0 ? r.minX : length-r.maxX) < 9 * scale + fringe
            let across = endColumn ? 0 : 2 - min(2,max(0,Int(dx/(4.6*scale))))
            let lane = layer < 3 ? layer : across
            let atStart = !hole.control && seed.row == courses/2 && x < 0
            let phase = atStart ? 0 : (side ? 1-t : t)
            return Stitch(seed:seed,phase:phase,lane:lane)
        }
    }
}
