import SwiftUI
import DockMagicKit
import Combine

enum Operation: String, Codable, CaseIterable {
    case plus = "Plus", minus = "Minus", times = "Times", divide = "Divide", mixed = "Mixed"
    var mark: String {
        switch self {
        case .plus: return "+"
        case .minus: return "−"
        case .times: return "×"
        case .divide: return "÷"
        case .mixed: return "Mixed"
        }
    }
}
enum Level: String, Codable, CaseIterable {
    case easy = "Easy", medium = "Medium", hard = "Hard"
}
struct Problem: Codable, Equatable {
    var a: Int
    var op: Operation
    var b: Int
    var answer: Int {
        switch op {
        case .plus: return a+b
        case .minus: return a-b
        case .times: return a*b
        case .divide: return a/b
        case .mixed: return 0
        }
    }
    var label: String { "\(a) \(op.mark) \(b)" }
    static func make(_ mode: Operation, _ level: Level) -> Self {
        let op = mode == .mixed ? Operation.allCases.dropLast().randomElement()! : mode
        let limit = level == .easy ? 10 : level == .medium ? 50 : 500
        let factor = level == .easy ? 5 : level == .medium ? 12 : 25
        let small = op == .times || op == .divide
        let x = Int.random(in: 1...(small ? factor : limit))
        let y = Int.random(in: 1...(small ? factor : limit))
        if op == .divide { return Problem(a:x*y, op:op, b:y) }
        if op == .minus { return Problem(a:max(x,y), op:op, b:min(x,y)) }
        return Problem(a:x, op:op, b:y)
    }
    static func parse(_ s: String) -> Int? {
        guard (1...4).contains(s.count), s.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(s)
    }
}

struct Sprint: Codable {
    var mode = Operation.mixed
    var level = Level.easy
    var scores = [Int]()
    var best = 0
    var day = Date.distantPast
    var record = 0
    var chain = 0
    var score = 0
    var attempts = 0
    var remaining = 60.0
    var problem: Problem?
    var input = ""
    var feedback = ""
    var correct = false
    var finished = false
    func today(_ date: Date = .now) -> Int {
        Calendar.current.isDate(day, inSameDayAs: date) ? record : 0
    }
    mutating func next() {
        let old = problem
        repeat { problem = .make(mode,level) } while old == problem
        input = ""
    }
    mutating func start() {
        score = 0
        attempts = 0
        chain = 0
        feedback = ""
        remaining = 60
        finished = false
        next()
    }
    mutating func submit(_ date: Date) {
        guard let p = problem, let n = Problem.parse(input) else { return }
        if !Calendar.current.isDate(day, inSameDayAs: date) { record = 0; chain = 0 }
        day = date
        attempts += 1
        correct = n == p.answer
        chain = correct ? chain+1 : 0
        record = max(record, chain)
        if correct { score += 1 }
        feedback = "\(p.label) = \(p.answer)"
        next()
    }
    mutating func advance(_ seconds: Double) {
        guard problem != nil, seconds > 0, seconds < 3 else { return }
        remaining = max(0, remaining-seconds)
        if remaining == 0 {
            scores = Array((scores+[score]).suffix(20))
            best = max(score,best)
            problem = nil
            finished = true
            input = ""
        }
    }
    static func sample(_ example: String?) -> Self {
        var s = Sprint()
        s.scores = [6,9,8,12,10,14,11,13,17,12,11,16,18,15,13,19,16,20,17,18]
        s.best = 20
        s.day = .now
        s.record = 9
        s.score = 18
        s.attempts = 20
        if example == "Results" { s.finished = true }
        if example == "Playing" {
            s.problem = Problem(a:42,op:.divide,b:7)
            s.remaining = 24
            s.feedback = "8 × 7 = 56"
            s.level = .medium
        }
        return s
    }
}

@MainActor final class Notebook: ObservableObject {
    static let shared = Notebook()
    @Published var game = Sprint()
    @Published var ready = false
    @Published var error = false
    @Published var savingFailed = false
    private var loading = false
    private var pending: String?
    private var writing = false
    private var last: Date?
    private let key = "math-sprint-v1"
    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) {
                game = try JSONDecoder().decode(Sprint.self, from: Data(raw.utf8))
            }
            ready = true
            error = false
        } catch { self.error = true }
    }
    func save() {
        guard ready, let data = try? JSONEncoder().encode(game) else { return }
        pending = String(decoding:data,as:UTF8.self)
        guard !writing else { return }
        writing = true
        Task {
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(key,value); savingFailed = false }
                catch { savingFailed = true }
            }
            writing = false
        }
    }
    func resume() { last = .now }
    func pause() { tick(); last = nil; save() }
    func tick() {
        guard let last, game.problem != nil else { return }
        let now = Date()
        game.advance(now.timeIntervalSince(last))
        self.last = now
        save()
    }
    func enter() {
        tick()
        game.submit(.now)
        save()
    }
}
