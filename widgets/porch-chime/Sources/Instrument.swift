import Foundation
import AVFoundation
import Combine
import DockMagicKit

struct Tuning: Equatable {
    static let woods = ["Bamboo","Aluminium","Glass"]
    static let scales = ["C major","D minor","G major","A minor"]
    static let times = [5,15,30]
    var material = 0, scale = 0, minutes = 5
    init(_ raw: String? = nil) {
        let fields = raw?.split(separator:"|", omittingEmptySubsequences:false).map(String.init) ?? []
        if let first = fields.first { material = Self.woods.firstIndex(of:first) ?? 0 }
        if fields.count > 1 { scale = Self.scales.firstIndex(of:fields[1]) ?? 0 }
        if fields.count > 2, let n = Int(fields[2]), Self.times.contains(n) { minutes = n }
    }
    var saved: String { "\(Self.woods[material])|\(Self.scales[scale])|\(minutes)" }
    func hz(_ i:Int) -> Double {
        guard (0..<7).contains(i) else { return 0 }
        let step = (scale % 2 == 0 ? [0,2,4,7,9,12,14] : [0,3,5,7,10,12,15])[i]
        return 440 * pow(2, Double([60,62,67,69][scale]+step-69)/12)
    }
    func wave(_ i:Int) -> Data {
        let f = hz(i)
        guard f > 0 else { return Data() }
        let rate = 24000
        let decay = [5.2,2.35,3.1][material]
        let count = Int(8 / decay * Double(rate))
        let overtone = [2.01,2.756,2.32][material]
        var data = Data()
        func tag(_ s:String) { data.append(contentsOf:s.utf8) }
        func put(_ n:Int,_ bytes:Int = 4) {
            for k in 0..<bytes { data.append(UInt8(truncatingIfNeeded:n >> (8*k))) }
        }
        tag("RIFF"); put(36+count*2); tag("WAVEfmt "); put(16)
        put(1,2); put(1,2); put(rate); put(rate*2); put(2,2); put(16,2)
        tag("data"); put(count*2)
        var pcm = [UInt8]()
        pcm.reserveCapacity(count*2)
        for k in 0..<count {
            let t = Double(k)/Double(rate), phase = 2*Double.pi*f*t
            let bell = sin(phase) + 0.24*sin(phase*1.002)
            let bright = 0.27*sin(phase*overtone) + 0.11*sin(phase*4.13)
            let y = (bell + bright*exp(-6*t))*exp(-decay*t)*(1-exp(-450*t))
            let value = Int(15000*y)
            pcm.append(UInt8(truncatingIfNeeded:value))
            pcm.append(UInt8(truncatingIfNeeded:value >> 8))
        }
        data.append(contentsOf:pcm)
        return data
    }
}

struct Gust {
    let end:Date
    func gain(_ now:Date) -> Double { min(1,max(0,end.timeIntervalSince(now)/20)) }
    func label(_ now:Date) -> String {
        let left = end.timeIntervalSince(now)
        guard left.isFinite, left > 0 else { return "Quiet" }
        return "\(Int(ceil(min(1800,left)/60))) min"
    }
    func nextChange(_ now: Date) -> Date? {
        let left = end.timeIntervalSince(now)
        guard left.isFinite, left > 0 else { return nil }
        let minutes = ceil(min(1800, left) / 60)
        return end.addingTimeInterval(-60 * (minutes - 1))
    }
}

struct Rack {
    static func length(_ i:Int) -> Double { 194-Double(i)*18 }
    var x = Array(repeating:0.0,count:7)
    var v = Array(repeating:0.0,count:7)
    var time = Date.now
    var flutter = 0.0
    var tagVelocity = 0.0
    var settled: Bool {
        abs(flutter) < 0.002 && abs(tagVelocity) < 0.012 &&
        x.allSatisfy { abs($0) < 0.06 } && v.allSatisfy { abs($0) < 0.35 }
    }
    mutating func stir(_ direction: Double) {
        guard direction.isFinite else { return }
        tagVelocity = min(7, max(-7, tagVelocity + 6 * direction))
    }
    mutating func hit(_ i:Int, _ force:Double) {
        guard v.indices.contains(i), force.isFinite else { return }
        v[i] = min(430,max(-430,v[i]+force))
    }
    mutating func advance(_ now:Date) {
        let elapsed = min(10, now.timeIntervalSince(time))
        guard elapsed > 0 else { return }
        time = now
        guard !settled else { return }
        let steps = Int(ceil(elapsed*120))
        let dt = elapsed/Double(steps)
        for _ in 0..<steps {
            tagVelocity -= (39 * flutter + 2.45 * tagVelocity) * dt
            flutter += tagVelocity * dt
            for i in x.indices {
                v[i] -= (x[i]*10500/Self.length(i)+3.6*v[i])*dt
                x[i] += v[i]*dt
                if abs(x[i]) > 32 { x[i] = x[i] < 0 ? -32 : 32; v[i] *= -0.35 }
            }
            for i in 0..<6 {
                let ratio = Self.length(i+1)/Self.length(i)
                let gap = 22 + x[i+1]-x[i]*ratio
                if gap < 0 {
                    x[i] += gap/2; x[i+1] -= gap/2
                    let impulse = max(0,(v[i]*ratio-v[i+1])*0.84)
                    v[i] -= impulse; v[i+1] += impulse
                }
            }
        }
    }
}

