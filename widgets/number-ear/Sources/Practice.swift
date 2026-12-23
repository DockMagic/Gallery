import Foundation

enum Lesson: String, Codable, CaseIterable {
    case small, hundred, prices, years, phone
    var title: String {
        switch self {
        case .small: "0 to 20"
        case .hundred: "Up to 100"
        case .prices: "Prices"
        case .years: "Years"
        case .phone: "Phone numbers"
        }
    }
    var short: String { self == .phone ? "Phone" : title }
    var hint: String {
        switch self {
        case .small: "Whole numbers from zero to twenty"
        case .hundred: "Whole numbers from zero to one hundred"
        case .prices: "Euros • last two digits are cents"
        case .years: "Four-digit years from 1900 to 2099"
        case .phone: "Ten digits • keep the first zero"
        }
    }
    var digits: Int {
        switch self {
        case .small: 2
        case .hundred: 3
        case .prices, .years: 4
        case .phone: 10
        }
    }
    func generate() -> [String] {
        var rng = SystemRandomNumberGenerator()
        return generate(using: &rng)
    }

    func generate<R: RandomNumberGenerator>(using rng: inout R) -> [String] {
        switch self {
        case .small: return (0...20).shuffled(using: &rng).prefix(10).map(String.init)
        case .hundred:
            // Guarantee practice across the three tricky decades.
            var values = [70,80,90].map { $0 + Int.random(in: 0...9, using: &rng) }
            for n in (0...100).shuffled(using: &rng) where values.count < 10 && !values.contains(n) {
                values.append(n)
            }
            return values.shuffled(using: &rng).map(String.init)
        case .years: return (1900...2099).shuffled(using: &rng).prefix(10).map(String.init)
        case .prices, .phone:
            // Sample the entire price or all nine digits after the trunk zero.
            let range = self == .prices ? 1...9999 : 100_000_000...999_999_999
            let prefix = self == .phone ? "0" : ""
            var prompts: [String] = []
            while prompts.count < 10 {
                let value = prefix + String(Int.random(in: range, using: &rng))
                if !prompts.contains(value) { prompts.append(value) }
            }
            return prompts
        }
    }

    // Store cents as digits. Never convert a phone number to an integer.
    func parse(_ input: String) -> String? {
        guard input.utf8.prefix(65).count <= 64 else { return nil }
        var raw = ""
        for char in input.trimmingCharacters(in: .whitespacesAndNewlines) {
            if char.isNumber, char.unicodeScalars.allSatisfy({ CharacterSet.decimalDigits.contains($0) }),
               let digit = char.wholeNumberValue, (0...9).contains(digit) {
                raw += String(digit)
            } else if self == .prices && ".,٫".contains(char) && !raw.contains(".") {
                raw += "."
            } else if self == .phone && (char.isWhitespace || "-()".contains(char)) {
                continue
            } else { return nil }
        }
        if let dot = raw.firstIndex(of: ".") {
            let cents = raw[raw.index(after: dot)...]
            guard raw.distance(from: raw.startIndex, to: dot) <= 2, (1...2).contains(cents.count) else { return nil }
            raw = String(raw[..<dot]) + cents + (cents.count == 1 ? "0" : "")
        }
        guard (1...digits).contains(raw.count) else { return nil }
        if self == .phone { return raw.count == digits ? raw : nil }
        guard let n = Int(raw) else { return nil }
        if self == .years { return raw.count == 4 ? raw : nil }
        if self == .small && n > 20 || self == .hundred && n > 100 { return nil }
        return String(n)
    }

    func display(_ raw: String) -> String {
        if self == .prices, let cents = Int(raw), (0...9999).contains(cents) {
            return "€\(cents / 100)." + String(format: "%02d", cents % 100)
        }
        if self == .phone { return Self.pairs(raw).joined(separator: " ") }
        return raw
    }

    static func pairs(_ raw: String) -> [String] {
        var parts: [String] = []
        for (i, char) in raw.enumerated() {
            if i.isMultiple(of: 2) { parts.append(String(char)) }
            else { parts[parts.count - 1].append(char) }
        }
        return parts
    }

