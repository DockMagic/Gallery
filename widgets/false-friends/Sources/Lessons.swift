import Foundation
import Combine
import DockMagicKit

struct Word {
    let language, term, trap, truth, other, example, translation: String
    init(_ language:String,_ term:String,_ trap:String,_ truth:String,_ other:String,_ example:String,_ translation:String) {
        self.language = language
        self.term = term
        self.trap = trap
        self.truth = truth
        self.other = other
        self.example = example
        self.translation = translation
    }
    var choices:[String] {
        let all = [truth,trap,other]
        let offset = term.utf8.reduce(0){ ($0 + Int($1)) % 3 }
        return Array(all.dropFirst(offset)) + Array(all.prefix(offset))
    }
    static let languages = ["Spanish","French","German"]
    static let deck:[Word] = [
        Word("Spanish","éxito","exit","success","effort","La obra fue un éxito.","The play was a success."),
        Word("Spanish","embarazada","embarrassed","pregnant","worried","Mi hermana está embarazada.","My sister is pregnant."),
        Word("Spanish","ropa","rope","clothes","luggage","La ropa está limpia.","The clothes are clean."),
        Word("Spanish","carpeta","carpet","folder","blanket","Guarda la carta en la carpeta.","Keep the letter in the folder."),
        Word("Spanish","largo","large","long","wide","El viaje fue largo.","The trip was long."),
        Word("Spanish","sopa","soap","soup","salt","La sopa está fría.","The soup is cold."),
        Word("French","librairie","library","bookshop","publisher","La librairie ouvre à midi.","The bookshop opens at noon."),
        Word("French","actuellement","actually","currently","usually","Il vit actuellement à Paris.","He currently lives in Paris."),
        Word("French","pain","pain","bread","butter","Je coupe le pain.","I cut the bread."),
        Word("French","bras","bras","arm","hand","Il lève le bras.","He raises his arm."),
        Word("French","attendre","to attend","to wait","to leave","Il faut attendre ici.","We have to wait here."),
        Word("French","coin","coin","corner","key","Elle habite au coin de la rue.","She lives on the street corner."),
        Word("German","Gift","gift","poison","glass","Die Pflanze enthält Gift.","The plant contains poison."),
        Word("German","bekommen","to become","to receive","to bring","Ich habe einen Brief bekommen.","I received a letter."),
        Word("German","Chef","chef","boss","guest","Mein Chef ist im Büro.","My boss is in the office."),
        Word("German","bald","bald","soon","late","Bis bald!","See you soon!"),
        Word("German","Rat","rat","advice","risk","Danke für den Rat.","Thanks for the advice."),
        Word("German","Mist","mist","manure","mud","Der Bauer verteilt Mist.","The farmer spreads manure.")
    ]
}

struct Entry: Codable {
    var day:Int
    var answer:String?
}
struct Journal: Codable {
    var version:Int? = 1
    var language:String?
    var records:[String:Entry]? = [:]
    var notes:[String:String]? = [:]
    static func day(_ date:Date, calendar:Calendar = .current)->Int {
        let local = date.timeIntervalSince1970 + Double(calendar.timeZone.secondsFromGMT(for:date))
        return Int(exactly:(local / 86400).rounded(.down)) ?? 0
    }
    static func limit(_ s:String)->String {
        var result = ""
        for ch in s.prefix(240) {
            if result.utf8.count + ch.utf8.count > 960 { break }
            result.append(ch)
        }
        return result
    }
    func today(_ day:Int, deck:[Word] = Word.deck)->Word? {
        let list = deck.filter{$0.language == language}
        let history = records ?? [:]
        if let current = list.first(where:{history[$0.term]?.day == day}) { return current }
        func priority(_ w:Word)->(Int,Int) {
            guard let e = history[w.term] else { return (1,0) }
            if e.answer != nil && e.answer != w.truth && Double(day)-Double(e.day) >= 2 { return (0,e.day) }
            return (2,e.day)
        }
        return list.min { priority($0) < priority($1) }
    }
    mutating func prepare(_ day:Int) {
        guard let w = today(day), records?[w.term]?.day != day else { return }
        if records == nil { records = [:] }
        records?[w.term] = Entry(day:day)
    }
    mutating func guess(_ word:Word,_ choice:String,_ day:Int) {
        guard today(day)?.term == word.term,word.choices.contains(choice),
              records?[word.term]?.day == day,records?[word.term]?.answer == nil else {return}
        records?[word.term]?.answer = choice
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func decode(_ s:String) throws -> Journal {
        var j = try JSONDecoder().decode(Journal.self,from:Data(s.utf8))
        guard (0...1).contains(j.version ?? 0) else {throw CocoaError(.fileReadCorruptFile)}
        j.version = 1
        if !Word.languages.contains(j.language ?? "") { j.language = nil }
        j.notes = j.notes ?? [:]
        return j
    }
}

final class Study:ObservableObject {
    static let shared = Study()
    enum Phase {case loading, ready, failed, unsaved}
    @Published var phase = Phase.loading
    @Published var journal = Journal()
    @Published var day = Journal.day(Date())
    private var saving = false
    private var dirty = false
    private var bag = Set<AnyCancellable>()
    private let key = "falseFriends"
    private init(){
        for name in [Notification.Name.NSCalendarDayChanged,.NSSystemTimeZoneDidChange,.NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main).sink { [weak self] _ in self?.refresh() }.store(in:&bag)
        }
        load()
    }
    func load(){
        phase = .loading
        Task { @MainActor in
            do {
                let raw = try await DM.storageGet(key)
                journal = try raw.map(Journal.decode) ?? Journal()
                phase = .ready
                refresh()
            } catch { phase = .failed }
        }
    }
    func refresh(){
        let now = Journal.day(Date())
        if now != day { day = now }
        guard phase == .ready, let w = journal.today(now), journal.records?[w.term]?.day != now else {return}
        journal.prepare(now)
        save()
    }
    func save(){
        dirty = true
        guard !saving else {return}
        saving = true
        Task { @MainActor in
            defer { saving = false }
            do {
                while dirty {
                    dirty = false
                    try await DM.storageSet(key,journal.encode())
                }
                if phase == .unsaved { phase = .ready; refresh() }
            } catch { phase = .unsaved }
        }
    }
    func show(_ preview:Bool,_ state:PreviewState?,_ example:String?)->(Journal,Phase,Int){
        guard preview else {return (journal,phase,day)}
        var j = Journal()
        if state == .loading { return (j,.loading,1) }
        if state == .failed { return (j,.failed,1) }
        if state != .empty {
            j.language = example == "Revealed" ? "French" : "Spanish"
            if example == nil { j.records = ["embarazada":Entry(day:1)] }
            j.prepare(1)
            if example != nil, let w = j.today(1) { j.guess(w,w.trap,1) }
        }
        return (j,.ready,1)
    }
}
