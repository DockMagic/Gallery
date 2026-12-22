import Foundation
import DockMagicKit
import Combine

enum Rain: String, Codable, CaseIterable {
    case drizzle = "Drizzle", shower = "Shower", storm = "Storm"
    var travel: Double {
        switch self { case .drizzle: 10; case .shower: 6.5; case .storm: 4.2 }
    }
    var icon: String {
        switch self { case .drizzle: "cloud.drizzle.fill"; case .shower: "cloud.rain.fill"; case .storm: "cloud.heavyrain.fill" }
    }
}

enum Lexicon {
    static let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    static func letter(_ input: String) -> String? {
        guard input.count == 1, input.first?.isASCII == true else { return nil }
        let key = input.lowercased()
        guard key.count == 1, let c = key.first, c.isASCII, c.isLetter else { return nil }
        return key
    }
    static let words = """
    rain dew mist sea bay sky fog sun day ice air wind reed lake tide drop snow glow blue
    moon pine leaf rose fern moss pool cloud glass splash river shore pearl light night quiet
    sail wave pier dock boat surf sand coast sand foggy hill park lane home road ride path
    star dark dawn dusk shade clear frost cold calm cool fresh stream brook stone trail green
    raincoat soft flow deep dim street bridge tower train taxi bus lamp neon city roof brick
    fox box wax mix fix six next text exit silk exam extra relax pixel oxen exact index flex
    jump jet jam joy jar just jazz join jade joke juicy major enjoy jelly magic jewel judge
    object adjust subject project reject banjo ninja pajama major injure
    crab globe cabin habit rabbit club table able noble marble web climb robe
    zoo zoom zero zip zone zest zigzag lazy hazy haze size cozy glow buzz maze gaze breeze
    quick quiz quest queen quote equal quite quake quilt quill quiet queue squid liquid square
    over velvet very vivid vine love view visit cave save drive brave move olive novel voice
    king kite key keep walk book rock bark bank fork silk ink milk kind look wake took dark
    warm white gold amber light pink plum lilac rust red gray coral peach honey wood smoke
    blush glow flash smile dream slow shine bloom rise float drift bright drop tiny ripple
    melt sound music echo song hear note bell touch type word hand space desk paper page
    write read learn lead try again speed time start play rest easy open turn hold point
    tea cup bread soup pear lime herb fruit good fast free fine first wish well room main
    soft safe shut shoe face fish bird bear wolf owl duck nest wing tail shell whale seal
    high low tree seed clay earth field grass apple cloud water ocean sleep round wide sweet
    tap pop catch fall bead wash clean swim slide storm spray wet thin blur eyes hush rush
    bend curve curl jump yawn yellow yes yet yoga year yard young yarn busy happy tiny shy
    """.split(whereSeparator: \.isWhitespace).map(String.init)
    static func pool(_ keys: Set<String>) -> [String] {
        keys.isEmpty ? words : words.filter { word in keys.contains { word.contains($0) } }
    }
}

