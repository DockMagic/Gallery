import Foundation

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct Day: Codable, Equatable, Comparable, Hashable {
    let year: Int
    let month: Int
    let day: Int
    static var calendar: Calendar { Calendar(identifier: .gregorian) }
    init(_ date: Date = Date(), utc: Bool = false) {
        var cal = Self.calendar
        if utc { cal.timeZone = TimeZone(secondsFromGMT: 0) ?? cal.timeZone }
        year = cal.component(.year, from: date)
        month = cal.component(.month, from: date)
        day = cal.component(.day, from: date)
    }
    init(_ year: Int, _ month: Int, _ day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }
    var valid: Bool {
        (1900...9999).contains(year) && (1...12).contains(month) && (1...31).contains(day) && Day(date) == self
    }
    var date: Date {
        Self.calendar.date(from: DateComponents(year:year, month:month, day:day, hour:9)) ?? Date(timeIntervalSince1970:0)
    }
    func plus(_ days: Int) -> Day {
        Day(Self.calendar.date(byAdding:.day, value:days, to:date) ?? date)
    }
    func until(_ end: Day) -> Int {
        Self.calendar.dateComponents([.day], from:date, to:end.date).day ?? 0
    }
    static func <(a: Day, b: Day) -> Bool { (a.year,a.month,a.day) < (b.year,b.month,b.day) }
    static let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
    var short: String { "\(Self.months.indices.contains(month-1) ? Self.months[month-1] : "?") \(day)" }
    var label: String { "\(short), \(year)" }
    static func age(_ date: Date, today: Day) -> String {
        let n = Day(date).until(today)
        return n <= 0 ? "today" : n == 1 ? "1 day ago" : "\(n) days ago"
    }
}

enum Term: String {
    case past, urgent, soon, safe
    static func level(_ n:Int) -> Term { n < 0 ? .past : n < 14 ? .urgent : n < 60 ? .soon : .safe }
    static func remaining(_ n:Int) -> String {
        if n == 0 { return "Due today" }
        return "\(n.magnitude) \(n.magnitude == 1 ? "day" : "days") \(n < 0 ? "late" : "left")"
    }
}

enum Money {
    static func parse(_ text:String) -> Int? {
        var s = text.trimmed
        if s.first == "$" { s = String(s.dropFirst()).trimmed }
        guard !s.isEmpty, s.count <= 32, s.allSatisfy({ "0123456789.,".contains($0) }) else { return nil }
        let parts = s.split(whereSeparator: { $0 == "." || $0 == "," })
        guard let last = parts.last, s.last?.isNumber == true else { return nil }
        var cents = 0
        if last.count <= 2, last.count < s.count {
            s.removeLast(last.count)
            let separator = s.removeLast()
            guard !s.contains(separator), !s.isEmpty ? s.last?.isNumber == true : true else { return nil }
            cents = (Int(last) ?? 0) * (last.count == 1 ? 10 : 1)
            if s.isEmpty { s = "0" }
        }
        if let grouping = s.first(where: { !$0.isNumber }) {
            let groups = s.split(separator: grouping, omittingEmptySubsequences:false)
            guard let first = groups.first, (1...3).contains(first.count), first != "0",
                  groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
            s = groups.joined()
        }
        guard let whole = Int(s), whole < 100_000_000 else { return nil }
        return whole * 100 + cents
    }
    static func display(_ cents: Int) -> String {
        let dollars = (cents / 100).formatted(.number.locale(Locale(identifier:"en_US")))
        return "$" + dollars + String(format:".%02d", cents % 100)
    }
}

enum Domain {
    // Retain a distinguishing character when multiple labels start alike.
    static func distinct(_ name:String, among names:[String], length:Int) -> String {
        guard length >= 2, name.count > length else { return name }
        let family = names.filter { $0 != name && $0.prefix(length) == name.prefix(length) }
        guard !family.isEmpty else { return String(name.prefix(length))+"…" }
        let chars = Array(name)
        for i in length..<chars.count where family.allSatisfy({ $0.dropFirst(i).first != chars[i] }) {
            return String(name.prefix(length-1)) + "…" + String(chars[i])
        }
        return String(name.prefix(length))+"…"
    }
    static func clean(_ raw:String) -> String? {
        var s = raw.trimmed.lowercased()
        if s.hasPrefix("https://") || s.hasPrefix("http://") {
            guard let url = URLComponents(string:s), url.user == nil, url.password == nil, let host = url.host else { return nil }
            s = host
        }
        if s.hasSuffix("/") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        let labels = s.split(separator:".", omittingEmptySubsequences:false)
        guard s.count <= 253, labels.count > 1, let tld = labels.last, tld.count > 1,
              tld.contains(where: \.isLetter), labels.allSatisfy({ part in
                  (1...63).contains(part.count) && part.first != "-" && part.last != "-" &&
                  part.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") })
              }) else { return nil }
        return s
    }
    static func supported(_ name:String) -> Bool { name.hasSuffix(".net") || name.hasSuffix(".com") }
    static func address(_ name:String) -> String? {
        guard clean(name) == name, supported(name), name.split(separator:".").count == 2 else { return nil }
        return "https://rdap.verisign.com/\(name.suffix(3))/v1/domain/\(name)"
    }
}

