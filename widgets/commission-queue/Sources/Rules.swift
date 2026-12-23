import Foundation

enum Stage: String, Codable, CaseIterable, Identifiable {
    case enquiry, sketch, approval, painting, delivery, done
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    var next: Stage? { Self.allCases.dropFirst(index+1).first }
    var fill: Double { [0.09,0.24,0.44,0.69,0.84,1][index] }
    var update: String {
        switch self {
        case .enquiry: return "I’ve received your enquiry and am reviewing the details."
        case .sketch: return "I’m working on the sketch."
        case .approval: return "The sketch is ready for your approval."
        case .painting: return "I’m painting your portrait."
        case .delivery: return "Your portrait is ready for delivery."
        case .done: return "Your commission is complete."
        }
    }
}

struct Day: Codable, Equatable, Comparable, Hashable {
    var year: Int
    var month: Int
    var day: Int
    static var cal: Calendar { Calendar(identifier: .gregorian) }
    static var today: Day { Day(Date()) }
    init(_ date: Date) {
        let parts = Self.cal.dateComponents([.year,.month,.day], from: date)
        year = parts.year ?? 2000
        month = parts.month ?? 1
        day = parts.day ?? 1
    }
    init(_ y: Int, _ m: Int, _ d: Int) { year=y; month=m; day=d }
    var date: Date {
        Self.cal.date(from: DateComponents(year: year, month: month, day: day, hour: 9)) ?? Date(timeIntervalSince1970: 0)
    }
    var valid: Bool { (1900...2200).contains(year) && (1...12).contains(month) && (1...31).contains(day) && Day(date) == self }
    static func < (l: Day, r: Day) -> Bool { (l.year,l.month,l.day) < (r.year,r.month,r.day) }
    func adding(_ count: Int) -> Day { Day(Self.cal.date(byAdding: .day, value: count, to: date) ?? date) }
    var first: Day { Day(year,month,1) }
    func shifting(_ months: Int) -> Day {
        let target = Day(Self.cal.date(byAdding: .month, value: months, to: first.date) ?? first.date)
        return target.valid ? target : first
    }
    var offset: Int { Self.cal.component(.weekday, from: first.date)-1 }
    var length: Int { Self.cal.range(of: .day, in: .month, for: first.date)?.count ?? 30 }
    func distance(from now: Day) -> Int {
        Self.cal.dateComponents([.day], from: now.date, to: date).day ?? 0
    }
    var title: String { "\(Self.months[month-1]) \(year)" }
    static let months = "January February March April May June July August September October November December".components(separatedBy:" ")
    var short: String { "\(Self.months[month-1].prefix(3)) \(day)" }
    var label: String { "\(short), \(year)" }
    func countdown(_ today: Day) -> String {
        let n = distance(from:today)
        if n == 0 { return "Due today" }
        return "\(abs(n)) day\(abs(n) == 1 ? "" : "s") \(n < 0 ? "late" : "left")"
    }
}

extension String {
    var clean: String { trimmingCharacters(in:.whitespacesAndNewlines) }
}

