import Foundation

// Stage coordinates are in half-step friendly units, with the origin at the spotlight.
struct Pose: Codable, Equatable {
    var x: Double
    var y: Double
    var turn: Int = 0
}

struct Block {
    let home: Pose
    let local: [CGPoint]

    init(_ coordinates: [Double]) {
        let points = stride(from: 0, to: coordinates.count, by: 2).map {
            CGPoint(x: coordinates[$0], y: coordinates[$0+1])
        }
        let xs = points.map(\.x), ys = points.map(\.y)
        let x = (xs.min()! + xs.max()!).rounded() / 2
        let y = (ys.min()! + ys.max()!).rounded() / 2
        home = Pose(x: x, y: y)
        local = points.map { CGPoint(x: $0.x-x, y: $0.y-y) }
    }

    func polygon(_ pose: Pose) -> [CGPoint] {
        local.map { p in
            var a = p.x, b = p.y
            for _ in 0..<pose.turn { (a,b) = (-b,a) }
            return CGPoint(x: pose.x+a, y: pose.y+b)
        }
    }

    func bounded(_ pose: Pose) -> Pose {
        let p = polygon(Pose(x: 0, y: 0, turn: pose.turn))
        let xs = p.map(\.x), ys = p.map(\.y)
        return Pose(x: min(10-xs.max()!, max(-10-xs.min()!, pose.x)),
                    y: min(5-ys.max()!, max(-5-ys.min()!, pose.y)), turn: pose.turn)
    }

    func settled(_ pose: Pose, assist: Bool = false) -> Pose {
        var p = bounded(pose)
        p.x = (p.x*2).rounded()/2
        p.y = (p.y*2).rounded()/2
        if assist && p.turn == 0 && abs(p.x-home.x) <= 0.5 && abs(p.y-home.y) <= 0.5 { return home }
        return p
    }
}

private func shape(_ xy: Double...) -> Block { Block(xy) }
private func box(_ x: Double,_ y: Double,_ w: Double,_ h: Double) -> Block {
    shape(x,y,x+w,y,x+w,y+h,x,y+h)
}

struct Puzzle {
    let name: String
    let blocks: [Block]
    let target: Mask
    let start: [Pose]
    var home: [Pose] { blocks.map(\.home) }

    init(_ name: String, _ blocks: [Block]) {
        self.name = name
        self.blocks = blocks
        target = Mask(blocks.map { $0.polygon($0.home) })
        if name == "Sailboat" {
            start = [Pose(x: -1, y: 3), Pose(x: -4, y: -1.5), Pose(x: 4.5, y: -0.5, turn: 1)]
        } else {
            var placed: [Pose] = []
            var used: [CGRect] = []
            // Scatter large pieces first, keeping each piece reachable at the start.
            for (i, b) in blocks.enumerated() {
                var best = b.home, cost = Double.infinity
                for t in 0..<4 {
                    let turn = (i + 1 + t) % 4
                    let bounds = b.polygon(Pose(x: 0,y: 0,turn: turn)).reduce(CGRect.null) {
                        $0.union(CGRect(origin: $1, size: .zero))
                    }
                    for y in -4...4 {
                        for x in -8...8 {
                            let p = Pose(x: Double(x), y: Double(y), turn: turn)
                            let r = bounds.offsetBy(dx: p.x, dy: p.y)
                            guard r.minX >= -10, r.maxX <= 10, r.minY >= -5, r.maxY <= 5 else { continue }
                            let overlap = used.reduce(0.0) { sum, u in
                                let a = r.intersection(u)
                                return sum + a.width*a.height + (a.isNull ? 0 : 1)
                            }
                            let sx = i%2 == 0 ? -5.0 : 5.0
                            let sy = i%4 < 2 ? -2.0 : 2.0
                            let d = abs(p.x-sx) + abs(p.y-sy) + Double(t)*1.5 + overlap*10
                            if d < cost { best = p; cost = d }
                        }
                    }
                }
                placed.append(best)
                let rect = b.polygon(best).reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
                used.append(rect.insetBy(dx: -0.85, dy: -0.85))
            }
            start = placed
        }
    }

    func score(_ poses: [Pose]) -> Int {
        let live = Mask(zip(blocks,poses).map { $0.polygon($1) })
        return target.match(live)
    }

