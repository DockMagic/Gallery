import Foundation

// The tray and the saved drawing use the same coordinates at every display scale.
struct Point: Codable, Equatable {
    var x, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    static func + (a: Self, b: Self) -> Self { Point(a.x+b.x, a.y+b.y) }
    static func - (a: Self, b: Self) -> Self { Point(a.x-b.x, a.y-b.y) }
    static func * (a: Self, b: Double) -> Self { Point(a.x*b,a.y*b) }
    var length: Double { hypot(x,y) }
    var unit: Self { length < 0.00001 ? Point(1,0) : self * (1/length) }
    var perpendicular: Self { Point(-y,x) }
    var cg: CGPoint { CGPoint(x:x,y:y) }
    func inset(_ d: Double) -> Self {
        Point(min(600-d,max(d,x)),min(400-d,max(d,y)))
    }
}

struct Stone: Codable, Equatable, Identifiable {
    static let sizes: [Double] = [46,21,34,26,37]
    var id: Int
    var center: Point
    var radius: Double { Self.sizes[id] }
    var frame: CGRect {
        let side = radius * 140/39
        return CGRect(x:center.x-side/2,y:center.y-side/2,width:side,height:side)
    }

    // Expand a small disk into an island. Retain some space between neighbouring teeth.
    func divert(_ p: Point) -> Point {
        let delta = p-center, d = delta.length, limit = radius*2.3
        guard d < limit else { return p }
        let t = 1-d/limit
        return center + delta.unit * (d+(radius+3)*t*t)
    }
}

struct Stroke: Codable, Equatable {
    let teeth: Int
    var points: [Point]
    var closed = false
    static let pitch = 11.0
    mutating func extend(to p: Point, final: Bool = false) {
        guard let last = points.last else { points = [p]; return }
        let delta = p-last, d = delta.length
        guard d >= (final ? 0.4 : 3.8) else { return }
        let steps = max(1,Int(ceil(d/6)))
        for i in 1...steps {
            points.append(last + delta * (Double(i)/Double(steps)))
        }
    }

    func tracks(around stones: [Stone]) -> [[Point]] {
        let count = points.count
        guard count > 1 else { return [] }
        func at(_ i: Int) -> Point {
            points[closed ? (i+count*3)%count : min(count-1,max(0,i))]
        }
        var paths = [[Point]](repeating: [],count: teeth)
        for i in 0..<count {
            let p = (at(i-1)+at(i)*2+at(i+1))*0.25
            let normal = (at(i+2)-at(i-2)).unit.perpendicular
            for j in 0..<teeth {
                let offset = Double(j-teeth/2)*Self.pitch
                var q = p + normal*offset
                for s in stones { q = s.divert(q) }
                // When a tooth crosses the exact centre, follow the shorter arc
                // between the two projected points instead of drawing a chord.
                if let prev = paths[j].last, (prev-q).length > 9 {
                    for s in stones {
                        let a = prev-s.center, b = q-s.center
                        guard max(a.length,b.length) < s.radius+14 else { continue }
                        let start = atan2(a.y,a.x)
                        let turn = atan2(a.x*b.y-a.y*b.x,a.x*b.x+a.y*b.y)
                        let n = max(1,Int(ceil(abs(turn)*s.radius/4)))
                        for k in 1..<n {
                            let f = Double(k)/Double(n)
                            let angle = start+turn*f
                            let r = a.length*(1-f)+b.length*f
                            paths[j].append(s.center+Point(cos(angle),sin(angle))*r)
                        }
                        break
                    }
                }
                paths[j].append(q)
            }
        }
        return paths
    }
}

struct Garden: Codable, Equatable {
    var stones: [Stone] = []
    var strokes: [Stroke] = []
    static let starter: Garden = {
        var g = Garden(stones: [Stone(id:0,center:Point(168,140)),
                                Stone(id:2,center:Point(415,266)),
                                Stone(id:1,center:Point(466,236))])
        func ring(_ center:Point,_ radius:Double,_ teeth:Int) -> Stroke {
            let points = (0..<120).map { i -> Point in
                let t = Double(i)*Double.pi/60
                return center+Point(cos(t),sin(t))*(radius+0.85*sin(t*3))
            }
            return Stroke(teeth:teeth,points:points,closed:true)
        }
        g.strokes = [ring(Point(168,140),79,5),ring(Point(433,255),79,3)]
        let wave = stride(from:-30,through:630,by:4).map { i -> Point in
            let t = (Double(i)-142)*Double.pi/306
            return Point(Double(i),205+79*cos(t))
        }
        g.strokes.append(Stroke(teeth:5,points:wave))
        return g
    }()

    func hit(_ p: Point) -> Int? {
        stones.firstIndex { ($0.center-p).length <= $0.radius+3 }
    }
    func fits(_ s: Stone) -> Bool {
        s.center == s.center.inset(s.radius+4) && stones.allSatisfy {
            $0.id == s.id || ($0.center-s.center).length >= $0.radius+s.radius+4
        }
    }
    @discardableResult mutating func add(at p: Point) -> Bool {
        guard let id = [2,1,0,3,4].first(where: { i in !stones.contains { $0.id == i } }) else { return false }
        let s = Stone(id:id,center:p.inset(Stone.sizes[id]+4))
        guard fits(s) else { return false }
        stones.append(s)
        return true
    }
    mutating func move(_ index: Int, to p: Point) {
        var s = stones[index]
        s.center = p.inset(s.radius+4)
        if fits(s) { stones[index] = s }
    }
    mutating func lay(_ stroke: Stroke) {
        guard stroke.points.count >= 2 else { return }
        strokes.append(stroke)
        var total = strokes.reduce(0) { $0+$1.points.count }
        while total > 10000 || strokes.count > 160 {
            total -= strokes.removeFirst().points.count
        }
    }
    var valid: Bool {
        guard Set(stones.map(\.id)).count == stones.count,
              stones.allSatisfy({ Stone.sizes.indices.contains($0.id) }),
              stones.allSatisfy(fits), strokes.count <= 160,
              strokes.reduce(0, { $0+$1.points.count }) <= 10000 else { return false }
        return strokes.allSatisfy { s in
            [1,3,5].contains(s.teeth) && s.points.count >= 2 && s.points.allSatisfy {
                (-40...640).contains($0.x) && (-40...440).contains($0.y)
            }
        }
    }
}

struct CollectionState: Codable, Equatable {
    var garden = Garden.starter
    var favorites: [Garden] = []
    var tool = 3
    mutating func keep() {
        guard favorites.count < 4, !favorites.contains(garden) else { return }
        favorites.append(garden)
    }
    static func read(_ data: Data) throws -> Self {
        let value = try JSONDecoder().decode(Self.self,from:data)
        guard [0,1,3,5].contains(value.tool), value.favorites.count <= 4,
              value.garden.valid, value.favorites.allSatisfy(\.valid) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return value
    }
}
