import Foundation
import Combine
import DockMagicKit
import AVFoundation

struct Practice: Codable {
    var minutes = 10
    var interval = 0
    var total = 0
    var streak = 0
    var last: Date?
    var elapsed = 0.0
    var end: Date?
    var duration: Double { Double(minutes * 60) }
    var running: Bool { end != nil }
    var active: Bool { running || elapsed > 0 }
    var remaining: Int { Int(ceil(duration - elapsed)) }
    var clock: String { String(format: "%02d:%02d", remaining / 60, remaining % 60) }
    var action: String { running ? "Pause" : active ? "Resume" : "Start" }

    func days(_ now: Date, _ calendar: Calendar = .current) -> Int {
        guard let last else { return 0 }
        let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day
        return gap == 0 || gap == 1 ? streak : 0
    }
    mutating func reset() { elapsed = 0; end = nil }
    mutating func start(_ now: Date) { end = now.addingTimeInterval(duration - elapsed) }
    enum Cue { case quiet, bell, finish, gap }
    mutating func advance(_ now: Date, calendar: Calendar = .current) -> Cue {
        guard let end else { return .quiet }
        let next = duration - end.timeIntervalSince(now)
        guard next >= elapsed, next - elapsed < 6 else { self.end = nil; return .gap }
        if next >= duration {
            total += minutes
            if last.map({ calendar.isDate($0, inSameDayAs: end) }) != true {
                streak = days(end, calendar) + 1
            }
            last = end
            reset()
            return .finish
        }
        let old = Int(elapsed)
        elapsed = next
        let step = interval * 60
        return step > 0 && old / step < Int(next) / step ? .bell : .quiet
    }
    static func read(_ raw: String?) throws -> Practice {
        guard let raw else { return Practice() }
        var p = try JSONDecoder().decode(Practice.self, from: Data(raw.utf8))
        guard (1...60).contains(p.minutes), (0..<p.minutes).contains(p.interval),
              (0..<p.duration).contains(p.elapsed), (0...100000000).contains(p.total),
              (0...p.total).contains(p.streak) else { throw CocoaError(.coderReadCorrupt) }
        p.end = nil
        return p
    }
}

// Mono PCM. Closely spaced modes beat slowly as the higher partials fade.
func bowlWave() -> Data {
    let rate = 22050, count = rate * 9
    var data = Data("RIFF".utf8)
    func word(_ n: Int, _ bytes: Int = 4) {
        for i in 0..<bytes { data.append(UInt8(truncatingIfNeeded: n >> (8*i))) }
    }
    word(36 + count*2)
    data.append(Data("WAVEfmt ".utf8))
    word(16); word(1,2); word(1,2); word(rate); word(rate*2); word(2,2); word(16,2)
    data.append(Data("data".utf8)); word(count*2)
    let modes = [(293.66,0.37,2.6),(294.08,0.16,2.2),(804.5,0.105,1.8),
                 (805.3,0.06,1.4),(1511.0,0.045,0.72),(2420.0,0.025,0.24),(146.8,0.12,0.05)]
    for i in 0..<count {
        let t = Double(i)/Double(rate)
        var value = 0.0
        for (hz,level,tau) in modes { value += level * sin(2 * .pi * hz * t) * exp(-t/tau) }
        word(Int(25500 * value * min(1,t*120,(9-t)*2)),2)
    }
    return data
}

final class Sitting: ObservableObject {
    static let shared = Sitting()
    @Published var p = Practice()
    @Published var ready = false
    @Published var notice = ""
    @Published var rippling = false
    @Published var strike = Date.distantPast
    private var player: AVAudioPlayer?
    private var bag = Set<AnyCancellable>()
    private var ticking: Task<Void,Never>?
    private var write: Task<Void,Never>?
    private let key = "singing-bowl.practice"
    private init() {
        DM.tileActions.filter { $0.widget == "singing-bowl" && $0.action == "strike" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.toggle() }.store(in:&bag)
        DM.removals.filter { $0 == "singing-bowl" }.receive(on: RunLoop.main).sink { [weak self] _ in
            self?.player?.stop()
            if self?.p.running == true { self?.toggle() }
        }.store(in:&bag)
        Task { await load() }
    }
    @MainActor func load() async {
        do {
            p = try Practice.read(try await DM.storageGet(key))
            ready = true
            notice = ""
        } catch { notice = "Couldn’t load practice" }
    }
    func save() {
        guard ready, let data = try? JSONEncoder().encode(p) else { return }
        let previous = write
        write = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet(key,String(decoding:data,as:UTF8.self)) }
            catch { notice = "Couldn’t save practice" }
        }
    }
    func ring(soft: Bool = false) {
        strike = Date()
        rippling = true
        Task { @MainActor in
            try? await Task.sleep(for:.seconds(4))
            if Date().timeIntervalSince(strike) >= 3.8 { rippling = false }
        }
        if player == nil { player = try? AVAudioPlayer(data:bowlWave()) }
        player?.currentTime = 0
        player?.volume = soft ? 0.45 : 0.8
        if player?.play() != true { notice = "Sound unavailable"; player = nil }
    }
    func reset() {
        ticking?.cancel()
        player?.stop()
        strike = .distantPast
        rippling = false
        notice = ""
        p.reset()
        save()
    }
    func toggle() {
        guard ready else { return }
        ticking?.cancel()
        notice = ""
        if p.running {
            player?.stop()
            if p.advance(Date()) == .finish { ring(); notice = "Session complete" }
            p.end = nil
        } else {
            p.start(Date())
            if p.elapsed == 0 { ring() }
            ticking = Task { @MainActor in
                while let end = p.end {
                    let delay = max(0.01,end.timeIntervalSinceNow - Double(p.remaining - 1))
                    do { try await Task.sleep(for:.seconds(min(delay,1))) } catch { return }
                    guard !Task.isCancelled else { return }
                    switch p.advance(Date()) {
                    case .finish: ring(); notice = "Session complete"
                    case .bell: ring(soft:true)
                    case .gap: notice = "Session paused"
                    case .quiet: break
                    }
                    if !p.running || Int(p.elapsed) % 5 == 0 { save() }
                }
            }
        }
        save()
    }
}
