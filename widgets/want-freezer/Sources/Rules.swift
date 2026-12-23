import Foundation

struct Cube: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var price: Int64
    var due: Date
    var reason = ""
    var early: Bool?
    func left(_ now: Date, _ cal: Calendar = .current) -> Int {
        max(0, cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: due)).day ?? 0)
    }
    func status(_ now: Date) -> String {
        let n = left(now)
        return n == 0 ? "Ready" : n == 1 ? "1 day" : "\(n) days"
    }
}

struct Band: Codable, Equatable {
    var price: Int64
    var days: Int
}

struct Freezer: Codable, Equatable {
    var cubes = [Cube]()
    var saved: Int64 = 0
    var coins: Int?
    var base = 30
    var bands = [Band]()
    var alerts = true
    var currency = Locale.current.currency?.identifier ?? "USD"
    var name = "", price = "", custom = "", threshold = "", duration = ""
    static let limit: Int64 = 999_999_999_999_99
    static func amount(_ raw: String, locale: Locale = .current) -> Int64? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.utf8.count <= 32 else { return nil }
        let parts = s.components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count <= 2 else { return nil }
        let groups = parts[0].components(separatedBy: locale.groupingSeparator ?? ",")
        func digits(_ x: String) -> Bool { !x.isEmpty && x.utf8.allSatisfy { (48...57).contains($0) } }
        guard groups.allSatisfy(digits), groups.count == 1 || (groups[0].count <= 3 && groups.dropFirst().allSatisfy{$0.count == 3}),
              let whole = Int64(groups.joined()), whole <= limit/100 else { return nil }
        let fraction = parts.count == 2 ? parts[1] : "0"
        guard digits(fraction), fraction.count <= 2, let cents = Int64(fraction) else { return nil }
        let n = whole * 100 + cents * (fraction.count == 1 ? 10 : 1)
        return n > 0 ? n : nil
    }
    func money(_ n: Int64) -> String {
        let f = NumberFormatter()
        f.locale = .current
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = n % 100 == 0 ? 0 : 2
        let v = NSDecimalNumber(decimal: Decimal(n)/100)
        return (f.string(from: v) ?? v.stringValue) + " " + currency
    }
    static func days(_ s: String) -> Int? {
        guard s.utf8.count <= 3, s.utf8.allSatisfy({(48...57).contains($0)}), let d = Int(s), (1...365).contains(d) else { return nil }
        return d
    }
    func wait(_ n: Int64) -> Int? {
        let standard = bands.last(where: {$0.price <= n})?.days ?? base
        return custom.isEmpty ? standard : Self.days(custom).flatMap { $0 >= (standard == base ? 1 : standard) ? $0 : nil }
    }
    var validBands: Bool {
        var p: Int64 = 0, d = base
        for b in bands {
            guard b.price > p, b.price <= Self.limit, b.days > d, b.days <= 365 else { return false }
            p = b.price
            d = b.days
        }
        return (1...365).contains(base) && bands.count <= 12
    }
    mutating func addBand() -> Bool {
        guard let p = Self.amount(threshold), let d = Self.days(duration) else { return false }
        let old = bands
        bands.append(Band(price:p,days:d))
        bands.sort{$0.price < $1.price}
        guard validBands else { bands = old; return false }
        threshold = ""
        duration = ""
        return true
    }
    var clean: String { name.trimmingCharacters(in:.whitespacesAndNewlines) }
    var issue: String? {
        if cubes.count >= 100 { return "Freezer full · Decide on a cube first" }
        if clean.isEmpty { return "Enter an item name" }
        if clean.utf8.count > 160 { return "Shorten the item name" }
        guard let p = Self.amount(price) else { return "Use a positive price under 1 trillion · Up to 2 decimals" }
        guard wait(p) != nil else { return "Choose 1–365 days and respect the price minimum" }
        return nil
    }
    mutating func freeze(_ now: Date, _ cal: Calendar = .current) -> Bool {
        guard issue == nil, let p = Self.amount(price), let days = wait(p),
              let date = cal.date(byAdding:.day,value:days,to:cal.startOfDay(for:now)) else { return false }
        cubes.append(Cube(name:clean,price:p,due:date))
        cubes.sort{$0.due < $1.due}
        name = ""
        price = ""
        custom = ""
        return true
    }
    mutating func thaw(_ id: UUID, _ now: Date) {
        guard let i = cubes.firstIndex(where:{$0.id == id}), cubes[i].left(now)>0,
              cubes[i].reason.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) else { return }
        cubes[i].early = true
        cubes[i].due = Calendar.current.startOfDay(for:now)
        cubes.sort{$0.due < $1.due}
    }
    mutating func decide(_ id: UUID, release: Bool, now: Date) -> Bool {
        guard let i = cubes.firstIndex(where:{$0.id == id}), cubes[i].left(now)==0 else { return false }
        if release {
            guard saved <= Int64.max - cubes[i].price else { return false }
            coins = min(23,max(0,coins ?? (saved > 0 ? 1 : 0))) + 1
            saved += cubes[i].price
        }
        cubes.remove(at:i)
        return true
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s: String) throws -> Self {
        let data = Data(s.utf8)
        guard var dict = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              dict["cubes"] != nil, dict["saved"] != nil else { throw Failure.invalid }
        let defaults = try JSONSerialization.jsonObject(with:JSONEncoder().encode(Self())) as? [String:Any] ?? [:]
        dict.merge(defaults){ old,_ in old }
        if let rows = dict["cubes"] as? [[String:Any]] {
            dict["cubes"] = rows.map { $0.merging(["reason":""]){old,_ in old} }
        }
        var f = try JSONDecoder().decode(Self.self,from:JSONSerialization.data(withJSONObject:dict))
        guard f.validBands, f.saved >= 0, Set(f.cubes.map(\.id)).count == f.cubes.count,
              f.cubes.allSatisfy({ $0.price > 0 && $0.price <= limit && abs($0.due.timeIntervalSince1970)<1e11 }) else { throw Failure.invalid }
        f.cubes.sort{$0.due < $1.due}
        return f
    }
    enum Failure: Error { case invalid }
}
