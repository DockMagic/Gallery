import Foundation

// A date is a civil day, independent of daylight saving and travel.
struct Day: Codable, Equatable, Comparable {
    let index: Int
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return c
    }
    init(_ date: Date = Date(), zone: TimeZone = .current) {
        var local = Self.calendar
        local.timeZone = zone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        let midnight = Self.calendar.date(from: parts) ?? date
        index = Int((midnight.timeIntervalSince1970 / 86400).rounded())
    }
    init(_ year: Int, _ month: Int, _ day: Int) {
        let date = Self.calendar.date(from: DateComponents(year: year, month: month, day: day))
        self.init(date ?? Date(timeIntervalSince1970: 0), zone: .gmt)
    }
    private init(index: Int) { self.index = index }
    static func < (a: Self,b: Self) -> Bool { a.index < b.index }
    var date: Date { Date(timeIntervalSince1970: Double(index) * 86400) }
    func plus(_ days: Int) -> Self {
        Self(index: min(3000000,max(-800000,index)) + min(3000000,max(-800000,days)))
    }
    var first: Day { plus(1 - Self.calendar.component(.day, from: date)) }
    func month(_ delta: Int) -> Day {
        Day(Self.calendar.date(byAdding: .month, value: delta, to: first.date) ?? date, zone: .gmt)
    }
    func label(_ format: String = "MMM d, yyyy") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = Self.calendar
        f.timeZone = .gmt
        f.dateFormat = format
        return f.string(from: date)
    }
}

enum Status: String, Codable, CaseIterable {
    case waiting = "Waiting", rejected = "Rejected", accepted = "Accepted", withdrawn = "Withdrawn"
}
struct Piece: Identifiable, Codable {
    var id = UUID()
    var name: String
    var count: Int
    var lines: Bool
    var lengthScale: Double { min(1,sqrt(Double(max(0,count)) / (lines ? 80 : 4000))) }
    var detail: String { "\(count.formatted()) " + (lines ? "line" : "word") + (count == 1 ? "" : "s") }
}
struct Market: Identifiable, Codable {
    var id = UUID()
    var name: String
    var days: Int
    var allows: Bool
}
struct Dot: Codable { var x, y: Double }
struct Stroke: Codable { var color: Int; var points: [Dot] }
struct Stamp: Identifiable, Codable {
    var id = UUID()
    var name: String
    var strokes: [Stroke]
}
struct Letter: Identifiable, Codable {
    var id = UUID()
    var piece, market: UUID
    var sent: Day
    var status: Status = .waiting
    var closed: Day?
    var stamp: UUID?
    func age(_ today: Day) -> Int { max(0,(closed ?? today).index - sent.index) }
    func late(_ today: Day, _ days: Int) -> Int { status == .waiting ? max(0,age(today) - days) : 0 }
}
enum SectionKind: String, CaseIterable, Codable {
    case log = "Mail log", pieces = "Pieces", markets = "Markets", stamps = "Stamps"
    var noun: String {
        switch self {
        case .log: "submission"
        case .pieces: "piece"
        case .markets: "market"
        case .stamps: "stamp"
        }
    }
}
struct Draft: Codable {
    var kind: SectionKind
    var id: UUID?
    var name = ""
    var amount = ""
    var flag = false
    var letter: Letter?
    var strokes: [Stroke] = []

    var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    static func positive(_ input: String, max limit: Int, locale: Locale = .current) -> Int? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let sep = locale.groupingSeparator, !sep.isEmpty, s.contains(sep) {
            let parts = s.components(separatedBy: sep)
            guard (1...3).contains(parts.first?.count ?? 0), parts.dropFirst().allSatisfy({$0.count == 3}) else { return nil }
            s = parts.joined()
        }
        guard s.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(s), n > 0, n <= limit else { return nil }
        return n
    }
    var number: Int? { Self.positive(amount, max: kind == .markets ? 36500 : 999999999) }
}

