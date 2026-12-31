import Foundation
import Combine
import DockMagicKit

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct PointLL: Equatable {
    let lat, lon: Double
}

struct Locator: Equatable {
    let code: String
    let centre: PointLL
    static let hint = "Use A–R, two digits, then optional letters A–X and two more digits."
    init?(_ raw: String) {
        let s = raw.clean
        guard [4,6,8].contains(s.utf8.count), s.utf8.allSatisfy({ $0 < 128 }) else { return nil }
        let b = s.uppercased().utf8.map(Int.init)
        var result = [Double]()
        for i in 0...1 {
            var offset = 0.0
            var span = 180.0
            for j in 0..<(b.count/2) {
                let radix = [18,10,24,10][j]
                let n = b[j*2+i] - (j % 2 == 0 ? 65 : 48)
                guard (0..<radix).contains(n) else { return nil }
                span /= Double(radix)
                offset += Double(n)*span
            }
            result.append((offset + span/2 - 90) * (i == 0 ? 2 : 1))
        }
        centre = PointLL(lat: result[1], lon: result[0])
        code = s.prefix(4).uppercased() + s.dropFirst(4).lowercased()
    }
}

struct Route: Equatable {
    let km: Double
    let heading: Double?
    static let radians = Double.pi / 180
    init(_ a: PointLL, _ b: PointLL) {
        let p = a.lat * Self.radians, q = b.lat * Self.radians
        let dl = (b.lon-a.lon) * Self.radians
        let h = pow(sin((q-p)/2),2) + cos(p)*cos(q)*pow(sin(dl/2),2)
        let arc = 2 * atan2(sqrt(max(0,h)), sqrt(max(0,1-h)))
        let x = sin(dl)*cos(q)
        let y = cos(p)*sin(q)-sin(p)*cos(q)*cos(dl)
        km = arc.isFinite ? 6371*arc : 0
        heading = hypot(x,y) > 1e-12 ? (atan2(x,y)/Self.radians + 360).truncatingRemainder(dividingBy:360) : nil
    }
    var distance: String { km > 0 && km < 1 ? "<1 km" : "\(Int(km.rounded())) km" }
    var bearing: String { heading.map { "\(Int($0.rounded()) % 360)°" } ?? (km < 1 ? "Same centre" : "Antipodes") }
    var pointer: String { heading == nil ? "No unique bearing" : "\(bearing) true" }
}

enum Days {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }
    static func key(_ d: Date) -> String {
        let c = calendar.dateComponents([.year,.month,.day], from:d)
        return String(format:"%04d-%02d-%02d",c.year ?? 0,c.month ?? 0,c.day ?? 0)
    }
    static func parse(_ s: String) -> Date? {
        let parts = s.split(separator:"-").compactMap { Int($0) }
        guard s.utf8.count == 10, parts.count == 3, (1...9999).contains(parts[0]),
              (1...12).contains(parts[1]), (1...31).contains(parts[2]),
              let d = calendar.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2],hour:12)),
              key(d) == s else { return nil }
        return d
    }
    static func label(_ s: String) -> String {
        guard let d = parse(s) else { return "Check date" }
        return d.formatted(Date.FormatStyle(date:.abbreviated,time:.omitted,locale:Locale(identifier:"en_US"),calendar:calendar))
    }
    static func start(_ d: Date) -> Date {
        calendar.date(from:calendar.dateComponents([.year,.month], from:d)) ?? d
    }
    static func shift(_ d: Date, _ months: Int) -> Date {
        calendar.date(byAdding:.month,value:months,to:start(d)) ?? d
    }
}

func counted(_ count: Int, _ noun: String) -> String {
    "\(count) \(noun)" + (count == 1 ? "" : "s")
}

struct Contact: Codable, Equatable, Identifiable {
    var id = UUID()
    var grid, call, band, date: String
    var field: String { String(grid.prefix(2)) }
    func path(from home: Locator?) -> Route? {
        guard let home, let to = Locator(grid) else { return nil }
        return Route(home.centre,to.centre)
    }
}

struct Draft: Codable, Equatable {
    var grid = "", call = "", band = ""
    var date: String?
    var editing: UUID?
    var station: String?
    init() {}
    init(_ c: Contact) {
        grid = c.grid
        call = c.call
        band = c.band
        date = c.date
        editing = c.id
    }
    func issue(today: String) -> String? {
        guard Locator(grid) != nil else { return Locator.hint }
        let name = call.clean
        guard (2...40).contains(name.utf8.count), name.utf8.allSatisfy({ $0 < 128 }),
              name.contains(where:\.isLetter), name.contains(where:\.isNumber),
              name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "/" }),
              !name.hasPrefix("/"), !name.hasSuffix("/"), !name.contains("//")
        else { return "Use letters and digits in the call sign, with / between parts if needed (up to 40 characters)." }
        let unit = band.clean.lowercased().replacingOccurrences(of:" ",with:"")
        let number = unit.prefix { $0.isNumber || $0 == "." }
        guard band.clean.utf8.count <= 24, !band.clean.contains(where: { $0.isNewline }), unit.utf8.count <= 24, let value = Double(number), value > 0, value <= 1000000,
              ["m","cm","mm","khz","mhz","ghz"].contains(String(unit.dropFirst(number.count)))
        else { return "Enter a positive band with its unit, such as 20 m or 70 cm." }
        guard Days.parse(date ?? today) != nil, (date ?? today) >= "1800-01-01", (date ?? today) <= today
        else { return "Choose a contact date from 1800 through today." }
        return nil
    }
    func record(today: String) -> Contact? {
        guard issue(today:today) == nil, let loc = Locator(grid) else { return nil }
        return Contact(id:editing ?? UUID(),grid:loc.code,call:call.clean.uppercased(),band:band.clean,date:date ?? today)
    }
}

