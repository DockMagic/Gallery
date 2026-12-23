import Foundation

struct Pair: Codable, Equatable, Hashable {
    var from = ""
    var to = ""
    // ECB euro reference currencies, including the base.
    static let codes = "AUD BRL CAD CHF CNY CZK DKK EUR GBP HKD HUF IDR ILS INR ISK JPY KRW MXN MYR NOK NZD PHP PLN RON SEK SGD THB TRY USD ZAR".components(separatedBy: " ")
    static func name(_ code: String) -> String {
        Locale(identifier: "en_US").localizedString(forCurrencyCode: code) ?? code
    }
    var valid: Bool { from != to && Self.codes.contains(from) && Self.codes.contains(to) }
    var title: String { "\(from) → \(to)" }
}

enum Days {
    static var calendar: Calendar { Calendar(identifier: .gregorian) }
    static func key(_ day: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    static func date(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard key.count == 10, parts.count == 3, (1999...9999).contains(parts[0]),
              (1...12).contains(parts[1]), (1...31).contains(parts[2]),
              let d = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)),
              Self.key(d) == key else { return nil }
        return d
    }
    static func display(_ key: String, monthOnly: Bool = false, short: Bool = false) -> String {
        guard let date = date(key) else { return "Unknown date" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = monthOnly ? "MMMM yyyy" : short ? "d MMM" : "d MMM yyyy"
        return f.string(from: date)
    }
    static func first(_ date: Date, offset: Int = 0) -> Date {
        let start = calendar.dateInterval(of: .month, for: date)?.start ?? date
        return calendar.date(byAdding: .month, value: offset, to: start) ?? start
    }
}

enum Figures {
    // A leading zero always indicates a decimal rate. Recognize whole thousands
    // pasted from English bank quotes as well as locally grouped amounts.
    static func parse(_ text: String, rate: Bool = false, locale: Locale = .current) -> Decimal? {
        guard text.utf8.count <= 80 else { return nil }
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{a0}", with: " ").replacingOccurrences(of: "\u{202f}", with: " ")
        guard !s.isEmpty, s.allSatisfy({ "0123456789., ".contains($0) }) else { return nil }
        let marks = s.filter { $0 == "," || $0 == "." }
        var decimal: Character?
        if let last = marks.last {
            let groups = s.components(separatedBy: String(last))
            let rateGrouping = rate && last == "," && groups.first != "0" &&
                (1...3).contains(groups.first?.count ?? 0) &&
                (groups.last == "000" || locale.groupingSeparator == ",")
            let singleDecimal = rate ? !rateGrouping : String(last) == locale.decimalSeparator
            if Set(marks).count == 2 || (marks.count == 1 && (singleDecimal || groups.last?.count != 3)) {
                decimal = last
            }
        }
        let parts = decimal.map { s.components(separatedBy: String($0)) } ?? [s]
        guard parts.count <= 2 else { return nil }
        let fraction = parts.count == 2 ? parts[1] : ""
        guard fraction.count <= (rate ? 10 : 2), fraction.allSatisfy(\.isNumber) else { return nil }
        let separators = Set(parts[0].filter { !$0.isNumber })
        var whole = parts[0]
        if let sep = separators.first {
            let groups = whole.split(separator: sep, omittingEmptySubsequences: false)
            guard separators.count == 1, let leading = groups.first, (1...3).contains(leading.count),
                  leading != "0", groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
            whole = groups.joined()
        }
        guard !whole.isEmpty || !fraction.isEmpty, whole.count <= (rate ? 7 : 15) else { return nil }
        return Decimal(string: (whole.isEmpty ? "0" : whole) + "." + fraction, locale: Locale(identifier: "en_US_POSIX"))
    }
    static func number(_ d: Decimal, places: Int, minimum: Int = 0, grouped: Bool = false) -> String {
        var source = d, rounded = Decimal.zero
        NSDecimalRound(&rounded, &source, places, .plain)
        if rounded == 0 { rounded = 0 }
        // Preserve the last cents of large values without a binary conversion.
        let raw = NSDecimalNumber(decimal: rounded).stringValue
        let parts = raw.components(separatedBy: ".")
        let digits = (parts.first ?? "").filter(\.isNumber)
        var output = ""
        for (i, ch) in digits.enumerated() {
            if grouped && i > 0 && (digits.count-i) % 3 == 0 { output += "," }
            output.append(ch)
        }
        var tail = parts.count > 1 ? parts[1] : ""
        while tail.count < minimum { tail += "0" }
        return (rounded < 0 ? "-" : "") + output + (tail.isEmpty ? "" : "." + tail)
    }
    static func money(_ d: Decimal) -> String { number(d, places: 2, minimum: 2, grouped: true) }
    static func rate(_ d: Decimal) -> String {
        guard d > 0, d.isFinite else { return "Unavailable" }
        let power = Int(floor(log10(max(1e-10, NSDecimalNumber(decimal: d).doubleValue))))
        return number(d, places: max(0, 4 - power))
    }
    static func percent(_ d: Decimal) -> String {
        if d != 0 && abs(d) < Decimal(5)/1000 { return d < 0 ? "−<0.01%" : "<0.01%" }
        return number(d, places: 2) + "%"
    }
}

struct Lookup: Equatable {
    var pair: Pair
    var day: String?
    var url: String? {
        guard pair.valid, day.map({ Days.date($0) != nil && $0 >= "1999-01-04" }) ?? true else { return nil }
        return "https://api.frankfurter.dev/v1/\(day ?? "latest")?from=\(pair.from)&to=\(pair.to)"
    }
    func read(_ text: String) -> Reference? {
        struct Reply: Decodable {
            let base: String
            let amount: Decimal
            let date: String
            let rates: [String: Decimal]
        }
        guard url != nil, let data = try? JSONDecoder().decode(Reply.self, from: Data(text.utf8)),
              data.base == pair.from, data.amount == 1, let rate = data.rates[pair.to],
              Days.date(data.date) != nil, data.date <= (day ?? Days.key(Date())),
              Reference.allowed(rate) else { return nil }
        return Reference(pair: pair, day: data.date, rate: rate)
    }
}

