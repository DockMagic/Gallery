import Foundation
import DockMagicKit
import SwiftUI
import AVFoundation
import Combine

struct ResponseMark {
    let id = UUID()
    let result:String
    let delta:Duration?
    var success:Bool { result == "Together!" }
    var caption:String {
        guard let delta else { return "Miss · no tap" }
        let parts = delta.components
        let ms = (Double(parts.seconds)*1000 + Double(parts.attoseconds)/1e15).rounded()
        return result + "  " + String(format:"%+.0f ms",ms)
    }
    static func nearest(next:Duration, previous:Duration?) -> Duration {
        if let previous, previous > .milliseconds(120), previous < .zero - next { return previous }
        return next
    }
}

struct Round: Codable, Equatable {
    static let pairs = [(2,3),(3,4),(3,5),(4,5),(3,7),(5,6),(5,7),(7,8)]
    var index = 0
    var lives = 5
    var cycles = 0
    var practice = false
    var hit = false
    var valid: Bool { Self.pairs.indices.contains(index) && (1...5).contains(lives) && (0...2).contains(cycles) }
    var pair: (Int,Int) { Self.pairs.indices.contains(index) ? Self.pairs[index] : (2,3) }
    var length: Int { pair.0 * pair.1 }
    var bpm: Int { 120 + 16 * min(7,max(0,index)) }
    var interval: Double { 60 / Double(bpm) }
    func beats(_ n:Int) -> Int {
        (n.isMultiple(of: pair.0) ? 1 : 0) + (n.isMultiple(of: pair.1) ? 2 : 0)
    }
    mutating func tap(delta:Duration) -> String {
        tap(offset:Double(delta.components.seconds)+Double(delta.components.attoseconds)/1e18)
    }
    mutating func tap(offset: Double) -> String {
        guard offset.isFinite else { return "Invalid time" }
        if abs(offset) <= 0.120000001 && !hit {
            hit = true
            return "Together!"
        }
        penalize()
        return hit ? "Extra tap" : (offset < 0 ? "Too early" : "Too late")
    }
    mutating func penalize() {
        if !practice && lives > 0 { lives -= 1 }
    }
    mutating func finish() -> String {
        if !hit { penalize() }
        let message = hit ? "Together!" : "Miss"
        hit = false
        if lives == 0 { return "Game over" }
        if practice { return message }
        cycles += 1
        if cycles == 3 {
            if index == Self.pairs.count-1 { return "All levels complete" }
            cycles = 0
            index += 1
            return "Level \(index+1)"
        }
        return message
    }
}

struct Record: Codable {
    var best = 0
    var muted = false
    var paused: Round?
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String?) throws -> Record {
        guard let raw else { return Record() }
        struct Legacy: Decodable { var best:Int; var muted:Bool?; var paused:Round? }
        let r = try JSONDecoder().decode(Legacy.self,from:Data(raw.utf8))
        return Record(best:min(Round.pairs.count,max(0,r.best)), muted:r.muted ?? false,
                      paused:r.paused?.valid == true ? r.paused : nil)
    }
}

final class Kit {
    var players:[AVAudioPlayer] = []
    func prepare() throws {
        if players.count == 4 { return }
        players = try (0..<4).map { mask in
            let player = try AVAudioPlayer(data:Self.wave(mask))
            player.prepareToPlay()
            return player
        }
    }
    func stop() { for p in players { p.stop() } }
    static func wave(_ mask:Int) -> Data {
        var data = Data()
        func ascii(_ s:String) { data.append(contentsOf:s.utf8) }
        func word(_ x:Int) {
            data.append(UInt8(truncatingIfNeeded:x))
            data.append(UInt8(truncatingIfNeeded:x >> 8))
        }
        func long(_ x:Int) { word(x); word(x >> 16) }
        let rate = 24000, count = 5760
        ascii("RIFF"); long(36+2*count); ascii("WAVEfmt "); long(16)
        word(1); word(1); long(rate); long(rate*2); word(2); word(16)
        ascii("data"); long(2*count)
        for i in 0..<count {
            let t = Double(i)/Double(rate)
            func voice(_ f:Double,_ decay:Double) -> Double {
                let phase = 2*Double.pi*f*t + 2.2*(1-exp(-110*t))
                return exp(-decay*t)*(sin(phase)+0.32*sin(phase*1.58)+0.17*sin(phase*2.36))
            }
            var v = 0.17*voice(1040,180)
            if mask & 1 != 0 { v += voice(112,18) }
            if mask & 2 != 0 { v += 0.83*voice(246,25) }
            word(Int(v*10500*min(1,Double(count-i)/240)))
        }
        return data
    }
}

