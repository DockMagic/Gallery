import Foundation

enum Cycle: String, Codable, CaseIterable {
    case weekly = "Weekly", monthly = "Monthly", quarterly = "Quarterly", yearly = "Yearly"
    var payments: Int {
        switch self {
        case .weekly: 52
        case .monthly: 12
        case .quarterly: 4
        case .yearly: 1
        }
    }
}

enum Group: String, Codable, CaseIterable {
    case media = "Entertainment", tools = "Tools", health = "Health", learning = "Learning"
    case home = "Home", storage = "Storage", other = "Other"
}

enum Currency: String, Codable, CaseIterable {
    case USD, EUR, GBP, CAD, AUD, INR, JPY, VND
    var sign: String {
        switch self {
        case .EUR: "€"
        case .GBP: "£"
        case .JPY: "¥"
        case .INR: "₹"
        case .VND: "₫"
        default: "$"
        }
    }
    var unit: Int { self == .VND || self == .JPY ? 1 : 100 }

    func parse(_ text: String, locale: Locale = .current) -> Int? {
        var input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if input.hasPrefix(sign) { input.removeFirst() }
        if input.hasSuffix(sign) { input.removeLast() }
        input = input.trimmingCharacters(in: .whitespaces)
        let sep = locale.decimalSeparator ?? "."
        let grouping = locale.groupingSeparator ?? ","
        if grouping.trimmingCharacters(in: .whitespaces).isEmpty {
            input = input.map { $0.isWhitespace ? grouping : String($0) }.joined()
        }
        // A standalone dot followed by cents is also valid on a decimal-comma keyboard.
        if sep != ".", !input.contains(sep), input.filter({ $0 == "." }).count == 1,
           let tail = input.split(separator: ".", omittingEmptySubsequences: false).last, tail.count <= 2 {
            input = input.replacingOccurrences(of: ".", with: sep)
        }
        let parts = input.components(separatedBy: sep)
        guard parts.count <= 2 else { return nil }
        let fraction = parts.count == 2 ? parts[1] : ""
        let groups = parts[0].components(separatedBy: grouping)
        if groups.count > 1 {
            guard (1...3).contains(groups[0].count), groups.last?.count == 3,
                  groups.dropFirst().dropLast().allSatisfy({ $0.count == 3 || (locale.region?.identifier == "IN" && $0.count == 2) }) else { return nil }
        }
        let digits = groups.joined()
        guard !digits.isEmpty || !fraction.isEmpty,
              digits.count <= 10, fraction.count <= (unit == 1 ? 0 : 2),
              (digits + fraction).allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let minor = (Int(digits) ?? 0) * unit + (Int(fraction) ?? 0) * (fraction.count == 1 ? 10 : 1)
        return minor > 0 ? minor : nil
    }

    func input(_ minor: Int) -> String {
        if minor % unit == 0 { return String(minor / unit) }
        return String(minor / unit) + (Locale.current.decimalSeparator ?? ".") + String(format: "%02d", minor % unit)
    }
    func money(_ minor: Int) -> String {
        let f = NumberFormatter()
        f.locale = .current
        f.numberStyle = .decimal
        f.minimumFractionDigits = minor % unit == 0 ? 0 : 2
        f.maximumFractionDigits = f.minimumFractionDigits
        return sign + (f.string(from: NSNumber(value: Double(minor)/Double(unit))) ?? input(minor))
    }
    func short(_ minor: Int, digits: Int = 4) -> String {
        let amount = Double(minor) / Double(unit)
        if amount < 1 && minor > 0 { return digits == 3 ? sign + String(money(minor).dropFirst(2)) : money(minor) }
        if amount < pow(10,Double(digits)) - 0.5 { return sign + String(Int(amount.rounded())) }
        for (scale,suffix) in [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"K")] where amount >= scale * 0.9995 {
            let n = amount / scale
            return sign + (n < 10 && digits >= 4 ? String(format:"%.1f",locale:.current,n) : String(Int(n.rounded()))) + suffix
        }
        return money(minor)
    }
}

// Store civil dates so travelling doesn't move a renewal across midnight.
struct Day: Codable, Hashable, Comparable {
    let y, m, d: Int
    static var cal: Calendar { Calendar(identifier: .gregorian) }
    init(_ date: Date = Date()) {
        let c = Self.cal.dateComponents([.year,.month,.day], from: date)
        y = c.year!
        m = c.month!
        d = c.day!
    }
    var date: Date { Self.cal.date(from: DateComponents(year:y,month:m,day:d,hour:12))! }
    static func < (a: Day,b: Day) -> Bool { (a.y,a.m,a.d) < (b.y,b.m,b.d) }
    func plus(_ days: Int) -> Day { Day(Self.cal.date(byAdding:.day,value:days,to:date)!) }
    func until(_ other: Day) -> Int { Self.cal.dateComponents([.day], from:date,to:other.date).day! }
    var label: String { ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][m-1] + " \(d)" }
    func when(_ today: Day) -> String {
        if self == today { return "Today" }
        if self == today.plus(1) { return "Tomorrow" }
        return y == today.y ? label : "\(label), \(y)"
    }
}

