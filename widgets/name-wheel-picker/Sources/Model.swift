import DockMagicKit
import Foundation
import Combine
import AVFoundation

struct Round: Codable, Equatable {
    var winner: String?
    var removed: Set<String> = []
}

struct Wheel: Codable, Equatable {
    var name = "My wheel"
    var text = ""
    var eliminate = false
    var round = Round()
    var undo: Round?
    var entries: [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: { $0.isNewline }).compactMap {
            let s = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return !s.isEmpty && seen.insert(s).inserted ? s : nil
        }
    }
    var available: [String] { entries.filter { !round.removed.contains($0) } }
    var title: String { name.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled wheel" : name }
    mutating func pick(_ choice: String) {
        guard available.contains(choice) else { return }
        undo = round
        round.winner = choice
        if eliminate { round.removed.insert(choice) }
    }
    mutating func edit(_ value: String) {
        text = value
        let valid = Set(entries)
        round.removed.formIntersection(valid)
        if let winner = round.winner, !valid.contains(winner) { round.winner = nil }
        undo = nil
    }
    mutating func reset() { undo = round; round = Round() }
    mutating func revert() { if let undo { round = undo }; undo = nil }
    var display: [String] {
        entries.filter { !round.removed.contains($0) || $0 == round.winner }
    }
}

struct Book: Codable, Equatable {
    var wheels = [Wheel()]
    var index = 0
    var sound = true
    var current: Wheel {
        get { wheels[index] }
        set { wheels[index] = newValue }
    }
    mutating func add() {
        wheels.append(Wheel(name: "Wheel \(wheels.count + 1)"))
        index = wheels.count - 1
    }
    mutating func delete() {
        wheels.remove(at: index)
        if wheels.isEmpty { wheels = [Wheel()] }
        index = min(index, wheels.count - 1)
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func decode(_ s: String) throws -> Book {
        let b = try JSONDecoder().decode(Book.self, from: Data(s.utf8))
        guard b.wheels.indices.contains(b.index) else { throw CocoaError(.coderReadCorrupt) }
        return b
    }
}

struct Spin {
    let choices: [String]
    let index: Int
    let start: TimeInterval
    var origin = 0
    let duration = 3.6
    var turns: Double { Double(crossings) / Double(choices.count) }
    var crossings: Int { 4 * choices.count + origin - index }
    func progress(_ now: Double) -> Double { max(0, min(1, (now-start)/duration)) }
    func rotation(_ t: Double) -> Double { turns * (1 - pow(1-t, 3)) - Double(origin)/Double(choices.count) }
    func crossing(_ i: Int) -> Double {
        duration * (1 - pow(1 - (Double(i)+0.5)/(turns * Double(choices.count)), 1.0/3))
    }
}

final class WheelModel: ObservableObject {
    static let shared = WheelModel()
    @Published var book = Book()
    @Published var ready = false
    @Published var error = ""
    @Published var spin: Spin?
    private var action: AnyCancellable?
    private var writing = false
    private var player: AVAudioPlayer?
    init() {
        action = DM.tileActions.filter { $0.widget == "spin-wheel" && $0.action == "spin" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.run() }
        Task { await load() }
    }
    @MainActor func load() async {
        do {
            if let raw = try await DM.storageGet("wheels") { book = try Book.decode(raw) }
            error = ""
            ready = true
        } catch { self.error = "Could not load wheels" }
    }
    func update(_ change: (inout Book) -> Void) {
        guard ready, spin == nil else { return }
        var next = book
        change(&next)
        guard let raw = try? next.encoded(), raw.utf8.count < 450000 else {
            error = "Storage full. Shorten a list."
            return
        }
        book = next
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            do {
                while true {
                    let snapshot = book
                    try await DM.storageSet("wheels", snapshot.encoded())
                    self.error = ""
                    if snapshot == book { break }
                }
            } catch { self.error = "Changes unsaved" }
        }
    }
    func run() {
        let choices = book.current.available
        guard ready, spin == nil, let index = choices.indices.randomElement() else { return }
        if book.sound, player == nil, let url = DMResources.url("tick.wav") {
            player = try? AVAudioPlayer(contentsOf: url)
            player?.volume = 0.4
            player?.prepareToPlay()
        }
        let origin = choices.firstIndex(of: book.current.round.winner ?? "") ?? 0
        update { $0.current.pick(choices[index]) }
        guard book.current.round.winner == choices[index] else { return }
        let s = Spin(choices: choices, index: index, start: ProcessInfo.processInfo.systemUptime, origin: origin)
        spin = s
        Task { @MainActor in
            func wait(_ offset: Double) async {
                let remaining = s.start + offset - ProcessInfo.processInfo.systemUptime
                if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }
            }
            if book.sound {
                var last = -1.0
                for i in 0..<s.crossings {
                    let time = s.crossing(i)
                    if time-last < 0.075 { continue }
                    await wait(time)
                    last = ProcessInfo.processInfo.systemUptime - s.start
                    if last < s.duration { player?.currentTime = 0; player?.play() }
                }
            }
            await wait(s.duration)
            spin = nil
            player = nil
        }
    }
}