    func speech(_ raw: String, language: String) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: language)
        f.numberStyle = .spellOut
        func words(_ n: Int) -> String { f.string(from: NSNumber(value: n)) ?? String(n) }
        let code = language.prefix(2)
        if self == .phone {
            if code == "fr" {
                return Self.pairs(raw).map { pair in
                    let n = Int(pair) ?? 0
                    return (pair.hasPrefix("0") ? words(0) + " " : "") + words(n)
                }.joined(separator: ", ")
            }
            return raw.compactMap { $0.wholeNumberValue }.map(words).joined(separator: ", ")
        }
        guard let n = Int(raw), n >= 0 else { return "" }
        if self == .years, (1900...2099).contains(n) {
            let tag = language.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? ""
            return Self.year(n, language: tag) { words($0).replacingOccurrences(of: "\u{ad}", with: "") }
        }
        guard self == .prices else { return words(n) }
        let a = n / 100, b = n % 100
        if code == "fr" || code == "en" {
            let units = words(a) + (a == 1 || (a == 0 && code == "fr") ? " euro" : " euros")
            let cents = code == "fr" ? (b == 1 ? " centime" : " centimes") : (b == 1 ? " cent" : " cents")
            return units + (b == 0 ? "" : (code == "fr" ? " et " : " and ") + words(b) + cents)
        }
        let currency = NumberFormatter()
        currency.locale = f.locale
        currency.numberStyle = .currency
        currency.currencyCode = "EUR"
        currency.minimumFractionDigits = 2
        currency.maximumFractionDigits = 2
        return currency.string(from: NSNumber(value: Double(n) / 100)) ?? display(raw)
    }

    private static func year(_ n: Int, language: Substring, words: (Int) -> String) -> String {
        let suffix = n % 100
        let tail = suffix == 0 ? "" : words(suffix)
        switch language {
        case "en":
            if n == 1900 { return "nineteen hundred" }
            if n < 1910 { return "nineteen oh " + tail }
            if n < 2000 { return "nineteen " + tail }
            if n == 2000 { return "two thousand" }
            if n < 2010 { return "two thousand and " + tail }
            return "twenty " + tail
        case "de" where n < 2000: return "neunzehnhundert" + tail
        case "nl":
            if n < 2000 { return "negentienhonderd" + tail }
            return suffix == 0 ? "tweeduizend" : "tweeduizend " + tail
        case "sv": return (n < 2000 ? "nittonhundra" : "tjugohundra") + tail
        case "da", "nb", "no", "nn":
            let hundreds = language == "da" ? "nitten hundrede" : "nitten hundre"
            if n >= 2000 { return words(n) }
            return suffix == 0 ? hundreds : hundreds + " og " + tail
        case "zh", "yue":
            return String(n).compactMap { $0.wholeNumberValue }.map { $0 == 0 ? "零" : words($0) }.joined() + "年"
        case "ja": return words(n) + "年"
        case "ko": return words(n) + "년"
        default: return words(n)
        }
    }
}

func elapsedText(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "—" }
    if seconds >= 3600 { return String(format: "%.1f h", seconds / 3600) }
    if seconds >= 60 { return String(format: "%.1f min", seconds / 60) }
    return String(format: "%.1f s", max(0.1, seconds))
}

struct Attempt: Codable, Equatable {
    var heard: String
    var typed: String
    var correct: Bool { heard == typed }
}

struct Session: Codable, Equatable {
    var prompts: [String]
    var answers: [Attempt] = []
    var draft = ""
    var feedback = false
    var review = false
    var done: Bool { answers.count >= prompts.count }
    var current: String? { done ? nil : prompts[answers.count] }
    var missed: [Attempt] { answers.filter { !$0.correct } }
    var score: Int { answers.count - missed.count }
    var last: Attempt? { feedback ? answers.last : nil }
    var drawerOpen: Bool { (feedback || done) && answers.last?.correct == true }
}

struct Record: Codable, Equatable {
    var streak = 0
    var best: Double?
    var session: Session?
    var lastRound: [Attempt] = []
    var confusions: [String:Int] = [:]
    var played: Bool { best != nil || streak > 0 || !lastRound.isEmpty || session?.answers.isEmpty == false }
    var patterns: [(key: String, value: Int)] {
        confusions.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
    }

