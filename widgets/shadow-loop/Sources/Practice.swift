import Foundation
import NaturalLanguage

struct Phrase: Codable, Equatable, Identifiable {
    var id = UUID()
    var text: String
    var hard = false
    init(_ text: String, hard: Bool = false) {
        self.text = text
        self.hard = hard
    }
    enum CodingKeys: CodingKey { case id, text, hard }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        text = try c.decode(String.self, forKey: .text)
        hard = try c.decodeIfPresent(Bool.self, forKey: .hard) ?? false
    }
}

enum ScriptRules {
    static let capacity = 99
    static let maxBytes = 48000
    static func clean(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    static func split(_ text: String) -> [String] {
        var result = [String]()
        let tokenizer = NLTokenizer(unit: .sentence)
        for line in text.split(whereSeparator: { $0.isNewline }) {
            let part = clean(String(line))
            guard !part.isEmpty else { continue }
            tokenizer.string = part
            let start = result.count
            tokenizer.enumerateTokens(in: part.startIndex..<part.endIndex) { range, _ in
                let s = clean(String(part[range]))
                if !s.isEmpty { result.append(s) }
                return result.count <= capacity
            }
            if start == result.count { result.append(part) }
            if result.count > capacity { break }
        }
        return result
    }
    static func readable(_ text: String) -> Bool {
        text.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }
    static func count(_ n: Int) -> String { n == 1 ? "1 sentence" : "\(n) sentences" }
    static func factor(_ quarters: Int) -> String {
        let fraction = ["", ".25", ".5", ".75"]
        let q = min(max(quarters, 1), 12)
        return "\(q / 4)" + fraction[q % 4] + "×"
    }
    static func gap(seconds: Double, quarters: Int) -> Double {
        guard seconds.isFinite && seconds > 0 else { return 0 }
        return min(1800, seconds) * Double(min(12, max(1, quarters))) / 4
    }
    static func rate(round: Int, step: Int) -> Int {
        100 + min(8, max(0, round)) * min(10, max(0, step))
    }
    // Invert measured playback speed relative to the same voice at 0.50.
    // The synthesizer's rate parameter is nonlinear, and voices vary slightly.
    private static let speedCurve: [(percent: Int, rate: Float)] = [
        (100, 0.50), (130, 0.55), (160, 0.60), (210, 0.70), (280, 0.80)
    ]
    static func speechRate(percent: Int) -> Float {
        var lower = speedCurve[0]
        guard percent > lower.percent else { return lower.rate }
        for upper in speedCurve.dropFirst() {
            if percent <= upper.percent {
                let fraction = Float(percent - lower.percent) / Float(upper.percent - lower.percent)
                return lower.rate + fraction * (upper.rate - lower.rate)
            }
            lower = upper
        }
        return lower.rate
    }
    static func minutes(_ seconds: Double) -> String {
        let value = seconds.isFinite ? min(3155760000, max(0, seconds)) : 0
        if value >= 86400 {
            let hours = Int(value / 3600)
            return "\(hours) hr \(Int(value / 60) % 60) min"
        }
        let tenths = Int((value / 6).rounded())
        let number = tenths % 10 == 0 ? "\(tenths / 10)" : "\(tenths / 10).\(tenths % 10)"
        return value > 0 && tenths == 0 ? "<0.1 min" : number + " min"
    }
    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(now, inSameDayAs: date) { return "Today" }
        if let previous = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(previous, inSameDayAs: date) { return "Yesterday" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "MMM d, yyyy"
        return f.string(from: date)
    }
}

struct Session: Codable, Equatable {
    var lines: [Phrase] = []
    var current: UUID?
    var round = 0
    var rounds = 3
    var quarters = 4
    var step = 0
    var language = ""
    var hidden = false
    var loop = false
    var hardOnly = false
    var seconds = 0.0
    var finished: Date?
    var draft = ""
    var editing: UUID?
    var composing = false
    var index: Int? { lines.firstIndex { $0.id == current } }
    var selected: Phrase? { index.map { lines[$0] } }
    var queue: [Phrase] { hardOnly ? lines.filter(\.hard) : lines }
    var position: Int { (index ?? 0) + 1 }
    var progress: Double {
        if lines.isEmpty { return 0 }
        if finished != nil { return 1 }
        return (Double(position - 1) + Double(round) / Double(max(1,rounds))) / Double(lines.count)
    }
    var rate: Int { ScriptRules.rate(round: round, step: step) }

