import SwiftUI
import DockMagicKit
import Combine

struct Line {
    let a: Int, b: Int
    func samples(_ p: [CGPoint], swing: CGFloat = 0) -> [CGPoint] {
        let u = p[a], v = p[b]
        let sag = min(9, hypot(u.x-v.x,u.y-v.y)*0.042)
        return (0...10).map { i in
            let t = CGFloat(i)/10
            let bend = 4*t*(1-t)
            return CGPoint(x:u.x+(v.x-u.x)*t+swing*bend, y:u.y+(v.y-u.y)*t+(sag+swing*0.6)*bend)
        }
    }
    static func intersects(_ a: CGPoint,_ b: CGPoint,_ c: CGPoint,_ d: CGPoint) -> Bool {
        func side(_ x: CGPoint,_ y: CGPoint,_ z: CGPoint) -> CGFloat {
            (y.x-x.x)*(z.y-x.y)-(y.y-x.y)*(z.x-x.x)
        }
        guard max(a.x,b.x) >= min(c.x,d.x), max(c.x,d.x) >= min(a.x,b.x),
              max(a.y,b.y) >= min(c.y,d.y), max(c.y,d.y) >= min(a.y,b.y) else { return false }
        return side(a,b,c)*side(a,b,d) <= 0 && side(c,d,a)*side(c,d,b) <= 0
    }
}
struct RoundState: Codable {
    var points: [CGPoint]
    var moves = 0
    var best: Int?
    var lines: [Line] {
        let n = points.count
        var result = (0..<n).map { Line(a:$0,b:($0+1)%n) }
        for i in stride(from:0,through:n-3,by:3) { result.append(Line(a:i,b:i+2)) }
        return result
    }
    func conflicts() -> (Set<Int>,Int) {
        let edges = lines, paths = edges.map { $0.samples(points) }
        var bad = Set<Int>(), count = 0
        for i in edges.indices {
            for j in 0..<i {
                let x = edges[i], y = edges[j]
                let shared = x.a == y.a || x.a == y.b ? x.a : (x.b == y.a || x.b == y.b ? x.b : -1)
                pair: for k in 1...10 {
                    for l in 1...10 {
                        if shared >= 0 && k == (shared == x.a ? 1 : 10) && l == (shared == y.a ? 1 : 10) { continue }
                        if Line.intersects(paths[i][k-1],paths[i][k],paths[j][l-1],paths[j][l]) {
                            bad.insert(i); bad.insert(j); count += 1
                            break pair
                        }
                    }
                }
            }
        }
        return (bad,count)
    }
    static func ring(_ n:Int) -> [CGPoint] {
        (0..<n).map { i in
            let t = Double(i)*2*Double.pi/Double(n)-1.78
            return CGPoint(x:242+185*cos(t),y:186+141*sin(t))
        }
    }
    init(_ n:Int, seed:Int) {
        points = Self.ring(n)
        var s = seed
        for i in (1..<n).reversed() {
            s = (s*48271)%2147483647
            points.swapAt(i,s%(i+1))
        }
        if conflicts().1 == 0 { points = Self.ring(n); points.swapAt(1,3) }
    }
    static func clamp(_ p:CGPoint) -> CGPoint {
        CGPoint(x:max(34,min(450,p.x)),y:max(34,min(338,p.y)))
    }
    mutating func move(_ i:Int, to p:CGPoint) {
        let q = Self.clamp(p)
        guard points.indices.contains(i), hypot(points[i].x-q.x,points[i].y-q.y)>2,
              !points.indices.contains(where:{ $0 != i && hypot(points[$0].x-q.x,points[$0].y-q.y)<42 }) else { return }
        points[i] = q
        moves += 1
        if conflicts().1 == 0 { best = min(best ?? moves,moves) }
    }
}
struct Logbook: Codable {
    static func date(_ now: Date = Date(), zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let d = cal.dateComponents([.year,.month,.day],from:now)
        return d.year!*10000+d.month!*100+d.day!
    }
    var day = date()
    var level = 1
    var games = [Int:RoundState]()
    var number: Int { level == 0 ? 5+day%11 : level+4 }
    var fresh: RoundState { RoundState(number,seed:level == 0 ? day : level*317) }
    var game: RoundState {
        get { games[level] ?? fresh }
        set { games[level] = newValue }
    }
    var cleared: Bool { games[0]?.best != nil }
    mutating func roll(_ today:Int) {
        if day != today { day = today; games[0] = nil }
    }
    mutating func reset() {
        var r = fresh
        r.best = game.best
        game = r
    }
    static func parse(_ raw:String) throws -> Logbook {
        let book = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard (0...11).contains(book.level), (10000101...99991231).contains(book.day),
              book.games.allSatisfy({ key,r in
                  (0...11).contains(key) && r.points.count == (key == 0 ? 5+book.day%11 : key+4)
                  && (0...100000000).contains(r.moves) && (r.best ?? 1)>0
                  && r.points.allSatisfy { RoundState.clamp($0) == $0 }
              }) else { throw CocoaError(.coderReadCorrupt) }
        return book
    }
}
final class Harbor: ObservableObject {
    static let shared = Harbor()
    @Published var book = Logbook()
    @Published var ready = false
    @Published var error = false
    private var pending: Task<Void,Never>?
    private var midnight: AnyCancellable?
    init() {
        midnight = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in self?.checkDay() }
        Task { await load() }
    }
    @MainActor func load() async {
        do {
            if let raw = try await DM.storageGet("logbook") { book = try Logbook.parse(raw) }
            ready = true
            error = false
            checkDay()
        } catch { self.error = true }
    }
    func checkDay() {
        if ready && book.day != Logbook.date() { book.roll(Logbook.date()); save() }
    }
    func save() {
        guard ready, let data = try? JSONEncoder().encode(book) else { return }
        let previous = pending
        pending = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet("logbook",String(decoding:data,as:UTF8.self)); self.error = false }
            catch { self.error = true }
        }
    }
}
