import Foundation

enum Kind: String, Codable, CaseIterable {
    case focus = "Focus", meeting = "Meeting", pause = "Break", personal = "Personal"
}

struct Block: Identifiable, Codable, Equatable {
    var id = UUID()
    var start: Int
    var end: Int
    var name = ""
    var kind = Kind.focus
    var length: Int { end - start }
    var title: String {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? kind.rawValue : clean
    }
    var range: String { Scale.time(start) + " – " + Scale.time(end) }
    func copy() -> Block { Block(start: start, end: end, name: name, kind: kind) }
}

enum Scale {
    // All geometry and stored times are local quarter hours since 06:00.
    static let count = 64
    static func time(_ slot: Int) -> String {
        String(format: "%02d:%02d", 6 + slot / 4, slot % 4 * 15)
    }
    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let rest = minutes % 60
        return "\(minutes / 60)h" + (rest == 0 ? "" : " \(rest)m")
    }
    static func calendar(_ zone: TimeZone = .autoupdatingCurrent) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal
    }
    static func key(_ date: Date, _ offset: Int = 0, cal: Calendar = calendar()) -> String {
        let d = cal.date(byAdding: .day, value: offset, to: date) ?? date
        return String(format: "%04d-%02d-%02d", cal.component(.year, from: d), cal.component(.month, from: d), cal.component(.day, from: d))
    }
    static func instant(_ key: String, _ slot: Int, cal: Calendar = calendar()) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (0...count).contains(slot),
              let date = cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 6 + slot / 4, minute: 15 * (slot % 4))),
              self.key(date, cal: cal) == key else { return nil }
        return date
    }
    static func minute(_ now: Date, cal: Calendar = calendar()) -> Int {
        (cal.component(.hour, from: now) - 6) * 60 + cal.component(.minute, from: now)
    }
    static func snap(_ value: Double) -> Int { min(count, max(0, Int(value.rounded()))) }
}

enum Edit {
    case move, start, end
}

enum Layout {
    static func valid(_ blocks: [Block]) -> Bool {
        var edge = 0
        for b in blocks {
            guard b.start >= edge, b.end <= Scale.count, b.start < b.end else { return false }
            edge = b.end
        }
        return Set(blocks.map(\.id)).count == blocks.count
    }

    static func create(_ from: Int, _ to: Int, in blocks: [Block]) -> Block? {
        let anchor = min(63, max(0, from == to ? from : (to < from ? from - 1 : from)))
        guard !blocks.contains(where: { ($0.start..<$0.end).contains(anchor) }) else { return nil }
        let low = blocks.last(where: { $0.end <= anchor })?.end ?? 0
        let high = blocks.first(where: { $0.start > anchor })?.start ?? Scale.count
        if from == to { return Block(start: anchor, end: min(high, anchor + 4)) }
        return Block(start: max(low, min(from, to)), end: min(high, max(from, to)))
    }

    static func draw(from x: Double, to y: Double, in blocks: [Block]) -> Block? {
        let cell = min(63,max(0,Int(x)))
        guard !blocks.contains(where: { ($0.start..<$0.end).contains(cell) }) else { return nil }
        let low = blocks.last(where: { $0.end <= cell })?.end ?? 0
        let high = blocks.first(where: { $0.start > cell })?.start ?? Scale.count
        let start = min(high, max(low, Scale.snap(x)))
        if abs(x-y) < 0.18 {
            let tap = min(high-1,start)
            return create(tap,tap,in:blocks)
        }
        if y < x {
            let right = max(low+1,start)
            return create(right,min(right-1,Scale.snap(y)),in:blocks)
        }
        let left = min(high-1,start)
        return create(left,max(left+1,Scale.snap(y)),in:blocks)
    }

    static func change(_ b: Block, _ edit: Edit, by delta: Int, in blocks: [Block]) -> Block {
        var result = b
        let other = blocks.filter { $0.id != b.id }
        let low = other.last(where: { $0.end <= b.start })?.end ?? 0
        let high = other.first(where: { $0.start >= b.end })?.start ?? Scale.count
        switch edit {
        case .start: result.start = max(low, min(b.end - 1, b.start + delta))
        case .end: result.end = min(high, max(b.start + 1, b.end + delta))
        case .move:
            let target = min(Scale.count - b.length, max(0,b.start + delta))
            let starts = [0] + other.map(\.end)
            let ends = other.map(\.start) + [Scale.count]
            let options = zip(starts,ends).compactMap { l,r -> Int? in
                guard r-l >= b.length else { return nil }
                return min(r-b.length,max(l,target))
            }
            result.start = options.min { abs($0-target) < abs($1-target) } ?? b.start
            result.end = result.start + b.length
        }
        return result
    }
    static func total(_ blocks: [Block], _ kind: Kind? = nil) -> Int {
        blocks.reduce(0) { $0 + ((kind == nil || $1.kind == kind) ? $1.length * 15 : 0) }
    }
}

struct Sheet: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var blocks: [Block]
}

struct Reminder: Codable, Equatable {
    let id: String
    let title: String
    let body: String
    let at: Date
}

struct Face {
    let block: Block
    let tomorrow: Bool
    let left: Int?
}

struct Book: Codable, Equatable {
    var days: [String: [Block]] = [:]
    var sheets: [Sheet] = []
    var draft = ""
    var alerts = true
    var scheduled: [String: Reminder] = [:]

    func face(at now: Date, cal: Calendar = Scale.calendar()) -> Face? {
        let minute = Scale.minute(now, cal: cal)
        for offset in 0...1 {
            let list = days[Scale.key(now, offset, cal: cal)] ?? []
            if let b = list.first(where: { offset == 1 || $0.end * 15 > minute }) {
                let active = offset == 0 && b.start * 15 <= minute
                return Face(block: b, tomorrow: offset == 1, left: active ? b.end * 15 - minute : nil)
            }
        }
        return nil
    }

    func reminders(at now: Date, cal: Calendar = Scale.calendar()) -> [Reminder] {
        guard alerts else { return [] }
        var pending: [Reminder] = []
        for offset in 0...1 {
            let key = Scale.key(now, offset, cal: cal)
            for b in days[key] ?? [] {
                guard let at = Scale.instant(key, b.start, cal: cal), at > now else { continue }
                pending.append(Reminder(id: "br-" + b.id.uuidString, title: b.title,
                                        body: "\(b.range) · \(Scale.duration(b.length * 15))", at: at))
            }
        }
        return pending
    }

    mutating func apply(_ sheet: Sheet, to key: String) {
        days[key] = sheet.blocks.map { $0.copy() }
    }
    mutating func set(_ b: Block, on key: String) {
        var list = (days[key] ?? []).filter { $0.id != b.id }
        list.append(b)
        list.sort { $0.start < $1.start }
        if Layout.valid(list) { days[key] = list }
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func decode(_ string: String) throws -> Book {
        let result = try JSONDecoder().decode(Book.self, from: Data(string.utf8))
        let ids = result.days.values.flatMap { $0.map(\.id) }
        guard Set(ids).count == ids.count,
              Set(result.sheets.map(\.id)).count == result.sheets.count,
              result.days.allSatisfy({ Scale.instant($0.key, 0) != nil && Layout.valid($0.value) }),
              result.sheets.allSatisfy({ Layout.valid($0.blocks) }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return result
    }
}