struct Book: Codable, Equatable {
    var home = ""
    var contacts = [Contact]()
    var draft = Draft()
    var version = 1
    init() {}
    enum Keys: String, CodingKey { case home, contacts, draft, version }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy:Keys.self)
        version = try box.decodeIfPresent(Int.self,forKey:.version) ?? 1
        home = try box.decode(String.self,forKey:.home)
        contacts = try box.decode([Contact].self,forKey:.contacts)
        draft = try box.decodeIfPresent(Draft.self,forKey:.draft) ?? Draft()
        guard version == 1, home.isEmpty || Locator(home) != nil,
              Set(contacts.map(\.id)).count == contacts.count,
              contacts.allSatisfy({ Locator($0.grid) != nil && Days.parse($0.date) != nil }),
              draft.editing.map({ id in contacts.contains { $0.id == id } }) ?? true
        else { throw Failure.invalid }
    }
    enum Failure: Error { case invalid, full, unread }
    var station: Locator? { Locator(home) }
    // Storage stays in logging order for the tile and the pins. The fixed-width
    // Gregorian keys sort chronologically, with a stable order for ties.
    var newestByDate: [Contact] { contacts.sorted { $0.date > $1.date } }
    var fields: [String:Int] { Dictionary(grouping:contacts,by:\.field).mapValues(\.count) }
    mutating func log(_ contact: Contact) {
        if let i = contacts.firstIndex(where: { $0.id == contact.id }) { contacts[i] = contact }
        else { contacts.insert(contact,at:0) }
        draft = Draft()
    }
    mutating func remove(_ id: UUID) {
        contacts.removeAll { $0.id == id }
        if draft.editing == id { draft = Draft() }
    }
    var csv: String {
        let origin = station
        var lines = ["Date,Call sign,Band,Station grid,Contact grid,Field,Distance (km),Initial bearing (degrees true)"]
        for c in newestByDate {
            let r = c.path(from:origin)
            let angle = r?.heading.map { String(Int($0.rounded()) % 360) } ?? ""
            let values = [c.date,c.call,c.band,home,c.grid,c.field,r?.distance.replacingOccurrences(of:" km",with:"") ?? "",angle]
            lines.append(values.map { value in
                let safe = value.clean.first.map { "=+-@".contains($0) } == true ? "'" + value : value
                return "\"" + safe.replacingOccurrences(of:"\"",with:"\"\"") + "\""
            }.joined(separator:","))
        }
        return lines.joined(separator:"\r\n") + "\r\n"
    }
}

// Only a successful read, including an absent file, opens the write gate.
struct Archive {
    private(set) var ready = false
    mutating func read(_ data: Data?) throws -> Book {
        ready = false
        let book = try data.map { try JSONDecoder().decode(Book.self,from:$0) } ?? Book()
        ready = true
        return book
    }
    func encode(_ book: Book, reserve: Int = 0) throws -> Data {
        guard ready else { throw Book.Failure.unread }
        let bytes = try JSONEncoder().encode(book)
        guard bytes.count < 4_950_000 - reserve else { throw Book.Failure.full }
        return bytes
    }
}

enum Phase { case loading, failed, ready }

final class Journal: ObservableObject {
    static let shared = Journal()
    @Published private(set) var book = Book()
    @Published private(set) var phase = Phase.loading
    @Published var warning = ""
    @Published private(set) var busy = false
    private var archive = Archive()
    private let file = "contacts.json"
    private var pending: Task<Void,Never>?
    private var revision = 0
    init(preview: Book? = nil, state: Phase = .ready) {
        if let preview {
            book = preview
            phase = state
        } else { Task { await load() } }
    }
    @MainActor func load() async {
        guard !archive.ready else { return }
        phase = .loading
        do {
            let data = try await DM.dataGet(file)
            book = try archive.read(data)
            phase = .ready
        } catch { phase = .failed }
    }
    func change(_ draft: Draft) {
        guard phase == .ready, !busy else { return }
        book.draft = draft
        revision += 1
        let ticket = revision
        let previous = pending
        pending = Task { @MainActor in
            await previous?.value
            guard ticket == revision else { return }
            do {
                let data = try archive.encode(book)
                try await DM.dataSet(file,data)
                if ticket == revision { warning = "" }
            } catch { warning = "Draft not saved. Shorten the entry or retry." }
        }
    }
    func save(_ next: Book, done: @escaping () -> Void) {
        guard phase == .ready, !busy else { return }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            await pending?.value
            do {
                let bytes = try archive.encode(next,reserve:next.contacts.count > book.contacts.count ? 8192 : 0)
                try await DM.dataSet(file,bytes)
                book = next
                warning = ""
                done()
            } catch Book.Failure.full { warning = "Log full. Export a copy and remove older contacts." }
            catch { warning = "Couldn’t save. Your previous log is intact. Try again." }
        }
    }
}