struct Record: Codable, Equatable {
    var expires: Day
    var created: Day?
    var registrar = ""
    var status = ""
    var servers = ""
    var checked: Date?
    var valid: Bool {
        expires.valid && (created.map { $0.valid && $0 <= expires } ?? true) &&
        (checked.map { abs($0.timeIntervalSince1970) < 253402300800 } ?? true)
    }
    static func parse(_ data:Data, domain:String, now:Date) -> Record? {
        typealias Map = [String:Any]
        guard let json = try? JSONSerialization.jsonObject(with:data) as? Map,
              (json["ldhName"] as? String)?.lowercased() == domain,
              let events = json["events"] as? [Map] else { return nil }
        func event(_ action:String) -> Day? {
            guard let value = events.first(where:{ $0["eventAction"] as? String == action })?["eventDate"] as? String else { return nil }
            let format = ISO8601DateFormatter()
            if value.contains(".") { format.formatOptions.insert(.withFractionalSeconds) }
            guard let date = format.date(from:value), value.count >= 10 else { return nil }
            let parts = value.prefix(10).split(separator:"-").compactMap { Int($0) }
            guard parts.count == 3, Day(parts[0],parts[1],parts[2]).valid else { return nil }
            return Day(date,utc:true)
        }
        guard let expiry = event("expiration"), let created = event("registration"),
              expiry <= Day(now).plus(36525) else { return nil }
        let entity = (json["entities"] as? [Map])?.first { ($0["roles"] as? [String])?.contains("registrar") == true }
        let card = (entity?["vcardArray"] as? [Any])?.last as? [[Any]]
        let name = card?.first { $0.first as? String == "fn" }?.last as? String
        let status = (json["status"] as? [String] ?? []).joined(separator:", ")
        let servers = (json["nameservers"] as? [Map] ?? []).compactMap { ($0["ldhName"] as? String)?.lowercased() }
        let record = Record(expires:expiry,created:created,registrar:name ?? "",status:status,
                            servers:servers.joined(separator:", "),checked:now)
        return record.valid ? record : nil
    }
}

struct Lease: Identifiable, Codable, Equatable {
    var id = UUID()
    var name:String
    var client:String
    var cents:Int?
    var record:Record
    var issue:String?
    // Older archives have no start day. New deeds only catch up from filing onward.
    var remindersFrom:Day?
    var manual:Bool { record.checked == nil }
    var valid:Bool {
        Domain.clean(name) == name && record.valid && (remindersFrom?.valid ?? true) && (manual || Domain.address(name) != nil) &&
        (cents.map { (0...9_999_999_999).contains($0) } ?? true)
    }
}

struct Draft: Codable, Equatable {
    var editing:UUID?
    var domain = ""
    var client = ""
    var cost = ""
    var manual = false
    var expires:Day?
    var created:Day?
    var registrar = ""
    var status = ""
    var servers = ""
    init(_ lease:Lease? = nil) {
        guard let lease else { return }
        editing = lease.id
        domain = lease.name
        client = lease.client
        cost = lease.cents.map(Money.display) ?? ""
        manual = lease.manual
        expires = lease.record.expires
        created = lease.record.created
        registrar = lease.record.registrar
        status = lease.record.status
        servers = lease.record.servers
    }
    var name:String? { Domain.clean(domain) }
    var byHand:Bool { manual || name.map { !Domain.supported($0) } == true }
    func error(_ list:[Lease], today:Day) -> String? {
        guard let name else { return "Enter a full domain with its ending. Use punycode for accented names." }
        if list.contains(where: { $0.id != editing && $0.name == name }) { return "This domain is already filed. Edit its deed instead." }
        if !cost.trimmed.isEmpty && Money.parse(cost) == nil { return "Enter $0 to $99,999,999.99 with up to two decimal places." }
        if byHand {
            guard let expires else { return "Pick an expiry date." }
            if expires > today.plus(36525) || !expires.valid { return "Choose an expiry within 100 years." }
            if let created, created > expires || created > today { return "Creation must be on or before today and expiry." }
        } else if Domain.address(name) == nil { return "Enter the registered domain without a subdomain, or file by hand." }
        return nil
    }
}

