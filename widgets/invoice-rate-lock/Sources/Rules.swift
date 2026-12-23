import Foundation

enum Day {
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return c
    }
    static let first = "1999-01-04"
    static var today: String {
        let c = Calendar(identifier: .gregorian)
        return key(Date(), using: c)
    }
    static func key(_ date: Date, using c: Calendar = cal) -> String {
        let d = c.dateComponents([.year,.month,.day], from: date)
        return String(format:"%04d-%02d-%02d",d.year ?? 0,d.month ?? 0,d.day ?? 0)
    }
    static func date(_ s: String) -> Date? {
        guard s.utf8.count == 10 else { return nil }
        let p = s.split(separator:"-").compactMap{Int($0)}
        guard p.count == 3, let d = cal.date(from:DateComponents(year:p[0],month:p[1],day:p[2])), key(d) == s else { return nil }
        return d
    }
    static func add(_ s: String, _ n: Int, _ unit: Calendar.Component = .day) -> String {
        guard let d = date(s), let next = cal.date(byAdding:unit,value:n,to:d) else { return s }
        return key(next)
    }
    static func days(_ start:String, _ end:String) -> Int {
        guard let a = date(start), let b = date(end) else { return 0 }
        return cal.dateComponents([.day],from:a,to:b).day ?? 0
    }
    static func age(_ s:String, _ now:String = today) -> String {
        let n = days(s,now)
        switch n {
        case 0: return "Today"
        case 1: return "1 day ago"
        case -1: return "Tomorrow"
        case 2...: return "\(n) days ago"
        default: return label(s)
        }
    }
    static func label(_ s:String, _ pattern:String = "d MMM yyyy") -> String {
        guard let d = date(s) else { return "Unknown date" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = pattern
        return f.string(from:d)
    }
    static func note(_ requested:String, _ published:String) -> String {
        guard requested != published else { return label(requested) }
        let reason = date(requested).map{cal.isDateInWeekend($0)} == true ? "Weekend" : label(requested,"d MMM")
        return "\(reason) · last published \(label(published))"
    }
}

enum Money {
    static let codes = "AUD BRL CAD CHF CNY CZK DKK EUR GBP HKD HUF IDR ILS INR ISK JPY KRW MXN MYR NOK NZD PHP PLN RON SEK SGD THB TRY USD ZAR".components(separatedBy:" ")
    static let limit = Decimal(99_999_999_999_999) / 100
    static func parse(_ raw:String) -> Decimal? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard (1...40).contains(s.count) else { return nil }
        let pattern = #"^(?:[0-9]+|[0-9]{1,3}(?:([., \u00a0\u202f])[0-9]{3})(?:\1[0-9]{3})*)(?:[.,][0-9]{1,2})?$"#
        guard s.range(of:pattern,options:.regularExpression) != nil else { return nil }
        let separators = s.filter{ $0 == "," || $0 == "." }
        if s.hasPrefix("0,") || s.hasPrefix("0.") {
            guard s.count <= 4 else { return nil }
        }
        var value = s.filter{$0.isNumber}
        if let i = s.lastIndex(where:{$0 == "." || $0 == ","}) {
            let n = s.distance(from:i,to:s.endIndex)-1
            if n <= 2 {
                guard let decimal = separators.last, !separators.dropLast().contains(decimal) else { return nil }
                value.insert(".",at:value.index(value.endIndex,offsetBy:-n))
            }
        }
        guard let d = Decimal(string:value,locale:Locale(identifier:"en_US_POSIX")), valid(d) else { return nil }
        return d
    }
    static func round(_ x:Decimal, _ places:Int = 2) -> Decimal {
        var v = x, result = Decimal()
        NSDecimalRound(&result,&v,places,.plain)
        return result
    }
    static func valid(_ x:Decimal) -> Bool { !x.isNaN && x > 0 && x <= limit && round(x) == x }
    static func digits(_ n:Decimal, places:Int = 2, grouped:Bool = true) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = grouped
        f.groupingSize = 3
        f.maximumFractionDigits = places
        f.minimumFractionDigits = places
        return f.string(from:NSDecimalNumber(decimal:round(n,places))) ?? "\(n)"
    }
    static func sign(_ n:Decimal) -> String { n > 0 ? "+" : n < 0 ? "−" : "" }
    static func show(_ n:Decimal, _ code:String, signed:Bool = false) -> String {
        (signed ? sign(n) : "") + digits(abs(n)) + " " + code
    }
    static func symbol(_ code:String) -> String {
        ["USD":"$","EUR":"€","GBP":"£","JPY":"¥","INR":"₹","KRW":"₩","THB":"฿","TRY":"₺","ILS":"₪","PHP":"₱","AUD":"A$","CAD":"C$","NZD":"NZ$","SGD":"S$","HKD":"HK$","BRL":"R$","CNY":"CN¥","IDR":"Rp","MXN":"MX$"][code] ?? code
    }
    static func short(_ n:Decimal, _ code:String, tiny:Bool = false) -> String {
        let v = abs(n), prefix = sign(n) + symbol(code)
        let units = ["","k","M","B","T","Q","Qi"]
        var scaled = v, i = 0
        while scaled >= 999.5 && i < units.count-1 { scaled /= 1000; i += 1 }
        if i == 0 {
            let places = round(v,0) == v || (tiny && v >= 10) ? 0 : 2
            return prefix + digits(v,places:places,grouped:false)
        }
        // Round once, directly from the scaled Decimal. A third whole digit
        // costs the same width whether it is rounded to zero or kept.
        let places = scaled < 10 ? 2 : scaled < 100 ? 1 : 0
        var amount = round(scaled,places)
        if tiny && places > 0 {
            let shorter = round(scaled,places-1)
            let singleDigit = shorter < 10 && shorter == round(shorter,0)
            if !singleDigit || abs(shorter-scaled)*100 <= scaled*3 {
                amount = shorter
            }
        }
        return prefix + NSDecimalNumber(decimal:amount).stringValue + units[i]
    }
}