enum ArchiveError: Error { case invalid, full }
struct Book: Codable {
    var version: Int? = 1
    var pieces: [Piece] = []
    var markets: [Market] = []
    var letters: [Letter] = []
    var stamps: [Stamp]?
    var draft: Draft?
    var designs: [Stamp] { stamps ?? [] }
    func piece(_ id: UUID) -> Piece? { pieces.first { $0.id == id } }
    func market(_ id: UUID) -> Market? { markets.first { $0.id == id } }
    func design(_ id: UUID?) -> Stamp? { designs.first { $0.id == id } }
    var waiting: [Letter] { letters.filter { $0.status == .waiting } }
    var withdrawals: [Letter] {
        let taken = Set(letters.filter { $0.status == .accepted }.map(\.piece))
        return waiting.filter { taken.contains($0.piece) }
    }
    func lateCount(_ today: Day) -> Int {
        let days = Dictionary(markets.map { ($0.id,$0.days) }, uniquingKeysWith: { a,_ in a })
        return waiting.filter { $0.late(today,days[$0.market] ?? 0) > 0 }.count
    }
    var accepted: Int { letters.filter { $0.status == .accepted }.count }
    var decisions: Int { letters.filter { $0.status == .rejected || $0.status == .accepted }.count }
    var rate: String {
        guard decisions > 0 else { return "—" }
        return (100 * Double(accepted) / Double(decisions)).formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...1))) + "%"
    }
    func warnings(_ l: Letter) -> [String] {
        let others = letters.filter { $0.piece == l.piece && $0.id != l.id }
        var lines = [String]()
        if let last = others.filter({$0.market == l.market}).max(by: {$0.sent < $1.sent}) {
            lines.append("Already sent here on \(last.sent.label()) · \(last.status.rawValue.lowercased()).")
        }
        let active = others.filter { $0.status == .waiting }
        for other in active {
            if let m = market(other.market), !m.allows {
                lines.append("Still out to \(m.name), which forbids simultaneous submissions.")
            }
        }
        if !active.isEmpty && market(l.market)?.allows == false {
            lines.append("This market requires exclusivity and the piece is already out.")
        }
        if others.contains(where: {$0.status == .accepted}) { lines.append("This piece has already been accepted.") }
        return lines
    }
    func problem(_ d: Draft, today: Day) -> String? {
        if d.kind != .log && d.clean.isEmpty { return "Enter a name." }
        switch d.kind {
        case .log:
            guard let l = d.letter, piece(l.piece) != nil, market(l.market) != nil else { return "Choose a piece and market." }
            if l.sent > today { return "Choose a sent date no later than today." }
            if l.status != .waiting {
                guard let end = l.closed, end >= l.sent, end <= today else { return "The outcome must be between the sent date and today." }
            }
        case .pieces, .markets:
            if d.number == nil { return d.kind == .markets ? "Enter 1 to 36,500 whole days." : "Enter a whole count from 1 to 999,999,999." }
        case .stamps:
            if d.strokes.isEmpty { return "Draw on the stamp to add your design." }
        }
        return nil
    }
    mutating func apply(_ d: Draft, today: Day) {
        guard problem(d,today:today) == nil else { return }
        let id = d.id ?? UUID()
        switch d.kind {
        case .pieces:
            if let n = d.number { pieces.put(Piece(id:id,name:d.clean,count:n,lines:d.flag)) }
        case .markets:
            if let n = d.number { markets.put(Market(id:id,name:d.clean,days:n,allows:d.flag)) }
        case .log:
            if var l = d.letter {
                if l.status == .waiting { l.closed = nil }
                letters.put(l)
            }
        case .stamps:
            var all = designs
            all.put(Stamp(id:id,name:d.clean,strokes:d.strokes))
            stamps = all
        }
        draft = nil
    }
    func linked(_ d: Draft) -> [Letter] {
        letters.filter { l in
            switch d.kind {
            case .pieces: l.piece == d.id
            case .markets: l.market == d.id
            case .log: l.id == d.id
            case .stamps: l.stamp == d.id
            }
        }
    }
    mutating func remove(_ d: Draft) {
        guard let id = d.id else { return }
        if d.kind == .stamps {
            stamps?.removeAll { $0.id == id }
            for i in letters.indices where letters[i].stamp == id { letters[i].stamp = nil }
        } else {
            let ids = Set(linked(d).map(\.id))
            letters.removeAll { ids.contains($0.id) }
            if d.kind == .markets { markets.removeAll { $0.id == id } }
            if d.kind == .pieces { pieces.removeAll { $0.id == id } }
        }
        draft = nil
    }
    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 4800000 else { throw ArchiveError.full }
        return data
    }
    static func read(_ data: Data?) throws -> Book {
        guard let data else { return Book() }
        var b = try JSONDecoder().decode(Book.self,from:data)
        guard (0...1).contains(b.version ?? 0),
              Set(b.pieces.map(\.id)).count == b.pieces.count,
              Set(b.markets.map(\.id)).count == b.markets.count,
              Set(b.letters.map(\.id)).count == b.letters.count,
              Set(b.designs.map(\.id)).count == b.designs.count,
              b.markets.allSatisfy({ (1...36500).contains($0.days) }),
              b.pieces.allSatisfy({ (1...999999999).contains($0.count) }) else { throw ArchiveError.invalid }
        let ps = Set(b.pieces.map(\.id)), ms = Set(b.markets.map(\.id))
        for l in b.letters + [b.draft?.letter].compactMap({$0}) {
            guard ps.contains(l.piece), ms.contains(l.market), valid(l.sent), valid(l.closed ?? l.sent) else { throw ArchiveError.invalid }
        }
        for stroke in b.designs.flatMap(\.strokes) + (b.draft?.strokes ?? []) {
            guard stroke.points.allSatisfy({ (0...1).contains($0.x) && (0...1).contains($0.y) }) else { throw ArchiveError.invalid }
        }
        b.version = 1
        return b
    }
    static func valid(_ d: Day) -> Bool { (-719162...2932896).contains(d.index) }

    static func example(_ day: Day) -> Book {
        let a = Piece(name:"The Salt Orchard",count:32,lines:true)
        let b = Piece(name:"Notes on Blue",count:1860,lines:false)
        let c = Piece(name:"A Small Weather",count:18,lines:true)
        let m = Market(name:"Lantern Quarterly",days:30,allows:true)
        let n = Market(name:"Low Tide Review",days:45,allows:true)
        let o = Market(name:"Juniper Letters",days:21,allows:false)
        return Book(pieces:[a,b,c],markets:[m,n,o],letters:[
            Letter(piece:a.id,market:m.id,sent:day.plus(-36)),
            Letter(piece:b.id,market:n.id,sent:day.plus(-24)),
            Letter(piece:c.id,market:o.id,sent:day.plus(-8)),
            Letter(piece:b.id,market:m.id,sent:day.plus(-49),status:.accepted,closed:day.plus(-2)),
            Letter(piece:c.id,market:n.id,sent:day.plus(-80),status:.rejected,closed:day.plus(-50)),
            Letter(piece:a.id,market:n.id,sent:day.plus(-88),status:.rejected,closed:day.plus(-65))
        ])
    }
}
extension Array where Element: Identifiable {
    mutating func put(_ item: Element) {
        if let i = firstIndex(where: { $0.id == item.id }) { self[i] = item }
        else { insert(item, at:0) }
    }
}
