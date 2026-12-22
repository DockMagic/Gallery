import Foundation
import Combine
import DockMagicKit

// A civil date stays the same even when the computer changes time zones.
struct Day: Codable, Comparable, Hashable {
    let value: Int
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()
    init(_ date: Date = Date(), zone: TimeZone = .current) {
        var local = Self.calendar
        local.timeZone = zone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        value = Int(Self.calendar.date(from: parts)!.timeIntervalSince1970 / 86400)
    }
    init(index: Int) { value = index }
    init(_ year: Int, _ month: Int, _ day: Int) {
        self.init(Self.calendar.date(from: DateComponents(year: year, month: month, day: day))!, zone: Self.calendar.timeZone)
    }
    static func < (l: Day, r: Day) -> Bool { l.value < r.value }
    func plus(_ n: Int) -> Day { Day(index: value + n) }
    func until(_ date: Day) -> Int { date.value - value }
    var date: Date { Date(timeIntervalSince1970: Double(value) * 86400) }
    var parts: DateComponents { Self.calendar.dateComponents([.year,.month,.day,.weekday], from: date) }
    var number: Int { parts.day! }
    var first: Day { plus(1 - number) }
    var gridStart: Day { first.plus(-((first.parts.weekday! + 5) % 7)) }
    var month: String { ["January","February","March","April","May","June","July","August","September","October","November","December"][parts.month! - 1] }
    var heading: String { "\(month) \(parts.year!)" }
    var short: String { "\(month.prefix(3)) \(number)" }
    func shift(_ n: Int) -> Day {
        Day(Self.calendar.date(byAdding: .month, value: n, to: date)!, zone: Self.calendar.timeZone)
    }
}

enum Level: Int, Codable, CaseIterable {
    case easy = 1, medium, hard
    var label: String { ["Easy","Medium","Hard"][rawValue-1] }
}
extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
struct Topic: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var level = Level.medium
    var scheduled: Day?
    var finished: Day?
    var seconds: Double = 0
    var done: Bool { finished != nil }
    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds)
        if total >= 86400 { return "\(total/86400)d \(total/3600%24)h" }
        return total >= 3600 ? String(format: "%d:%02d:%02d", total/3600, total/60%60, total%60)
                             : String(format: "%02d:%02d", total/60, total%60)
    }
}
struct Exam: Codable, Identifiable, Equatable {
    var id = UUID()
    var subject = ""
    var day: Day
    var topics = [Topic()]
    var color = 0
    var review: Day { day.plus(-1) }
    var count: Int { topics.filter(\.done).count }
    var progress: Double { Double(count) / Double(max(1,topics.count)) }
    var valid: Bool { !subject.clean.isEmpty && !topics.isEmpty && topics.allSatisfy { !$0.title.clean.isEmpty } }
    func due(_ date: Day) -> [Topic] {
        topics.filter { $0.finished == date || $0.scheduled == date }
            .sorted { $0.level.rawValue > $1.level.rawValue }
    }
    func includes(_ date: Day) -> Bool {
        date == day || date == review || topics.contains { $0.finished == date || $0.scheduled == date }
    }
    func countdown(_ today: Day) -> String {
        switch today.until(day) {
        case 0: return "Exam today"
        case 1: return "1 day"
        case ..<0: return "Past exam"
        case let n: return "\(n) days"
        }
    }
}

