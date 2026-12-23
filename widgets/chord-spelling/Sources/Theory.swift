import Foundation

enum Quality: String, Codable, CaseIterable {
    case major = "Major", minor = "Minor", dim = "Diminished", aug = "Augmented"
    case dom7 = "Dominant seventh", maj7 = "Major seventh", min7 = "Minor seventh", half = "Half-diminished"

    var intervals: [Int] {
        switch self {
        case .major: return [0,4,7]
        case .minor: return [0,3,7]
        case .dim: return [0,3,6]
        case .aug: return [0,4,8]
        case .dom7: return [0,4,7,10]
        case .maj7: return [0,4,7,11]
        case .min7: return [0,3,7,10]
        case .half: return [0,3,6,10]
        }
    }
    var symbol: String {
        switch self {
        case .major: return ""
        case .minor: return "m"
        case .dim: return "°"
        case .aug: return "+"
        case .dom7: return "7"
        case .maj7: return "Δ7"
        case .min7: return "m7"
        case .half: return "ø7"
        }
    }
    var short: String {
        rawValue.replacingOccurrences(of: " seventh", with: " 7th")
    }
}

enum Letter: String, CaseIterable, Codable {
    case C, D, E, F, G, A, B
    var step: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    static func natural(_ step: Int) -> Int {
        60 + [0,2,4,5,7,9,11][step % 7] + 12 * (step / 7)
    }
}
enum Sign: Int, Codable, CaseIterable {
    case flat = -1, natural, sharp
    var label: String { self == .natural ? "♮" : Tone.mark(rawValue) }
}
struct Tone: Equatable {
    let degree: Int
    let step: Int   // from middle C
    let midi: Int
    var pc: Int { midi % 12 }
    var alter: Int { midi - Letter.natural(step) }
    var role: String { ["Root","Third","Fifth","Seventh"][degree] }
    static func mark(_ n: Int) -> String {
        switch n {
        case -2: return "♭♭"
        case -1: return "♭"
        case 1: return "♯"
        case 2: return "𝄪"
        case 3: return "♯𝄪"
        default: return ""
        }
    }
    var name: String { Letter.allCases[step % 7].rawValue + Self.mark(alter) }
}

struct Chord: Codable, Equatable {
    var letter: Letter
    var sign: Sign = .natural
    var quality: Quality = .major
    var root: String { letter.rawValue + Tone.mark(sign.rawValue) }
    var name: String { root + " " + quality.rawValue.lowercased() }
    var symbol: String { root + quality.symbol }
    func tones(_ inversion: Int = 0) -> [Tone] {
        let offsets = quality.intervals
        let bass = min(max(inversion, 0), offsets.count - 1)
        let highest = letter.step + (bass == 0 ? 2 * (offsets.count - 1) : 7 + 2 * (bass - 1))
        let lower = highest > 12 ? 1 : 0
        return offsets.indices.map { index in
            let degree = (bass + index) % offsets.count
            let octave = (degree < bass ? 1 : 0) - lower
            return Tone(degree: degree, step: letter.step + 2 * degree + 7 * octave,
                        midi: Letter.natural(letter.step) + sign.rawValue + offsets[degree] + 12 * octave)
        }
    }
    static let pool = Letter.allCases.flatMap { letter in
        Sign.allCases.flatMap { sign in Quality.allCases.map { Chord(letter: letter, sign: sign, quality: $0) } }
    }
    func grade(_ keys: [Int]) -> Grade {
        let valid = keys.filter { PianoRange.contains($0) }
        let pcs = Set(valid.map { $0 % 12 })
        let answer = tones()
        return Grade(missing: answer.filter { !pcs.contains($0.pc) },
                     extra: valid.filter { key in !answer.contains { $0.pc == key % 12 } },
                     malformed: valid.count != keys.count || pcs.count != keys.count)
    }
}