    mutating func normalize() {
        rounds = min(9, max(1, rounds))
        round = min(rounds - 1, max(0, round))
        quarters = min(12, max(1, quarters))
        step = min(10, max(0, step))
        seconds = seconds.isFinite ? min(3155760000, max(0, seconds)) : 0
        if !lines.contains(where: \.hard) { hardOnly = false }
        if !queue.contains(where: { $0.id == current }) {
            current = queue.first?.id
            round = 0
            loop = false
        }
        if current == nil { finished = nil }
        if !lines.contains(where: { $0.id == editing }) { editing = nil }
        if lines.isEmpty { composing = true }
    }
    func validate(_ additions: [String]) -> String? {
        if additions.isEmpty { return "Paste or type a sentence first." }
        if lines.count + additions.count - (editing == nil ? 0 : 1) > ScriptRules.capacity {
            return "Keep up to 99 sentences. Remove some or paste less."
        }
        if additions.contains(where: { !ScriptRules.readable($0) }) {
            return "Include words or numbers in each sentence."
        }
        if additions.contains(where: { $0.count > 500 }) {
            return "Split long sentences into lines of 500 characters or fewer."
        }
        let used = lines.filter { $0.id != editing }.reduce(0) { $0 + $1.text.utf8.count }
        if used + additions.reduce(0, { $0 + $1.utf8.count }) > ScriptRules.maxBytes {
            return "This tape is full. Remove some sentences or paste less."
        }
        return nil
    }
    mutating func commit(_ additions: [String]) {
        guard validate(additions) == nil else { return }
        if let i = lines.firstIndex(where: { $0.id == editing }), let first = additions.first {
            lines[i].text = first
            lines.insert(contentsOf: additions.dropFirst().map { Phrase($0, hard: lines[i].hard) }, at: i + 1)
            if editing == current { round = 0; finished = nil }
        } else {
            let items = additions.map { Phrase($0) }
            lines += items
            if finished != nil || current == nil {
                current = items.first?.id
                finished = nil
                hardOnly = false
                loop = false
                round = 0
            }
        }
        draft = ""
        editing = nil
        composing = false
        normalize()
    }
    mutating func delete(_ id: UUID) {
        guard let i = lines.firstIndex(where: { $0.id == id }), id != editing else { return }
        lines.remove(at: i)
        if current == id {
            current = lines.dropFirst(i).first { !hardOnly || $0.hard }?.id ?? queue.first?.id
            round = 0
            loop = false
        }
        normalize()
    }
    mutating func advance(now: Date) {
        guard selected != nil, finished == nil else { return }
        if round + 1 < rounds { round += 1; return }
        if loop { round = 0; return }
        if let i = queue.firstIndex(where: { $0.id == current }), queue.indices.contains(i+1) {
            current = queue[i+1].id
            round = 0
        } else {
            finished = now
        }
    }
}

enum TapeError: Error { case unreadable, tooLarge }
struct TapeStore {
    private(set) var ready = false
    mutating func read(_ raw: String?) throws -> Session {
        ready = false
        var s = Session()
        if let raw {
            let data = Data(raw.utf8)
            if let old = try? JSONDecoder().decode([String].self, from: data) {
                s.lines = old.map { Phrase($0) }
            } else {
                guard var obj = try JSONSerialization.jsonObject(with: data) as? [String:Any],
                      obj["lines"] != nil, (obj["version"] == nil || (1...2).contains(obj["version"] as? Int ?? 0)),
                      let defaults = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String:Any]
                else { throw TapeError.unreadable }
                for (key, value) in defaults where obj[key] == nil { obj[key] = value }
                s = try JSONDecoder().decode(Session.self, from: JSONSerialization.data(withJSONObject: obj))
            }
        }
        guard Set(s.lines.map(\.id)).count == s.lines.count, s.lines.count <= ScriptRules.capacity,
              s.lines.allSatisfy({ ScriptRules.readable($0.text) && $0.text.count <= 500 }),
              s.finished.map({ $0.timeIntervalSince1970.isFinite && abs($0.timeIntervalSince1970) < 253402300800 }) ?? true else { throw TapeError.unreadable }
        s.normalize()
        ready = true
        return s
    }
    func write(_ s: Session) throws -> String {
        guard ready, var obj = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String:Any]
        else { throw TapeError.unreadable }
        obj["version"] = 2
        let data = try JSONSerialization.data(withJSONObject: obj)
        guard data.count < 500000, let result = String(data: data, encoding: .utf8) else { throw TapeError.tooLarge }
        return result
    }
}