struct Score: Codable, Equatable {
    var date: Date
    var wpm: Int
    var accuracy: Int?
    var caught: Int
    var lost: Int
    var errors: [String:Int]
    var valid: Bool {
        (0...999).contains(wpm) && (0...100).contains(accuracy ?? 0) &&
        caught >= 0 && lost >= 0 && errors.allSatisfy { Lexicon.letter($0.key) == $0.key && $0.value > 0 }
    }
    var stamp: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

struct Falling: Codable {
    let word: String
    var birth: Double
    var index = 0
    var next: String { String(word.dropFirst(index).prefix(1)) }
}
struct Splash {
    let lane: Int
    let birth, position: Double
    let caught: Bool
}

struct Round: Codable {
    let rain: Rain
    let keys: Set<String>
    var elapsed = 0.0
    var lanes = [Falling]()
    var errors = [String:Int]()
    var correct = 0, caught = 0, lost = 0
    var target: Int?
    var wrongAt = -1.0
    var wrongLane: Int?
    var splashes = [Splash]()
    var pool = [String]()
    var recent = [String]()
    enum CodingKeys: CodingKey {
        case rain, keys, elapsed, lanes, errors, correct, caught, lost, target
    }
    init(rain: Rain, keys: Set<String>) {
        self.rain = rain
        self.keys = keys
        pool = Lexicon.pool(keys)
        for offset in [0.23, 0.44, 0.04] {
            lanes.append(Falling(word: choose(), birth: -offset * rain.travel))
        }
    }
    mutating func choose() -> String {
        if pool.isEmpty { pool = Lexicon.pool(keys) }
        let used = lanes.map { $0.word.prefix(1) }
        let choices = pool.filter { !used.contains($0.prefix(1)) && !recent.contains($0) }
        let word = choices.randomElement() ?? pool.filter { !used.contains($0.prefix(1)) }.randomElement() ?? pool.randomElement() ?? "rain"
        recent = Array((recent + [word]).suffix(10))
        return word
    }
    var valid: Bool {
        guard (0..<60).contains(elapsed), lanes.count == 3, correct >= 0, correct < 100000,
              caught >= 0, lost >= 0, target.map({ lanes.indices.contains($0) }) ?? true,
              errors.allSatisfy({ Lexicon.letter($0.key) == $0.key && (1...100000).contains($0.value) }) else { return false }
        return lanes.allSatisfy { Lexicon.words.contains($0.word) && (0..<$0.word.count).contains($0.index) && $0.birth <= elapsed && $0.birth >= elapsed - rain.travel }
    }
    var misses: Int { errors.values.reduce(0,+) }
    var accuracy: Int? {
        correct + misses == 0 ? nil : Int((Double(correct) * 100 / Double(correct + misses)).rounded())
    }
    var over: Bool { elapsed >= 60 }
    func score(_ now: Date) -> Score {
        // One minute of active time, five correct keystrokes per standard word.
        Score(date: now, wpm: Int((Double(correct) / 5).rounded()), accuracy: accuracy, caught: caught, lost: lost, errors: errors)
    }
    func position(_ i: Int) -> Double { (elapsed - lanes[i].birth) / rain.travel }
    mutating func replace(_ i: Int, hit: Bool) {
        splashes.append(Splash(lane: i, birth: elapsed, position: position(i), caught: hit))
        if target == i { target = nil }
        if wrongLane == i { wrongLane = nil }
        let next = choose()
        lanes[i] = Falling(word: next, birth: elapsed)
        if hit { caught += 1 } else { lost += 1 }
    }
    mutating func advance(_ dt: Double) {
        guard dt > 0, dt <= 2, !over else { return }
        elapsed = min(60, elapsed + dt)
        splashes.removeAll { elapsed - $0.birth >= 0.72 }
        for i in lanes.indices where position(i) >= 1 { replace(i, hit: false) }
    }
    mutating func type(_ key: String) {
        guard !over, let letter = Lexicon.letter(key) else { return }
        let order = lanes.indices.sorted { position($0) > position($1) }
        let i = target ?? order.first(where: { lanes[$0].next == letter }) ?? order[0]
        let wanted = lanes[i].next
        guard wanted == letter else {
            errors[wanted, default: 0] += 1
            wrongLane = i
            wrongAt = elapsed
            return
        }
        wrongLane = nil
        target = i
        lanes[i].index += 1
        correct += 1
        if lanes[i].index == lanes[i].word.count { replace(i, hit: true) }
    }
}

struct Logbook: Codable {
    var rain = Rain.drizzle
    var keys = Set<String>()
    var scores = [Score]()
    var best = 0
    var paused: Round?
    mutating func add(_ s: Score) {
        best = max(best, s.wpm)
        scores = Array((scores + [s]).suffix(365))
        paused = nil
    }
    func encode() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ text: String?) throws -> Logbook {
        guard let text else { return Logbook() }
        let b = try JSONDecoder().decode(Logbook.self, from: Data(text.utf8))
        guard b.keys.allSatisfy({ Lexicon.letter($0) == $0 }), b.scores.count <= 365,
              b.scores.allSatisfy(\.valid), (0...999).contains(b.best),
              b.best >= b.scores.map(\.wpm).max() ?? 0,
              b.paused.map({ $0.valid && $0.keys == b.keys && $0.rain == b.rain }) ?? true else { throw CocoaError(.coderReadCorrupt) }
        return b
    }
    static var sample: Logbook {
        var b = Logbook()
        for n in [38,46,41,50,49,43,53,61,56,59,65,62] {
            b.add(Score(date: Date(timeIntervalSince1970: 1769850000), wpm: n, accuracy: 96, caught: 69, lost: 2, errors: ["r":3,"p":1,"f":6,"k":2,"b":1]))
        }
        return b
    }
}

@MainActor final class Records: ObservableObject {
    static let shared = Records()
    @Published var book = Logbook()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var loading = false, saving = false, dirty = false
    func load() async {
        guard !ready, !loading else { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            book = try Logbook.read(try await DM.storageGet("typeDrops1"))
            ready = true
        } catch { failed = true }
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet("typeDrops1", book.encode())
                    unsaved = false
                } catch { unsaved = true }
            }
            saving = false
        }
    }
}
