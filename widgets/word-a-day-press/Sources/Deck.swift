import SwiftUI
import DockMagicKit
import AVFoundation
import NaturalLanguage

struct Entry: Codable, Equatable {
    var word = "", meaning = "", example = "", language = ""
    var cleaned: Entry {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        return Entry(word: trim(word), meaning: trim(meaning), example: trim(example), language: language)
    }
    var valid: Bool { [word, meaning, example].allSatisfy { !$0.isEmpty } }
    static let starter = [
        Entry(word:"glean", meaning:"To gather small bits of information from different places.", example:"What can we glean from the notes in the margins?"),
        Entry(word:"lilt", meaning:"A gentle rise and fall in the sound of a voice.", example:"I knew her by the lilt in her greeting."),
        Entry(word:"umber", meaning:"A natural brown pigment used in painting.", example:"He mixed umber with white to paint the dunes."),
        Entry(word:"quell", meaning:"To calm or put an end to something.", example:"A walk helped quell my nerves."),
        Entry(word:"rill", meaning:"A small stream.", example:"A silver rill ran between the rocks."),
        Entry(word:"deft", meaning:"Quick and skillful in movement or thought.", example:"With a deft twist, she freed the knot."),
        Entry(word:"gloam", meaning:"The fading light of evening.", example:"Bats darted through the gloam."),
        Entry(word:"wry", meaning:"Showing dry amusement at an awkward situation.", example:"He gave a wry smile as the rain began."),
        Entry(word:"brio", meaning:"Lively energy and confidence.", example:"The quartet played the finale with brio."),
        Entry(word:"edict", meaning:"An official order issued by a ruler.", example:"The queen’s edict opened the royal gardens to all."),
        Entry(word:"waft", meaning:"To drift gently through the air.", example:"I could smell cinnamon waft down the hall."),
        Entry(word:"plumb", meaning:"To explore something in depth.", example:"Her poems plumb the mysteries of sleep."),
        Entry(word:"tacit", meaning:"Understood without being said aloud.", example:"We had a tacit agreement to leave Sundays free."),
        Entry(word:"knell", meaning:"The solemn sound of a bell announcing a death.", example:"A distant knell broke the silence."),
        Entry(word:"rift", meaning:"A serious break in a relationship.", example:"A letter helped heal the rift between the sisters."),
        Entry(word:"mirth", meaning:"Amusement expressed in laughter.", example:"The cat’s sneeze filled the room with mirth."),
        Entry(word:"hew", meaning:"To shape by cutting with a tool.", example:"They used axes to hew the beams."),
        Entry(word:"pith", meaning:"The central or essential part of an idea.", example:"One sentence held the pith of her argument."),
        Entry(word:"aloft", meaning:"High up in the air.", example:"A warm current kept the glider aloft."),
        Entry(word:"vivid", meaning:"Strikingly clear or intense.", example:"I have a vivid memory of that red gate."),
        Entry(word:"dirge", meaning:"A slow, mournful song.", example:"The wind played a dirge in the pines."),
        Entry(word:"elate", meaning:"To fill someone with joy.", example:"Even a glimpse of land would elate the crew."),
        Entry(word:"fey", meaning:"Having an otherworldly charm.", example:"Moonlight gave the garden a fey beauty."),
        Entry(word:"roam", meaning:"To wander without a fixed route.", example:"We let the goats roam the hillside."),
        Entry(word:"stark", meaning:"Bare and severe in appearance.", example:"One chair stood in the stark room."),
        Entry(word:"dross", meaning:"Worthless material mixed with something valuable.", example:"The editor sifted the gold from the dross."),
        Entry(word:"wisp", meaning:"A thin, delicate strand or streak.", example:"A wisp of smoke rose from the chimney."),
        Entry(word:"lithe", meaning:"Bending and moving with graceful ease.", example:"The dancer’s lithe body curved like a bow."),
        Entry(word:"poise", meaning:"Calm self-assurance under pressure.", example:"She answered the tough questions with poise."),
        Entry(word:"amble", meaning:"To walk at a relaxed pace.", example:"We watched a bear amble across the meadow."),
        Entry(word:"zest", meaning:"Keen enjoyment and enthusiasm.", example:"He tackled each new puzzle with zest.")
    ]
}

struct Deck: Codable, Equatable {
    var entries = Entry.starter
    var draft = Entry()
    var pending = [Int]()
    var known = Set<Int>()
    var due = [Int:Int]()
    var index = 0, day = 0
    static func serial(_ date: Date, zone: TimeZone = .current) -> Int {
        let local = date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))
        return Int(floor(local / 86400)) + 719163
    }
    mutating func advance(_ today: Int) {
        guard day != today else { return }
        defer { day = today }
        if day == 0 { return }
        if let next = due.filter({ $0.value <= today }).min(by: { ($0.value,$0.key) < ($1.value,$1.key) })?.key {
            index = next
            due[next] = today + 3
        } else if !pending.isEmpty {
            index = pending.removeFirst()
        } else {
            let order = (1...entries.count).map { (index + $0) % entries.count }
            index = order.first { !known.contains($0) && due[$0] == nil } ?? order.first { due[$0] == nil } ?? order[0]
        }
    }
    mutating func mark(_ learned: Bool) {
        if learned { known.insert(index); due[index] = nil }
        else { known.remove(index); due[index] = day + 3 }
    }
    mutating func add() {
        guard draft.cleaned.valid else { return }
        pending.append(entries.count)
        entries.append(draft.cleaned)
        draft = Entry()
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self), data.count < 490000 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
    static func decode(_ s: String) throws -> Deck {
        let d = try JSONDecoder().decode(Deck.self, from: Data(s.utf8))
        guard d.entries.indices.contains(d.index), (d.pending + Array(d.due.keys)).allSatisfy(d.entries.indices.contains) else { throw CocoaError(.fileReadCorruptFile) }
        return d
    }
}

@MainActor final class Press: ObservableObject {
    static let shared = Press()
    @Published var deck = Deck() { didSet { if ready && deck != oldValue { save() } } }
    @Published var ready = false; @Published var failed = false; @Published var unsaved = false
    private var loading = false, saving = false, dirty = false
    private let speaker = AVSpeechSynthesizer()
    func load() async {
        guard !loading else { return }
        if ready { deck.advance(Deck.serial(.now)); return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("press") { deck = try Deck.decode(raw) }
            ready = true
            deck.advance(Deck.serial(.now))
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while dirty {
                dirty = false
                guard let raw = deck.encoded else { unsaved = true; return }
                do { try await DM.storageSet("press",raw); unsaved = false }
                catch { unsaved = true }
            }
        }
    }
    func speak() {
        let e = deck.entries[deck.index]
        let lang = deck.index < Entry.starter.count ? "en" : (e.language.isEmpty ? NLLanguageRecognizer.dominantLanguage(for:e.word + " " + e.example)?.rawValue : e.language)
        let u = AVSpeechUtterance(string:e.word)
        u.voice = AVSpeechSynthesisVoice(language:lang)
        u.rate = 0.43
        speaker.stopSpeaking(at:.immediate)
        speaker.speak(u)
    }
}
