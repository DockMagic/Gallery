import SwiftUI
import DockMagicKit

enum Light: Int, Codable {
    case white = 0, cyan, magenta, blue, yellow, green, red, black
    var name: String { ["White","Cyan","Magenta","Blue","Yellow","Green","Red","Black"][rawValue] }
    var letter: String { String(name.prefix(1)) }
    var tint: Color {
        [Color.white, Color(rgb:0x42edff),Color(rgb:0xff52cb),Color(rgb:0x538aff),
         Color(rgb:0xffdf43),Color(rgb:0x58f894),Color(rgb:0xff484a),Color.black][rawValue]
    }
    func through(_ gel: Light) -> Light { Light(rawValue:rawValue | gel.rawValue) ?? self }
}
extension Color {
    init(rgb: Int) {
        self.init(red:Double(rgb >> 16)/255, green:Double((rgb >> 8)&255)/255, blue:Double(rgb&255)/255)
    }
}
struct Gel: Codable, Equatable {
    let color: Light
    let span: Int
    static let kinds = [1,2].flatMap { n in [Light.cyan,.magenta,.yellow].map { Gel(color:$0,span:n) } }
}
struct Placement: Codable, Equatable {
    let kind, row, col: Int
    var copy:Int? = nil
    var gel: Gel { Gel.kinds.indices.contains(kind) ? Gel.kinds[kind] : Gel.kinds[0] }
    func covers(_ x:Int) -> Bool { x >= col && x < col + gel.span }
}
struct Stage: Codable, Equatable {
    // Lowercase starts a two-lamp strip. Its second cell is marked with a dash.
    static let scores = [
        "CMY/...", "CMY/M..", "CMY/MYC", "c-M/..Y", "m-Y/C.C",
        "y-CM/.MY.", "c-m-/MYYC", "m-CY/Cy-M", "y-m-/c-CY", "Cm-Y/y-c-",
        "c-Ym-/Ym-CY", "m-y-C/Yc-MY", "y-c-M/Cm-YC", "Mc-y-/y-m-C", "Cm-c-/y-Cm-",
        "c-m-y-/My-c-M", "y-Cm-Y/c-y-c-", "m-y-c-/Yc-m-Y", "Cy-m-C/m-c-y-", "c-Yy-M/m-c-MC",
        "m-Cy-M/Yy-m-C", "y-m-c-/Mc-y-M", "c-m-CY/Yy-Cm-", "My-c-M/c-m-y-", "y-c-m-/Cm-y-C"
    ]
    let level: Int
    let width: Int
    let solution: [Placement]
    var pieces: [Placement] = []
    static func make(_ level:Int) -> Stage {
        let score = scores.indices.contains(level) ? scores[level] : "c-m-y-/My-c-M"
        let rows = score.split(separator:"/")
        var answer = [Placement]()
        for (r,line) in rows.enumerated() {
            for (x,s) in line.enumerated() {
                if let k = Array("CMYcmy").firstIndex(of:s) {
                    answer.append(Placement(kind:k,row:r,col:x))
                }
            }
        }
        return Stage(level:scores.indices.contains(level) ? level : 0,width:rows.first?.count ?? 3,solution:answer)
    }
    static func randomStage() -> Stage {
        let width = 6
        let singleLamps = Set((0..<width).shuffled().prefix(2))
        let bridge = Int.random(in:0..<(width-1))
        var answer = [Placement]()
        for r in 0...1 {
            var x = 0
            while x < width {
                if r == 1 && singleLamps.contains(x) {
                    x += 1
                    continue
                }
                // Reserve a pair on the full row. Never bridge over a gap on the second row.
                let canSpan = x+1 < width && (r == 0 ? x+1 != bridge : !singleLamps.contains(x+1))
                let wide = canSpan && ((r == 0 && x == bridge) || Bool.random())
                let options = Gel.kinds.indices.filter { k in
                    Gel.kinds[k].span == (wide ? 2 : 1) && !answer.contains { p in
                        p.gel.color == Gel.kinds[k].color && (p.covers(x) || (wide && p.covers(x+1)))
                    }
                }
                let k = options.randomElement() ?? 0
                answer.append(Placement(kind:k,row:r,col:x))
                x += Gel.kinds[k].span
            }
        }
        return Stage(level:25,width:width,solution:answer)
    }
    var title:String { level == 25 ? "Random" : "Level \(level+1)" }
    func light(_ x:Int, target:Bool = false) -> Light {
        (target ? solution : pieces).filter{$0.covers(x)}.reduce(Light.white){$0.through($1.gel.color)}
    }
    var matches:Int { (0..<width).filter{light($0) == light($0,target:true)}.count }
    var won:Bool { width > 0 && matches == width }
    func left(_ k:Int) -> Int { solution.filter{$0.kind == k}.count - pieces.filter{$0.kind == k}.count }
    func valid(_ p:Placement) -> Bool {
        Gel.kinds.indices.contains(p.kind) && (0...1).contains(p.row) && p.col >= 0 && p.col <= width-p.gel.span &&
        !pieces.contains{$0.row == p.row && ($0.covers(p.col) || p.covers($0.col))}
    }
    mutating func place(_ p:Placement) -> Bool {
        guard valid(p), left(p.kind)>0 else { return false }
        var fitted = p
        let used = pieces.filter{$0.kind == p.kind}.compactMap(\.copy)
        let count = solution.filter{$0.kind == p.kind}.count
        guard let free = (0..<count).first(where:{!used.contains($0)}) else { return false }
        if let copy = p.copy {
            guard (0..<count).contains(copy), !used.contains(copy) else { return false }
        } else { fitted.copy = free }
        pieces.append(fitted)
        return true
    }
    var saved:String? { (try? JSONEncoder().encode(self)).flatMap{String(data:$0,encoding:.utf8)} }
    static func read(_ raw:String) -> Stage? {
        guard let s = try? JSONDecoder().decode(Stage.self,from:Data(raw.utf8)),
              (0...25).contains(s.level), (3...6).contains(s.width), (1...12).contains(s.solution.count),
              s.level == 25 || (make(s.level).solution == s.solution && make(s.level).width == s.width) else { return nil }
        var check = Stage(level:s.level,width:s.width,solution:s.solution)
        for p in s.solution { guard check.place(p) else { return nil } }
        guard (0..<s.width).allSatisfy({check.light($0) != .white}) else { return nil }
        check.pieces = []
        for p in s.pieces { guard check.place(p) else { return nil } }
        return check
    }
    static var example:Stage {
        var s = make(6)
        for p in s.solution.prefix(4) { _ = s.place(p) }
        return s
    }
}

@MainActor final class Rig: ObservableObject {
    static let shared = Rig()
    @Published var history = [[Placement]]()
    @Published var stage:Stage?
    @Published var failed = false
    @Published var loading = true
    @Published var unsaved = false
    private var previous:String?
    private var pending:Task<Void,Never>?
    let key = "filter-beam.stage"
    init() { reload() }
    func reload() {
        loading = true
        Task {
            defer { loading = false }
            do {
                let raw = try await DM.storageGet(key) ?? ""
                stage = Stage.read(raw)
                failed = !raw.isEmpty && stage == nil
                previous = failed ? raw : nil
            } catch { failed = true }
        }
    }
    func update(_ next:Stage?) {
        guard let value = next?.saved ?? (next == nil ? "" : nil) else { return }
        stage = next
        failed = false
        let prior = pending
        pending = Task {
            await prior?.value
            do {
                if let previous {
                    try await DM.storageSet(key+".previous",previous)
                    self.previous = nil
                }
                try await DM.storageSet(key,value)
                unsaved = false
            } catch { unsaved = true }
        }
    }
}
