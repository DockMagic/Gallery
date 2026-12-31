import Foundation

struct Key: Equatable {
    let fifths: Int
    init(_ value: Int) { fifths = (-7...7).contains(value) ? value : 0 }
    static let sharps = ["F","C","G","D","A","E","B"]
    static var flats: [String] { Array(sharps.reversed()) }
    static let degrees = ["I","ii","iii","IV","V","vi","vii°"]
    static let suffixes = ["","m","m","","","m","°"]
    var position: Int { (fifths + 12) % 12 }
    var twin: Key? { abs(fifths) < 5 ? nil : Key(fifths > 0 ? fifths - 12 : fifths + 12) }
    static func at(_ index: Int, prefer: Int) -> Key {
        let i = (index % 12 + 12) % 12
        let normal = Key(i > 6 ? i - 12 : i)
        return normal.twin?.fifths == prefer ? Key(prefer) : normal
    }
    var mark: String { fifths < 0 ? "♭" : "♯" }
    var changed: [String] { Array((fifths < 0 ? Self.flats : Self.sharps).prefix(abs(fifths))) }
    var signature: String { changed.map { $0 + mark }.joined(separator: "  ") }
    var count: String {
        if fifths == 0 { return "No sharps or flats" }
        let sign = fifths > 0 ? "sharp" : "flat"
        return "\(abs(fifths)) \(sign)" + (abs(fifths) == 1 ? "" : "s")
    }
    var short: String { fifths == 0 ? "♮" : "\(abs(fifths))\(mark)" }
    var notes: [String] {
        let letters = ["C","D","E","F","G","A","B"]
        let altered = changed
        return (0..<7).map {
            let letter = letters[((fifths + 7) * 4 + $0) % 7]
            return letter + (altered.contains(letter) ? mark : "")
        }
    }
    var name: String { notes[0] }
    var relative: String { notes[5] + " minor" }
    func chord(_ degree: Int) -> String {
        guard (0..<7).contains(degree) else { return "" }
        return notes[degree] + Self.suffixes[degree]
    }
    func triad(_ degree: Int) -> [Int] {
        guard (0..<7).contains(degree) else { return [] }
        let steps = [0,2,4,5,7,9,11]
        let root = 48 + ((position * 7 + steps[degree]) % 12)
        return [root, root + (Self.suffixes[degree].isEmpty ? 4 : 3), root + (degree == 6 ? 6 : 7)]
    }
}

enum Wheel {
    struct Snap {
        let target: Double
        let peak: Double
        let travelTime: Double

        init(from angle: Double, key: Key) {
            let delta = Wheel.distance(from: angle, to: -30 * Double(key.fifths))
            target = angle + delta
            // A spelling change occupies the same notch. Give it a short stroke
            // toward the sharp or flat side, even when there is no travel.
            let direction = abs(delta) < 0.001 ? (key.fifths < 0 ? 1.0 : -1.0) : (delta > 0 ? 1.0 : -1.0)
            peak = target + direction * 3.5
            travelTime = 0.12 + min(1, abs(delta) / 180) * 0.12
        }
    }

    static func distance(from: Double, to: Double) -> Double {
        guard from.isFinite, to.isFinite else { return 0 }
        let d = to.truncatingRemainder(dividingBy: 360) - from.truncatingRemainder(dividingBy: 360)
        return d - 360 * (d/360).rounded()
    }
    static func nearest(_ angle: Double) -> Int {
        guard angle.isFinite else { return 0 }
        return Int((-angle.truncatingRemainder(dividingBy: 360)/30).rounded())
    }
}

enum BookError: Error { case invalid }
struct Tune: Codable, Equatable {
    var title = ""
    var fifths: Int?
    var steps: [Int] = []
    var key: Key? { fifths.map(Key.init) }
    var hasContent: Bool { !title.isEmpty || !steps.isEmpty }
    var clean: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var valid: Bool {
        (fifths.map { (-7...7).contains($0) } ?? steps.isEmpty)
            && steps.count <= 8 && steps.allSatisfy { (0..<7).contains($0) }
    }
    var issue: String? {
        if key == nil { return "Choose a key on the compass." }
        if steps.isEmpty { return "Add a chord to your progression." }
        if clean.isEmpty { return "Enter a song title." }
        if clean.count > 160 { return "Shorten the title to 160 characters." }
        if clean.contains(where: { $0.isNewline }) { return "Use one line for the song title." }
        return valid ? nil : "Check the progression."
    }
    mutating func put(_ degree: Int, replacing index: Int? = nil) {
        guard key != nil, (0..<7).contains(degree) else { return }
        if let index {
            if steps.indices.contains(index) { steps[index] = degree }
        } else if steps.count < 8 { steps.append(degree) }
    }
    mutating func remove(_ index: Int) {
        guard steps.indices.contains(index) else { return }
        steps.remove(at: index)
    }
    var sequence: String {
        guard let key else { return "" }
        return steps.map(key.chord).joined(separator: " · ")
    }
}

struct Song: Codable, Equatable, Identifiable {
    var id = UUID()
    var saved: Tune
    var edit: Tune?
    var date: Date?
    var current: Tune { edit ?? saved }
    func stamp(now: Date, calendar: Calendar = .current) -> String {
        guard let date, (Date.distantPast...Date.distantFuture).contains(date) else { return "Saved" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US")
        format.timeZone = calendar.timeZone
        format.dateFormat = "MMM d, yyyy"
        return format.string(from: date)
    }
}

struct Book: Codable, Equatable {
    var version: Int? = 1
    var draft = Tune()
    var songs: [Song] = []
    var active: UUID?
    var selected: Int? { songs.firstIndex { $0.id == active } }
    var tune: Tune {
        get { selected.map { songs[$0].current } ?? draft }
        set {
            guard newValue.valid else { return }
            if let i = selected {
                let original = songs[i].saved
                songs[i].edit = original == newValue ? nil : newValue
            } else { draft = newValue }
        }
    }
    var dirty: Bool { selected.map { songs[$0].edit != nil } ?? draft.hasContent }
    mutating func open(_ id: UUID?) {
        if let id {
            guard songs.contains(where: { $0.id == id }) else { return }
        } else if !draft.hasContent || draft.fifths == nil {
            draft.fifths = tune.fifths
        }
        active = id
    }
    mutating func save(now: Date = .now) {
        var value = tune
        guard value.issue == nil else { return }
        value.title = value.clean
        if let i = selected {
            songs[i] = Song(id: songs[i].id, saved: value, date: now)
        } else {
            let song = Song(saved: value, date: now)
            songs.insert(song, at: 0)
            active = song.id
            draft = Tune(fifths: value.fifths)
        }
    }
    mutating func delete(_ id: UUID) {
        if active == id { open(nil) }
        songs.removeAll { $0.id == id }
    }
    mutating func reset() {
        if let i = selected { songs[i].edit = nil } else { draft = Tune(fifths: draft.fifths) }
    }
    var valid: Bool {
        (version ?? 1) == 1 && draft.valid && (active == nil || selected != nil)
        && Set(songs.map(\.id)).count == songs.count
        && songs.allSatisfy { $0.saved.valid && $0.saved.key != nil && !$0.saved.steps.isEmpty && ($0.edit?.valid ?? true) }
    }
    func encoded() throws -> String {
        guard valid else { throw BookError.invalid }
        return String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ raw: String?) throws -> Book {
        guard let raw else { return Book() }
        let book = try JSONDecoder().decode(Book.self, from: Data(raw.utf8))
        guard book.valid else { throw BookError.invalid }
        return book
    }
}