    static let all = [
        Puzzle("Sailboat", [
            shape(-5,1.5,5,1.5,3,3.5,-3,3.5),
            shape(-4,1,-0.5,-4.5,-0.5,1),
            shape(0,1,0,-3.5,3.5,1)
        ]),
        Puzzle("House", [
            box(-3,-0.5,6,4.5), shape(-4,-0.5,0,-4,4,-0.5), box(1.5,-3.5,1.5,3)
        ]),
        Puzzle("Fir Tree", [
            shape(-3,0,0,-4.5,3,0), shape(-4,2.5,0,-2.5,4,2.5), box(-1,2.5,2,2)
        ]),
        Puzzle("Fish", [
            shape(-5,0,-2,-2.5,1,-2.5,3,0,1,2.5,-2,2.5),
            shape(2.5,0,5.5,-2.5,5.5,2.5), shape(-2,-2.5,0,-4,1,-2.5),
            shape(-2,2.5,1,2.5,0,4)
        ]),
        Puzzle("Rocket", [
            box(-1.5,-2,3,5), shape(-1.5,-2,0,-4.5,1.5,-2),
            shape(-1.5,0,-1.5,3,-3.5,4.5,-3.5,2), shape(1.5,0,3.5,2,3.5,4.5,1.5,3)
        ]),
        Puzzle("Crown", [
            box(-4,1.5,8,2), shape(-4,1.5,-5,-3,0,1.5),
            shape(-3,1.5,0,-4,3,1.5), shape(0,1.5,5,-3,4,1.5)
        ]),
        Puzzle("Hammer", [
            box(-1,-1,2,5.5), box(-3,-4,4.5,3),
            shape(1.5,-4,3,-4,5,-1.5,1.5,-2.5), box(-4.5,-4,1.5,3.5)
        ]),
        Puzzle("Mountain Pass", [
            shape(-6,3,-1,-4.5,4,3), shape(0,3,3,-2,6,3),
            box(-5,3,10,1), shape(-6,3,-4,-1,-2,3)
        ]),
        Puzzle("Cat", [
            shape(-4,-2,4,-2,4,1,2,3.5,-2,3.5,-4,1),
            shape(-4,-2,-4,-4.5,-1,-2), shape(1,-2,4,-4.5,4,-2),
            box(-5.5,0,2,1), box(3.5,0,2,1)
        ]),
        Puzzle("Key", [
            shape(-6,-3,-1,-3,-1,-1.5,-4.5,-1.5,-4.5,1.5,-1,1.5,-1,3,-6,3),
            box(-2.5,-1.5,1.5,3), box(-1,-1,7,2), box(4.5,1,1.5,2.5), box(2,1,1.5,1.5)
        ]),
        Puzzle("Castle", [
            box(-4,0,8,4), box(-5,-2,2.5,6), box(2.5,-2,2.5,6),
            box(-1.5,-3,3,3), shape(-2,-3,0,-4.5,2,-3)
        ]),
        Puzzle("Butterfly", [
            box(-0.5,-2.5,1,5.5), shape(-0.5,-1,-5,-4,-5,0,-0.5,1),
            shape(0.5,-1,5,-4,5,0,0.5,1), shape(-0.5,0,-4,1,-3,4,-0.5,2),
            shape(0.5,0,4,1,3,4,0.5,2)
        ]),
        Puzzle("Bridge", [
            box(-5,-1,10,1.5), box(-5.5,-3.5,1.5,7), box(4,-3.5,1.5,7),
            shape(-4,-1,-4,-3.5,0,-1), shape(4,-1,4,-3.5,0,-1)
        ]),
        Puzzle("Teapot", [
            shape(-3,-2,2,-2,3,1,1.5,3.5,-2.5,3.5,-4,1),
            shape(-3,-2,-1,-3.5,0,-3.5,2,-2), box(-1.5,-4.5,2,1),
            shape(2,0,5,-2.5,6,-2.5,3,2,2,2),
            shape(-3,-2,-6,-2,-6,1.5,-3,2,-3,1,-5,0.5,-5,-1,-3,-1)
        ]),
        Puzzle("Windmill", [
            shape(-2,4.5,-1,-1,1,-1,2,4.5),
            shape(0,-1,-1.5,-4.5,0,-4.5), shape(0,-1,4,-2.5,4,-1),
            shape(0,-1,3,2.5,1.5,2.5), shape(0,-1,-4,0.5,-4,-1)
        ]),
        Puzzle("Watering Can", [
            box(-3,-1.5,5,5), shape(2,1,5,-2,6,-1,2,3.5),
            shape(-3,-1.5,-5.5,-1.5,-5.5,2.5,-3,2.5,-3,1.5,-4.5,1.5,-4.5,-0.5,-3,-0.5),
            box(-2.5,-3.5,1,2), box(0.5,-3.5,1,2), box(-2.5,-4.5,4,1)
        ]),
        Puzzle("Airplane", [
            shape(-5,-1,3,-1,5,0,3,1,-5,1),
            shape(-2,-1,-3,-4.5,-1,-4.5,2,-1), shape(-2,1,-3,4.5,-1,4.5,2,1),
            shape(-5,-1,-5,-2.5,-4,-2.5,-3,-1), shape(-5,1,-5,2.5,-4,2.5,-3,1)
        ]),
        Puzzle("Lighthouse", [
            shape(-2,3,-1,-1,1,-1,2,3), box(-1.5,-3,3,2), shape(-2,-3,0,-4.5,2,-3),
            shape(-1.5,-2,-5.5,-3,-5.5,-1), shape(1.5,-2,5.5,-3,5.5,-1), box(-3,3,6,1.5)
        ]),
        Puzzle("Swan", [
            shape(-5,0,3,0,2,3,-2,3), shape(-4,0,-4.5,-2.5,1,0),
            box(2,-3.5,1.5,5), box(2,-4,3,1.5), shape(5,-4,6,-2.5,5,-2.5),
            box(-5,3.5,10,1)
        ]),
        Puzzle("Pagoda", [
            box(-3,1,6,3), shape(-5,1,-2,-1,2,-1,5,1), box(-2,-2.5,4,1.5),
            shape(-4,-2.5,0,-4.5,4,-2.5), box(-4,3.5,8,1)
        ])
    ]
}
