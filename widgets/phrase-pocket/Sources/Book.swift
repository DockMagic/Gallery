import Foundation
import DockMagicKit
import Combine
import AVFoundation

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var folded: String { clean.folding(options: [.caseInsensitive,.diacriticInsensitive], locale: Locale(identifier:"en")) }
}

struct Phrase: Codable, Identifiable, Equatable {
    var id = UUID()
    var text = ""
    var meaning = ""
    var situation = ""
    var language = ""
    var modified: Date? = nil

    var valid: Bool { [text,meaning,situation,language].allSatisfy { !$0.clean.isEmpty } }

    func matches(_ query:String, _ tab:String?) -> Bool {
        if let tab, tab.folded != situation.folded { return false }
        return query.clean.isEmpty || [text,meaning,situation,language].contains { $0.folded.contains(query.folded) }
    }

    func voiceIndex(_ tags:[String]) -> Int? {
        let en = Locale(identifier:"en")
        let key = language.folded.replacingOccurrences(of:"_",with:"-")
        guard !key.isEmpty else { return nil }
        if let i = tags.firstIndex(where: { $0.folded == key || en.localizedString(forIdentifier:$0)?.folded == key }) { return i }
        let base = String(key.prefix { $0 != "-" })
        guard !base.isEmpty else { return nil }
        return tags.firstIndex { tag in
            let code = String(tag.prefix { $0 != "-" }).folded
            return code == base || en.localizedString(forLanguageCode:code)?.folded == key
        }
    }
}

struct Book: Codable {
    var version: Int? = 1
    var phrases = [Phrase]()
    var pin: UUID?
    var draft: Phrase?
    var pinnedTab: String?

    var cycle: [Phrase] {
        guard let key = pinnedTab?.folded else { return [] }
        return phrases.filter { $0.situation.folded == key }
    }
    func tabIndex(_ name:String) -> Int {
        tabs.firstIndex { $0.folded == name.folded } ?? 0
    }
    mutating func selectTab(_ name:String) {
        guard let match = tabs.first(where: { $0.folded == name.folded }) else { return }
        pinnedTab = match
        repairPin()
    }
    mutating func selectPhrase(_ p:Phrase) {
        guard phrases.contains(where: { $0.id == p.id }) else { return }
        pinnedTab = nil
        pin = p.id
    }
    mutating func advance(back:Bool = false) {
        let group = cycle
        guard !group.isEmpty else { return }
        let current = group.firstIndex { $0.id == pin } ?? 0
        pin = group[(current + (back ? group.count - 1 : 1)) % group.count].id
    }
    mutating func repairPin() {
        let group = cycle
        pinnedTab = group.first?.situation
        pin = group.first(where: { $0.id == pin })?.id ?? group.first?.id ?? featured?.id
    }
    var featured: Phrase? { phrases.first { $0.id == pin } ?? phrases.first }
    var tabs:[String] {
        var seen = Set<String>()
        return phrases.compactMap { seen.insert($0.situation.folded).inserted ? $0.situation : nil }
    }
    mutating func commit(at date:Date = Date()) {
        guard var p = draft, p.valid else { return }
        p.text = p.text.clean
        p.meaning = p.meaning.clean
        p.situation = p.situation.clean
        p.language = p.language.clean
        p.modified = date
        if let i = phrases.firstIndex(where: { $0.id == p.id }) { phrases[i] = p }
        else { phrases.insert(p,at:0) }
        repairPin()
        draft = nil
    }
    mutating func remove(_ p:Phrase) {
        phrases.removeAll { $0.id == p.id }
        if pin == p.id { pin = phrases.first { $0.situation.folded == p.situation.folded }?.id ?? phrases.first?.id }
        if draft?.id == p.id { draft = nil }
        repairPin()
    }
    enum Problem: Error { case incompatible, full }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 500_000 else { throw Problem.full }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String) throws -> Book {
        let data = Data(raw.utf8)
        var b:Book
        if let old = try? JSONDecoder().decode([Phrase].self,from:data) { b = Book(phrases:old) }
        else { b = try JSONDecoder().decode(Book.self,from:data) }
        guard (b.version ?? 0) <= 1, Set(b.phrases.map(\.id)).count == b.phrases.count else { throw Problem.incompatible }
        b.version = 1
        b.repairPin()
        return b
    }
    static let cyclingExample:Book = {
        var b = example
        b.selectTab("Bakery")
        b.advance()
        return b
    }()
    static let longExample:Book = {
        var b = example
        b.phrases.insert(Phrase(text:"Could you say that more slowly, please?",meaning:"Ask someone to slow down",situation:"Language class",language:"English"),at:0)
        b.pin = b.phrases.first?.id
        return b
    }()
    static let example:Book = {
        let p = Phrase(text:"Hello",meaning:"A friendly greeting",situation:"Bakery",language:"English")
        return Book(phrases:[p,Phrase(text:"One loaf, please.",meaning:"Ask for a loaf of bread",situation:"Bakery",language:"English"),Phrase(text:"I have an appointment.",meaning:"Check in at reception",situation:"Doctor’s desk",language:"English"),Phrase(text:"After you.",meaning:"Let someone go first",situation:"Neighbours",language:"English")],pin:p.id)
    }()
}

