import Foundation
import DockMagicKit
import Combine

struct Beam {
    let left: Int
    let right: Int
    func moment(_ a: Int, _ b: Int) -> Int { b * right - a * left }
    // A restoring spring supplies K sin(theta) against the load moment M cos(theta).
    func angle(_ a: Int, _ b: Int, stiffness: Double) -> Double {
        atan(Double(moment(a,b)) / stiffness)
    }
}

struct OldDesign {
    let top: Beam
    let lower: [Beam]
    let weights: [Int]
    static let assignments = [
        [0,1,2,3],[2,0,3,1],[3,1,2,0],[1,3,0,2],
        [2,1,0,3],[0,3,2,1],[3,2,0,1],[1,0,3,2],
        [0,2,1,3],[1,3,2,0],[3,0,1,2],[2,3,1,0],
        [1,2,3,0],[0,3,1,2],[2,0,1,3],[3,1,0,2]
    ]
    static let designs: [OldDesign] = {
        var choices: [(Beam,Int,Int)] = []
        for l in 1...3 {
            for r in 1...3 where l != r {
                for a in 1...9 where a*l % r == 0 && a*l/r <= 9 {
                    choices.append((Beam(left:l,right:r),a,a*l/r))
                }
            }
        }
        var result = [OldDesign]()
        for t in [Beam(left:3,right:3),Beam(left:3,right:4),Beam(left:4,right:3)] {
            for (x,a,b) in choices {
                for (y,c,d) in choices where t.moment(a+b,c+d) == 0 && Set([a,b,c,d]).count == 4 {
                    result.append(OldDesign(top:t,lower:[x,y],weights:[a,b,c,d]))
                }
            }
        }
        return result
    }()
    static func make(_ level:Int) -> OldDesign {
        let n = min(designs.count,max(1,level)) - 1
        let i = (n * 37) % max(1,designs.count)
        if designs.indices.contains(i) {
            let design = designs[i]
            let order = assignments[n % assignments.count]
            return OldDesign(top:design.top,lower:design.lower,weights:order.map { design.weights[$0] })
        }
        return OldDesign(top:Beam(left:3,right:3),lower:[Beam(left:1,right:2),Beam(left:1,right:3)], weights:[8,4,9,3])
    }
}

struct Puzzle {
    // Each block of eight hooks runs from -4 through -1, then +1 through +4.
    static func hook(_ row:Int,_ distance:Int) -> Int {
        guard (0...3).contains(row), (-4...4).contains(distance), distance != 0 else { return -1 }
        return row*8 + distance + (distance < 0 ? 4 : 3)
    }
    static func distance(_ hook:Int) -> Int { hook%8 - (hook%8 < 4 ? 4 : 3) }
    let anchors:[Int]
    let weights:[Int]
    let solution:[Int]
    var rods:Int { anchors.count+1 }
    var available:[Int] { (0..<rods*8).filter { !anchors.contains($0) } }

    // Build pairs from equal moments, then counterbalance the branch totals.
    static let designs:[Puzzle] = {
        var list = [Puzzle]()
        func build(_ left:(Int,Int,Int),_ right:(Int,Int,Int)? = nil,
                   counter:Int = 0, nested:Int = 0, mirror:Bool = false) {
            let sign = mirror ? -1 : 1
            func slot(_ row:Int,_ d:Int) -> Int { hook(row,d*sign) }
            var anchors = [slot(0,-3)]
            var pieces = [(Int,Int)]()
            func pair(_ row:Int,_ spec:(Int,Int,Int)) -> Int {
                let (l,r,moment) = spec
                let a = moment/l, b = moment/r
                pieces += [(a,slot(row,-l)),(b,slot(row,r))]
                return a+b
            }
            if right != nil { anchors.append(slot(0,3)) }
            var total = pair(nested == 0 ? 1 : 3,left)
            if nested != 0 {
                anchors.append(slot(1,1))
                let mass = total/nested
                pieces.append((mass,slot(1,-nested)))
                total += mass
            }
            if let right { total -= pair(2,right) }
            if counter > 0 { pieces.append((total*3/counter,slot(0,counter))) }
            // Repeatable shuffle keeps saved piece identities stable.
            var seed = list.count+13
            for i in (1..<pieces.count).reversed() {
                seed = (seed*137+79)%997
                pieces.swapAt(i,seed%(i+1))
            }
            list.append(Puzzle(anchors:anchors,weights:pieces.map { $0.0 },solution:pieces.map { $0.1 }))
        }
        build((1,3,3),counter:3)
        build((1,4,4),counter:3,mirror:true)
        build((1,3,3),counter:2)
        build((2,4,16),counter:4,mirror:true)
        build((1,4,4),(2,3,6))
        build((1,3,9),(2,4,16),mirror:true)
        build((1,4,8),(2,3,12))
        build((3,2,6),(1,4,4))
        build((1,3,6),(1,4,4),counter:1)
        build((1,4,8),(3,4,12),counter:1,mirror:true)
        build((2,4,12),(2,4,4),counter:2)
        build((3,4,12),(2,4,4),counter:2,mirror:true)
        build((2,4,16),(2,4,4),counter:4,nested:4)
        build((1,4,8),(3,4,12),counter:4,nested:2,mirror:true)
        build((2,3,12),(2,4,4),counter:4,nested:2)
        build((1,4,8),(2,4,12),counter:2,nested:2,mirror:true)
        return list
    }()
    static func make(_ level:Int, legacy:Bool = false) -> Puzzle {
        let index = min(designs.count,max(1,level))-1
        if !legacy { return designs[index] }
        let old = OldDesign.make(index+1)
        let ends = [hook(1,-old.lower[0].left),hook(1,old.lower[0].right),
                    hook(2,-old.lower[1].left),hook(2,old.lower[1].right)]
        return Puzzle(anchors:[hook(0,-old.top.left),hook(0,old.top.right)],
                      weights:old.weights,solution:OldDesign.assignments[index].map { ends[$0] })
    }
}

