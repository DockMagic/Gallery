import Foundation
import Combine
import DockMagicKit

func number(_ text: String) -> Int? {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard s.allSatisfy({ $0.isNumber }), let n = Int(s), (1...999999999).contains(n) else { return nil }
    return n
}
struct Instruction: Codable, Identifiable {
    var id = UUID()
    var title = ""
    var interval = ""
    var start = ""
    func applies(_ row: Int) -> Bool {
        guard let step = number(interval), let first = number(start), row >= first else { return false }
        return (row-first) % step == 0
    }
}
struct KnitProject: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var target = ""
    var rules: [Instruction] = []
    var done = 0
    var repeats: Int? = 0
    var days: [String:Int]? = [:]
    var total: Int { number(target) ?? 0 }
    var finished: Bool { done == total }
    var row: Int { min(done+1,total) }
    var problem: String? {
        if name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return "Give your project a name." }
        if total == 0 { return "Enter 1 to 999,999,999 whole rows." }
        if !(0...total).contains(done) { return "Keep at least as many rows as you’ve finished." }
        for r in rules {
            guard !r.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                  number(r.interval) != nil, let first = number(r.start), first <= total else {
                return "Each instruction needs a name, a positive interval and a first row within the project."
            }
        }
        return nil
    }
    static func key(_ date: Date, _ cal: Calendar) -> String {
        let d = cal.dateComponents([.year,.month,.day], from:date)
        return "\(d.year ?? 0)-\(d.month ?? 0)-\(d.day ?? 0)"
    }
    static func window(_ date: Date, _ cal: Calendar) -> [String] {
        (0..<14).compactMap { cal.date(byAdding:.day,value: -$0,to:date).map { key($0,cal) } }
    }
    mutating func step(_ forward: Bool, at date: Date = Date(), calendar: Calendar = .current) {
        guard forward ? !finished : done > 0 else { return }
        let delta = forward ? 1 : -1
        done += delta
        let keys = Self.window(date,calendar)
        var log = (days ?? [:]).filter { keys.contains($0.key) }
        log[Self.key(date,calendar),default:0] += delta
        days = log
    }
    mutating func repeatStep(_ forward: Bool) {
        repeats = max(0,min(999999999,(repeats ?? 0)+(forward ? 1 : -1)))
    }
    func pace(_ date: Date, calendar: Calendar = .current) -> Double {
        let net = Self.window(date,calendar).reduce(0.0) { $0 + Double(days?[$1] ?? 0) }
        return max(0,net/14)
    }
    func finish(_ date: Date, calendar: Calendar = .current) -> Date? {
        let rate = pace(date,calendar:calendar)
        guard rate > 0, !finished else { return nil }
        let count = ceil(Double(total-done)/rate)
        guard count <= 365000 else { return nil }
        return calendar.date(byAdding:.day,value:Int(count),to:date)
    }
}
struct Basket: Codable {
    var projects: [KnitProject] = []
    var index = 0
    var draft: KnitProject?
    var version: Int? = 1
    var current: KnitProject? { projects.indices.contains(index) ? projects[index] : nil }
    mutating func commit() {
        guard var p = draft else { return }
        if let i = projects.firstIndex(where: {$0.id == p.id}) {
            p.done = projects[i].done
            p.days = projects[i].days
            p.repeats = projects[i].repeats
            guard p.problem == nil else { return }
            projects[i] = p
            index = i
        } else {
            guard p.problem == nil else { return }
            index = projects.count
            projects.append(p)
        }
        draft = nil
    }
    func encoded() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func read(_ raw: String) throws -> Basket {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        var b: Basket
        if let legacy = try? decoder.decode([KnitProject].self,from:data) {
            b = Basket(projects:legacy)
        } else { b = try decoder.decode(Basket.self,from:data) }
        guard (b.version ?? 1) == 1, Set(b.projects.map(\.id)).count == b.projects.count,
              b.projects.allSatisfy({ $0.problem == nil && (0...999999999).contains($0.repeats ?? 0) &&
                  ($0.days ?? [:]).values.allSatisfy { (-999999999...999999999).contains($0) } })
        else { throw CocoaError(.fileReadCorruptFile) }
        if b.current == nil { b.index = 0 }
        b.version = 1
        return b
    }
}

final class TallyStore: ObservableObject {
    static let shared = TallyStore()
    @Published var ready = false
    @Published var failed = false
    @Published var basket = Basket() {
        didSet { if ready && !preview { save() } }
    }
    private let preview: Bool
    private let key = "row-tally"
    private var listener: AnyCancellable?
    private var pending = false
    private var saving = false
    init(preview: Bool = false) {
        self.preview = preview
        guard !preview else { return }
        listener = DM.tileActions.filter { $0.widget == "row-tally" && $0.action == "plus" }
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.change { $0.step(true) } }
        Task { await load() }
    }
    func change(_ action: (inout KnitProject)->Void) {
        guard ready, var p = basket.current else { return }
        action(&p)
        let i = basket.index
        basket.projects[i] = p
        if basket.draft?.id == p.id { basket.draft?.done = p.done }
    }
    @MainActor func load() async {
        failed = false
        do {
            if let raw = try await DM.storageGet(key) { basket = try Basket.read(raw) }
            ready = true
        } catch { failed = true }
    }
    func save() {
        pending = true
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while pending {
                pending = false
                do {
                    let raw = try basket.encoded()
                    try await DM.storageSet(key,raw)
                    failed = false
                } catch { failed = true }
            }
        }
    }
}
