import SwiftUI
import DockMagicKit

struct Garden: Codable, Equatable {
    var n: Int
    var cells: [Int]
    var moves = 0
    var seconds = 0.0
    var root: Int { n*(n-1) }
    static func spin(_ x:Int)->Int { (x << 1) & 15 | (x >> 3) }
    func neighbor(_ i:Int,_ d:Int)->Int? {
        let j = i + [-n,1,n,-1][d]
        guard cells.indices.contains(j), abs(j%n-i%n)<=1 else { return nil }
        return j
    }
    func links(_ i:Int)->[(Int,Int)] {
        (0..<4).compactMap { d in
            guard cells[i] & (1<<d) != 0, let j = neighbor(i,d),
                  cells[j] & (1<<((d+2)%4)) != 0 else { return nil }
            return (j,d)
        }
    }
    // Incoming direction and distance in breadth-first order.
    func flow()->[(Int,Int,Int)] {
        var q = [(root,-1,0)], seen:Set<Int> = [root], k = 0
        while k < q.count {
            let (i,_,depth) = q[k]
            for (j,d) in links(i) where seen.insert(j).inserted {
                q.append((j,(d+2)%4,depth+1))
            }
            k += 1
        }
        return q
    }
    var won: Bool { flow().count == cells.count }
    var buds:[Int] { cells.indices.filter { $0 != root && cells[$0].nonzeroBitCount == 1 } }
    static func tree(_ n:Int, seed:Int)->Garden {
        var g = Garden(n:n,cells:Array(repeating:0,count:n*n))
        var state = UInt64(truncatingIfNeeded:seed)
        var frontier = [(Int,Int,Int)]()
        func add(_ i:Int) {
            for d in 0..<4 {
                if let j = g.neighbor(i,d), g.cells[j]==0 { frontier.append((i,j,d)) }
            }
        }
        add(g.root)
        while !frontier.isEmpty {
            state = state &* 6364136223846793005 &+ 1
            let (i,j,d) = frontier.remove(at:Int(state>>32)%frontier.count)
            if g.cells[j] != 0 { continue }
            g.cells[i] |= 1<<d
            g.cells[j] |= 1<<((d+2)%4)
            add(j)
        }
        return g
    }
    func scrambled()->Garden {
        var g = self
        repeat {
            for i in cells.indices where i != root {
                for _ in 0..<Int.random(in:0...3) { g.cells[i] = Self.spin(g.cells[i]) }
            }
        } while g.won
        return g
    }
    static func fresh(_ n:Int)->Garden { tree(n,seed:Int.random(in:1...Int.max)).scrambled() }
    mutating func turn(_ i:Int) {
        guard cells.indices.contains(i), cells[i] != 15, !won else { return }
        cells[i] = Self.spin(cells[i])
        moves += 1
    }
    var valid:Bool {
        (4...7).contains(n) && cells.count == n*n && cells.allSatisfy { (1...15).contains($0) }
        && cells.reduce(0){$0+$1.nonzeroBitCount} == 2*(n*n-1) && (0...100000000).contains(moves)
        && (0...1e10).contains(seconds)
    }
    var clock:String {
        let s = Int(seconds)
        return s < 3600 ? String(format:"%02d:%02d",s/60,s%60) : "\(s/3600)h \(s/60%60)m"
    }
    mutating func tick(_ delta:Double) {
        if delta > 0 && delta < 5 && moves > 0 && !won { seconds += delta }
    }
}

struct Book: Codable, Equatable {
    var game = Garden.fresh(4)
    var history:[Garden] = []
    var hidden = false
    mutating func play(_ i:Int) {
        guard !game.won else { return }
        game.turn(i)
        if game.won { history = Array(([game]+history).prefix(500)) }
    }
    var encoded:String { (try? JSONEncoder().encode(self)).flatMap { String(data:$0,encoding:.utf8) } ?? "" }
    static func read(_ raw:String)->Book? {
        guard let b = try? JSONDecoder().decode(Book.self,from:Data(raw.utf8)), b.game.valid,
              b.history.allSatisfy({$0.valid && $0.won}) else { return nil }
        return b
    }
}

@MainActor final class Shelf:ObservableObject {
    static let shared = Shelf()
    @Published var book = Book()
    @Published var ready = false
    @Published var error = false
    private var loading = false
    private var saving = false
    private var pending:String?
    func load() async {
        guard !ready && !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("gardens") {
                guard let b = Book.read(raw) else { error = true; return }
                book = b
            }
            error = false
            ready = true
        } catch { self.error = true }
    }
    func save() {
        guard ready else { return }
        pending = book.encoded
        guard !saving else { return }
        saving = true
        Task {
            while let raw = pending {
                pending = nil
                do { try await DM.storageSet("gardens",raw); error = false }
                catch { self.error = true }
            }
            saving = false
        }
    }
}