struct Mobile: Codable, Equatable {
    var level:Int
    var places:[Int]
    var legacy:Bool
    init(level:Int = 1,places:[Int]? = nil,legacy:Bool = false) {
        self.level = level
        self.legacy = legacy
        self.places = places ?? Array(repeating:-1,count:Puzzle.make(level,legacy:legacy).weights.count)
    }
    var puzzle:Puzzle { Puzzle.make(level,legacy:legacy) }
    var valid:Bool {
        let p = puzzle, used = places.filter { $0 != -1 }
        return (1...Puzzle.designs.count).contains(level) && places.count == p.weights.count &&
            used.allSatisfy { p.available.contains($0) } && Set(used).count == used.count
    }
    var loads: [(mass:Int,moment:Int)] {
        let p = puzzle
        var result = Array(repeating:(mass:0,moment:0),count:p.rods)
        guard valid else { return result }
        func add(_ mass:Int,_ h:Int) {
            result[h/8].mass += mass
            result[h/8].moment += mass*Puzzle.distance(h)
        }
        for (i,h) in places.enumerated() where h >= 0 { add(p.weights[i],h) }
        for i in p.anchors.indices.reversed() { add(result[i+1].mass,p.anchors[i]) }
        return result
    }
    var angles:[Double] {
        loads.enumerated().map { i,load in
            let limit = i == 0 ? 0.087 : (puzzle.rods == 4 ? 0.082 : 0.15)
            return limit*atan(Double(load.moment)/(i == 0 ? 16 : 9))*2 / .pi
        }
    }
    var balancedCount:Int { loads.filter { $0.mass > 0 && $0.moment == 0 }.count }
    var solved:Bool { valid && !places.contains(-1) && balancedCount == puzzle.rods }
    mutating func move(_ id:Int,to hook:Int) {
        guard valid,places.indices.contains(id),hook == -1 || puzzle.available.contains(hook) else { return }
        if hook >= 0,let other = places.firstIndex(of:hook) { places[other] = places[id] }
        places[id] = hook
    }
}

private struct OldBoard:Decodable {
    let level:Int
    let places:[Int]
    func migrated() -> Mobile? {
        guard (1...16).contains(level),places.count == 4,places.allSatisfy({ (-1...3).contains($0) }) else { return nil }
        let p = Puzzle.make(level,legacy:true)
        let ends = p.solution.sorted()
        let m = Mobile(level:level,places:places.map { $0 < 0 ? -1 : ends[$0] },legacy:true)
        return m.valid ? m : nil
    }
}
private struct OldBook:Decodable {
    let version:Int
    let board:OldBoard
    let last:OldBoard?
}

struct ProgressBook: Codable, Equatable {
    var version = 2
    var board = Mobile()
    var last:Mobile?
    var valid:Bool { version == 2 && board.valid && (last?.solved ?? true) }
    static func read(_ raw:String?) -> ProgressBook? {
        guard let raw else { return ProgressBook() }
        let data = Data(raw.utf8), decoder = JSONDecoder()
        if let book = try? decoder.decode(Self.self,from:data), book.valid { return book }
        if let old = try? decoder.decode(OldBook.self,from:data),old.version == 1,let board = old.board.migrated() {
            let last = old.last?.migrated()
            guard old.last == nil || last?.solved == true else { return nil }
            return ProgressBook(board:board,last:last)
        }
        if let old = try? decoder.decode(OldBoard.self,from:data),let m = old.migrated() {
            return ProgressBook(board:m,last:m.solved ? m : nil)
        }
        return nil
    }
    func encoded() -> String? {
        guard valid,let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    mutating func place(_ id:Int,_ hook:Int) {
        board.move(id,to:hook)
        if board.solved { last = board }
    }
    mutating func advance() {
        guard board.solved else { return }
        board = Mobile(level:board.level % Puzzle.designs.count + 1)
    }
}
final class Studio: ObservableObject {
    static let shared = Studio()
    enum Phase { case loading, ready, failed, unsaved }
    @Published private(set) var book = ProgressBook()
    @Published private(set) var phase = Phase.loading
    @Published private(set) var previous: ProgressBook?
    private let key = "mobile-poise.progress"
    private var writing = false
    private init() { reload() }
    func reload() {
        phase = .loading
        Task { @MainActor in
            do {
                if let saved = ProgressBook.read(try await DM.storageGet(key)) {
                    book = saved
                    phase = .ready
                } else { phase = .failed }
            } catch { phase = .failed }
        }
    }
    func commit(_ next:ProgressBook, undo:Bool = false) {
        guard phase == .ready, next.valid, next != book else { return }
        previous = undo ? nil : book
        book = next
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            do {
                repeat {
                    let snapshot = book
                    guard let value = snapshot.encoded() else { phase = .unsaved; return }
                    try await DM.storageSet(key,value)
                    if snapshot == book { break }
                } while true
                phase = .ready
            } catch { phase = .unsaved }
        }
    }
}
