import Foundation
import Combine
import DockMagicKit

struct Score: Codable {
    var day = ""
    var attempts = 0
    var clean = 0
    var previous: Int?

    static func key(_ date: Date = Date(), zone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year,.month,.day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
    func on(_ today: String) -> Score {
        day == today ? self : Score(day: today, previous: attempts > 0 ? attempts : previous)
    }
}

struct Passage: Codable, Identifiable {
    var id = UUID()
    var name: String
    var bars: String
    var target = 10
    var score = Score()
    var backup: Score?
    var title: String { bars.isEmpty ? name : "\(name) · Bars \(bars)" }
    static func limit(_ n: Int) -> Int { min(20,max(3,n)) }
    mutating func mark(_ yes: Bool, day: String) {
        let current = score.on(day)
        guard current.clean < target, current.attempts < Int.max else { return }
        backup = current
        score = current
        score.attempts += 1
        score.clean = yes ? current.clean + 1 : 0
    }
    mutating func undo(_ day: String) {
        guard let old = backup, old.day == day else { return }
        score = old
        backup = nil
    }
    mutating func again(_ day: String) {
        guard score.on(day).clean >= target else { return }
        backup = score
        score.clean = 0
    }
}

struct Draft: Codable {
    var editing: UUID?
    var name = ""
    var bars = ""
    var target = 10
    var valid: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
struct Book: Codable {
    var passages = [Passage]()
    var selected: UUID?
    var draft: Draft?
    var active: Passage? { passages.first { $0.id == selected } ?? passages.first }
    mutating func update(_ action: (inout Passage)->Void) {
        guard let id = active?.id, let i = passages.firstIndex(where: {$0.id == id}) else { return }
        action(&passages[i])
    }
    mutating func commit() {
        guard let d = draft, d.valid else { return }
        let name = d.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let bars = d.bars.trimmingCharacters(in: .whitespacesAndNewlines)
        let goal = Passage.limit(d.target)
        if let id = d.editing {
            guard let i = passages.firstIndex(where: {$0.id == id}) else { return }
            passages[i].name = name
            passages[i].bars = bars
            passages[i].target = goal
            passages[i].score.clean = min(goal, passages[i].score.clean)
            if let old = passages[i].backup { passages[i].backup?.clean = min(goal,old.clean) }
        } else {
            let p = Passage(name:name,bars:bars,target:goal)
            passages.append(p)
            selected = p.id
        }
        draft = nil
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 470000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw: String) throws -> Book {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        var result: Book
        if let legacy = try? decoder.decode([Passage].self,from:data) {
            result = Book(passages:legacy)
        } else { result = try decoder.decode(Book.self,from:data) }
        var ids = Set<UUID>()
        for i in result.passages.indices {
            var p = result.passages[i]
            if !ids.insert(p.id).inserted { p.id = UUID(); ids.insert(p.id) }
            p.target = Passage.limit(p.target)
            func normalized(_ value: Score) -> Score {
                var s = value
                s.attempts = max(0,s.attempts)
                s.clean = max(0,min(p.target,s.clean,s.attempts))
                s.previous = s.previous.map { max(0,$0) }
                return s
            }
            p.score = normalized(p.score)
            p.backup = p.backup.map(normalized)
            result.passages[i] = p
        }
        if let d = result.draft { result.draft?.target = Passage.limit(d.target) }
        return result
    }
}

final class Practice: ObservableObject {
    static let shared = Practice()
    @Published var book = Book()
    @Published var day = Score.key()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var bag = Set<AnyCancellable>()
    private var writing = false
    private var dirty = false
    private let key = "ten-clean.book"
    init(preview: Bool = false) {
        guard !preview else { return }
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.day = Score.key() }.store(in:&bag)
        }
        load()
    }
    func load() {
        failed = false
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
                ready = true
            } catch { failed = true }
        }
    }
    func change(_ edit: (inout Book,String)->Void) {
        guard ready else { return }
        day = Score.key()
        edit(&book,day)
        save()
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key,book.encoded())
                    unsaved = false
                } catch { unsaved = true }
            }
            writing = false
        }
    }
    static func example(_ state: PreviewState?, _ example: String?) -> Practice {
        let m = Practice(preview:true)
        m.failed = state == .failed
        m.ready = !m.failed && state != .loading
        if m.ready && state != .empty {
            let won = example == "Complete"
            m.book.passages = [
                Passage(name:"Nocturne",bars:"17–20",score:Score(day:m.day,attempts:won ? 18 : 14,clean:won ? 10 : 6,previous:23),backup:Score(day:m.day,attempts:won ? 17 : 13,clean:won ? 9 : 5,previous:23)),
                Passage(name:"Étude",bars:"8–9",target:8,score:Score(day:m.day,attempts:8,clean:3,previous:12)),
                Passage(name:"Waltz",bars:"32",score:Score(day:m.day,attempts:0,previous:16))]
            if example == "Edit" { m.book.draft = Draft(editing:m.book.active?.id,name:"Nocturne",bars:"17–20",target:10) }
        }
        return m
    }
}