struct Rate: Codable, Equatable {
    let day:String
    let value:Decimal
    var number:Double { NSDecimalNumber(decimal:value).doubleValue }
    static func format(_ value:Decimal) -> String {
        Money.digits(value,places:value < 0.01 ? 8 : 5)
    }
    var display:String { Self.format(value) }
    var caption:String { "ECB " + display }
}
enum BookError: Error { case invalid, unavailable, full }

struct FXSeries: Decodable {
    let amount:Decimal
    let base:String
    let rates:[String:[String:Decimal]]
    static func read(_ data:Data, from:String, to:String, start:String, end:String) throws -> [Rate] {
        let series = try JSONDecoder().decode(Self.self,from:data)
        guard series.amount == 1, series.base == from, from != to, start <= end else { throw BookError.invalid }
        let points = try series.rates.keys.sorted().map { day -> Rate in
            guard Day.date(day) != nil, day <= end, let n = series.rates[day]?[to], n > 0, n <= 1_000_000 else { throw BookError.invalid }
            return Rate(day:day,value:n)
        }
        guard !points.isEmpty else { throw BookError.unavailable }
        return points
    }
    static func url(_ from:String, _ to:String,_ start:String,_ end:String) -> String {
        "https://api.frankfurter.dev/v1/\(start)..\(end)?from=\(from)&to=\(to)"
    }
}

struct Invoice: Codable, Equatable, Identifiable {
    var id = UUID()
    var amount: Decimal
    var foreign:String
    var home:String
    var issued:String
    var paid:String?
    var received:Decimal?
    var rates:[Rate] = []
    var checked:String?
    var reference:String { String(id.uuidString.prefix(6)) }
    var open:Bool { paid == nil }
    var end:String { paid ?? Day.today }
    var first:Rate? { rates.first }
    var last:Rate? { rates.last }
    var original:Decimal? { first.map{Money.round($0.value * amount)} }
    var bankRate:Decimal? {
        guard let received, received > 0, amount > 0 else { return nil }
        return received / amount
    }
    var valueRateCaption:String {
        if let bankRate { return "Bank rate " + Rate.format(bankRate) }
        return checked == nil ? "No rate yet" : last?.caption ?? "No rate yet"
    }
    var value:Decimal? { received ?? (checked == nil && paid != nil ? nil : last.map{ Money.round($0.value * amount) }) }
    var difference:Decimal? {
        guard let value, let original else { return nil }
        return value - original
    }
    var valid:Bool {
        Money.valid(amount) && Money.codes.contains(foreign) && Money.codes.contains(home) && foreign != home
        && Day.date(issued) != nil && issued >= Day.first
        && (paid.map { Day.date($0) != nil && $0 >= issued } ?? true)
        && (checked.map { Day.date($0) != nil } ?? true)
        && (received.map { Money.valid($0) && !open } ?? true)
        && rates.allSatisfy { $0.value > 0 && $0.value <= 1_000_000 && Day.date($0.day) != nil }
        && (first.map{$0.day <= issued} ?? true)
        && zip(rates,rates.dropFirst()).allSatisfy{ $0.day < $1.day }
    }
    var needsRates:Bool {
        if open || first == nil { return true }
        guard let paid, let checked else { return true }
        return checked <= paid && last?.day != paid
    }
    mutating func apply(_ points:[Rate], today:String) throws {
        let through = paid ?? today
        guard let from = points.lastIndex(where:{$0.day <= issued}),
              let to = points.lastIndex(where:{$0.day <= through}), from <= to,
              Day.days(points[from].day,issued) <= 7, Day.days(points[to].day,through) <= 7,
              points[to].day >= (last?.day ?? "") else { throw BookError.unavailable }
        let count = min(90,to-from+1)
        rates = (0..<count).map { points[from + $0 * (to-from) / max(count-1,1)] }
        checked = today
    }
}

