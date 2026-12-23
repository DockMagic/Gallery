import Foundation

enum Side: String, Codable, CaseIterable {
    case left = "A", right = "B"
    var other: Side { self == .left ? .right : .left }
}

struct Pair: Codable, Equatable {
    var a = 0, b = 0
    subscript(side: Side) -> Int {
        get { side == .left ? a : b }
        set { if side == .left { a = newValue } else { b = newValue } }
    }
    var line: String { "\(a)–\(b)" }
}

struct Setup: Codable, Equatable {
    var a = "", b = ""
    var first: Side = .left
    var golden = false
    func name(_ side: Side) -> String { side == .left ? a : b }
    static func clean(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    var cleaned: Setup { Setup(a: Self.clean(a), b: Self.clean(b), first: first, golden: golden) }
    var problem: String? {
        let t = cleaned
        for name in [t.a,t.b] {
            if !name.unicodeScalars.contains(where: { !$0.properties.isDefaultIgnorableCodePoint && !CharacterSet.controlCharacters.contains($0) }) {
                return "Enter a name for each team."
            }
            if name.count > 100 || name.utf8.count > 1024 { return "Use up to 100 characters per name." }
            if name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) && $0.value != 8205 }) {
                return "Remove hidden control characters from the name."
            }
        }
        if t.a.caseInsensitiveCompare(t.b) == .orderedSame { return "Give the teams different names." }
        return nil
    }
    // Use the first distinct word initials, then the first differing letters
    // for single-word names that start alike.
    func initial(_ side: Side) -> String {
        let ours = name(side), theirs = name(side.other)
        let initials = ours.split(separator: " ").compactMap(\.first)
        let others = theirs.split(separator: " ").compactMap(\.first)
        for (x, y) in zip(initials, others) where x.uppercased() != y.uppercased() {
            return String(x.uppercased().prefix(1))
        }
        let letters = ours.filter { !$0.isWhitespace }
        let otherLetters = theirs.filter { !$0.isWhitespace }
        for (x, y) in zip(letters, otherLetters) where x.uppercased() != y.uppercased() {
            return String(x.uppercased().prefix(1))
        }
        if letters.count > otherLetters.count,
           let extra = letters.dropFirst(otherLetters.count).first(where: { $0.uppercased() != otherLetters.first?.uppercased() }) {
            return String(extra.uppercased().prefix(1))
        }
        return String(letters.prefix(1).uppercased().prefix(1))
    }

    func short(_ side: Side, fits: (String) -> Bool) -> String {
        let ours = name(side), theirs = name(side.other)
        if fits(ours) { return ours }
        let words = ours.split(separator: " "), otherWords = theirs.split(separator: " ")
        if words.count > 1, words.first?.lowercased() == otherWords.first?.lowercased(),
           let last = words.last, last.lowercased() != otherWords.last?.lowercased(),
           fits(String(last)) { return String(last) }
        var prefix = ""
        for letter in ours {
            let next = prefix + String(letter)
            guard fits(next + "…") else { break }
            prefix = next
        }
        prefix = Self.clean(prefix)
        if !prefix.isEmpty && !theirs.lowercased().hasPrefix(prefix.lowercased()) {
            return prefix + "…"
        }
        let initials = String(words.compactMap(\.first)).uppercased()
        let otherInitials = String(otherWords.compactMap(\.first)).uppercased()
        if initials != otherInitials && fits(initials) { return initials }
        return initial(side)
    }
}

struct ResultSet: Equatable {
    var games: Pair
    var breaker: Pair?
    var line: String { games.line + (breaker.map { " (\($0.line))" } ?? "") }
}

struct Score: Equatable {
    private(set) var games = Pair()
    private(set) var points = Pair()
    private(set) var sets = Pair()
    private(set) var completed = [ResultSet]()
    private var opening: Side
    let golden: Bool

    init(_ setup: Setup) { opening = setup.first; golden = setup.golden }
    var breaker: Bool { games == Pair(a: 6, b: 6) }
    var winner: Side? { sets.a == 2 ? .left : sets.b == 2 ? .right : nil }
    var server: Side {
        if breaker && ((points.a + points.b + 1) / 2) % 2 == 1 { return opening.other }
        return opening
    }
    var deuce: Bool { !breaker && points == Pair(a: 3, b: 3) }
    var situation: String {
        if winner != nil { return "Match over" }
        if breaker { return "Tiebreak" }
        if deuce { return golden ? "Golden point" : "Deuce" }
        if max(points.a, points.b) == 4 { return "Advantage" }
        for side in Side.allCases where points[side] == 3 {
            if games[side] >= 5 && games[side] > games[side.other] {
                return sets[side] == 1 ? "Match point" : "Set point"
            }
            return side == server ? "Game point" : "Break point"
        }
        return "Game \(games.a + games.b + 1)"
    }
    func card(_ side: Side) -> String {
        if breaker { return String(points[side]) }
        switch points[side] {
        case 0: return "0"
        case 1: return "15"
        case 2: return "30"
        case 3: return "40"
        default: return "Ad"
        }
    }
    @discardableResult
    mutating func give(_ side: Side) -> Bool {
        guard winner == nil else { return false }
        let tie = breaker
        points[side] += 1
        let lead = points[side] - points[side.other]
        let won = tie ? points[side] >= 7 && lead >= 2 : points[side] >= 4 && (golden || lead >= 2)
        if !won {
            if !tie && points.a == 4 && points.b == 4 { points = Pair(a: 3, b: 3) }
            return true
        }
        games[side] += 1
        if tie || (games[side] >= 6 && games[side] - games[side.other] >= 2) {
            completed.append(ResultSet(games: games, breaker: tie ? points : nil))
            sets[side] += 1
            games = Pair()
        }
        opening = opening.other
        points = Pair()
        return true
    }
}

