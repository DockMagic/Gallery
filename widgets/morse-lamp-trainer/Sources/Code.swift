import Foundation
import DockMagicKit
import SwiftUI
import AVFoundation

enum Morse {
    static let order = Array("KMURESNAPTLWIJZFOYVGQHBCDX")
    static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,?!/'()-:;=+@&_\"$")
    static let codes = ".- -... -.-. -.. . ..-. --. .... .. .--- -.- .-.. -- -. --- .--. --.- .-. ... - ..- ...- .-- -..- -.-- --.. ----- .---- ..--- ...-- ....- ..... -.... --... ---.. ----. .-.-.- --..-- ..--.. -.-.-- -..-. .----. -.--. -.--.- -....- ---... -.-.-. -...- .-.-. .--.-. .-... ..--.- .-..-. ...-..-".components(separatedBy: " ")
    static let map = Dictionary(uniqueKeysWithValues: zip(alphabet,codes))
    static let reverse = Dictionary(uniqueKeysWithValues: zip(codes,alphabet))
    static func daily(_ date: Date, calendar: Calendar = .current) -> Character {
        let origin = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate:0))
        let day = calendar.dateComponents([.day],from:origin,to:calendar.startOfDay(for:date)).day ?? 0
        return alphabet[(day % 26 + 26) % 26]
    }
    // One seamless loop of 65 cycles, mono PCM at 44.1 kHz.
    static func beep() -> Data {
        var wav = Data("RIFF".utf8)
        func put(_ n:Int, bytes:Int = 4) {
            for i in 0..<bytes { wav.append(UInt8(truncatingIfNeeded:n >> (8*i))) }
        }
        put(36+8820)
        wav.append(contentsOf:"WAVEfmt ".utf8)
        put(16); put(1,bytes:2); put(1,bytes:2)
        put(44100); put(88200); put(2,bytes:2); put(16,bytes:2)
        wav.append(contentsOf:"data".utf8); put(8820)
        for i in 0..<4410 {
            put(Int(6200*sin(Double(i)*2*Double.pi*650/44100)),bytes:2)
        }
        return wav
    }
    static func clean(_ s: String) -> String {
        s.replacingOccurrences(of:"’",with:"'").folding(options:.diacriticInsensitive,locale:Locale(identifier:"en_US")).uppercased()
    }
    static func encode(_ s: String) -> String {
        clean(s).split(whereSeparator: {$0.isWhitespace}).map {
            $0.compactMap { map[$0] }.joined(separator:" ")
        }.filter { !$0.isEmpty }.joined(separator:"/")
    }
    static func units(_ c: Character) -> Int { c == "/" ? 7 : c == " " ? 3 : c == "-" ? 3 : 1 }
    static func mark(_ seconds: Double) -> String { seconds >= 0.30 ? "-" : "." }
    static func decode(_ code: String) -> String {
        String(code.split(separator:"/").map { word in
            String(word.split(separator:" ").map { reverse[String($0)] ?? "�" })
        }.joined(separator:" "))
    }
}

struct Logbook: Codable, Equatable {
    var sound = true
    var level = 2
    var streak = 0
    var draft = ""
    var sent = ""
    mutating func grade(_ correct: Bool) {
        streak = correct ? min(5,streak+1) : 0
        if streak == 5 && level < 26 { level += 1; streak = 0 }
    }
    static func restore(_ string: String) -> Logbook {
        guard let log = try? JSONDecoder().decode(Self.self,from:Data(string.utf8)),
              (2...26).contains(log.level), (0...5).contains(log.streak) else { return Self() }
        return log
    }
    var json: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
}

@MainActor final class Radio: ObservableObject {
    static let shared = Radio()
    @Published var log = Logbook() {
        didSet {
            guard ready, !preview else { return }
            if oldValue.sound != log.sound { tone(lit) }
            if writer == nil {
                writer = Task {
                    repeat {
                        let value = log.json
                        do { try await DM.storageSet("lamp.v1",value); failed = false }
                        catch { failed = true; break }
                        if value == log.json { break }
                    } while true
                    writer = nil
                }
            }
        }
    }
    @Published var ready = false
    @Published var failed = false
    @Published var lit = false
    @Published var playing = false
    @Published var tape = ""
    @Published var target: Character?
    @Published var feedback = ""
    var writer: Task<Void,Never>?
    var job: Task<Void,Never>?
    var player: AVAudioPlayer?
    var down: Date?
    var released: Date?
    let preview: Bool
    init(preview: Bool = false) {
        self.preview = preview
        if preview { ready = true; return }
        Task {
            do {
                log = Logbook.restore(try await DM.storageGet("lamp.v1") ?? "")
                do {
                    player = try? AVAudioPlayer(data:Morse.beep())
                    player?.numberOfLoops = -1
                    player?.prepareToPlay()
                }
                ready = true
            } catch { failed = true }
        }
    }
    func tone(_ on: Bool) {
        if on && log.sound { player?.currentTime = 0; player?.play() }
        else { player?.pause() }
    }
    func light(_ on: Bool) { lit = on; tone(on) }
    func stop() {
        job?.cancel(); job = nil; light(false); playing = false; down = nil
    }
    func play(_ code: String) {
        stop()
        tape = ""; playing = true
        job = Task {
            do {
                var gap = false
                for c in code {
                    try Task.checkCancellation()
                    let signal = c == "." || c == "-"
                    if signal && gap { try await Task.sleep(for:.milliseconds(160)) }
                    try Task.checkCancellation()
                    tape.append(c)
                    if signal { light(true) }
                    try await Task.sleep(for:.milliseconds(160 * Morse.units(c)))
                    if signal { light(false) }
                    gap = signal
                }
                playing = false
            } catch {}
        }
    }
    func lesson() {
        if target == nil {
            let pool = Morse.order.prefix(log.level)
            target = Int.random(in:0..<3) == 0 ? pool.last : pool.randomElement()
        }
        feedback = ""
        if let target { play(Morse.map[target] ?? "") }
    }
    func guess(_ letter: Character) {
        guard let target, !playing else { return }
        let ok = letter == target
        let level = log.level
        log.grade(ok)
        feedback = ok ? "Correct · \(target)" : "You typed \(letter) · It was \(target)"
        if log.level > level { feedback += " · Added \(Morse.order[level])" }
        self.target = nil
    }
    func key(_ pressed: Bool, at now: Date = Date()) {
        if pressed {
            guard down == nil else { return }
            down = now; light(true)
        } else if let start = down {
            down = nil; light(false)
            let gap = released.map { start.timeIntervalSince($0) } ?? 2
            let separator = log.sent.isEmpty || gap < 0.55 ? "" : gap < 1.45 ? " " : "/"
            log.sent += separator + Morse.mark(now.timeIntervalSince(start))
            released = now
        }
    }
}
