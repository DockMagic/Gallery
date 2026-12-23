import Foundation
import DockMagicKit
import SwiftUI

struct Life: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var birth: Int
    var death: Int
    var early: Bool? = nil
    var late: Bool? = nil
    static func shift(_ year:Int,_ step:Int) -> Int {
        let next = min(9999,max(-9999,min(9999,max(-9999,year)) + step.signum()))
        return next == 0 ? (step < 0 ? -1:1):next
    }
    static func index(_ y: Int) -> Int { y < 0 ? y + 1 : y }
    static func year(_ y: Int, _ rough: Bool = false) -> String {
        (rough ? "c. " : "") + (y < 0 ? "\(y.magnitude) BC" : "\(y)")
    }
    var start: Int { Self.index(birth) }
    var end: Int { Self.index(death) }
    var dates: String { Self.year(birth, early == true) + " – " + Self.year(death, late == true) }
    var valid: Bool {
        !id.isEmpty && !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        [birth,death].allSatisfy { $0 != 0 && $0.magnitude <= 9999 } && birth <= death
    }
    static let roster: [Life] = """
Socrates|-470|-399|b
Plato|-427|-347|bd
Aristotle|-384|-322
Alexander the Great|-356|-323
Archimedes|-287|-212|b
Hannibal|-247|-183|bd
Julius Caesar|-100|-44
Cleopatra|-69|-30
Augustus|-63|14
Seneca the Younger|-4|65|b
Nero|37|68
Marcus Aurelius|121|180
Hypatia|355|415|b
Justinian I|482|565|b
Charlemagne|748|814|b
Murasaki Shikibu|973|1014|bd
William the Conqueror|1028|1087|b
Genghis Khan|1162|1227|b
Marco Polo|1254|1324|b
Dante Alighieri|1265|1321|b
Joan of Arc|1412|1431|b
Johannes Gutenberg|1400|1468|b
Leonardo da Vinci|1452|1519
Nicolaus Copernicus|1473|1543
Michelangelo|1475|1564
Martin Luther|1483|1546
Henry VIII|1491|1547
Elizabeth I|1533|1603
Galileo Galilei|1564|1642
William Shakespeare|1564|1616
Johannes Kepler|1571|1630
René Descartes|1596|1650
Rembrandt|1606|1669
Isaac Newton|1643|1727
Johann Sebastian Bach|1685|1750
Voltaire|1694|1778
Benjamin Franklin|1706|1790
George Washington|1732|1799
Catherine the Great|1729|1796
Thomas Jefferson|1743|1826
Wolfgang Amadeus Mozart|1756|1791
Napoleon|1769|1821
Ludwig van Beethoven|1770|1827
Jane Austen|1775|1817
Mary Shelley|1797|1851
Charles Dickens|1812|1870
Charles Darwin|1809|1882
Abraham Lincoln|1809|1865
Ada Lovelace|1815|1852
Queen Victoria|1819|1901
Florence Nightingale|1820|1910
Frederick Douglass|1818|1895|b
Harriet Tubman|1822|1913|b
Karl Marx|1818|1883
Leo Tolstoy|1828|1910
Emily Dickinson|1830|1886
Mark Twain|1835|1910
Claude Monet|1840|1926
Vincent van Gogh|1853|1890
Nikola Tesla|1856|1943
Marie Curie|1867|1934
Mahatma Gandhi|1869|1948
Albert Einstein|1879|1955
Pablo Picasso|1881|1973
Virginia Woolf|1882|1941
Charlie Chaplin|1889|1977
Amelia Earhart|1897|1937|d
Louis Armstrong|1901|1971
George Orwell|1903|1950
Frida Kahlo|1907|1954
Alan Turing|1912|1954
Rosa Parks|1913|2005
Nelson Mandela|1918|2013
Katherine Johnson|1918|2020
Martin Luther King Jr.|1929|1968
Anne Frank|1929|1945
Yuri Gagarin|1934|1968
Neil Armstrong|1930|2012
Stephen Hawking|1942|2018
Muhammad Ali|1942|2016
""".split(separator:"\n").compactMap { row in
        let f = row.split(separator:"|")
        guard f.count >= 3, let b = Int(f[1]), let d = Int(f[2]) else { return nil }
        let flags = f.count > 3 ? String(f[3]) : ""
        return Life(id:String(f[0]),name:String(f[0]),birth:b,death:d,early:flags.contains("b"),late:flags.contains("d"))
    }
}
struct Match: Equatable {
    let a,b: Life
    var from: Int { max(a.birth,b.birth) }
    var to: Int { min(a.death,b.death) }
    var years: Int { Life.index(to) - Life.index(from) }
    var roughStart: Bool { [a,b].contains { $0.birth == from && $0.early == true } }
    var roughEnd: Bool { [a,b].contains { $0.death == to && $0.late == true } }
    var range: String { Life.year(from,roughStart) + (years == 0 ? "" : " – " + Life.year(to,roughEnd)) }
    var value: String {
        if years == 0 { return "Uncertain" }
        let span = (roughStart || roughEnd ? "c. " : "") + "\(abs(years)) " + (abs(years) == 1 ? "year" : "years")
        return years < 0 ? span + " apart" : span
    }
    func ages(_ p: Life) -> String {
        guard years >= 0 else { return p.dates }
        let age = Life.index(from) - p.start
        return (p.early == true || roughStart || roughEnd ? "c. " : "") + "\(age)" + (years == 0 ? "" : "–\(age+years)")
    }
}
struct Draft: Codable {
    var id = UUID().uuidString
    var name = "", birth = "", death = ""
    var bc = false, diedBC = false, early = false, late = false
    init(_ p: Life? = nil) {
        if let p {
            id = p.id
            name = p.name
            birth = String(p.birth.magnitude)
            death = String(p.death.magnitude)
            bc = p.birth < 0
            diedBC = p.death < 0
            early = p.early == true
            late = p.late == true
        }
    }
    var person: Life? {
        guard let b = Int(birth), let d = Int(death), (1...9999).contains(b), (1...9999).contains(d) else { return nil }
        let p = Life(id:id,name:name.split(whereSeparator: {$0.isWhitespace}).joined(separator:" "),birth:bc ? -b : b,death:diedBC ? -d : d,early:early,late:late)
        return p.valid ? p : nil
    }
}
struct Round: Codable {
    var pairs: [[String]]
    var answers: [Bool] = []
    var step = 0
    static func make(_ list:[Life]) -> Round? {
        var yes = [[String]](), no = [[String]]()
        for a in list.shuffled() {
            for b in list where a.id < b.id {
                let m = Match(a:a,b:b)
                if m.years >= 2 { yes.append([a.id,b.id]) }
                if (-80 ... -2).contains(m.years) { no.append([a.id,b.id]) }
            }
        }
        let count = Int.random(in:2...3)
        let pairs = Array(yes.shuffled().prefix(count)) + Array(no.shuffled().prefix(5-count))
        return pairs.count == 5 ? Round(pairs:pairs.shuffled()) : nil
    }
    func question(_ index:Int) -> Match? {
        guard pairs.indices.contains(index), pairs[index].count == 2,
              let a = Life.roster.first(where:{$0.id == pairs[index][0]}),
              let b = Life.roster.first(where:{$0.id == pairs[index][1]}) else { return nil }
        return Match(a:a,b:b)
    }
    var score: Int { answers.enumerated().filter { ($0.element == ((question($0.offset)?.years ?? 0) > 0)) }.count }
    var valid:Bool { pairs.count == 5 && (0...5).contains(step) && answers.count <= 5 && (step...step+1).contains(answers.count) && pairs.indices.allSatisfy{question($0) != nil} }
}
struct Book: Codable {
    var custom: [Life] = []
    var first: String?, second: String?
    var draft: Draft?
    var round: Round?
    var people:[Life] { custom + Life.roster }
    func find(_ id:String?) -> Life? { people.first{$0.id == id} }
    var match: Match? {
        guard let a = find(first), let b = find(second), a.id != b.id else { return nil }
        return Match(a:a,b:b)
    }
    mutating func remove(_ id:String) {
        custom.removeAll{$0.id == id}
        if first == id { first = nil }
        if second == id { second = nil }
        draft = nil
    }
    mutating func save() {
        guard let p = draft?.person else { return }
        if let i = custom.firstIndex(where:{$0.id == p.id}) { custom[i] = p }
        else { custom.insert(p,at:0)
            if first == nil { first = p.id } else { second = p.id }
        }
        draft = nil
    }
    func encode() -> String? {
        guard let data = try? JSONEncoder().encode(self), data.count < 450000 else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func read(_ string:String?) -> Book? {
        guard let string else { return Book() }
        let data = Data(string.utf8)
        let decoder = JSONDecoder()
        guard var book = (try? decoder.decode(Book.self,from:data)) ?? (try? decoder.decode([Life].self,from:data)).map({Book(custom:$0)}),
              book.custom.allSatisfy({$0.valid}), Set(book.people.map(\.id)).count == book.people.count else { return nil }
        if book.find(book.first) == nil { book.first = nil }
        if book.find(book.second) == nil || book.second == book.first { book.second = nil }
        if book.round?.valid == false { book.round = nil }
        return book
    }
}
final class Library: ObservableObject {
    static let shared = Library()
    @Published var book = Book()
    @Published var failed = false
    @Published var full = false
    @Published var loading = false; @Published var writeError = false
    var pending: String?
    var writing = false
    let preview: Bool
    typealias Reader = (@escaping (Result<String?,Error>) -> Void) -> Void
    private let reader: Reader
    private static let key = "lifespans"
    private static func readStorage(_ complete: @escaping (Result<String?,Error>) -> Void) {
        Task { @MainActor in
            do { complete(.success(try await DM.storageGet(key))) }
            catch { complete(.failure(error)) }
        }
    }
    init(_ preview: Bool = false, state:PreviewState? = nil, example:String? = nil, reader: Reader? = nil) {
        self.reader = reader ?? Self.readStorage
        self.preview = preview
        if !preview { reload() } else if state == .loading { loading = true }
        else if state == .failed { failed = true }
        else if state != .empty && state != .loading {
            book.first = "Ada Lovelace"
            book.second = "Charles Dickens"
            if example == "Long names" { book.first = "Michelangelo"; book.second = "William Shakespeare" }
            if example == "Ancient" { book.first = "Augustus"; book.second = "Seneca the Younger" }
            if example == "Gap" { book.second = "Plato" }
            if example == "Answer" { book.round = Round(pairs:[["Napoleon","Jane Austen"]],answers:[true]) }
            if example == "Quiz" { book.round = Round(pairs:[["Napoleon","Jane Austen"]]) }
            if example == "Editor" { book.draft = Draft() }
        }
    }
    func reload() {
        guard !preview, !loading, !writing, pending == nil else { return }
        loading = true
        failed = false
        reader { [weak self] result in
            guard let self else { return }
            defer { self.loading = false }
            guard case let .success(raw) = result, let restored = Book.read(raw) else {
                self.failed = true
                return
            }
            self.book = restored
        }
    }
    func change(_ update:(inout Book)->Void) {
        guard !loading, !failed else { return }
        var next = book
        update(&next)
        guard let string = next.encode() else { full = true; return }
        full = false
        book = next
        if !preview { pending = string; flush() }
    }
    func flush() {
        guard !loading, !failed, !preview, !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while let next = pending {
                pending = nil
                do { try await DM.storageSet(Self.key,next); writeError = false }
                catch { pending = pending ?? next; writeError = true; return }
            }
        }
    }
}
