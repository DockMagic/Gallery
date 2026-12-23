import Foundation
import CoreGraphics

struct PrintJob {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static func day(_ date: Date, in c: Calendar = calendar) -> Int {
        let parts = c.dateComponents([.year,.month,.day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return Int((utc.date(from: parts) ?? date).timeIntervalSince1970 / 86400)
    }
    static let names = ["Cherry circle","Lagoon square","Golden flower","Indigo diamond","Orange star","Green cross","Plum hexagon"]
    static let colors = [0xcb2940,0x008787,0xf2ad11,0x354fa2,0xef631c,0x468239,0x893c85]
    static let width = 180
    let day: Int
    let tray: [Int]
    let answer: [Int]
    let masks: [[Int]]
    let target: [Int]
    init(_ day: Int) {
        self.day = day
        let weekday = ((day % 7) + 10) % 7
        let count = [3,3,4,5,5,6,7][weekday]
        var seed = UInt64(truncatingIfNeeded: day)
        func next(_ bound: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int(seed >> 32) % bound
        }
        func shuffled(_ values: [Int]) -> [Int] {
            var a = values
            for i in a.indices { a.swapAt(i, i + next(a.count-i)) }
            return a
        }
        let positions = Array(shuffled(Array(0..<7)).prefix(count))
        tray = positions.sorted()
        let order = shuffled(positions)
        answer = order
        let start = Double(next(360)) * .pi / 180
        var paths = Array(repeating: [Int](), count: 7)
        let w = Self.width
        for (i,id) in positions.enumerated() {
            let angle = start + Double(i)*2*Double.pi/Double(count)
            let distance = count == 3 ? 0.188 : 0.217
            let cx = 0.5 + cos(angle)*distance, cy = 0.5 + sin(angle)*distance
            let turn = Double(next(60)-30) * .pi/180
            let dx = cos(turn), dy = sin(turn)
            let r = count == 3 ? 0.29 : 0.263
            for p in 0..<(w*w) {
                let x = ((Double(p%w)+0.5)/Double(w)-cx)/r
                let y = ((Double(p/w)+0.5)/Double(w)-cy)/r
                if Self.contains(id,x*dx-y*dy,x*dy+y*dx) { paths[id].append(p) }
            }
        }
        masks = paths
        target = Self.compose(paths, order)
    }
    static func contains(_ id: Int,_ x: Double,_ y: Double) -> Bool {
        let a = abs(x), b = abs(y)
        guard max(a,b)<=1 else { return false }
        switch id {
        case 0: return x*x+y*y<=1
        case 1: return max(a,b)<0.73
        case 2: return hypot(x,y)<0.895+0.105*cos(9*atan2(y,x))
        case 3: return a+b<=1
        case 4:
            let t = abs((atan2(x,-y)*5).remainder(dividingBy:2 * .pi))/5
            return hypot(x,y)*(cos(t)+1.45*sin(t))<=1
        case 5: return min(a,b)<0.39 && max(a,b)<0.9
        case 6: return b<0.866 && a+b*0.57735<=1
        default: return false
        }
    }
    static func compose(_ masks: [[Int]],_ order: [Int]) -> [Int] {
        var result = Array(repeating:-1,count:width*width)
        for id in order where masks.indices.contains(id) {
            for p in masks[id] { result[p] = id }
        }
        return result
    }
    func matches(_ order: [Int]) -> Bool {
        order.sorted() == tray && Self.compose(masks,order) == target
    }
}

struct Round: Codable {
    var order: [Int] = []
    var tries = 0
    func valid(_ job: PrintJob) -> Bool {
        tries >= 0 && order.count <= job.tray.count && Set(order).count == order.count &&
        order.allSatisfy(job.tray.contains) && (order.count < job.tray.count || tries > 0)
    }
    mutating func press(_ id: Int, on job: PrintJob) {
        guard job.tray.contains(id), !order.contains(id) else { return }
        order.append(id)
        if order.count == job.tray.count && tries < Int.max { tries += 1 }
    }
}
struct Ledger: Codable {
    var rounds: [Int:Round] = [:]
    var wins: Set<Int> = []
    var archived: [Int:Int]? = [:]
    func streak(_ day: Int) -> Int {
        var n = 0, d = day
        if !wins.contains(d), d > Int.min { d -= 1 }
        while wins.contains(d) {
            n += 1
            if d == Int.min { break }
            d -= 1
        }
        return n
    }
    mutating func record(_ round: Round, job: PrintJob) {
        guard round.valid(job), !wins.contains(job.day) else { return }
        rounds[job.day] = round
        if job.matches(round.order) { wins.insert(job.day) }
        if rounds.count > 40 {
            for key in rounds.keys.sorted().filter({$0 != job.day && wins.contains($0)}).prefix(rounds.count-40) {
                if wins.contains(key) {
                    if archived == nil { archived = [:] }
                    archived?[key] = rounds[key]?.tries
                } else { continue }
                rounds[key] = nil
            }
        }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw: String?) throws -> Ledger {
        guard let raw else { return Ledger() }
        let data = Data(raw.utf8)
        if let book = try? JSONDecoder().decode(Self.self,from:data) { return book }
        let old = try JSONDecoder().decode([Int:Round].self,from:data)
        var book = Ledger()
        for (day,round) in old {
            let job = PrintJob(day)
            guard round.valid(job) else { throw CocoaError(.fileReadCorruptFile) }
            book.record(round,job:job)
        }
        return book
    }
}
