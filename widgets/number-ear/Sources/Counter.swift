import SwiftUI
import DockMagicKit
import AVFoundation
import Combine

struct Ledger {
    private(set) var canWrite = false
    mutating func load(_ text: String?) throws -> Book {
        canWrite = false
        let book = try Book.read(text)
        canWrite = true
        return book
    }
    func save(_ book: Book) throws -> String {
        guard canWrite else { throw Book.Invalid.incompatible }
        return try book.encoded()
    }
}

func languageName(_ tag: String) -> String {
    Locale(identifier: "en_US").localizedString(forIdentifier: tag.replacingOccurrences(of: "-", with: "_")) ?? tag
}

enum Condition { case loading, failed, missing, ready, unsaved }
struct Screen {
    var book = Book()
    var condition: Condition = .loading
    var record: Record { book.record }
    var lesson: Lesson { book.level }
    var session: Session? { record.session }
    var playable: Bool { condition == .ready && session?.done == false && session?.feedback == false }
    var drawerOpen: Bool { condition == .ready && session?.drawerOpen == true }

    static func example(_ state: PreviewState?, _ example: String?) -> Screen {
        var face = Screen(condition: .ready)
        if state == .loading { face.condition = .loading; return face }
        if state == .failed { face.condition = .failed; return face }
        if state == .empty { return face }
        if example == "Add a voice" { face.condition = .missing; return face }
        var s = Session(prompts: ["1450","575","2605","90","320","4275","1870","3750","215","6420"])
        s.answers = s.prompts.prefix(7).map { Attempt(heard: $0, typed: $0) }
        s.draft = "3750"
        var r = Record(streak: 7, best: 2.42, session: s)
        if example == "Receipt" || example == "Mix-ups" {
            face.book.level = .hundred
            s = Session(prompts: ["35","72","14","90","88","62","9","70","56","22"])
            s.answers = zip(s.prompts, ["35","82","14","80","88","62","9","90","56","22"]).map { Attempt(heard: $0, typed: $1) }
            r = Record(streak: 2, best: 1.86, session: s, lastRound: s.answers, confusions: ["70 → 80":3,"90 → 80":1,"70 → 90":1])
        } else if example == "Phone numbers" {
            face.book.level = .phone
            s.prompts = ["0370586021","0426080955","0136071408","0791428170","0593295431",
                         "0235397820","0720181493","0123456787","0426511505","0684235671"]
            s.answers = s.prompts.prefix(7).map { Attempt(heard:$0,typed:$0) }
            s.draft = "0123456787"
            r.session = s
            r.streak = 12
            r.best = 12.55
        } else if example == "Years" {
            face.book.level = .years
            r = Record(streak:124,best:3.1,session:Session(prompts:["1998","2024","1953","1966","2001","2015","1983","1900","1970","1935"],draft:"1998"))
        } else if example == "First steps" {
            face.book.level = .small
            r = Record(session:Session(prompts:["17","9","12","11","5","19","18","0","2","3"],answers:[Attempt(heard:"17",typed:"7")],feedback:true),confusions:["10 → 0":1])
        }
        face.book.record = r
        return face
    }
}

@MainActor
final class Counter: ObservableObject {
    static let shared = Counter()
    @Published private(set) var screen = Screen()
    @Published private(set) var installed = [String]()
    @Published private(set) var resumed = false
    @Published private(set) var tooLong = false
    private var voices = [String: AVSpeechSynthesisVoice]()
    private var synth: AVSpeechSynthesizer?
    private var clock = AnswerClock()
    private var ledger = Ledger()
    private var pending: Book?
    private var saving = false
    private var reading = false
    private var removal: AnyCancellable?
    private let storageKey = "number-ear.ledger"

