import Foundation

enum Clef: String, Codable, CaseIterable {
    case treble = "Treble", bass = "Bass"
    var bottom: Int { self == .treble ? 30 : 18 } // E4 and G2, in diatonic steps from C0
}

struct Pitch: Codable, Equatable {
    var clef: Clef
    var step: Int  // zero is the bottom line, two steps per staff space
    static let steps = -2...10
    static let letters = ["C","D","E","F","G","A","B"]
    static let semitones = [0,2,4,5,7,9,11]
    var index: Int { (clef.bottom + step) % 7 }
    var octave: Int { (clef.bottom + step) / 7 }
    var name: String { Self.letters[index] + String(octave) }
    var id: String { clef.rawValue + name }
    var midi: Int { 12 * (octave + 1) + Self.semitones[index] }
    func keyboardMidi(_ key: Int) -> Int {
        12 * (octave + 1) + key
    }
    static func key(_ input: String) -> Int? {
        letters.firstIndex(of: input.uppercased())
    }
    static func daily(_ now: Date, zone: TimeZone = .current) -> Pitch {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        // Count local civil dates, independent of UTC midnight and DST.
        let local = calendar.dateComponents([.year,.month,.day], from: now)
        calendar.timeZone = TimeZone(secondsFromGMT:0)!
        let midnight = calendar.date(from: local) ?? now
        let days = Int(floor(midnight.timeIntervalSinceReferenceDate / 86400))
        let day = (days % 26 + 26) % 26
        return Pitch(clef: day % 2 == 0 ? .treble : .bass, step: (day * 5 % 13) - 2)
    }
}

struct Record: Codable, Equatable {
    var tries = 0
    var wins = 0
    var seconds = 0.0
    var misses = 0.0
    mutating func add(_ elapsed: Double, correct: Bool) {
        let t = min(12, max(0.1, elapsed))
        seconds = tries == 0 ? t : 0.65 * seconds + 0.35 * t
        misses = 0.6 * misses + (correct ? 0 : 0.4)
        wins += correct ? 1 : 0
        tries += 1
    }
    var weight: Double { tries == 0 ? 2.5 : 1 + min(5, seconds) * 0.8 + misses * 4 }
    var valid: Bool {
        (0...100_000_000).contains(tries) && (0...tries).contains(wins)
            && (0...12).contains(seconds) && (0...1).contains(misses)
    }
}

struct Round: Codable, Equatable {
    static let beat = 3.0
    static let count = 10
    static let duration = beat * Double(count)
    var queue: [Pitch]
    var elapsed = 0.0
    var slot = 0
    var score = 0
    var choice: Int?
    var done: Bool { slot == Self.count }
    var fraction: Double { min(1,max(0,elapsed / Self.beat - Double(slot))) }
    var valid: Bool {
        queue.count == Self.count && (0...Self.duration).contains(elapsed)
        && slot == Int(elapsed / Self.beat) && (0...(slot + (choice == nil ? 0 : 1))).contains(score)
        && (choice == nil || (!done && (0...6).contains(choice!)))
    }
}

struct Lesson: Codable, Equatable {
    var note: Pitch
    var records: [String: Record] = [:]
    var streak = 0
    var missed = false
    var practiceTime = 0.0
    var timed = false
    var round: Round?
    var current: Pitch {
        if timed, let round, !round.done { return round.queue[round.slot] }
        return note
    }
    var totals: (wins: Int, tries: Int) {
        records.values.reduce((0,0)) { ($0.0 + $1.wins, $0.1 + $1.tries) }
    }
    func pitches(_ clef: Clef) -> [Pitch] {
        Pitch.steps.map { Pitch(clef: clef, step: $0) }
    }
    func pick(_ clef: Clef, after previous: Pitch?, draw: Double = .random(in: 0..<1)) -> Pitch {
        let candidates = pitches(clef).filter { $0 != previous }
        let weights = candidates.map { records[$0.id, default: Record()].weight }
        var ticket = weights.reduce(0,+) * draw
        for (p,w) in zip(candidates,weights) {
            ticket -= w
            if ticket < 0 { return p }
        }
        return candidates[candidates.count - 1]
    }
    mutating func changeClef(_ clef: Clef) {
        guard clef != note.clef else { return }
        note = pick(clef, after: nil)
        practiceTime = 0
        missed = false
        round = nil
    }
    mutating func start() {
        timed = true
        var queue = [pick(note.clef,after:round?.queue.last)]
        for _ in 1..<Round.count { queue.append(pick(note.clef, after: queue.last)) }
        round = Round(queue: queue)
    }
    mutating func log(_ pitch: Pitch, _ time: Double, _ hit: Bool) {
        records[pitch.id, default: Record()].add(time, correct: hit)
        streak = hit ? streak + 1 : 0
    }
    // Advance only while visible. Sleep and interruptions do not use up a round.
    mutating func advance(_ dt: Double) {
        guard dt > 0, dt.isFinite else { return }
        if !timed {
            if dt <= 60 { practiceTime = min(12, practiceTime + dt) }
        } else if dt <= 2.5, var r = round, !r.done {
            r.elapsed = min(Round.duration, r.elapsed + dt)
            while r.slot < Int(r.elapsed / Round.beat) {
                if r.choice == nil { log(r.queue[r.slot], Round.beat, false) }
                r.slot += 1
                r.choice = nil
            }
            round = r
        }
    }
    mutating func answer(_ key: Int) {
        guard (0...6).contains(key) else { return }
        let pitch = current
        let hit = key == pitch.index
        if timed {
            guard var r = round, !r.done, r.choice == nil else { return }
            log(pitch, r.fraction * Round.beat, hit)
            r.choice = key
            if hit { r.score += 1 }
            round = r
        } else {
            if !missed { log(note, practiceTime, hit) }
            missed = !hit
            if hit {
                note = pick(note.clef, after: note)
                practiceTime = 0
            }
        }
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func restore(_ string: String) -> Lesson? {
        guard let x = try? JSONDecoder().decode(Self.self, from: Data(string.utf8)),
              Pitch.steps.contains(x.note.step), (0...12).contains(x.practiceTime),
              x.round?.valid != false, x.round?.queue.allSatisfy({ $0.clef == x.note.clef && Pitch.steps.contains($0.step) }) != false,
              x.records.values.allSatisfy({ $0.valid }) else { return nil }
        let ids = Set(Clef.allCases.flatMap { x.pitches($0).map(\.id) })
        guard Set(x.records.keys).isSubset(of: ids), (0...x.totals.wins).contains(x.streak) else { return nil }
        return x
    }
}