struct Plan: Codable, Equatable {
    var exams: [Exam] = []
    var draft: Exam?
    var running: UUID?
    var checkpoint: Date?
    func topic(_ id: UUID) -> Topic? {
        for exam in exams {
            if let t = exam.topics.first(where: { $0.id == id }) { return t }
        }
        return nil
    }
    mutating func update(_ id: UUID, _ edit: (inout Topic) -> Void) {
        for i in exams.indices {
            if let j = exams[i].topics.firstIndex(where: { $0.id == id }) {
                edit(&exams[i].topics[j])
                return
            }
        }
    }
    func next(_ today: Day) -> Exam? { exams.first { $0.day >= today } }
    func topicSubject(_ today: Day) -> String? {
        if let running { return exams.first { $0.topics.contains { $0.id == running } }?.subject }
        if next(today)?.review == today { return nil }
        return exams.first { $0.day > today && $0.due(today).contains { !$0.done } }?.subject
    }
    func headline(_ today: Day) -> String {
        guard let nearest = next(today) else { return "" }
        if let id = running, let t = topic(id) { return t.title }
        if nearest.review == today { return "Review" }
        for exam in exams where exam.day > today {
            if let t = exam.due(today).first(where: { !$0.done }) { return t.title }
        }
        if nearest.day == today { return nearest.subject }
        return exams.contains { $0.due(today).contains(where: \.done) } ? "All done" : "Rest day"
    }

    mutating func schedule(from today: Day, force: Bool = false) {
        exams.sort { $0.day < $1.day }
        guard force || exams.contains(where: { exam in
            exam.day >= today && exam.topics.contains { !$0.done && ($0.scheduled ?? today.plus(-1)) < today }
        }) else { return }
        var loads: [Day:Int] = [:]
        for exam in exams where exam.day >= today {
            loads[exam.review, default: 0] += 2
            loads[exam.day, default: 0] += 3
        }
        for i in exams.indices where exams[i].day >= today {
            let items = exams[i].topics
            let order = items.indices.filter { !items[$0].done }.sorted { items[$0].level.rawValue > items[$1].level.rawValue }
            let days = max(1, today.until(exams[i].review))
            let weight = order.reduce(0) { $0 + items[$1].level.rawValue }
            var used = 0
            // Each topic gets a window proportional to its difficulty. Reserve
            // one day apiece when possible, then distribute the spare days.
            func boundary(_ index: Int, _ units: Int) -> Int {
                if days >= order.count { return index + (days - order.count) * units / weight }
                return days * units / weight
            }
            for (k,j) in order.enumerated() {
                let start = boundary(k,used)
                used += items[j].level.rawValue
                let end = min(boundary(k+1,used), days)
                var chosen = today.plus(start)
                for offset in start..<max(start,end) {
                    if loads[chosen,default:0] == 0 { break }
                    let candidate = today.plus(offset)
                    if loads[candidate,default:0] < loads[chosen,default:0] { chosen = candidate }
                }
                exams[i].topics[j].scheduled = chosen
                loads[chosen,default:0] += items[j].level.rawValue
            }
        }
    }
    mutating func commit(today: Day) {
        guard var exam = draft, exam.valid else { return }
        exam.subject = exam.subject.clean
        for i in exam.topics.indices {
            exam.topics[i].title = exam.topics[i].title.clean
            if let old = topic(exam.topics[i].id) {
                exam.topics[i].seconds = old.seconds
                exam.topics[i].finished = old.finished
            }
        }
        if let i = exams.firstIndex(where: { $0.id == exam.id }) { exams[i] = exam }
        else { exams.append(exam) }
        draft = nil
        if let running, topic(running) == nil { stop() }
        schedule(from: today, force: true)
    }
    mutating func toggle(_ id: UUID, today: Day) {
        if running == id { stop() }
        update(id) { t in
            t.finished = t.done ? nil : today
            if !t.done, let date = t.scheduled, date < today { t.scheduled = nil }
        }
        schedule(from: today)
    }
    mutating func stop() { running = nil; checkpoint = nil }
    mutating func play(_ id: UUID, now: Date) {
        tick(now)
        guard running != id, topic(id) != nil else { stop(); return }
        running = id
        checkpoint = now
    }
    func elapsed(_ now: Date) -> Double {
        guard let checkpoint else { return 0 }
        let gap = now.timeIntervalSince(checkpoint)
        return (0...45).contains(gap) ? gap : 0
    }
    mutating func tick(_ now: Date) {
        guard let id = running, let checkpoint else { return }
        guard (0...45).contains(now.timeIntervalSince(checkpoint)) else { stop(); return }
        let extra = elapsed(now)
        update(id) { $0.seconds += extra }
        self.checkpoint = now
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func restored(_ raw: String?, today: Day) throws -> Plan {
        guard let raw else { return Plan() }
        var p = try JSONDecoder().decode(Plan.self, from: Data(raw.utf8))
        p.stop()
        p.schedule(from: today)
        return p
    }
}

enum Phase { case loading, ready, failed }
final class Notebook: ObservableObject {
    static let shared = Notebook()
    @Published var plan = Plan()
    @Published var phase = Phase.loading
    @Published var writeFailed = false
    @Published var today = Day()
    private var bag = Set<AnyCancellable>()
    private var writing = false
    private var dirty = false
    private let key = "exam-countdown-v1"
    let preview: Bool