@MainActor final class Porch: ObservableObject {
    static let shared = Porch()
    @Published var tuning = Tuning()
    @Published private(set) var gust: String?
    @Published var error = false
    @Published var storeError = false
    @Published var moving = false
    private var rack = Rack()
    private var players = [Int:AVAudioPlayer]()
    private var breeze:Task<Void,Never>?

    private var save:Task<Void,Never>?
    private var removal:AnyCancellable?
    private var edited = false
    private let key = "porch.settings"
    init() {
        removal = DM.removals.sink { id in
            if id == "porch-chime" { Task { @MainActor in self.stop() } }
        }
        Task {
            do {
                let raw = try await DM.storageGet(key)
                if !edited { tuning = Tuning(raw) }
            } catch { storeError = true }
        }
    }
    func choose(_ new:Tuning) {
        edited = true
        tuning = new
        let previous = save
        save = Task {
            await previous?.value
            do { try await DM.storageSet(key,new.saved); storeError = false }
            catch { storeError = true }
        }
    }
    func motion() -> Rack {
        rack.advance(.now)
        if moving && rack.settled {
            Task { @MainActor in
                if moving && rack.settled { moving = false }
            }
        }
        return rack
    }
    func strike(_ i:Int, force:Double, volume:Float = 0.24, wind:Double = 0.27) {
        guard tuning.hz(i)>0 else { return }
        let index = tuning.material*100+tuning.scale*10+i
        do {
            let player:AVAudioPlayer
            if let cached = players[index] { player = cached }
            else {
                player = try AVAudioPlayer(data:tuning.wave(i))
                players[index] = player
            }
            player.currentTime = 0
            player.volume = volume
            guard player.play() else { throw CocoaError(.fileReadUnknown) }
            error = false
        } catch { self.error = true; stop(); return }
        rack.advance(.now)
        rack.hit(i,force)
        rack.stir(force < 0 ? -wind : wind)
        if !moving { moving = true }
    }
    func stop() {
        breeze?.cancel()
        gust = nil
        for p in players.values { p.stop() }
    }
    // Share Breeze's existing sleep with the countdown, even under Reduce Motion.
    private func pause(_ seconds: Double, during session: Gust) async {
        let resume = Date.now.addingTimeInterval(seconds)
        while !Task.isCancelled {
            let now = Date.now
            guard let change = session.nextChange(now) else { return }
            let label = session.label(now)
            if gust != label { gust = label }
            guard now < resume else { return }
            do {
                try await Task.sleep(for: .seconds(min(change, resume).timeIntervalSince(now)))
            } catch { return }
        }
    }
    func start() {
        stop()
        let session = Gust(end:Date.now.addingTimeInterval(Double(tuning.minutes)*60))
        gust = session.label(.now)
        breeze = Task {
            while !Task.isCancelled {
                let dir = Bool.random() ? 1 : -1
                let first = Int.random(in:0...6)
                for j in 0..<Int.random(in:1...4) {
                    let gain = session.gain(.now)
                    guard !Task.isCancelled, gain > 0 else { break }
                    strike((first+dir*j+7)%7,force:Double(dir)*Double.random(in:160...300),
                           volume:Float(gain)*Float.random(in:0.07...0.15), wind:j == 0 ? 1 : 0)
                    await pause(Double.random(in:0.19...0.62), during: session)
                }
                let left = session.end.timeIntervalSinceNow
                if left <= 0 { break }
                await pause(Double.random(in:2...6), during: session)
            }
            if !Task.isCancelled { gust = nil }
        }
    }
}
