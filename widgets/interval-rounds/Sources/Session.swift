import DockMagicKit
import Foundation
import Combine
import AVFoundation

struct SetPlan: Codable, Equatable {
    var name = ""
    var work = 180
    var rest = 60
    var rounds = 3
    var total: Int { (work + rest) * rounds - rest }
    var valid: Bool {
        (10...3599).contains(work) && (10...3599).contains(rest) && (1...20).contains(rounds)
    }
    static func parse(_ value: String) -> Int? {
        let parts = value.components(separatedBy: ":")
        guard parts.count <= 2, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }),
              let a = Int(parts[0]), a <= 3599 else { return nil }
        if parts.count == 1 { return a >= 10 ? a : nil }
        guard parts[1].count == 2, let b = Int(parts[1]), b < 60, a < 60, a*60+b >= 10 else { return nil }
        return a*60+b
    }
}
func clockText(_ n: Int) -> String { String(format:"%02d:%02d", n/60,n%60) }

struct Match: Codable {
    var plan = SetPlan()
    var saved = [SetPlan]()
    var start: Date?
    var held: Double = 0
    var paused = false
    var alerts = true
    var bell = true
    var editable: Bool { start == nil && !paused }
    var key: String { plan.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var index: Int? { saved.firstIndex { $0.name.lowercased() == key.lowercased() } }
    mutating func save() {
        guard !key.isEmpty, plan.valid else { return }
        plan.name = key
        if let index { saved[index] = plan }
        else if saved.count < 12 { saved.append(plan) }
    }
    mutating func reset() { held = 0; start = nil; paused = false }
    mutating func toggle(_ now: Date) {
        if let start {
            held = min(Double(plan.total),max(0,now.timeIntervalSince(start)))
            self.start = nil
            paused = held < Double(plan.total)
        } else {
            if !paused { held = 0 }
            start = now.addingTimeInterval(-held)
            paused = false
        }
    }
    func face(_ now: Date) -> Face {
        let t = Int(min(Double(plan.total),max(0,start.map { now.timeIntervalSince($0) } ?? held)))
        let cycle = plan.work + plan.rest
        let rest = t % cycle >= plan.work
        let done = t == plan.total
        return Face(round:t/cycle+1, phase:done ? "Done" : rest ? "Rest" : "Work",
                    left:done ? 0 : (rest ? cycle : plan.work) - t%cycle, duration:rest ? plan.rest : plan.work)
    }
    static func read(_ string: String) throws -> Match {
        let m = try JSONDecoder().decode(Match.self,from:Data(string.utf8))
        guard m.plan.valid, m.saved.allSatisfy(\.valid), m.held >= 0, m.held <= Double(m.plan.total)
        else { throw CocoaError(.fileReadCorruptFile) }
        return m
    }
}
struct Face {
    let round: Int
    let phase: String
    let left: Int
    let duration: Int
    var remaining: Double { Double(left) / Double(duration) }
}

@MainActor final class Referee: ObservableObject {
    static let shared = Referee()
    @Published var match = Match()
    @Published var ready = false
    @Published var error = ""
    @Published var denied = false
    var visible = true
    private var loading = false
    private var alarm: Task<Void,Never>?
    private var writer: Task<Void,Never>?
    private var removal: AnyCancellable?
    private var player: AVAudioPlayer?
    private let key = "round-bell.v1"
    init() {
        removal = DM.removals.filter { $0 == "round-bell" }.receive(on:RunLoop.main).sink { [weak self] _ in
            Task { @MainActor in
                self?.player?.stop()
                self?.change { $0.reset() }
            }
        }
    }
    func load() async {
        guard !loading && !ready else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) {
                match = try Match.read(raw)
                if match.start != nil { match.toggle(.now) }
            }
            ready = true
            error = ""
            persist()
        } catch { self.error = "Could not load sets" }
    }
    func persist() {
        guard let data = try? JSONEncoder().encode(match) else { return }
        let previous = writer
        writer = Task {
            await previous?.value
            do {
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                error = ""
            } catch { self.error = "Changes not saved" }
        }
    }
    func change(_ edit: (inout Match)->Void) {
        guard ready else { return }
        var next = match
        edit(&next)
        if next.plan != match.plan && next.editable { next.reset() }
        match = next
        persist()
        arm()
    }
    func arm() {
        alarm?.cancel()
        guard let start = match.start else { return }
        alarm = Task {
            while !Task.isCancelled {
                let now = Date()
                let face = match.face(now)
                if face.left > 0 {
                    let deadline = start.addingTimeInterval(floor(now.timeIntervalSince(start))+Double(face.left))
                    do { try await Task.sleep(for:.seconds(max(0.001,deadline.timeIntervalSinceNow))) }
                    catch { return }
                    if Date() < deadline { continue }
                }
                guard !Task.isCancelled else { return }
                let next = match.face(.now)
                if next.left == 0 {
                    match.toggle(.now)
                    persist()
                }
                if match.bell {
                    if player == nil, let url = DMResources.url("strike.wav") { player = try? AVAudioPlayer(contentsOf:url) }
                    player?.currentTime = 0
                    player?.play()
                }
                if !visible && match.alerts {
                    do {
                        try await DM.notify(title:"Round Bell",body:next.left == 0 ? "All rounds complete" : "Round \(next.round) · \(next.phase) · \(clockText(next.left))",sound:false)
                        denied = false
                    } catch { denied = true }
                }
                if next.left == 0 { return }
            }
        }
    }
}