struct Ledger: Codable, Equatable {
    var version:Int? = 1
    var leases:[Lease] = []
    var draft:Draft?
    var muted:Bool? = false
    var scheduled:[String:Date]? = [:]
    var sorted:[Lease] { leases.sorted {
        ($0.record.expires,$0.name) < ($1.record.expires,$1.name)
    } }
    func next(_:Day, excluding:UUID? = nil) -> Lease? {
        sorted.first { $0.id != excluding }
    }
    func total(_:Day) -> Int {
        leases.compactMap(\.cents).reduce(0,+)
    }
    var unsetCosts:Int { leases.filter { $0.cents == nil }.count }
    var valid:Bool {
        (version ?? 0) <= 1 && leases.allSatisfy(\.valid) && Set(leases.map(\.id)).count == leases.count &&
        Set(leases.map(\.name)).count == leases.count && (draft?.expires?.valid ?? true) && (draft?.created?.valid ?? true)
    }
}

enum FileIssue: Error { case unreadable, full }
struct Archive {
    private(set) var ready = false
    mutating func read(_ text:String?) throws -> Ledger {
        ready = false
        var book = Ledger()
        if let text {
            let data = Data(text.utf8)
            if let saved = try? JSONDecoder().decode(Ledger.self,from:data) { book = saved }
            else { book.leases = try JSONDecoder().decode([Lease].self,from:data) }
        }
        guard book.valid else { throw FileIssue.unreadable }
        ready = true
        return book
    }
    func write(_ book:Ledger) throws -> String {
        guard ready, book.valid else { throw FileIssue.unreadable }
        let data = try JSONEncoder().encode(book)
        guard data.count < 500_000 else { throw FileIssue.full }
        return String(decoding:data,as:UTF8.self)
    }
}

struct Reminder {
    let lease:Lease
    let days:Int
    var date:Date { lease.record.expires.plus(-days).date }
    var legacyKey:String {
        let expiry = lease.record.expires
        return "\(lease.id.uuidString)-\(days)-\(expiry.year)-\(expiry.month)-\(expiry.day)"
    }
    var key:String { "\(legacyKey)-\(lease.name)" }

    func title(on day:Day) -> String {
        let left = day.until(lease.record.expires)
        if left < 0 { return "\(lease.name) is \(Term.remaining(left))" }
        if left == 0 { return "\(lease.name) expires today" }
        return "\(lease.name) expires in \(left) \(left == 1 ? "day" : "days")"
    }

    static func window(_ leases:[Lease], now:Date) -> [Reminder] {
        var targets:[Reminder] = []
        for lease in leases {
            var latest:Reminder?
            for days in [60,14,2] {
                let mark = Reminder(lease:lease,days:days)
                if let start = lease.remindersFrom, Day(mark.date) < start { continue }
                if mark.date <= now { latest = mark }
                else if mark.date.timeIntervalSince(now) < 30*86400 { targets.append(mark) }
            }
            if let latest { targets.append(latest) }
        }
        return targets.sorted { $0.date < $1.date }
    }
}

// A queued notification is already entrusted to macOS. Keep the most recent
// elapsed mark in the archive so refreshing or relaunching cannot replay it.
struct ReminderPlan {
    var saved:[String:Date]
    var cancel:[String] = []
    var pending:[Reminder] = []

    init(_ book:Ledger, now:Date) {
        saved = book.scheduled ?? [:]
        let targets = Reminder.window(book.leases,now:now)
        var keep = Set<String>()
        for mark in targets {
            let due = mark.date <= now
            if due, let old = saved[mark.legacyKey], old <= now {
                saved[mark.key] = mark.date
            }
            if book.muted == true && !due { continue }
            if let previous = saved[mark.key], previous == mark.date || (due && previous <= now) {
                keep.insert(mark.key)
            } else if book.muted != true {
                pending.append(mark)
            }
        }
        for (id,date) in saved where !keep.contains(id) {
            if date > now { cancel.append(id) }
            else { saved[id] = nil }
        }
    }
}
