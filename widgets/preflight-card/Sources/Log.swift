import Foundation
import Combine
import DockMagicKit

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
struct Step: Codable, Identifiable {
    static let phases = ["Before","During","After"]
    var id = UUID()
    var title: String
    var phase: String
    var required: Bool
    var tick = false
}
struct Record: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var version: String
    var note: String
    var seconds: Double
    var skipped: [String]
    var skippedIDs: [UUID]?
    var duration: String {
        guard seconds.isFinite, seconds >= 0 else { return "Unknown" }
        guard seconds < 864000000 else { return "10,000+ days" }
        let s = Int(seconds)
        if s >= 86400 { return "\(s/86400)d \(s/3600%24)h" }
        if s >= 3600 { return "\(s/3600)h \(s/60%60)m" }
        return s >= 60 ? "\(s/60)m \(s%60)s" : "\(s)s"
    }
    var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy · HH:mm"
        return f.string(from: date)
    }
}
struct Project: Codable, Identifiable {
    var id = UUID()
    var name: String
    var steps = [Step]()
    var started: Date?
    var friday: Bool?
    var version = ""
    var note = ""
    var history = [Record]()
    var draft: String?
    var renameDraft: String?
    var renameStep: UUID?
    var ranking: [(key:String,value:Int)] {
        var counts = [String:Int]()
        let labels = Dictionary(steps.map { ($0.id, $0.phase + " · " + $0.title) }, uniquingKeysWith: { a,_ in a })
        for r in history {
            for (i,label) in r.skipped.enumerated() {
                if let ids = r.skippedIDs, ids.indices.contains(i), let current = labels[ids[i]] {
                    counts[current,default:0] += 1
                } else { counts[label,default:0] += 1 }
            }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
    }
    func neighbor(_ id:UUID,_ up:Bool) -> Int? {
        guard !running, let i = steps.firstIndex(where:{$0.id == id}) else { return nil }
        if up { return steps.indices.last { $0 < i && steps[$0].phase == steps[i].phase } }
        return steps.indices.first { $0 > i && steps[$0].phase == steps[i].phase }
    }
    mutating func move(_ id:UUID,_ up:Bool) {
        guard let j = neighbor(id,up), let i = steps.firstIndex(where:{$0.id == id}) else { return }
        steps.swapAt(i,j)
    }
    var ordered: [Step] {
        Step.phases.flatMap { group in steps.filter { $0.phase == group } }
    }
    func available(_ id:UUID) -> Bool {
        guard running else { return false }
        for s in ordered {
            if s.id == id { return true }
            if s.required && !s.tick { return false }
        }
        return false
    }
    mutating func toggle(_ id:UUID) {
        guard available(id), let index = steps.firstIndex(where:{$0.id == id}) else { return }
        steps[index].tick.toggle()
    }
    var left: Int { steps.filter { $0.required && !$0.tick }.count }
    var running: Bool { started != nil }
    var ready: Bool { running && !steps.isEmpty && left == 0 }
    var skips: [String] {
        Step.phases.flatMap { phase in steps.filter { !$0.tick && $0.phase == phase }.map { phase + " · " + $0.title } }
    }
    var most: String? {
        let counts = Dictionary(uniqueKeysWithValues:ranking.map { ($0.key,$0.value) })
        guard let n = counts.values.max() else { return nil }
        return counts.filter { $0.value == n }.keys.sorted().joined(separator:", ") + "  (\(n)×)"
    }
    mutating func add(_ title:String, _ phase:String, _ required:Bool) {
        let t = title.clean
        guard !running, steps.count < 99, !t.isEmpty, t.utf8.count <= 240,
              Step.phases.contains(phase), !steps.contains(where: {$0.phase == phase && $0.title.lowercased() == t.lowercased()}) else { return }
        steps.append(Step(title:t,phase:phase,required:required))
        draft = nil
    }
    static func warn(_ date:Date, _ calendar:Calendar = .current) -> Bool {
        calendar.component(.weekday, from:date) == 6 && (12..<18).contains(calendar.component(.hour,from:date))
    }
    mutating func start(_ now:Date) {
        guard !running, !steps.isEmpty else { return }
        for i in steps.indices { steps[i].tick = false }
        started = now
        friday = Self.warn(now)
    }
    mutating func finish(_ now:Date) {
        guard let start = started, ready, !version.clean.isEmpty, version.utf8.count <= 100, note.utf8.count <= 4000 else { return }
        history.insert(Record(date:now, version:version.clean,note:note,seconds:max(0,now.timeIntervalSince(start)),skipped:skips, skippedIDs:ordered.filter { !$0.tick }.map(\.id)),at:0)
        started = nil
        version = ""
        note = ""
        friday = nil
        for i in steps.indices { steps[i].tick = false }
    }
}
struct Book: Codable {
    var schema: Int? = 1
    var projects = [Project]()
    var selected: UUID?
    var name = ""
    var current: Project? { projects.first { $0.id == selected } ?? projects.first }
    mutating func deleteProject(_ id:UUID) {
        projects.removeAll { $0.id == id }
        if selected == id { selected = projects.first?.id }
    }
    mutating func rename(_ id:UUID) -> Bool {
        guard let i = projects.firstIndex(where:{$0.id == id}), let title = projects[i].renameDraft?.clean, !title.isEmpty else { return false }
        if let step = projects[i].renameStep {
            guard !projects[i].running, title.utf8.count <= 240,
                  let j = projects[i].steps.firstIndex(where:{$0.id == step}) else { return false }
            let phase = projects[i].steps[j].phase
            guard !projects[i].steps.contains(where:{$0.id != step && $0.phase == phase && $0.title.lowercased() == title.lowercased()}) else { return false }
            var labels = [String:UUID]()
            for s in projects[i].steps { labels[s.phase + " · " + s.title] = s.id }
            for k in projects[i].history.indices where projects[i].history[k].skippedIDs == nil {
                let names = projects[i].history[k].skipped
                projects[i].history[k].skippedIDs = names.map { labels[$0] ?? UUID() }
            }
            projects[i].steps[j].title = title
        } else {
            guard title.utf8.count <= 100, !projects.contains(where:{$0.id != id && $0.name.lowercased() == title.lowercased()}) else { return false }
            projects[i].name = title
        }
        projects[i].renameDraft = nil
        projects[i].renameStep = nil
        return true
    }
    mutating func create() {
        guard !name.clean.isEmpty, name.utf8.count <= 100, !projects.contains(where: {$0.name.lowercased() == name.clean.lowercased()}) else { return }
        let p = Project(name:name.clean)
        selected = p.id
        projects.append(p)
        name = ""
    }
    mutating func edit(_ id:UUID, _ change:(inout Project)->Void) {
        if let i = projects.firstIndex(where: {$0.id == id}) { change(&projects[i]) }
    }
    enum Issue: Error { case incompatible, full }
    func encode() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 470000 else { throw Issue.full }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String?) throws -> Book {
        guard let raw else { return Book() }
        let data = Data(raw.utf8)
        var b: Book
        if let old = try? JSONDecoder().decode([Project].self,from:data) { b = Book(projects:old) }
        else { b = try JSONDecoder().decode(Book.self,from:data) }
        guard (b.schema ?? 1) == 1, Set(b.projects.map(\.id)).count == b.projects.count else { throw Issue.incompatible }
        for p in b.projects {
            guard p.steps.count <= 99, Set(p.steps.map(\.id)).count == p.steps.count,
                  p.steps.allSatisfy({ Step.phases.contains($0.phase) && !$0.title.clean.isEmpty }),
                  Set(p.history.map(\.id)).count == p.history.count,
                  p.history.allSatisfy({abs($0.date.timeIntervalSince1970) < 253402300800}) else { throw Issue.incompatible }
        }
        return b
    }
}
final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var problem: String?
    @Published var loading = true
    @Published var limit = false
    private var loaded = false
    private var writing = false
    private var pending: String?
    private let key = "preflight"
    init(sample:String? = nil) {
        guard let sample else { Task { await retry() }; return }
        loading = sample == "Loading"
        if sample == "Error" { problem = "Could not read your cards. Saved data is protected." }
        guard ["Run","History","Go","Editor"].contains(sample) else { return }
        var p = Project(name:"Field Notes")
        p.add("Verify the backup","Before",true)
        p.add("Review release notes","Before",false)
        p.add("Deploy the build","During",true)
        p.add("Check the live site","After",true)
        p.start(Date(timeIntervalSince1970:1767268800))
        p.version = "2.4.0"
        p.steps[0].tick = true
        if sample == "Go" { p.steps[2].tick = true; p.steps[3].tick = true }
        p.history = [Record(date:Date(timeIntervalSince1970:1766664000),version:"2.3.0",note:"Quiet rollout",seconds:1380,skipped:["Before · Review release notes"])]
        if sample == "History" {
            p.history.append(Record(date:Date(timeIntervalSince1970:1766059200),version:"2.2.0",note:"",seconds:1940,skipped:["Before · Review release notes","After · Send recap"]))
            p.history.append(Record(date:Date(timeIntervalSince1970:1765454400),version:"2.1.0",note:"",seconds:1560,skipped:["Before · Review release notes","During · Save screenshots","After · Send recap"]))
        }
        if sample == "Editor" {
            p.started = nil
            p.steps[0].tick = false
            p.version = ""
        }
        book.projects = [p]
    }
    @MainActor func retry() async {
        problem = nil
        if loaded { flush(); return }
        loading = true
        defer { loading = false }
        do { book = try Book.read(try await DM.storageGet(key)); loaded = true }
        catch { problem = "Could not read your cards. Saved data is protected." }
    }
    @MainActor func update(_ change:(inout Book)->Void) {
        guard loaded, problem == nil else { return }
        var next = book
        change(&next)
        do {
            pending = try next.encode()
            book = next
            if limit { limit = false }
            flush()
        } catch { limit = true }
    }
    @MainActor private func flush() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(key,value) }
                catch {
                    if pending == nil { pending = value }
                    problem = "Changes are in memory only. Retry saving before quitting."
                    break
                }
            }
        }
    }
}