    init() {
        removal = DM.removals.filter { $0 == "number-ear" }.receive(on: RunLoop.main).sink { [weak self] _ in
            Task { @MainActor in self?.pause() }
        }
        Task { await load() }
    }
    func load() async {
        guard !ledger.canWrite, !reading else { return }
        reading = true
        defer { reading = false }
        screen.condition = .loading
        do {
            let text = try await DM.storageGet(storageKey)
            screen.book = try ledger.load(text)
            screen.condition = .ready
            refreshVoices()
        } catch { screen.condition = .failed }
    }

    func refreshVoices() {
        guard ledger.canWrite else { return }
        var choices = [String: AVSpeechSynthesisVoice]()
        for voice in AVSpeechSynthesisVoice.speechVoices() {
            if voice.voiceTraits.contains(.isPersonalVoice) || voice.voiceTraits.contains(.isNoveltyVoice) { continue }
            let tag = voice.language
            if let previous = choices[tag], previous.quality.rawValue >= voice.quality.rawValue { continue }
            choices[tag] = voice
        }
        voices = choices
        installed = Array(choices.keys)
        if screen.condition != .unsaved {
            screen.condition = choices[screen.book.language] == nil ? .missing : .ready
        }
    }

    // Serialize writes and keep the latest complete snapshot while a write is pending.
    private func persist() {
        guard ledger.canWrite else { return }
        pending = screen.book
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while let next = pending {
                pending = nil
                do {
                    try await DM.storageSet(storageKey, ledger.save(next))
                    if screen.condition == .unsaved {
                        screen.condition = .ready
                        refreshVoices()
                    }
                } catch {
                    pending = screen.book
                    screen.condition = .unsaved
                    pause()
                    return
                }
            }
        }
    }
    func retry() {
        switch screen.condition {
        case .unsaved: persist()
        case .failed: Task { await load() }
        default: refreshVoices()
        }
    }
    func select(language: String? = nil, level: Lesson? = nil) {
        guard ledger.canWrite else { return }
        pause()
        if let language { screen.book.language = language }
        if let level { screen.book.level = level }
        refreshVoices()
        persist()
    }
    func clear() {
        guard ledger.canWrite else { return }
        pause()
        screen.book.records.removeValue(forKey: screen.book.key)
        persist()
    }

    func pause() {
        synth?.stopSpeaking(at: .immediate)
        clock.start = nil
        resumed = false
        tooLong = false
    }
    func start(review: Bool = false) {
        guard screen.condition == .ready else { return }
        screen.book.record.start(screen.lesson, review: review)
        persist()
        play(new: true)
    }
    func play(_ prompt: String? = nil, slow: Bool = false, new: Bool = false) {
        guard screen.condition == .ready,
              let raw = prompt ?? screen.session?.last?.heard ?? screen.session?.current else { return }
        guard let voice = voices[screen.book.language] else { screen.condition = .missing; return }
        let speech = AVSpeechUtterance(string: screen.lesson.speech(raw, language: screen.book.language))
        speech.voice = voice
        speech.rate = AVSpeechUtteranceDefaultSpeechRate * (slow ? 0.7 : 1)
        if synth == nil { synth = AVSpeechSynthesizer() }
        synth?.stopSpeaking(at: .immediate)
        if screen.playable && prompt == nil {
            if new { clock.begin() }
            resumed = true
        }
        synth?.speak(speech)
    }
    func edit(_ draft: String) {
        guard screen.playable else { return }
        tooLong = draft.utf8.prefix(65).count > 64
        if tooLong { return }
        screen.book.record.session?.draft = draft
        persist()
    }
    func submit() {
        guard screen.playable, resumed, !tooLong, let s = screen.session, screen.lesson.parse(s.draft) != nil else { return }
        synth?.stopSpeaking(at: .immediate)
        screen.book.record.check(screen.lesson, elapsed: clock.end())
        resumed = false
        persist()
    }
    func next() {
        guard screen.condition == .ready, screen.session?.feedback == true else { return }
        screen.book.record.session?.feedback = false
        persist()
        play(new: true)
    }
}
