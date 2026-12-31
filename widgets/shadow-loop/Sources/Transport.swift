import DockMagicKit
import SwiftUI
import Combine
import NaturalLanguage
@preconcurrency import AVFoundation

enum Access { case loading, failed, ready }
enum Stage { case stopped, preparing, speaking, gap, pausedVoice, pausedGap }

struct TransportClock {
    var elapsed = 0.0
    var start: Double?
    static func interrupted(wall: Double, awake: Double) -> Bool {
        !awake.isFinite || !wall.isFinite || awake < 0 || wall - awake > 2 || awake > 15
    }
    func time(at uptime: Double) -> Double {
        elapsed + max(0, uptime - (start ?? uptime))
    }
    mutating func run(at uptime: Double) { if start == nil { start = uptime } }
    mutating func stop(at uptime: Double) { elapsed = time(at: uptime); start = nil }
    func angle(at uptime: Double) -> Double { time(at: uptime).truncatingRemainder(dividingBy: 6) * 60 }
}

struct VoiceList {
    static let english = Locale(identifier: "en_US")
    static func label(_ code: String) -> String {
        if code.isEmpty { return "Automatic" }
        return english.localizedString(forIdentifier: code) ?? code
    }
    static var choices: [String] {
        let codes = Set(AVSpeechSynthesisVoice.speechVoices().map(\.language))
        return codes.sorted { label($0) < label($1) }
    }
    static func resolve(_ session: Session) -> AVSpeechSynthesisVoice? {
        var code = session.language
        if code.isEmpty {
            let text = session.lines.map(\.text).joined(separator: " ")
            code = NLLanguageRecognizer.dominantLanguage(for: text)?.rawValue ?? AVSpeechSynthesisVoice.currentLanguageCode()
        }
        return AVSpeechSynthesisVoice(language: code)
    }
}