struct PageTurn:Equatable {
    let id = UUID()
    var height:Double = 0.5
    var index:Int = 0
}

enum Stage { case idle, loading, ready, failed }
@MainActor final class Library:ObservableObject {
    static let shared = Library()
    @Published var stage = Stage.idle
    @Published var book = Book()
    @Published var warning = ""
    @Published var turn = PageTurn()
    private var actions:AnyCancellable?
    private init() {
        actions = DM.tileActions.filter { $0.widget == "phrase-pocket" && $0.action == "next" }
            .receive(on:RunLoop.main).sink { [weak self] _ in
                Task { @MainActor in self?.step() }
            }
    }
    func fan(to name:String?, height:Double? = nil) {
        let index = name.map { book.tabIndex($0) } ?? 0
        let target = name == nil ? 0.09 : Double(index + 1) * 0.13 + 0.09
        turn = PageTurn(height:min(0.95,max(0.05,height ?? target)),index:index)
    }
    func step(back:Bool = false) {
        guard stage == .ready, book.cycle.count > 1 else { return }
        book.advance(back:back)
        fan(to:book.pinnedTab)
        save()
    }
    private let key = "phrase-pocket"
    private var writing = false
    private var pending = false
    private var speaker: AVSpeechSynthesizer?
    private var removal:AnyCancellable?
    func load() async {
        guard stage == .idle || stage == .failed else { return }
        stage = .loading
        do {
            if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
            stage = .ready
        } catch { stage = .failed }
    }
    func save() {
        guard stage == .ready else { return }
        pending = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while pending {
                pending = false
                do {
                    try await DM.storageSet(key,book.encoded())
                    warning = ""
                } catch Book.Problem.full {
                    warning = "Book full. Shorten the draft or remove a phrase."
                } catch { warning = "Changes are only in memory." }
            }
        }
    }
    func stop() { speaker?.stopSpeaking(at:.immediate) }
    func speak(_ phrase:Phrase,slow:Bool) -> String {
        stop()
        let voices = AVSpeechSynthesisVoice.speechVoices()
        guard let i = phrase.voiceIndex(voices.map(\.language)) else { return "No voice installed for \(phrase.language)." }
        if speaker == nil {
            speaker = AVSpeechSynthesizer()
            removal = DM.removals.filter { $0 == "phrase-pocket" }.receive(on:RunLoop.main).sink { [weak self] _ in
                Task { @MainActor in self?.stop() }
            }
        }
        let line = AVSpeechUtterance(string:phrase.text)
        line.voice = voices[i]
        line.rate = AVSpeechUtteranceDefaultSpeechRate * (slow ? 0.68 : 1)
        speaker?.speak(line)
        return ""
    }
}
