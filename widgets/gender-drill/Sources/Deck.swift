import Foundation
import SwiftUI
import DockMagicKit

let articles = ["der","die","das"]
let clues = ["-ung","-heit","-keit","-schaft","-tion","-chen","-lein","Days","Months","Seasons","No clue"]
struct Noun: Codable, Identifiable, Equatable {
    var id = UUID()
    var word = ""
    var plural = ""
    var gender = 0
    var key: String { word.lowercased() }
    var clue: Int {
        for (i,set) in [
            "montag dienstag mittwoch donnerstag freitag samstag sonntag sonnabend",
            "januar februar märz april mai juni juli august september oktober november dezember",
            "frühling sommer herbst winter"
        ].enumerated() where set.split(separator:" ").contains(Substring(key)) {
            return gender == 0 ? i+7 : 10
        }
        for i in 0..<7 where key.hasSuffix(String(clues[i].dropFirst())) {
            if ["kuchen","knochen","rachen","drachen","zeichen","rochen","rechen","groschen","kaninchen","eichhörnchen","kennzeichen","abzeichen","versprechen","verbrechen","lächeln","lein"].contains(key) { return 10 }
            return gender == (i < 5 ? 1 : 2) ? i : 10
        }
        return 10
    }
    var lesson: String {
        switch clue {
        case 0...4: return "The suffix \(clues[clue]) is feminine."
        case 5,6: return "Diminutives in \(clues[clue]) are neuter."
        case 7...9: return "\(clues[clue]) are masculine."
        default: return "No reliable clue. Learn the article with the noun."
        }
    }
    func clean() -> Noun? {
        var n = self
        n.word = word.trimmingCharacters(in:.whitespacesAndNewlines)
        n.plural = plural.trimmingCharacters(in:.whitespacesAndNewlines)
        guard articles.indices.contains(gender), [n.word,n.plural].allSatisfy({ s in
            s.utf8.count <= 256 && s.contains(where:{$0.isLetter}) && s.allSatisfy({$0.isLetter || $0 == "-" || $0 == " " || $0 == "’"})
        }) else { return nil }
        n.word = n.word.prefix(1).uppercased() + n.word.dropFirst()
        return n
    }
}
let stock: [Noun] = [
"Montag Montage Dienstag Dienstage Mittwoch Mittwoche Donnerstag Donnerstage Freitag Freitage Samstag Samstage Sonntag Sonntage Januar Januare Februar Februare März Märze April Aprile Mai Maie Juni Junis Juli Julis August Auguste September September Oktober Oktober November November Dezember Dezember Frühling Frühlinge Sommer Sommer Herbst Herbste Winter Winter Apfel Äpfel Tisch Tische Stuhl Stühle Baum Bäume Hund Hunde Zug Züge Schlüssel Schlüssel Garten Gärten Kuchen Kuchen",
"Wohnung Wohnungen Zeitung Zeitungen Rechnung Rechnungen Übung Übungen Meinung Meinungen Einladung Einladungen Gesundheit — Freiheit Freiheiten Wahrheit Wahrheiten Krankheit Krankheiten Schönheit Schönheiten Möglichkeit Möglichkeiten Schwierigkeit Schwierigkeiten Fähigkeit Fähigkeiten Süßigkeit Süßigkeiten Freundschaft Freundschaften Mannschaft Mannschaften Landschaft Landschaften Gesellschaft Gesellschaften Information Informationen Station Stationen Nation Nationen Situation Situationen Tür Türen Katze Katzen Tasche Taschen Blume Blumen Stadt Städte",
"Mädchen Mädchen Brötchen Brötchen Häuschen Häuschen Bärchen Bärchen Märchen Märchen Büchlein Büchlein Häuslein Häuslein Kindlein Kindlein Haus Häuser Buch Bücher Kind Kinder Auto Autos Brot Brote Ei Eier Glas Gläser Fenster Fenster Zimmer Zimmer Bett Betten Fahrrad Fahrräder Bild Bilder"
].enumerated().flatMap { g,line -> [Noun] in
    let a = line.components(separatedBy:" ")
    return stride(from:0,to:a.count-1,by:2).map { Noun(word:a[$0],plural:a[$0+1],gender:g) }
}