struct Entry: Codable, Equatable {
    var id:UUID?
    var amount = ""
    var foreign = "USD"
    var home = "EUR"
    var issued = Day.today
    var paid:String?
    var bank = ""
    init(_ old:Invoice? = nil) {
        if let old {
            id = old.id
            amount = Money.digits(old.amount,grouped:false)
            foreign = old.foreign
            home = old.home
            issued = old.issued
            paid = old.paid
            bank = old.received.map{Money.digits($0,grouped:false)} ?? ""
        }
    }
    var issue:String? {
        if Money.parse(amount) == nil { return "Enter a positive invoice amount below one trillion, with up to two decimals." }
        if foreign == home { return "Choose two different currencies." }
        if issued < Day.first || issued > Day.today || Day.date(issued) == nil { return "Choose an issue date from 4 Jan 1999 through today." }
        if let paid {
            if paid < issued || paid > Day.today || Day.date(paid) == nil { return "Choose a payment date between issue and today." }
            if !bank.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && Money.parse(bank) == nil { return "Enter a positive bank amount below one trillion or leave it blank." }
        }
        return nil
    }
    func invoice(previous:Invoice?) -> Invoice? {
        guard issue == nil, let n = Money.parse(amount) else { return nil }
        var row = Invoice(id:id ?? previous?.id ?? UUID(),amount:n,foreign:foreign,home:home,issued:issued,paid:paid,received:paid == nil ? nil : Money.parse(bank))
        if let old = previous, old.foreign == foreign, old.home == home, old.issued == issued {
            if old.paid == paid || (paid != nil && paid == old.checked && old.open) {
                row.rates = old.rates
                row.checked = old.checked
            } else if let first = old.first {
                row.rates = paid == nil ? old.rates : [first]
                row.checked = nil
            }
        }
        return row.valid ? row : nil
    }
}

struct Book: Codable, Equatable {
    var version:Int? = 1
    var rows:[Invoice] = []
    var draft:Entry?
    var selected:UUID?
    var focus:String?
    var active:[Invoice] { rows.filter(\.open) }
    var homes:[String] { Array(Set(active.map(\.home))).sorted() }
    var home:String { homes.first(where:{$0 == focus}) ?? active.first?.home ?? "EUR" }
    var group:[Invoice] { active.filter{$0.home == home} }
    var net:Decimal? {
        let g = group
        guard !g.isEmpty, g.allSatisfy({$0.difference != nil}) else { return nil }
        return g.reduce(Decimal.zero){$0 + ($1.difference ?? 0)}
    }
    var oldest:String? { group.compactMap{$0.last?.day}.min() }
    func isStale(today:String, failed:Bool) -> Bool {
        let invoices = group
        return !invoices.isEmpty && (failed || invoices.contains { $0.checked != today })
    }
    // Only a matched response may trigger the shackle. Restoring or selecting a
    // cached invoice, or refreshing its existing quote, never counts as arrival.
    mutating func mergeRates(requested:[Invoice], results:[Invoice]) -> Set<UUID> {
        let original = Dictionary(uniqueKeysWithValues:requested.map{($0.id,$0)})
        let updates = Dictionary(uniqueKeysWithValues:results.map{($0.id,$0)})
        var arrivals = Set<UUID>()
        for i in rows.indices {
            let row = rows[i]
            guard row == original[row.id], let result = updates[row.id] else { continue }
            if row.first == nil && result.first != nil { arrivals.insert(row.id) }
            rows[i] = result
        }
        return arrivals
    }
    var current:Invoice? { rows.first{$0.id == selected} ?? active.first ?? rows.first }
    var pending:Bool { rows.contains { $0.first == nil || $0.checked == nil } }
    mutating func put(_ invoice:Invoice) {
        rows.removeAll{$0.id == invoice.id}
        rows.insert(invoice,at:0)
        selected = invoice.id
        if invoice.open { focus = invoice.home }
        draft = nil
    }
    mutating func delete(_ id:UUID) {
        rows.removeAll{$0.id == id}
        if selected == id { selected = nil }
    }
    static func count(_ n:Int) -> String { "\(n) open invoice" + (n == 1 ? "" : "s") }
}

// A failed or unfinished read always leaves the write gate closed.
struct Archive {
    private(set) var ready = false
    mutating func open(_ text:String?) throws -> Book {
        ready = false
        var b = Book()
        if let text {
            let data = Data(text.utf8)
            if let legacy = try? JSONDecoder().decode([Invoice].self,from:data) { b.rows = legacy }
            else { b = try JSONDecoder().decode(Book.self,from:data) }
            guard (b.version ?? 0) <= 1, b.rows.allSatisfy(\.valid),
                  Set(b.rows.map(\.id)).count == b.rows.count else { throw BookError.invalid }
            b.version = 1
        }
        ready = true
        return b
    }
    func save(_ book:Book) throws -> String {
        guard ready else { throw BookError.invalid }
        var compact = book
        var data = try JSONEncoder().encode(compact)
        // Keep the exact endpoints and all entries. Reduce only cached plot samples.
        for step in [45,22,10,5,2] where data.count >= 505_000 {
            for i in compact.rows.indices {
                let series = book.rows[i].rates
                if series.count > step {
                    compact.rows[i].rates = (0..<step).map { series[$0*(series.count-1)/(step-1)] }
                }
            }
            data = try JSONEncoder().encode(compact)
        }
        guard data.count < 505_000 else { throw BookError.full }
        return String(decoding:data,as:UTF8.self)
    }
}
