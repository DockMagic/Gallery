import SwiftUI
import DockMagicKit

extension String {
    var clean:String { trimmingCharacters(in:.whitespacesAndNewlines) }
    var key:String { clean.lowercased() }
    var points:Int? {
        guard let n = Int(clean.replacingOccurrences(of:"−", with:"-")), (-999999999...999999999).contains(n) else { return nil }
        return n
    }
}

struct Match: Codable, Identifiable {
    var id = UUID()
    var title = ""
    var players = ["",""]
    var low = false
    var target = ""
    var rows:[[Int]] = []
    var finished:Date?
    var issue:String? {
        if title.clean.isEmpty { return "Name the game." }
        if players.count < 2 || players.contains(where:{$0.clean.isEmpty}) { return "Enter at least two names and fill every seat." }
        if Set(players.map(\.key)).count != players.count { return "Use distinct names for each player." }
        if !target.clean.isEmpty && target.points == nil { return "Use a whole target from −999999999 to 999999999." }
        if !rows.allSatisfy({$0.count == players.count && $0.allSatisfy { (-999999999...999999999).contains($0) }}) { return "Check the scores." }
        return nil
    }
    var totals:[Int] {
        var result = players.map{_ in 0}
        for row in rows {
            for i in row.indices where i < result.count { result[i] += row[i] }
        }
        return result
    }
    func better(_ a:Int,_ b:Int)->Bool { low ? a < b : a > b }
    var leaders:[Int] {
        let t = totals
        guard !rows.isEmpty, let best = t.min(by:better) else { return [] }
        return t.indices.filter { t[$0] == best }
    }
    var gap:Int {
        let t = totals.sorted(by:better)
        return t.count < 2 ? 0 : abs(t[0]-t[1])
    }
    var reached:Bool {
        guard let goal = target.points, !rows.isEmpty else { return false }
        return totals.contains { $0 >= goal }
    }
    var dealer:String? { players.isEmpty ? nil : players[rows.count % players.count] }
    var stamp:String {
        guard let finished else { return "In play" }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier:"en_US")
        fmt.dateFormat = "MMM d, yyyy · h:mm a"
        return fmt.string(from:finished)
    }
    mutating func removeSeat(_ i:Int) {
        guard players.indices.contains(i) else { return }
        players.remove(at:i)
        for r in rows.indices where rows[r].indices.contains(i) { rows[r].remove(at:i) }
    }
    mutating func seat(_ s:String) {
        if let i = players.firstIndex(where:{$0.clean.isEmpty}) { players[i] = s }
        else {
            players.append(s)
            for r in rows.indices { rows[r].append(0) }
        }
    }
}
struct Entry:Codable {
    var id:UUID
    var round:Int
    var values:[String]
    var valid:Bool { !values.isEmpty && values.allSatisfy{$0.points != nil} }
}
struct Record {
    var wins = 0, draws = 0, losses = 0
    var played:Int { wins+draws+losses }
    var summary:String { "\(wins) " + (wins == 1 ? "win" : "wins") + " in \(played) " + (played == 1 ? "game" : "games") }
}
struct Book:Codable {
    var version:Int? = 1
    var games:[Match] = []
    var setup:Match?
    var entry:Entry?
    var current:Match? { games.first{$0.finished == nil} }
    var names:[String] { unique(games.flatMap(\.players)) }
    func unique(_ list:[String])->[String] {
        var used = Set<String>()
        return list.filter{used.insert($0.key).inserted}.sorted{$0.key < $1.key}
    }
    func record(_ name:String, against:String? = nil, game:String)->Record {
        var r = Record()
        for m in games where m.finished != nil && m.title.key == game.key {
            guard let i = m.players.firstIndex(where:{$0.key == name.key}) else { continue }
            if let other = against {
                guard let j = m.players.firstIndex(where:{$0.key == other.key}), i != j else { continue }
                let t = m.totals
                if t[i] == t[j] { r.draws += 1 }
                else if m.better(t[i],t[j]) { r.wins += 1 }
                else { r.losses += 1 }
            } else if m.leaders.contains(i) { r.wins += 1 }
            else { r.losses += 1 }
        }
        return r
    }
    mutating func saveSetup() {
        guard var m = setup, m.issue == nil else { return }
        m.title = m.title.clean
        m.players = m.players.map(\.clean)
        m.target = m.target.points.map(String.init) ?? ""
        if let i = games.firstIndex(where:{$0.id == m.id}) { games[i] = m }
        else if current == nil { games.insert(m,at:0) }
        else { return }
        setup = nil
    }
    mutating func post() {
        guard let e = entry, e.valid, let i = games.firstIndex(where:{$0.id == e.id}),
              e.values.count == games[i].players.count, (0...games[i].rows.count).contains(e.round) else { return }
        let row = e.values.compactMap(\.points)
        if games[i].rows.count == e.round { games[i].rows.append(row) }
        else { games[i].rows[e.round] = row }
        entry = nil
    }
    func encode() throws -> Data {
        let d = try JSONEncoder().encode(self)
        guard d.count < 4_900_000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return d
    }
    static func read(_ data:Data) throws -> Book {
        let decoder = JSONDecoder()
        var b:Book
        if let old = try? decoder.decode([Match].self, from:data) { b = Book(games:old) }
        else { b = try decoder.decode(Book.self,from:data) }
        guard (b.version ?? 0) <= 1, Set(b.games.map(\.id)).count == b.games.count,
              b.games.filter({$0.finished == nil}).count <= 1,
              b.games.allSatisfy({$0.issue == nil && ($0.finished == nil || !$0.rows.isEmpty)}) else { throw CocoaError(.fileReadCorruptFile) }
        if let e = b.entry {
            guard let m = b.games.first(where:{$0.id == e.id}), e.values.count == m.players.count,
                  (0...m.rows.count).contains(e.round), b.setup == nil else { throw CocoaError(.fileReadCorruptFile) }
        }
        b.version = 1
        return b
    }
}
final class Ledger:ObservableObject {
    static let shared = Ledger()
    @Published var state = "Opening"
    @Published var book = Book() { didSet { if state == "" || state == "Unsaved" { save() } } }
    let file = "score-pad.json"
    var dirty = false, writing = false, sampleOnly = false
    var lastPost = Date.distantPast
    var fresh:Bool { Date().timeIntervalSince(lastPost) < 0.35 }
    init() { load() }
    var previewTab = "Play"
    init(preview:PreviewState?,example:String?) {
        sampleOnly = true
        state = "Preview"
        if preview == .loading { state = "Opening" }
        else if preview == .failed { state = "Read error" }
        else if preview == .empty { state = "" } else {
            let m = Match(title:"Rummy",players:["Maya","Theo","June","Finn"],target:"100",rows:[[12,6,9,4],[8,15,3,11],[16,0,12,8],[5,9,6,13],[10,8,7,9],[7,11,4,6]])
            book.games = [m]
            if let example {
                book.games[0].finished = Date(timeIntervalSince1970:1738490400)
                switch example {
                case "Setup": book.setup = Match()
                case "Round":
                    book.games[0].finished = nil
                    book.entry = Entry(id:m.id,round:6,values:["4","1","","3"])
                default: previewTab = example
                }
            }
            state = ""
        }
    }
    func load() {
        state = "Opening"
        Task { @MainActor in
            do {
                if let data = try await DM.dataGet(file) { book = try Book.read(data) }
                state = ""
            } catch { state = "Read error" }
        }
    }
    func save() {
        guard !sampleOnly else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(file,book.encode())
                    state = ""
                } catch { state = "Unsaved" }
            }
        }
    }
}

func shortPoints(_ value:Int)->String {
    let units = ["","K","M","B","T","Q"]
    var n = Double(value)
    var u = 0
    while abs(n) >= 999.5 && u < units.count-1 { n /= 1000; u += 1 }
    if u == 0 { return String(value) }
    let rounded = (n*10).rounded()/10
    if abs(n) < 10 && rounded != rounded.rounded() { return String(rounded)+units[u] }
    return String(Int(n.rounded()))+units[u]
}