struct Plan: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var price: Int
    var cycle: Cycle
    var start: Day
    var group: Group
    var annual: Int { price * cycle.payments }

    func next(_ today: Day) -> Day {
        guard today > start else { return start }
        if cycle == .weekly { return start.plus((start.until(today) + 6) / 7 * 7) }
        let step = 12 / cycle.payments
        let months = (today.y - start.y) * 12 + today.m - start.m
        func due(_ offset: Int) -> Day {
            Day(Day.cal.date(byAdding:.month,value:offset,to:start.date)!)
        }
        let offset = months / step * step
        let candidate = due(offset)
        return candidate < today ? due(offset + step) : candidate
    }
}

struct Draft: Codable, Equatable {
    var editing: UUID?
    var name = ""
    var price = ""
    var cycle = Cycle.monthly
    var start = Day()
    var group = Group.media
    var currency = Currency.USD
    func plan(today: Day, original: Plan?) -> Plan? {
        let clean = name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !clean.isEmpty, let value = currency.parse(price), start >= today else { return nil }
        // A February adjustment must not permanently move a 31st renewal.
        let anchor = original.flatMap { $0.cycle == cycle && $0.next(today) == start ? $0.start : nil }
        return Plan(id: editing ?? UUID(),name: clean,price:value,cycle:cycle,start:anchor ?? start,group:group)
    }
}

enum Order: String, Codable, CaseIterable {
    case date = "Next charge", price = "Price", monthly = "Monthly cost", category = "Category", name = "Name"
}
struct Alert: Codable, Equatable {
    var at: Date
    var body: String
}
struct Ledger: Codable, Equatable {
    var plans: [Plan] = []
    var currency = Currency.USD
    var draft: Draft?
    var order = Order.date
    var reverse = false
    var reminders = true
    var scheduled: [String:Alert] = [:]
    var annual: Int { plans.reduce(0) { $0 + $1.annual } }
    var monthly: Int { (annual + 6) / 12 }
    var categories: [(Group,Int)] {
        Group.allCases.map { g in (g,plans.filter { $0.group == g }.reduce(0) { $0 + $1.annual }) }
            .filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
    }
    func sorted(_ today: Day, by sort: Order, descending: Bool = false) -> [Plan] {
        plans.sorted { a,b in
            let (a,b) = descending ? (b,a) : (a,b)
            switch sort {
            case .date where a.next(today) != b.next(today): return a.next(today) < b.next(today)
            case .category where a.group != b.group: return a.group.rawValue < b.group.rawValue
            case .monthly where a.annual != b.annual: return a.annual < b.annual
            case .price where a.price != b.price: return a.price < b.price
            default: return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        }
    }
    func savings(_ off: Set<UUID>) -> Int {
        plans.reduce(0) { $0 + (off.contains($1.id) ? $1.annual : 0) }
    }

    func alerts(now: Date) -> [String:Alert] {
        guard reminders else { return [:] }
        let today = Day(now)
        var batches: [Day:[Plan]] = [:]
        for plan in plans {
            var due = plan.next(today.plus(2))
            while due <= today.plus(31) {
                batches[due,default:[]].append(plan)
                due = plan.next(due.plus(1))
            }
        }
        var result: [String:Alert] = [:]
        for (day,items) in batches {
            let morning = Day.cal.date(bySettingHour:9,minute:0,second:0,of:day.plus(-2).date)!
            let id = "orbit-\(day.y)-\(day.m)-\(day.d)"
            let names = items.prefix(2).map(\.name).joined(separator:", ") + (items.count > 2 ? " and \(items.count - 2) more" : "")
            let amount = currency.money(items.reduce(0) { $0 + $1.price })
            let body = "\(names) · \(amount) due \(day.label)"
            if morning <= now, let prior = scheduled[id], prior.body == body, Day(prior.at) == day.plus(-2) { result[id] = prior; continue }
            let at = max(morning,now.addingTimeInterval(30))
            if Day(at) == day.plus(-2) { result[id] = Alert(at:at,body:body) }
        }
        return result
    }
}
