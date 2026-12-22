import SwiftUI
import DockMagicKit
import Combine

// Store calendar components so a target stays on the same date when traveling.
struct Day: Codable, Equatable {
    let year, month, day: Int

    static var local: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    init(_ date: Date = Date(), calendar: Calendar = local) {
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }

    func date(in calendar: Calendar = local) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    func adding(_ n: Int, calendar: Calendar = local) -> Day {
        Day(calendar.date(byAdding: .day, value: n, to: date(in: calendar)) ?? date(in: calendar), calendar: calendar)
    }

    func until(_ other: Day, calendar: Calendar = local) -> Int {
        calendar.dateComponents([.day], from: date(in: calendar), to: other.date(in: calendar)).day ?? 0
    }

    var label: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from: date())
    }

    var valid: Bool { (1...9999).contains(year) && Day(date()) == self }
}

func cleaned(_ text: String) -> String {
    text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
}

struct Step: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var done = false
}

struct Camp: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var steps = [Step]()
    var draft = ""
    var count: Int { steps.filter(\.done).count }
    var progress: Double { steps.isEmpty ? 0 : Double(count) / Double(steps.count) }
    mutating func addStep() {
        let title = cleaned(draft)
        guard !title.isEmpty else { return }
        steps.append(Step(name: title))
        draft = ""
    }
}

struct Goal: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var start: Day
    var target: Day
    var camps = [Camp]()
    var expanded: UUID?
    var progress: Double {
        camps.isEmpty ? 0 : camps.map(\.progress).reduce(0,+) / Double(camps.count)
    }
    var percent: Int { progress == 1 ? 100 : min(99, Int((progress * 100).rounded())) }
    var reached: Int { camps.filter { $0.progress == 1 }.count }

    func schedule(_ today: Day) -> Schedule {
        let left = today.until(target)
        let span = start.until(target)
        let expected = left <= 0 ? 1 : max(0, 1 - Double(left) / Double(max(1, span)))
        let planned = Int((expected * 100).rounded())
        let pace: String
        if progress == 1 { pace = "Summit reached" }
        else if !camps.contains(where: { !$0.steps.isEmpty }) { pace = "Plan your steps" }
        else if left <= 0 || percent < planned { pace = "Behind pace" }
        else if percent > planned { pace = "Ahead of pace" }
        else { pace = "On pace" }
        return Schedule(left: left, planned: planned, pace: pace)
    }
}

struct Schedule {
    let left, planned: Int
    let pace: String
    var days: String {
        if left == 0 { return "Due today" }
        return "\(abs(left)) day\(abs(left) == 1 ? "" : "s") \(left < 0 ? "late" : "left")"
    }
    var compact: String {
        if abs(left) > 999 { return left < 0 ? "Overdue" : "999+ days" }
        if left < 0 { return "Overdue" }
        return left == 0 ? "Today" : "\(left) " + (left == 1 ? "day" : "days")
    }
    var small: String {
        if left < 0 { return "Late" }
        if left > 999 { return "2+ years" }
        return compact
    }
}

struct Editor: Codable, Equatable {
    enum Kind: String, Codable { case goal, camp, step }
    var kind: Kind
    var id: UUID?
    var input = ""
    var date = Day().adding(30)
}

struct Plan: Codable, Equatable {
    var goals = [Goal]()
    var selected: UUID?
    var editor: Editor? = Editor(kind: .goal)
    var current: Goal? { goals.first { $0.id == selected } }
    mutating func changeGoal(_ edit: (inout Goal) -> Void) {
        if let i = goals.firstIndex(where: { $0.id == selected }) { edit(&goals[i]) }
    }
    mutating func changeCamp(_ id: UUID, _ edit: (inout Camp) -> Void) {
        changeGoal { goal in
            if let index = goal.camps.firstIndex(where: { $0.id == id }) { edit(&goal.camps[index]) }
        }
    }

