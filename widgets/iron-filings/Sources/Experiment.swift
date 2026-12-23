import SwiftUI
import DockMagicKit

struct Bar: Codable, Equatable {
    var x: Double
    var y: Double
    var angle: Double
    mutating func move(_ a: Double, _ b: Double) {
        guard a.isFinite, b.isFinite else { return }
        x = min(494,max(66,a))
        y = min(288,max(66,b))
    }
    mutating func rotate(_ radians: Double) {
        guard radians.isFinite else { return }
        angle = (angle + radians.truncatingRemainder(dividingBy: 2 * .pi)).truncatingRemainder(dividingBy: 2 * .pi)
    }
    func pole(_ sign: Double) -> CGPoint {
        CGPoint(x:x-52*sign*cos(angle),y:y-52*sign*sin(angle))
    }
    func contains(_ p: CGPoint) -> Bool {
        let a = p.x-x, b = p.y-y
        return abs(a*cos(angle)+b*sin(angle)) <= 64 && abs(b*cos(angle)-a*sin(angle)) <= 23
    }
}

struct Sheet: Equatable {
    var bars: [Bar] = []
    var lines = false
    var seed = 0
    var offsets:[UInt8]=[]
    static let demo = Sheet(bars:[Bar(x:173,y:144,angle:0.42), Bar(x:389,y:207,angle:-0.55)])
    mutating func add() {
        guard bars.count < 4 else { return }
        let spots = [Bar(x:280,y:177,angle:-0.32),Bar(x:118,y:104,angle:0.38),Bar(x:442,y:250,angle:0.38),Bar(x:118,y:250,angle:-0.38),Bar(x:442,y:104,angle:-0.38)]
        if let spot = spots.first(where:{ s in bars.allSatisfy{hypot($0.x-s.x,$0.y-s.y)>138} }) ?? spots.max(by:{ distance($0)<distance($1) }) { bars.append(spot) }
    }
    func distance(_ b:Bar)->Double { bars.map{hypot(b.x-$0.x,b.y-$0.y)}.min() ?? 0 }
    mutating func remove(_ index:Int) {
        if bars.indices.contains(index) { bars.remove(at:index) }
    }
    struct Record: Codable { var bars:[Bar]; var lines:Bool?; var seed:Int?; var settled:Data? }
    func saved() throws -> String {
        String(decoding:try JSONEncoder().encode(Record(bars:bars,lines:lines,seed:seed,settled:offsets.isEmpty ? nil:Data(offsets))),as:UTF8.self)
    }
    static func read(_ raw:String?) throws -> Sheet {
        guard let raw else { return Sheet() }
        let r = try JSONDecoder().decode(Record.self,from:Data(raw.utf8))
        guard r.bars.count <= 4 else { throw CocoaError(.fileReadCorruptFile) }
        return Sheet(bars:r.bars.map{ var b=$0; b.move(b.x,b.y); b.rotate(0); return b },lines:r.lines ?? false,seed:max(0,min(999999,r.seed ?? 0)),offsets:r.settled?.count == Bed.count*2 ? Array(r.settled ?? Data()):[])
    }
}

struct Field {
    var poles:[(CGPoint,Double)]
    init(_ bars:[Bar]) {
        poles = bars.flatMap{ [($0.pole(1),1.0),($0.pole(-1),-1.0)] }
    }
    func value(_ p:CGPoint)->CGPoint {
        var x=0.0, y=0.0
        for (q,s) in poles {
            let dx=p.x-q.x, dy=p.y-q.y
            let r2=dx*dx+dy*dy
            if r2 > 1e-12 {
                let k=s/(r2*sqrt(r2))
                x += dx*k
                y += dy*k
            }
        }
        return CGPoint(x:x,y:y)
    }
}

@MainActor final class Experiment: ObservableObject {
    static let shared = Experiment()
    var swivel=Swivel(Sheet())
    @Published var sheet = Sheet()
    @Published var state = "Loading"
    @Published var selected = 0
    @Published var undo: Bar?
    private var saving = false
    private var revision = 0
    func load() async {
        guard state == "Loading" || state == "Unavailable" else { return }
        state = "Loading"
        do {
            sheet = try Sheet.read(try await DM.storageGet("iron.sheet"))
            swivel=Swivel(sheet)
            state = ""
        } catch { state = "Unavailable" }
    }
    private init() { Task { await load() } }
    func change(reduce:Bool=false,_ edit:(inout Sheet)->Void) {
        guard state.isEmpty || state == "Unsaved" else { return }
        let old=sheet
        var next=old
        edit(&next)
        guard next != old else { return }
        if next.bars != old.bars || next.seed != old.seed {
            let fresh=next.seed != old.seed
            if fresh { next.offsets=[] }
            next.settle(from:old,bed:fresh ? Bed(next):swivel.end)
            swivel.update(next,at:ProcessInfo.processInfo.systemUptime,fresh:fresh,instant:reduce)
        }
        sheet=next
        revision &+= 1
        save()
    }
    func save() {
        guard !saving else { return }
        saving=true
        Task {
            defer { saving=false }
            while true {
                let current=revision
                do {
                    try await DM.storageSet("iron.sheet",try sheet.saved())
                    if !state.isEmpty { state="" }
                } catch { state="Unsaved"; return }
                if revision == current { return }
                try? await Task.sleep(for:.milliseconds(80))
            }
        }
    }
}