let PianoRange = 59...84
let pitchNames = ["C","C♯/D♭","D","D♯/E♭","E","F","F♯/G♭","G","G♯/A♭","A","A♯/B♭","B"]
struct Grade {
    let missing: [Tone]
    let extra: [Int]
    let malformed: Bool
    var correct: Bool { missing.isEmpty && extra.isEmpty && !malformed }
    var feedback: String {
        if malformed { return "Choose each pitch once." }
        if correct { return "Correct! Every tone is in place." }
        let missed = missing.map { $0.role.lowercased() + " " + $0.name }.joined(separator: ", ")
        let wrong = extra.map { pitchNames[$0 % 12] }.joined(separator: ", ")
        return [wrong.isEmpty ? "" : "Remove " + wrong, missed.isEmpty ? "" : "Missing " + missed]
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

struct Practice: Codable, Equatable {
    var version: Int? = 1
    var current: Chord?
    var inversion: Int?
    var weaknesses: [String:Int]?
    var question: Chord?
    var keys: [Int]?
    var checked: Bool?
    var quizzing: Bool?
    var retry: Bool?
    var position: Int { min(max(0, inversion ?? 0), (current?.quality.intervals.count ?? 1) - 1) }
    var selection: [Int] { keys ?? [] }
    var quiz: Bool { question != nil && quizzing == true }

    func tileTones(for chord: Chord) -> [Tone] {
        if question == chord && checked != true { return [] }
        return chord.tones()
    }

    mutating func toggle(_ midi: Int) {
        guard let question, checked != true, PianoRange.contains(midi) else { return }
        var input = selection
        if let index = input.firstIndex(where: { $0 % 12 == midi % 12 }) { input.remove(at: index) }
        else if input.count < question.quality.intervals.count { input.append(midi) }
        keys = input
    }
    mutating func start(_ chord: Chord) {
        // Both Try again and Today's practice can restart a revealed question.
        retry = question == chord && (checked == true || retry == true)
        question = chord
        quizzing = true
        keys = []
        checked = false
    }
    mutating func check() {
        guard let q = question, checked != true, selection.count == q.quality.intervals.count else { return }
        checked = true
        var scores = weaknesses ?? [:]
        let n = min(100, max(0, scores[q.name] ?? 0))
        let correct = q.grade(selection).correct
        if correct && retry == true { return }
        let weight = correct ? n - 1 : n + 1
        scores[q.name] = weight > 0 ? min(100, weight) : nil
        weaknesses = scores
    }
    func today(_ date: Date, calendar: Calendar = .current) -> Chord? {
        let scores = weaknesses ?? [:]
        guard let worst = scores.values.max(), worst > 0 else { return current ?? question }
        let choices = Chord.pool.filter { scores[$0.name] == worst }
        guard !choices.isEmpty else { return current ?? question }
        let day = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date(timeIntervalSince1970: 0)),
                                          to: calendar.startOfDay(for: date)).day ?? 0
        let index = (day % choices.count + choices.count) % choices.count
        return choices[index]
    }
}

// One snapshot holds both the keyboard and the grading result, including unfinished quizzes.
struct PracticeStore {
    private(set) var ready = false
    enum Problem: Error { case unread, incompatible }
    mutating func read(_ string: String?) throws -> Practice {
        ready = false
        guard let string else { ready = true; return Practice() }
        let data = Data(string.utf8)
        let fields = try JSONDecoder().decode([String:IgnoredField].self, from: data)
        let known: Set<String> = ["version","current","inversion","weaknesses","question","keys","checked","quizzing","retry"]
        guard Set(fields.keys).isSubset(of: known) else { throw Problem.incompatible }
        var state = try JSONDecoder().decode(Practice.self, from: data)
        guard (0...1).contains(state.version ?? 0) else { throw Problem.incompatible }
        state.version = 1
        if state.inversion != nil { state.inversion = state.position }
        if let scores = state.weaknesses {
            let all = Set(Chord.pool.map(\.name))
            guard scores.keys.allSatisfy(all.contains) else { throw Problem.incompatible }
            state.weaknesses = scores.mapValues { min(100,max(0,$0)) }
        }
        if let q = state.question {
            let input = state.selection
            guard input.count <= q.quality.intervals.count, !q.grade(input).malformed,
                  state.checked != true || input.count == q.quality.intervals.count else { throw Problem.incompatible }
        } else if !state.selection.isEmpty || state.checked == true { throw Problem.incompatible }
        ready = true
        return state
    }
    private struct IgnoredField: Decodable { init(from decoder: Decoder) {} }
    func save(_ state: Practice) throws -> String {
        guard ready else { throw Problem.unread }
        return String(decoding: try JSONEncoder().encode(state), as: UTF8.self)
    }
}