    init(preview: Bool = false) {
        self.preview = preview
        if preview { return }
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.pulse(.now) }.store(in: &bag)
        Task { await load() }
    }
    @MainActor func load() async {
        phase = .loading
        do {
            let raw = try await DM.storageGet(key)
            today = Day()
            plan = try Plan.restored(raw, today: today)
            if plan.exams.isEmpty && plan.draft == nil { plan.draft = Exam(day: today.plus(14)) }
            phase = .ready
            if raw != nil { save() }
        } catch { phase = .failed }
    }
    // Only one outstanding write. Coalesce edits that arrive during a save.
    func save() {
        guard !preview, phase == .ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, plan.encoded())
                    if writeFailed { writeFailed = false }
                } catch { writeFailed = true }
            }
            writing = false
        }
    }
    func pulse(_ now: Date) {
        guard !preview, phase == .ready else { return }
        let date = Day(now)
        var changed = false
        if let last = plan.checkpoint, !(0..<10).contains(now.timeIntervalSince(last)) {
            plan.tick(now)
            changed = true
        }
        if today != date {
            today = date
            plan.schedule(from: date)
            changed = true
        }
        if changed { save() }
    }
    func change(_ edit: (inout Plan) -> Void) {
        guard phase == .ready else { return }
        if !preview { plan.tick(.now) }
        edit(&plan)
        save()
    }

    static func example(_ state: PreviewState?, _ example: String?) -> Notebook {
        let m = Notebook(preview: true)
        m.today = Day(2026, 5, 12)
        m.phase = state == .loading ? .loading : (state == .failed ? .failed : .ready)
        let day = m.today
        if state == .empty { m.plan.draft = Exam(day:day.plus(14)) }
        guard m.phase == .ready, state != .empty else { return m }
        func subject(_ name: String, _ days: Int, _ color: Int, _ names: [String], _ done: Int) -> Exam {
            let topics = names.enumerated().map { index, title in
                Topic(title: title, level: [.medium, .hard, .medium, .easy][index % 4],
                      finished: index < done ? day.plus(index - done) : nil,
                      seconds: index < done ? 1518 : 0)
            }
            return Exam(subject: name, day: day.plus(days), topics: topics, color: color)
        }
        m.plan.exams = [
            subject("Biology", 6, 0, ["Cells","Genetics","Enzymes","Ecology","Evolution"], 1),
            subject("Calculus", 9, 1, ["Limits","Derivatives","Integrals","Series","Vectors","Curves"], 2),
            subject("History", 14, 2, ["Ancient Rome","Renaissance","Revolutions","Cold War"], 1)
        ]
        m.plan.schedule(from: day, force: true)
        m.plan.exams[0].topics[0].finished = day
        m.plan.exams[1].topics[2].scheduled = day
        m.plan.exams[0].topics[1].seconds = 754
        if example == "Study timer" { m.plan.play(m.plan.exams[0].topics[1].id, now: .now) }
        if example == "Edit exam" { m.plan.draft = m.plan.exams[0] }
        if example == "Long names" { m.plan.exams = [subject("Environmental Science", 128, 0, ["Ecology and tropical ecosystems"], 0)]; m.plan.schedule(from:day,force:true) }
        if example == "Review" { m.today = day.plus(5); m.plan.schedule(from: m.today) }
        if example == "Exam today" { m.today = day.plus(6); m.plan.schedule(from: m.today) }
        return m
    }
}