enum Amount {
    static let limit = 99_999_999_999 // cents
    static func digits(_ s: String) -> Bool {
        !s.isEmpty && s.allSatisfy { $0.isASCII && $0.isNumber }
    }
    static func parse(_ input: String, locale: Locale = .current) -> Int? {
        var s = input.clean
        if s.first == "$" { s = String(s.dropFirst()).clean }
        guard s.count <= 48 else { return nil }
        for spacer in ["\u{00a0}", "\u{202f}"] { s = s.replacingOccurrences(of:spacer, with:" ") }
        let separators = s.filter { "., ".contains($0) }
        var fraction = ""
        if let last = separators.last, last != " ", let i = s.lastIndex(of:last) {
            let tail = String(s[s.index(after:i)...])
            if tail.count <= 2 {
                guard digits(tail) else { return nil }
                fraction = tail
                s = String(s[..<i])
                guard !s.contains(last) else { return nil }
                if s.isEmpty { s = "0" }
            } else if String(last) == locale.decimalSeparator { return nil }
        }
        if let group = s.first(where: { "., ".contains($0) }) {
            let parts = s.components(separatedBy:String(group))
            guard (1...3).contains(parts.first?.count ?? 0), parts.dropFirst().allSatisfy({$0.count == 3}) else { return nil }
            s = parts.joined()
        }
        guard digits(s), let whole = Int(s), whole <= limit/100 else { return nil }
        return whole*100 + (Int((fraction+"00").prefix(2)) ?? 0)
    }
    static func text(_ n: Int) -> String {
        let dollars = (n/100).formatted(.number.locale(Locale(identifier:"en_US")))
        return "$" + dollars + (n%100 == 0 ? "" : String(format:".%02d",n%100))
    }
    // Only used where even the exact amount on its own would be clipped.
    static func shortTotal(_ cents: Int) -> String {
        let dollars = Double(cents)/100
        if dollars < 1 { return text(cents) }
        let scales = [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"K"),(1.0,"")]
        let (unit,suffix) = scales.first { dollars.rounded() >= $0.0 } ?? (1.0,"")
        let value = (dollars/unit).rounded()
        return (value*unit == dollars ? "$" : "≈$") + String(Int(value)) + suffix
    }
    static func field(_ n: Int) -> String { "\(n/100)" + String(format:".%02d",n%100) }
}

struct Job: Codable, Identifiable, Equatable {
    var id = UUID()
    var client: String
    var details: String
    var size: String
    var price: Int
    var deposit: Int
    var further: Int? = nil
    var due: Day
    var stage: Stage
    var used: Int
    var agreed: Int
    var remind: Bool? = nil
    var balance: Int { price - deposit - (further ?? 0) }
    var valid: Bool {
        !client.clean.isEmpty && due.valid && (0...Amount.limit).contains(price) &&
        (0...price).contains(deposit) && (0...(price-deposit)).contains(further ?? 0) &&
        (0...999).contains(agreed) && (0...agreed).contains(used)
    }
    var alert: Date? { remind == true && stage != .done ? due.adding(-3).date : nil }
    var update: String {
        let subject = details.isEmpty ? "your portrait" : details
        let target = stage == .done ? "" : " The agreed deadline is \(due.label)."
        let rounds = agreed == 0 ? "" : " We’ve used \(used) of \(agreed) agreed revision \(agreed == 1 ? "round" : "rounds")."
        let payment = balance > 0 ? " The remaining balance is \(Amount.text(balance))." : ""
        return "Hi \(client),\n\nHere’s a quick update on \(subject). \(stage.update)\(target)\(rounds)\(payment)\n\nThank you for commissioning me!"
    }
    mutating func tick(_ delta: Int) {
        used = max(0,min(agreed,used + max(-1,min(1,delta))))
    }
    var format: (Double,Double) {
        let parts = size.lowercased().replacingOccurrences(of:"×",with:"x").components(separatedBy:"x")
        func dimension(_ s:String) -> Double? {
            Double(s.clean.replacingOccurrences(of:",",with:".").prefix { $0.isNumber || $0 == "." })
        }
        if parts.count == 2, let w = dimension(parts[0]), let h = dimension(parts[1]),
           w.isFinite, h.isFinite, w > 0, h > 0 {
            return (min(1.45,max(0.56,w/h)),min(1,0.65 + max(w,h)/100))
        }
        switch size.lowercased() {
        case "small","mini","a5": return (0.72,0.68)
        case "large","a2": return (0.8,1)
        default: return (0.8,0.88)
        }
    }
}