struct Score: Codable {
    var hits = 0
    var tries = 0
    mutating func mark(_ hit:Bool) {
        if tries >= 999999 { tries /= 2; hits /= 2 }
        tries += 1
        if hit { hits += 1 }
    }
}
struct Deck: Codable {
    var custom = [Noun]()
    var queue = [String]()
    var scores = [String:Score]()
    var draft: Noun?
    var last: Date?
    var daily: Score?
    var waiting: Set<String>?
    func today(_ now:Date = Date()) -> Score {
        guard let last, Calendar.current.isDate(last,inSameDayAs:now) else {return Score()}
        return daily ?? Score()
    }
    var ranked: [Int] {
        clues.indices.sorted { a,b in
            let x = scores[clues[a]] ?? Score()
            let y = scores[clues[b]] ?? Score()
            let u = x.tries == 0 ? 2 : Double(x.hits)/Double(x.tries)
            let v = y.tries == 0 ? 2 : Double(y.hits)/Double(y.tries)
            if u != v {return u < v}
            return x.tries == y.tries ? a < b : x.tries > y.tries
        }
    }
    var weakest:String? {
        guard let i = ranked.first, let s = scores[clues[i]], s.tries > 0 else {return nil}
        return clues[i]
    }
    var version: Int? = 1
    var all: [Noun] { custom + stock }
    var current: Noun? { all.first{$0.key == queue.first} }
    mutating func repair() {
        var keys = Set(all.map(\.key))
        waiting?.formIntersection(keys)
        queue = queue.filter{keys.remove($0) != nil} + keys.sorted().shuffled()
    }
    mutating func answer(_ g:Int, at date:Date = Date()) {
        guard let n = current, articles.indices.contains(g) else {return}
        let hit = g == n.gender
        scores[clues[n.clue],default:Score()].mark(hit)
        daily = today(date)
        daily?.mark(hit)
        if hit { waiting?.remove(n.key) }
        else { waiting = (waiting ?? []).union([n.key]) }
        last = date
        queue.removeFirst()
        queue.insert(n.key,at:hit ? queue.count : min(2,queue.count))
    }
    mutating func remove(_ n:Noun) {
        waiting?.remove(n.key)
        custom.removeAll{$0.id == n.id}
        queue.removeAll{$0 == n.key}
    }
    mutating func saveDraft() -> Bool {
        guard let n = draft?.clean(), !all.contains(where:{$0.key == n.key && $0.id != n.id}) else {return false}
        if let old = custom.first(where:{$0.id == n.id}) { remove(old) }
        custom.insert(n,at:0)
        queue.insert(n.key,at:0)
        draft = nil
        return true
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 485000 else {throw CocoaError(.fileWriteOutOfSpace)}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String?) throws -> Deck {
        var d = Deck()
        if let raw {
            let data = Data(raw.utf8)
            if let old = try? JSONDecoder().decode([Noun].self,from:data) { d.custom = old }
            else { d = try JSONDecoder().decode(Deck.self,from:data) }
            guard (d.version ?? 0) <= 1, Set(d.all.map(\.key)).count == d.all.count,
                Set(d.custom.map(\.id)).count == d.custom.count,
                d.custom.allSatisfy({$0.clean() != nil}), d.draft.map({articles.indices.contains($0.gender)}) ?? true,
                (Array(d.scores.values) + [d.daily ?? Score()]).allSatisfy({$0.hits >= 0 && $0.tries >= $0.hits}) else { throw CocoaError(.fileReadCorruptFile) }
        }
        d.repair()
        return d
    }
}

final class Market: ObservableObject {
    static let shared = Market()
    @Published var deck = Deck() { didSet { persist() } }
    @Published var state = "Loading"
    @Published var missedSave = false
    @Published var result: Noun?
    @Published var choice = -1
    @Published var travel: CGFloat = 0
    @Published var busy = false
    let preview: Bool
    var saving = false
    var dirty = false
    let key = "article-market"
    init(example:String? = nil) {
        preview = example != nil
        if let example {
            state = example
            deck.queue = ["zeitung","apfel"]
            if example == "Scores" {
                deck.scores = ["-ung":Score(hits:3,tries:5),"No clue":Score(hits:2,tries:4),"-schaft":Score(hits:1,tries:4),"Days":Score(hits:4,tries:4)]
            }
            if example.isEmpty { deck.queue = ["gesellschaft","apfel"] }
            if example.isEmpty {deck.daily = Score(hits:7,tries:9); deck.last = Date(); deck.waiting = ["apfel"]}
            if example == "Miss" {result = deck.current; choice = 0; deck.answer(0)}
        } else { load() }
    }
    func load() {
        state = "Loading"
        Task { @MainActor in
            do {
                deck = try Deck.read(try await DM.storageGet(key))
                state = ""
                persist()
            } catch { state = "Read error" }
        }
    }
    func persist() {
        guard !preview, state.isEmpty else {return}
        dirty = true
        guard !saving else {return}
        saving = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do { try await DM.storageSet(key,try deck.encoded()); missedSave = false }
                catch { missedSave = true }
            }
            saving = false
        }
    }
    func sort(_ i:Int, reduce:Bool) {
        guard !busy, result == nil, let n = deck.current else {return}
        choice = i
        busy = true
        Task { @MainActor in
            if !reduce {
                let duration = Flight.duration(hit:i == n.gender)
                withAnimation(.linear(duration:duration)) { travel = CGFloat(duration) }
                try? await Task.sleep(for:.seconds(duration + 0.03))
            }
            result = n
            deck.answer(i)
            travel = 0
            busy = false
        }
    }
}