struct Reference: Codable, Equatable {
    let pair: Pair
    let day: String
    let rate: Decimal
    static func allowed(_ value: Decimal) -> Bool { value >= Decimal(1)/10000000 && value <= 10000000 }
    var valid: Bool { pair.valid && Days.date(day) != nil && Self.allowed(rate) }
}

struct ResultLine: Equatable {
    let benchmark: Decimal
    let received: Decimal
    let markup: Decimal
    let cost: Decimal
    init?(amount: Decimal, rate: Decimal, fee: Decimal, reference: Decimal, deducted: Bool) {
        guard amount > 0, amount < 1000000000000000, rate > 0, rate < 10000000,
              fee >= 0, fee < 1000000000000000, !deducted || fee < amount,
              Reference.allowed(reference) else { return nil }
        let converted = deducted ? amount - fee : amount
        benchmark = amount * reference
        received = converted * rate
        markup = (reference - rate) * 100 / reference
        cost = fee + (converted * (reference - rate)) / reference
    }
}

struct Offer: Equatable, Codable {
    var name = ""
    var rate = ""
    var fee = ""
    var used: Bool { !name.isEmpty || !rate.isEmpty || !fee.isEmpty }
    var price: Decimal? { Figures.parse(rate, rate: true) }
    var charge: Decimal? { fee.isEmpty ? 0 : Figures.parse(fee) }
    var reciprocal: String? {
        guard let price, price > 0 else { return nil }
        let text = Figures.number(1 / price, places: 10)
        guard let inverse = Figures.parse(text, rate: true), inverse > 0 else { return nil }
        return text
    }
    func problem(amount: Decimal?, deducted: Bool) -> String? {
        guard used else { return nil }
        guard let price, price > 0 else { return rate.isEmpty ? "Enter a rate" : "Use a positive rate" }
        guard let charge else { return "Check the fee" }
        if deducted, let amount, charge >= amount { return "Fee must be less than amount" }
        return nil
    }
}

enum RateWarning: Equatable {
    case direction(inverse: String)
    case quote(percent: String)
}

struct Sheet: Equatable, Codable {
    var pair = Pair()
    var amount = ""
    var deducted = false
    var day: String?
    var offers = [Offer(), Offer(), Offer()]
    var pin: Reference?
    var value: Decimal? { Figures.parse(amount) }
    var lookup: Lookup { Lookup(pair: pair, day: day) }
    var filled: Int { offers.filter(\.used).count }
    var complete: Bool {
        pair.valid && (value ?? 0) > 0 && filled > 0 &&
        offers.allSatisfy { $0.problem(amount: value, deducted: deducted) == nil }
    }
    func rateWarning(_ index: Int, _ ref: Reference?) -> RateWarning? {
        guard offers.indices.contains(index), let price = offers[index].price, price > 0,
              let ref, ref.pair == pair, Reference.allowed(ref.rate) else { return nil }
        let gap = abs(price - ref.rate)
        guard gap * 5 > ref.rate else { return nil }

        // Cross-multiply to check the exact reciprocal, then check what the field will store.
        let product = price * ref.rate
        if abs(1 - product) * 5 <= product,
           let inverse = offers[index].reciprocal,
           let entered = Figures.parse(inverse, rate: true),
           abs(entered - ref.rate) * 5 <= ref.rate {
            return .direction(inverse: inverse)
        }
        return .quote(percent: Figures.number(gap * 100 / ref.rate, places: 0) + "%")
    }
    func result(_ index: Int, _ ref: Reference?) -> ResultLine? {
        guard offers.indices.contains(index), let value, let rate = offers[index].price,
              let fee = offers[index].charge, let ref, ref.pair == pair else { return nil }
        return ResultLine(amount: value, rate: rate, fee: fee, reference: ref.rate, deducted: deducted)
    }
    // Version 1 treated every lone comma in a rate as a decimal separator.
    // Preserve that meaning when a stored quote could now look like thousands.
    mutating func preserveLegacyRates() {
        for i in offers.indices {
            let rate = offers[i].rate.trimmingCharacters(in: .whitespacesAndNewlines)
            let parts = rate.components(separatedBy: ",")
            guard parts.count == 2, parts[1].count == 3, !rate.contains(".") else { continue }
            let normalized = parts.joined(separator: ".")
            if Figures.parse(normalized, rate: true) != nil { offers[i].rate = normalized }
        }
    }
    mutating func validate() throws {
        guard offers.count <= 3, day.map({Days.date($0) != nil}) ?? true,
              pin.map({ $0.valid && $0.pair == pair && $0.day <= (day ?? "") }) ?? true else { throw BookError.invalid }
        while offers.count < 3 { offers.append(Offer()) }
    }
    enum CodingKeys: CodingKey { case pair, amount, deducted, day, offers, pin }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pair = try c.decode(Pair.self, forKey: .pair)
        amount = try c.decode(String.self, forKey: .amount)
        deducted = try c.decodeIfPresent(Bool.self, forKey: .deducted) ?? false
        day = try c.decodeIfPresent(String.self, forKey: .day)
        offers = try c.decode([Offer].self, forKey: .offers)
        pin = try c.decodeIfPresent(Reference.self, forKey: .pin)
        try validate()
    }
}