    mutating func commit(today: Day) {
        guard let e = editor else { return }
        let name = cleaned(e.input)
        guard !name.isEmpty else { return }
        switch e.kind {
        case .goal:
            guard e.date.valid else { return }
            if e.id == nil {
                guard goals.count < 3, today.until(e.date) >= 0 else { return }
                let goal = Goal(name: name, start: today, target: e.date)
                goals.append(goal)
                selected = goal.id
            } else {
                changeGoal { $0.name = name; $0.target = e.date }
            }
        case .camp:
            changeGoal { goal in
                if let id = e.id, let i = goal.camps.firstIndex(where: { $0.id == id }) {
                    goal.camps[i].name = name
                } else if e.id == nil {
                    let camp = Camp(name: name)
                    goal.camps.append(camp)
                    goal.expanded = camp.id
                }
            }
        case .step:
            if let id = current?.expanded {
                changeCamp(id) { camp in
                    if let i = camp.steps.firstIndex(where: { $0.id == e.id }) {
                        camp.steps[i].name = name
                    }
                }
            }
        }
        editor = nil
    }

    mutating func remove() {
        guard let e = editor, let id = e.id else { return }
        editor = nil
        switch e.kind {
        case .goal:
            goals.removeAll { $0.id == id }
            selected = goals.first?.id
            if goals.isEmpty { editor = Editor(kind: .goal) }
        case .camp:
            changeGoal {
                $0.camps.removeAll { $0.id == id }
                if $0.expanded == id { $0.expanded = $0.camps.first?.id }
            }
        case .step:
            if let camp = current?.expanded { changeCamp(camp) { $0.steps.removeAll { $0.id == id } } }
        }
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func decode(_ raw: String?) throws -> Plan {
        guard let raw else { return Plan() }
        let p = try JSONDecoder().decode(Plan.self, from: Data(raw.utf8))
        guard p.goals.count <= 3, p.goals.isEmpty || p.current != nil,
              p.goals.allSatisfy({ $0.start.valid && $0.target.valid }),
              p.editor?.date.valid != false else { throw CocoaError(.coderReadCorrupt) }
        return p
    }

    static func sample(_ day: Day, example: String?) -> Plan {
        var camps = [
            Camp(name: "Find a theme", steps: [Step(name: "Collect references", done: true), Step(name: "Pick a palette", done: true)]),
            Camp(name: "Sketch the collection", steps: [Step(name: "Draw the cover", done: true), Step(name: "Block in the landscapes"), Step(name: "Review all six sketches")]),
            Camp(name: "Paint the final pieces", steps: [Step(name: "Paint the first pair")]),
            Camp(name: "Prepare the exhibition", steps: [Step(name: "Frame the prints")])
        ]
        if example == "Summit" {
            for i in camps.indices {
                for j in camps[i].steps.indices { camps[i].steps[j].done = true }
            }
        }
        if example == "New trail" { camps = [] }
        if example == "Long trail" {
            let goal = Goal(name: "Complete a collection of watercolor landscapes for the summer exhibition", start: day.adding(-3000), target: day.adding(999), camps: camps, expanded: camps[0].id)
            return Plan(goals:[Goal(name:"Read more",start:day,target:day),goal,Goal(name:"Walk",start:day,target:day)],selected:goal.id,editor:nil)
        }
        let g = Goal(name: "My first art show", start: day.adding(-9), target: day.adding(31),
                     camps: camps, expanded: camps.dropFirst().first?.id)
        return Plan(goals: [g], selected: g.id, editor: nil)
    }
}

final class ClimbStore: ObservableObject {
    static let shared = ClimbStore()
    enum Phase { case loading, ready, failed }
    @Published private(set) var phase = Phase.loading
    @Published var plan = Plan() {
        didSet { if phase == .ready { save() } }
    }
    @Published private(set) var unsaved = false
    private var writing = false
    private var dirty = false
    private let key = "summit.plan.v1"

    private init() { Task { await load() } }
    @MainActor func load() async {
        phase = .loading
        do {
            plan = try Plan.decode(try await DM.storageGet(key))
            phase = .ready
        } catch { phase = .failed }
    }

    // A single writer keeps older drafts from arriving after a newer edit.
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, try plan.encoded())
                    unsaved = false
                } catch { unsaved = true }
            }
            writing = false
        }
    }
}