struct Draft: Codable, Equatable {
    var id = UUID()
    var client = "", details = "", size = "", price = "", deposit = "0", further = "0"
    var due = Day.today.adding(14)
    var stage: Stage = .enquiry
    var used = "0", agreed = "2"
    var remind = false
    init() {}
    init(_ job:Job) {
        id=job.id; client=job.client; details=job.details; size=job.size
        price=Amount.field(job.price); deposit=Amount.field(job.deposit); further=Amount.field(job.further ?? 0)
        due=job.due; stage=job.stage; used=String(job.used); agreed=String(job.agreed); remind=job.remind == true
    }
    func make() throws -> Job {
        guard !client.clean.isEmpty else { throw Problem("Enter the client’s name.") }
        guard client.count <= 240, details.count <= 4000, size.count <= 120 else {
            throw Problem("Use up to 240 characters for the name, 4,000 for the description and 120 for size.")
        }
        guard let p = stage == .enquiry && price.clean.isEmpty ? 0 : Amount.parse(price) else { throw Problem("Enter a price from $0 to $999,999,999.99 with up to two decimals.") }
        guard let d = stage == .enquiry && deposit.clean.isEmpty ? 0 : Amount.parse(deposit), d <= p else { throw Problem("Enter a deposit from $0 to \(Amount.text(p)).") }
        guard let f = Amount.parse(further), f <= p-d else { throw Problem("Enter later payments from $0 to \(Amount.text(p-d)).") }
        guard Amount.digits(agreed.clean), let a=Int(agreed.clean), (0...999).contains(a) else { throw Problem("Use 0 to 999 whole rounds for the agreement.") }
        guard Amount.digits(used.clean), let u=Int(used.clean), u <= a else { throw Problem("Enter 0 to \(a) rounds used.") }
        guard due.valid else { throw Problem("Pick a valid deadline.") }
        return Job(id:id,client:client.clean,details:details.clean,size:size.clean,price:p,deposit:d,further:f,due:due,stage:stage,used:u,agreed:a,remind:remind)
    }
}

struct Problem: LocalizedError {
    var errorDescription:String?
    init(_ message:String) { errorDescription=message }
}

struct Book: Codable, Equatable {
    var version = 1
    var jobs: [Job] = []
    var draft: Draft?
    var scheduled: [String:Date] = [:]
    var next: Job? { jobs.filter{$0.stage != .done}.min{$0.due < $1.due} }
    var unpaid: Int { jobs.reduce(0){$0 + $1.balance} }
    var owedLabel: String? {
        let total = unpaid
        return total > 0 ? Amount.text(total) + " owed" : nil
    }
    var idleLabel: String {
        owedLabel ?? (jobs.isEmpty ? "Add a job" : "All done")
    }
    mutating func put(_ job: Job) {
        if let i = jobs.firstIndex(where:{$0.id == job.id}) { jobs[i]=job } else { jobs.append(job) }
    }
    static func read(_ text:String?) throws -> Book {
        guard let text else { return Book() }
        let data = Data(text.utf8)
        let decoder = JSONDecoder()
        let book: Book
        if text.clean.first == "[" {
            book = Book(jobs:try decoder.decode([Job].self,from:data))
        } else { book = try decoder.decode(Book.self,from:data) }
        guard book.version == 1, book.draft?.due.valid != false,
              book.jobs.allSatisfy(\.valid), Set(book.jobs.map(\.id)).count == book.jobs.count else {
            throw Problem("Cannot read this version of the rack.")
        }
        return book
    }
    func encode() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 510_000 else { throw Problem("Storage full. Shorten the draft or remove a finished job.") }
        return String(decoding:data,as:UTF8.self)
    }
}

// The only way to obtain a write payload is through a successful read.
struct LedgerStorage {
    private(set) var ready = false
    mutating func read(_ value:String?) throws -> Book {
        ready = false
        let book = try Book.read(value)
        ready = true
        return book
    }
    func save(_ book:Book) throws -> String {
        guard ready else { throw Problem("Read the saved rack before changing it.") }
        return try book.encode()
    }
}