@MainActor final class Session: ObservableObject {
    static let shared = Session()
    @Published var record = Record()
    @Published var round = Round()
    @Published var running = false
    @Published var pulse = 0
    @Published var mark:ResponseMark?
    var previousTarget:ContinuousClock.Instant?
    @Published var message = ""
    @Published var status = "Loading"
    @Published var silent = false
    let kit = Kit()
    var loop:Task<Void,Never>?
    var saveTask:Task<Void,Never>?
    var removal: AnyCancellable?
    let key = "double-drum.v1"
    var target = ContinuousClock.now
    var loaded = false
    init() {
        removal = DM.removals.sink { id in
            if id == "double-drum" { Task { @MainActor in Session.shared.pause() } }
        }
        load()
    }
    func load() {
        status = "Loading"
        Task {
            do {
                record = try Record.read(try await DM.storageGet(key))
                round = record.paused ?? Round()
                loaded = true
                status = ""
            } catch { status = "Read failed" }
        }
    }
    func save() {
        guard loaded else { return }
        let previous = saveTask
        saveTask = Task {
            await previous?.value
            do {
                try await DM.storageSet(key,record.encode())
                status = ""
            } catch { status = "Unsaved" }
        }
    }
    func checkpoint() {
        var r = round
        r.hit = false
        record.paused = r
        save()
    }
    func pause() {
        guard running else { return }
        loop?.cancel()
        kit.stop()
        running = false
        pulse = 0
        round.hit = false
        message = "Paused"
        checkpoint()
    }
    func end(_ result:String) {
        loop?.cancel()
        running = false
        pulse = 0
        message = result
        record.paused = nil
        save()
    }
    func toggle() {
        record.muted.toggle()
        if record.muted { kit.stop() }
        save()
    }
    func tap() {
        guard running else { return }
        let now = ContinuousClock.now
        let upcoming = target.duration(to:now)
        guard upcoming < .seconds(0.4) else { return }
        let delta = ResponseMark.nearest(next:upcoming,previous:previousTarget?.duration(to:now))
        let result = round.tap(delta:delta)
        mark = ResponseMark(result:result,delta:delta)
        message = mark?.caption ?? result
        if round.lives == 0 { end("Game over") }
        else if !round.practice { checkpoint() }
    }
    func start(_ r:Round) {
        guard loaded, !running, r.valid else { return }
        previousTarget = nil
        mark = nil
        round = r
        silent = false
        do { try kit.prepare() } catch { silent = true }
        running = true
        message = "Get ready"
        if !r.practice { record.best = max(record.best,r.index+1) }
        checkpoint()
        let first = ContinuousClock.now.advanced(by:.seconds(0.65))
        target = first.advanced(by:.seconds(Double(round.length-1)*round.interval))
        loop = Task {
            var next = first
            while !Task.isCancelled {
                for n in 1...round.length {
                    do { try await Task.sleep(until:next, tolerance:.milliseconds(1), clock:.continuous) }
                    catch { return }
                    guard !Task.isCancelled else { return }
                    if next.duration(to:.now) > .milliseconds(100) { pause(); return }
                    pulse = n
                    if n == 1 && message == "Get ready" { message = "Count the pulses" }
                    if !record.muted && !silent {
                        let mask = round.beats(n)
                        if kit.players.indices.contains(mask) {
                            let player = kit.players[mask]
                            player.currentTime = 0
                            if !player.play() { silent = true }
                        } else { silent = true }
                    }
                    if n < round.length { next = next.advanced(by:.seconds(round.interval)) }
                }
                do { try await Task.sleep(until:target.advanced(by:.milliseconds(121)),tolerance:.milliseconds(1),clock:.continuous) }
                catch { return }
                guard !Task.isCancelled else { return }
                if target.duration(to:.now) > .milliseconds(230) { pause(); return }
                let old = round.index
                if !round.hit {
                    mark = ResponseMark(result:"Miss",delta:nil)
                }
                let outcome = round.finish()
                message = mark?.caption ?? outcome
                previousTarget = target
                if old != round.index { pulse = 0 }
                if round.lives == 0 || round.cycles == 3 { end(outcome); return }
                if !round.practice {
                    record.best = max(record.best,round.index+1)
                    checkpoint()
                }
                next = target.advanced(by:.seconds(old == round.index ? round.interval : 1.25))
                target = next.advanced(by:.seconds(Double(round.length-1)*round.interval))
            }
        }
    }
}
