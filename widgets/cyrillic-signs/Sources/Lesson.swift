import SwiftUI
import DockMagicKit

struct Street {
    let word: String
    let meaning: String
    let color: Color
    let neon: Bool
    init(_ word: String,_ meaning: String,_ color: Color,_ neon: Bool = false) {
        self.word = word
        self.meaning = meaning
        self.color = color
        self.neon = neon
    }
    static let original = [
        Street("МЕТРО","Metro",Color(red:1,green:0.23,blue:0.32),true),
        Street("АПТЕКА","Pharmacy",Color(red:0,green:0.38,blue:0.31)),
        Street("ВХОД","Entrance",Color(red:0.12,green:0.3,blue:0.56)),
        Street("ВЫХОД","Exit",Color(red:0.13,green:0.93,blue:0.79),true),
        Street("КАССА","Ticket office",Color(red:0.67,green:0.19,blue:0.09)),
        Street("ВОКЗАЛ","Railway station",Color(red:0.16,green:0.24,blue:0.36)),
        Street("РЕСТОРАН","Restaurant",Color(red:1,green:0.57,blue:0.1),true),
        Street("ПОЧТА","Post office",Color.indigo),
        Street("ХЛЕБ","Bread",Color.brown),
        Street("КАФЕ","Café",Color.pink,true),
        Street("ГОСТИНИЦА","Hotel",Color(red:0.34,green:0.15,blue:0.21)),
        Street("ПЛОЩАДЬ","Square",Color(red:0.08,green:0.33,blue:0.35)),
        Street("ПОДЪЕЗД","Building entrance",Color(red:0.26,green:0.26,blue:0.29)),
        Street("БАГАЖ","Baggage",Color.cyan,true),
        Street("ЦЕНТР","Center",Color(red:0.43,green:0.22,blue:0.12)),
        Street("ЧАЙ","Tea",Color.orange,true),
        Street("ШКОЛА","School",Color(red:0.23,green:0.34,blue:0.16)),
        Street("МЁД","Honey",Color.yellow,true),
        Street("МЕНЮ","Menu",Color(red:0.45,green:0.13,blue:0.2)),
        Street("ЭТАЖ","Floor",Color.blue),
        Street("УЛИЦА","Street",Color(red:0.09,green:0.27,blue:0.44)),
        Street("ЯРМАРКА","Market fair",Color.mint,true)]
    static let groups = ["АКМОТ","ВЕНРСУХ","БГДЁЖЗ","ИЙЛПФЦ","ЧШЩЪЫ","ЬЭЮЯ"]
    static let titles = ["Familiar sounds","Familiar shapes, different sounds","New shapes 1","New shapes 2","New shapes 3","New shapes 4"]
    var level:Int { groupsForWord.max() ?? 0 }
    private var groupsForWord:[Int] { glyphs.compactMap { l in Self.groups.firstIndex { $0.contains(l) } } }
    static let all = ([Street("ТОМАТ","Tomato",Color(red:0.63,green:0.12,blue:0.08))] + original).sorted { $0.level < $1.level }
    static let hints = [
        "ah as in father","k as in key","m as in map","o as in more","t as in top",
        "Looks like B, sounds v","Looks like E, often sounds ye","Looks like H, sounds n","Looks like P, sounds r","Looks like C, sounds s","Looks like Y, sounds oo","Looks like X, sounds kh as in loch",
        "b as in bus","g as in garden","d as in door","yo as in yolk","zh as in vision","z as in zoo",
        "ee as in see","y as in yes","l as in lamp","p as in park","f as in food","ts as in cats",
        "ch as in chat","sh as in shop","A longer, softer sh","Silent hard sign · separates sounds","Like i in bit, farther back",
        "Silent soft sign · often softens a consonant","eh as in egg","yu as in use","ya as in yard"]
    static let questions = ["М","Р","Ж","Ц","Щ","Ю"]
    static let choices = [["t","m","k"],["p","n","r"],["zh","z","g"],["ch","ts","s"],["sh","ch","shch"],["yu","ya","u"]]
    static let letters = groups.joined().map(String.init)
    static let key = Dictionary(uniqueKeysWithValues: zip(letters,
        "a k m o t v e n r s u kh b g d yo zh z i j l p f ts ch sh shch \" y ' eh yu ya".components(separatedBy:" ")))
    var glyphs: [String] { word.map(String.init) }
    var tokens: [String] { glyphs.map { Self.key[$0] ?? "" } }
    var answer: String { tokens.joined() }
    static func clean(_ input:String) -> String {
        input.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of:"’",with:"'").replacingOccurrences(of:"‘",with:"'")
            .replacingOccurrences(of:"“",with:"\"").replacingOccurrences(of:"”",with:"\"")
    }
    // Align Latin characters before grouping them back into Cyrillic letters.
    func grade(_ input:String) -> (hits:[Bool], extra:Bool) {
        let a = Array(answer), b = Array(Self.clean(String(input.prefix(128))))
        let owner = tokens.enumerated().flatMap { Array(repeating:$0.offset,count:$0.element.count) }
        var d = Array(repeating:Array(0...b.count),count:a.count+1)
        for i in a.indices {
            d[i+1][0] = i+1
            for j in b.indices {
                d[i+1][j+1] = min(d[i][j]+(a[i] == b[j] ? 0 : 1), d[i+1][j]+1,d[i][j+1]+1)
            }
        }
        var hits = glyphs.map { _ in true }
        var i = a.count, j = b.count, extra = input.count > 128
        while i+j > 0 {
            if i>0 && j>0 && a[i-1] == b[j-1] { i -= 1; j -= 1 }
            else if j>0 && d[i][j] == d[i][j-1]+1 {
                extra = true
                if i>0 && i<owner.count && owner[i-1] == owner[i] { hits[owner[i]] = false }
                j -= 1
            } else if i>0 {
                hits[owner[i-1]] = false
                if j>0 && d[i][j] == d[i-1][j-1]+1 { j -= 1 }
                i -= 1
            }
        }
        return (hits,extra)
    }
}

