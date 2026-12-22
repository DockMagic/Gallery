import Foundation
import DockMagicKit
import Combine

struct Quiz: Codable, Equatable {
    enum Mode: String, Codable { case symbol = "Symbol", spot = "Position" }
    let mode: Mode
    private(set) var questions: [Int]
    private(set) var choices: [Int]
    private(set) var answers: [Int] = []
    private(set) var index = 0
    private(set) var finished = false

    init(_ mode: Mode) {
        self.mode = mode
        let deck = Array((1...118).shuffled().prefix(10))
        questions = deck
        choices = Self.options(deck[0])
    }
    static func options(_ id: Int) -> [Int] {
        (Array((1...118).filter { $0 != id }.shuffled().prefix(3)) + [id]).shuffled()
    }
    var target: Element { Element.all[questions[index] - 1] }
    var score: Int { zip(questions, answers).filter { $0 == $1 }.count }
    var picked: Int? { answers.count > index ? answers[index] : nil }
    mutating func choose(_ id: Int) {
        guard picked == nil, choices.contains(id) else { return }
        answers.append(id)
    }
    mutating func next() {
        guard picked != nil else { return }
        if index == questions.count - 1 { finished = true; return }
        index += 1
        choices = Self.options(questions[index])
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func restore(_ string: String?) -> Quiz? {
        guard let string, let q = try? JSONDecoder().decode(Quiz.self, from: Data(string.utf8)),
              q.questions.count == 10, Set(q.questions).count == 10,
              q.questions.indices.contains(q.index),
              (q.index...q.index+1).contains(q.answers.count),
              !q.finished || q.answers.count == 10,
              q.choices.count == 4, Set(q.choices).count == 4,
              q.choices.contains(q.questions[q.index]),
              (q.questions + q.answers + q.choices).allSatisfy({ (1...118).contains($0) }),
              q.picked.map({ q.choices.contains($0) }) ?? true else { return nil }
        return q
    }
    static func example(spot: Bool) -> Quiz {
        var q = Quiz(spot ? .spot : .symbol)
        q.questions = [26,9,7,11,83,4,75,8,96,10]
        q.choices = [9,26,53,100]
        return q
    }
}

@MainActor final class Practice: ObservableObject {
    static let shared = Practice()
    @Published var quiz = Quiz(.symbol)
    private var revision = 0
    private var writer: Task<Void, Never>?
    private let key = "round-v1"

    init() {
        Task {
            let saved = try? await DM.storageGet(key)
            if revision == 0, let restored = Quiz.restore(saved) { quiz = restored }
        }
    }
    func update(_ change: (inout Quiz) -> Void) {
        change(&quiz)
        revision += 1
        guard let text = quiz.encoded else { return }
        let previous = writer
        writer = Task {
            await previous?.value
            try? await DM.storageSet(key, text)
        }
    }
}
