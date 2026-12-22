import Foundation
import DockMagicKit
import Combine
import AVFoundation

struct Entry: Codable {
    var date: Date
    var title: String
    var minutes: Int
    var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM d · HH:mm"
        return f.string(from: date)
    }
}

struct Session: Codable {
    var minutes = 25
    var elapsed = 0.0
    var last: Date?
    var title = ""
    var log = [Entry]()
    var running: Bool { last != nil }
    var total: Double { Double(minutes * 60) }
    var left: Int { Int(ceil(total - elapsed)) }
    var clock: String { String(format: "%02d:%02d", left/60, left%60) }
    var done: Bool { left == 0 }
    var fraction: Double { 1 - elapsed/total }
    var action: String { running ? "Snuff" : done ? "Light again" : elapsed > 0 ? "Relight" : "Light candle" }
    mutating func reset() { last = nil; elapsed = 0 }
    mutating func toggle(_ now: Date) {
        if running { advance(now); last = nil }
        else {
            if done { reset() }
            last = now
        }
    }
    mutating func advance(_ now: Date) {
        guard let last else { return }
        let delta = now.timeIntervalSince(last)
        guard (0...6).contains(delta) else { self.last = nil; return }
        elapsed += delta
        self.last = now
        if elapsed >= total {
            let end = now.addingTimeInterval(total - elapsed)
            elapsed = total
            self.last = nil
            let label = title.trimmingCharacters(in: .whitespacesAndNewlines)
            log.insert(Entry(date:end, title: label.isEmpty ? "Focus" : label, minutes:minutes), at:0)
            log = Array(log.prefix(3))
            title = ""
        }
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func restore(_ raw: String?, at now: Date) -> Session {
        guard let raw, var s = try? JSONDecoder().decode(Session.self,from:Data(raw.utf8)),
              (1...99).contains(s.minutes), (0...s.total).contains(s.elapsed) else { return Session() }
        s.advance(now)
        return s
    }
    static var example: Session {
        let now = Date()
        return Session(minutes:25,elapsed:383,last:now,title:"Sketch the garden",log:
            ["Read a chapter","Morning pages","Study light"].enumerated().map {
                Entry(date:now.addingTimeInterval(-Double($0.offset+1)*3600),title:$0.element,minutes:[20,25,15][$0.offset])
            })
    }
}

@MainActor final class Hearth: ObservableObject {
    static let shared = Hearth()
    @Published var state = Session()
    @Published var sound = false
    @Published var warning = ""
    private var player: AVAudioPlayer?
    private var subscriptions = Set<AnyCancellable>()
    private var loop: Task<Void,Never>?
    private var writer: Task<Void,Never>?
    private var pending: String?
    private let key = "candle-focus-v1"
    private var loaded = false

    init() {
        DM.tileActions.sink { [weak self] event in
            guard event.widget == "candle-focus", event.action == "wick" else { return }
            Task { @MainActor in self?.toggle() }
        }.store(in:&subscriptions)
        DM.removals.sink { [weak self] id in
            guard id == "candle-focus" else { return }
            Task { @MainActor in
                guard let self else { return }
                self.sound = false
                if self.state.running { self.toggle() }
            }
        }.store(in:&subscriptions)
        Task {
            do {
                let value = try await DM.storageGet(key)
                if !loaded {
                    state = Session.restore(value,at:.now)
                    loaded = true
                    sync()
                }
            } catch { warning = "Couldn’t load sessions" }
        }
    }
    func save() {
        loaded = true
        pending = state.encoded
        guard writer == nil else { return }
        writer = Task {
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(key,value) }
                catch { warning = "Couldn’t save sessions" }
            }
            writer = nil
        }
    }
    func toggle() { state.toggle(.now); sync() }
    func reset() { state.reset(); sync() }
    func sync() {
        save()
        updateSound()
        loop?.cancel()
        guard state.running else { return }
        loop = Task {
            var ticks = 0
            while state.running {
                try? await Task.sleep(for:.seconds(min(1,state.total-state.elapsed)))
                if Task.isCancelled { return }
                state.advance(.now)
                ticks += 1
                if ticks % 5 == 0 || !state.running { save() }
            }
            updateSound()
        }
    }
    func updateSound() {
        guard sound && state.running else { player?.pause(); return }
        if player == nil, let url = DMResources.url("Coals.wav") {
            player = try? AVAudioPlayer(contentsOf:url)
            player?.numberOfLoops = -1
            player?.volume = 0.42
        }
        if player?.play() != true { sound = false; warning = "Audio unavailable" }
    }
}