struct Notebook: Codable {
    var index = 0
    var draft = ""
    var drafts = [String:String]()
    var checked = false
    var missed = Set<String>()
    var solved = Set<String>()
    var group = 0
    var completed = 0
    var card = 0
    var retry = false
    var learning:Bool { completed <= street.level }
    var lessonGroup:Int { min(completed,5) }
    var cards:[String] { Street.groups[lessonGroup].map(String.init) }
    var quiz:Bool { card >= cards.count }
    var letter:String { cards.indices.contains(card) ? cards[card] : Street.questions[lessonGroup] }
    mutating func advance() {
        guard learning && !quiz else { return }
        card += 1
        retry = false
    }
    mutating func choose(_ option:String) {
        guard learning && quiz else { return }
        retry = Street.key[letter] != option
        if !retry { completed += 1; card = 0; group = street.level }
    }
    var street: Street { Street.all.indices.contains(index) ? Street.all[index] : Street.all[0] }
    var correct: Bool { checked && Street.clean(draft) == street.answer }
    var lit: Bool { solved.contains(street.word) }
    mutating func previousSigns() {
        guard let slot = Street.all.lastIndex(where: { $0.level < completed }) else { return }
        drafts[street.word] = draft
        index = slot
        group = street.level
        draft = drafts[street.word] ?? ""
        checked = false
        card = 0
        retry = false
    }
    mutating func move(_ step:Int) {
        guard !learning else { return }
        drafts[street.word] = correct ? nil : draft
        index = (index + Street.all.count + step % Street.all.count) % Street.all.count
        if step < 0 && street.level >= completed { index = Street.all.lastIndex { $0.level < completed } ?? 0 }
        group = street.level
        card = 0
        retry = false
        draft = drafts[street.word] ?? ""
        checked = false
    }
    mutating func check() {
        guard !learning, !Street.clean(draft).isEmpty else { return }
        checked = true
        let result = street.grade(draft)
        let wrong = Set(zip(street.glyphs,result.hits).compactMap { $1 ? nil : $0 })
        missed.subtract(street.glyphs)
        missed.formUnion(wrong)
        if correct { solved.insert(street.word) }
    }
    enum Keys:String,CodingKey { case index,draft,drafts,checked,missed,solved,group,completed,card,retry }
    init() {}
    init(from decoder:Decoder) throws {
        let c = try decoder.container(keyedBy:Keys.self)
        let n = try c.decodeIfPresent(Int.self,forKey:.index) ?? 0
        index = Street.all.indices.contains(n) ? n : 0
        if let count = try c.decodeIfPresent(Int.self,forKey:.completed) {
            completed = min(6,max(0,count))
        } else if Street.original.indices.contains(n) {
            index = Street.all.firstIndex { $0.word == Street.original[n].word } ?? 0
        }
        group = street.level
        card = min(cards.count,max(0,try c.decodeIfPresent(Int.self,forKey:.card) ?? 0))
        retry = try c.decodeIfPresent(Bool.self,forKey:.retry) ?? false
        draft = try c.decodeIfPresent(String.self,forKey:.draft) ?? ""
        drafts = try c.decodeIfPresent([String:String].self,forKey:.drafts) ?? [:]
        checked = try c.decodeIfPresent(Bool.self,forKey:.checked) ?? false
        missed = (try c.decodeIfPresent(Set<String>.self,forKey:.missed) ?? []).intersection(Street.letters)
        solved = try c.decodeIfPresent(Set<String>.self,forKey:.solved) ?? []
    }
    func encodeText() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String) throws -> Self { try JSONDecoder().decode(Self.self,from:Data(raw.utf8)) }
}

@MainActor final class Practice:ObservableObject {
    static let shared = Practice()
    static let sample = Practice(preview:true)
    @Published var book = Notebook() { didSet { if ready && !preview { save() } } }
    @Published var ready = false
    @Published var error = false
    let preview:Bool
    let key = "cyrillic-signs.practice"
    var saving = false
    var pending = false
    init(preview:Bool = false) {
        self.preview = preview
        if preview { ready = true } else { load() }
    }
    func load() {
        error = false
        Task {
            do {
                if let raw = try await DM.storageGet(key) { book = try Notebook.read(raw) }
                ready = true
            } catch { self.error = true }
        }
    }
    func save() {
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            while pending {
                pending = false
                do { try await DM.storageSet(key,try book.encodeText()); error = false }
                catch { self.error = true }
            }
            saving = false
        }
    }
}