    mutating func start(_ lesson: Lesson, review: Bool = false) {
        let prompts = review ? lastRound.filter { !$0.correct }.map(\.heard) : lesson.generate()
        guard !prompts.isEmpty else { return }
        session = Session(prompts: prompts, review: review)
    }

    mutating func check(_ lesson: Lesson, elapsed: Double?) {
        guard var s = session, !s.feedback, let heard = s.current,
              let typed = lesson.parse(s.draft) else { return }
        let answer = Attempt(heard: heard, typed: typed)
        s.answers.append(answer)
        s.feedback = !s.done
        s.draft = ""
        session = s
        guard !s.review else { return }
        if s.done { lastRound = s.answers }
        if answer.correct {
            streak = min(streak, Int.max - 1) + 1
            if let t = elapsed, t.isFinite, t > 0, t < 86400 { best = min(t, best ?? t) }
        } else {
            streak = 0
            let a = String(repeating: "0", count: max(0, typed.count - heard.count)) + heard
            let b = String(repeating: "0", count: max(0, heard.count - typed.count)) + typed
            for (i, pair) in zip(a, b).enumerated() where pair.0 != pair.1 {
                let key: String
                if (lesson == .hundred || lesson == .small) && i == a.count - 2 {
                    key = "\((pair.0.wholeNumberValue ?? 0) * 10) → \((pair.1.wholeNumberValue ?? 0) * 10)"
                } else { key = "\(pair.0) → \(pair.1)" }
                confusions[key] = min(confusions[key, default: 0], Int.max - 1) + 1
            }
        }
    }
}

struct Book: Codable, Equatable {
    var version = 2
    var language = "fr-FR"
    var level = Lesson.prices
    var records: [String: Record] = [:]
    var key: String { language + "/" + level.rawValue }
    var record: Record {
        get { records[key] ?? Record() }
        set { records[key] = newValue }
    }

    enum Invalid: Error { case incompatible, full }
    static func read(_ text: String?) throws -> Book {
        guard let text else { return Book() }
        let data = Data(text.utf8)
        let decoder = JSONDecoder()
        struct Header: Decodable { var version: Int? }
        let v = try decoder.decode(Header.self, from: data).version ?? 1
        if v == 1 {
            struct Prior: Decodable { var language: String; var level: Lesson; var streak: Int; var best: Double? }
            let old = try decoder.decode(Prior.self, from: data)
            guard old.streak >= 0, old.best.map({ $0 > 0 && $0 < 86400 }) ?? true else { throw Invalid.incompatible }
            var book = Book(language: old.language, level: old.level)
            book.record = Record(streak: old.streak, best: old.best)
            return book
        }
        guard v == 2 else { throw Invalid.incompatible }
        let book = try decoder.decode(Book.self, from: data)
        for (key,r) in book.records {
            guard let id = key.split(separator:"/").last, let level = Lesson(rawValue: String(id)),
                  r.streak >= 0, r.best.map({ $0 > 0 && $0 < 86400 }) ?? true,
                  r.lastRound.count <= 10, r.confusions.values.allSatisfy({ $0 >= 0 })
            else { throw Invalid.incompatible }
            if let s = r.session {
                guard (1...10).contains(s.prompts.count), s.answers.count <= s.prompts.count,
                      s.prompts.allSatisfy({ level.parse($0) == $0 }),
                      !s.feedback || (!s.answers.isEmpty && !s.done),
                      s.draft.utf8.count <= 64,
                      zip(s.prompts, s.answers).allSatisfy({ $0 == $1.heard })
                else { throw Invalid.incompatible }
            }
            for a in r.lastRound + (r.session?.answers ?? []) {
                guard level.parse(a.heard) == a.heard, level.parse(a.typed) == a.typed else { throw Invalid.incompatible }
            }
        }
        return book
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 510_000 else { throw Invalid.full }
        return String(decoding: data, as: UTF8.self)
    }
}

// Continuous listening time excludes sleep. A closed round can resume unranked.
struct AnswerClock {
    var start: SuspendingClock.Instant?
    mutating func begin(now: SuspendingClock.Instant = .now) {
        if start == nil { start = now }
    }
    mutating func end(now: SuspendingClock.Instant = .now) -> Double? {
        defer { start = nil }
        guard let start else { return nil }
        let parts = start.duration(to: now).components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}