final class Player: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = Player()
    @Published var tape = Session()
    @Published var stage = Stage.stopped
    @Published var access = Access.loading
    @Published var failure: String?
    @Published var saveError = false
    @Published var inputError: String?
    @Published var deleting: UUID?
    @Published var discard = false
    var codes = [String]()
    @Published var voices = false
    @Published var day = Date()
    private var store = TapeStore()
    private var reading = false
    private var writing = false
    private var pending = false
    private var bag = Set<AnyCancellable>()
    private var synth: AVSpeechSynthesizer?
    private var utterance: AVSpeechUtterance?
    private var gapTask: Task<Void,Never>?
    private var checkpoint: Task<Void,Never>?
    private var gapEnd = 0.0
    private var remaining = 0.0
    private var voiceStart = 0.0
    private var mark = 0.0
    private var stamp = Date()
    private(set) var clock = TransportClock()
    private var uptime: Double { ProcessInfo.processInfo.systemUptime }
    var speakingRate = 100
    var active: Bool { stage == .speaking || stage == .gap || stage == .preparing }
    var running: Bool { stage == .speaking || stage == .gap }
    var shownRate: Int { stage == .stopped ? tape.rate : speakingRate }
    var status: String {
        if access == .loading { return "Loading" }
        if access == .failed { return "Read error" }
        if failure != nil { return "Voice error" }
        if tape.lines.isEmpty { return "Add text" }
        if tape.finished != nil { return "Finished" }
        switch stage {
        case .speaking: return "Listen"
        case .preparing: return "Starting"
        case .gap: return "Your turn"
        case .pausedGap, .pausedVoice: return "Paused"
        case .stopped: return "Ready"
        }
    }
    init(preview: Bool = false) {
        super.init()
        guard !preview else { return }
        DM.tileActions.filter { $0.widget == "shadow-loop" && $0.action == "play" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.toggle() }.store(in: &bag)
        DM.removals.filter { $0 == "shadow-loop" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.stop() }.store(in: &bag)
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.day = Date() }.store(in: &bag)
        Task { @MainActor in await load() }
    }
    @MainActor func load() async {
        guard !store.ready, !reading else { return }
        reading = true
        defer { reading = false }
        access = .loading
        do {
            let raw = try await DM.storageGet("shadow.loop")
            tape = try store.read(raw)
            access = .ready
        } catch { access = .failed }
    }
    func save() {
        guard store.ready else { return }
        pending = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while pending {
                pending = false
                do {
                    let raw = try store.write(tape)
                    try await DM.storageSet("shadow.loop", raw)
                    if saveError { saveError = false }
                } catch { saveError = true }
            }
        }
    }
    func type(_ value: String) {
        guard value.utf8.count <= 60000 else {
            inputError = "Paste a shorter passage (up to 60 KB). Your previous draft is intact."
            return
        }
        inputError = nil
        tape.draft = value
        tape.composing = true
        save()
    }
    func compose(_ phrase: Phrase? = nil) {
        if tape.editing == nil && tape.draft.isEmpty {
            tape.editing = phrase?.id
            tape.draft = phrase?.text ?? ""
        }
        tape.composing = true
        inputError = nil
        save()
    }
    func closeEditor(clear: Bool = false) {
        if clear { tape.draft = ""; tape.editing = nil }
        discard = false
        inputError = nil
        tape.composing = false
        save()
    }
    func submit() {
        let incoming = ScriptRules.split(tape.draft)
        if let reason = tape.validate(incoming) { inputError = reason; return }
        if let id = tape.editing, tape.current == id { stop() }
        tape.commit(incoming)
        inputError = nil
        save()
    }
    func remove(_ id: UUID) {
        guard id != tape.editing else { return }
        if id == tape.current { stop() }
        tape.delete(id)
        deleting = nil
        save()
    }
    func star(_ id: UUID) {
        guard let i = tape.lines.firstIndex(where: { $0.id == id }) else { return }
        if tape.hardOnly && tape.current == id { stop() }
        tape.lines[i].hard.toggle()
        tape.normalize()
        save()
    }
    func filter() {
        let keep = tape.finished == nil && (tape.hardOnly || tape.selected?.hard == true)
        if !keep { stop() }
        tape.hardOnly.toggle()
        if !keep {
            tape.current = tape.queue.first?.id
            tape.finished = nil
            tape.loop = false
            tape.round = 0
        }
        save()
    }
    func choose(_ id: UUID) {
        stop()
        tape.current = id
        tape.loop = true
        tape.round = 0
        tape.finished = nil
        play()
    }
    func rewind() {
        let resume = active
        stop()
        tape.round = 0
        tape.finished = nil
        if !tape.loop { tape.current = tape.queue.first?.id }
        if resume { play() } else { save() }
    }
    func configure(_ change: (inout Session) -> Void) {
        change(&tape)
        tape.normalize()
        save()
    }
    func toggle() {
        guard access == .ready, tape.selected != nil else { return }
        if slept { stop(); return }
        if active { pause(); return }
        if tape.finished != nil { rewind() }
        switch stage {
        case .pausedVoice:
            if synth?.continueSpeaking() == true { stage = .speaking; beginTiming() }
            else { stop(); play() }
        case .pausedGap: startGap(remaining)
        default: play()
        }
    }
    private func play() {
        guard let phrase = tape.selected else { return }
        failure = nil
        guard let voice = VoiceList.resolve(tape) else {
            failure = "No voice found. Choose an installed voice below."
            save()
            return
        }
        let speaker = synth ?? AVSpeechSynthesizer()
        synth = speaker
        speaker.delegate = self
        let u = AVSpeechUtterance(string: phrase.text)
        u.voice = voice
        speakingRate = tape.rate
        u.rate = ScriptRules.speechRate(percent: speakingRate)
        utterance = u
        stage = .preparing
        save()
        speaker.speak(u)
        watch()
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        Task { @MainActor in started(u) }
    }
    private func started(_ u: AVSpeechUtterance) {
        guard utterance === u, stage == .preparing else { return }
        voiceStart = clock.elapsed
        stage = .speaking
        beginTiming()
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in ended(u) }
    }
    private func ended(_ u: AVSpeechUtterance) {
        guard utterance === u else { return }
        utterance = nil
        let paused = stage == .pausedVoice
        if slept { stop(); return }
        record()
        let duration = clock.elapsed - voiceStart
        guard (stage == .speaking || paused), duration > 0.03 else { voiceProblem(); return }
        remaining = ScriptRules.gap(seconds: duration, quarters: tape.quarters)
        if paused { stage = .pausedGap; save() }
        else { startGap(remaining) }
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        Task { @MainActor in if utterance === u { voiceProblem() } }
    }
    private func startGap(_ seconds: Double) {
        stage = .gap
        gapEnd = uptime + seconds
        beginTiming()
        save()
        gapTask?.cancel()
        gapTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            guard let self, self.stage == .gap else { return }
            if self.slept { self.stop(); return }
            self.record()
            self.tape.advance(now: Date())
            if self.tape.finished != nil { self.day = Date(); self.stop() }
            else { self.stage = .stopped; self.play() }
        }
    }
    private func beginTiming() {
        mark = uptime
        stamp = Date()
        clock.run(at: mark)
        watch()
    }
    private var slept: Bool {
        running && TransportClock.interrupted(wall: Date().timeIntervalSince(stamp), awake: uptime - mark)
    }
    private func record() {
        let now = uptime
        if running && !slept { tape.seconds += max(0, now - mark) }
        clock.stop(at: now)
        mark = now
        stamp = Date()
    }
    private func watch() {
        checkpoint?.cancel()
        checkpoint = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(6)) } catch { return }
            guard let self else { return }
            if self.stage == .preparing { self.voiceProblem(); return }
            guard self.running else { return }
            if self.slept { self.stop(); return }
            self.record()
            if self.stage == .speaking && self.clock.elapsed - self.voiceStart > 1800 {
                self.voiceProblem(); return
            }
            self.save()
            self.beginTiming()
        }
    }
    private func voiceProblem() {
        stop()
        failure = "Speech stopped. Try another installed voice or check the text."
    }
    private func pause() {
        checkpoint?.cancel()
        gapTask?.cancel()
        record()
        if stage == .gap {
            remaining = max(0, gapEnd - uptime)
            stage = .pausedGap
        } else if stage == .speaking && synth?.pauseSpeaking(at: .immediate) == true {
            stage = .pausedVoice
        } else { stop() }
        save()
    }
    func stop() {
        checkpoint?.cancel()
        gapTask?.cancel()
        record()
        utterance = nil
        stage = .stopped
        failure = nil
        synth?.stopSpeaking(at: .immediate)
        synth?.delegate = nil
        synth = nil
        save()
    }
}