enum BookError: Error { case invalid, tooLarge, unread }

struct Match: Codable, Equatable, Identifiable {
    let id: UUID
    private(set) var setup: Setup
    private(set) var plays: String
    private(set) var updated: Date
    private(set) var score: Score
    enum CodingKeys: CodingKey { case id, setup, plays, updated }
    init(_ setup: Setup, now: Date = Date()) {
        id = UUID()
        self.setup = setup.cleaned
        plays = ""
        updated = now
        score = Score(setup)
    }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(UUID.self, forKey: .id)
        setup = try box.decode(Setup.self, forKey: .setup).cleaned
        plays = try box.decode(String.self, forKey: .plays)
        updated = try box.decode(Date.self, forKey: .updated)
        guard setup.problem == nil, abs(updated.timeIntervalSince1970) < 253402300800,
              let rebuilt = Self.replay(setup, plays) else { throw BookError.invalid }
        score = rebuilt
    }
    static func replay(_ setup: Setup, _ plays: String) -> Score? {
        var next = Score(setup)
        for byte in plays.utf8 {
            guard (byte == 65 || byte == 66), next.give(byte == 65 ? .left : .right) else { return nil }
        }
        return next
    }
    @discardableResult
    mutating func edit(_ change: Setup) -> Bool {
        guard change.problem == nil, let next = Self.replay(change, plays),
              (score.winner == nil) == (next.winner == nil) else { return false }
        score = next
        setup = change.cleaned
        return true
    }
    mutating func point(_ side: Side, now: Date = Date()) {
        guard score.give(side) else { return }
        plays += side.rawValue
        updated = now
    }
    @discardableResult
    mutating func undo(now: Date = Date()) -> Bool {
        guard !plays.isEmpty else { return false }
        let remaining = String(plays.dropLast())
        guard let next = Self.replay(setup, remaining) else { return false }
        plays = remaining
        score = next
        updated = now
        return true
    }
    var results: String { score.completed.map(\.line).joined(separator: "   ") }
    var finalLines: (sets: String, games: String)? {
        guard let winner = score.winner else { return nil }
        func winnerFirst(_ pair: Pair) -> String { "\(pair[winner])–\(pair[winner.other])" }
        return (winnerFirst(score.sets), score.completed.map { winnerFirst($0.games) }.joined(separator: "  "))
    }
}

struct Draft: Codable, Equatable {
    var target: UUID?
    var setup = Setup()
}

struct Book: Codable, Equatable {
    var version: Int? = 1
    var live: Match?
    var history: [Match] = []
    var finished: UUID?
    var draft: Draft?
    var final: Match? { history.first { $0.id == finished } }
    mutating func prepareRematch() {
        guard let previous = final, live == nil else { return }
        draft = Draft(setup: previous.setup)
        finished = nil
    }
    func find(_ id: UUID) -> Match? { live?.id == id ? live : history.first { $0.id == id } }

    mutating func point(_ side: Side, now: Date = Date()) {
        guard var m = live else { return }
        m.point(side, now: now)
        if m.score.winner != nil {
            history.insert(m, at: 0)
            finished = m.id
            live = nil
        } else { live = m }
    }
    mutating func undo(_ id: UUID, now: Date = Date()) {
        guard live == nil || live?.id == id, var m = find(id), m.undo(now: now) else { return }
        if live == nil { history.removeAll { $0.id == id } }
        finished = nil
        live = m
    }
    mutating func remove(_ id: UUID) {
        if live?.id == id { live = nil }
        if finished == id { finished = nil }
        if draft?.target == id { draft = nil }
        history.removeAll { $0.id == id }
    }
    mutating func commit(_ form: Draft) -> String? {
        if let reason = form.setup.problem { return reason }
        if let id = form.target {
            guard var match = find(id) else { return "This match is no longer available." }
            guard match.edit(form.setup) else { return "That rule changes when the match ends. Undo points first." }
            if live?.id == id { live = match }
            else if let i = history.firstIndex(where: { $0.id == id }) { history[i] = match }
        } else {
            guard live == nil else { return "Finish the current match first." }
            finished = nil
            live = Match(form.setup)
        }
        draft = nil
        return nil
    }
    static func read(_ text: String?) throws -> Book {
        guard let text else { return Book() }
        var book = try JSONDecoder().decode(Book.self, from: Data(text.utf8))
        let ids = book.history.map(\.id) + [book.live?.id].compactMap { $0 }
        guard (book.version ?? 1) == 1, Set(ids).count == ids.count,
              book.live?.score.winner == nil, book.history.allSatisfy({ $0.score.winner != nil }),
              book.finished == nil || (book.live == nil && book.final != nil) else { throw BookError.invalid }
        if let target = book.draft?.target, book.find(target) == nil { throw BookError.invalid }
        book.version = 1
        return book
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 510_000 else { throw BookError.tooLarge }
        return String(decoding: data, as: UTF8.self)
    }
}

enum CourtDate {
    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: now)
        switch calendar.dateComponents([.day], from: start, to: end).day {
        case 0: return "Today"
        case 1: return "Yesterday"
        case -1: return "Tomorrow"
        default:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "MMM d, yyyy"
            return formatter.string(from: date)
        }
    }
    static func count(_ n: Int) -> String { n == 1 ? "1 match" : "\(max(0, n)) matches" }
}
