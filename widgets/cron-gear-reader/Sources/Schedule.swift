import Foundation

struct CronIssue: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }
}

struct Schedule {
    static let labels = ["Minute", "Hour", "Day", "Month", "Weekday"]
    static let ranges = [0...59, 0...23, 1...31, 1...12, 0...7]
    static let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
    static let days = ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]
    static let fullDays = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
    let tokens: [String]
    let values: [[Int]]
    let eitherDay: Bool

    static func fields(_ input: String) -> [String] {
        input.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    static func parse(_ token: String, index: Int) throws -> [Int] {
        let range = ranges[index]
        let name = labels[index]
        func number(_ raw: Substring) throws -> Int {
            if index == 3, let m = months.firstIndex(where: { $0.uppercased() == raw.uppercased() }) { return m + 1 }
            if index == 4, let d = days.firstIndex(where: { $0.uppercased() == raw.uppercased() }) { return d }
            let hint = index == 3 ? " or Jan–Dec" : index == 4 ? " or Sun–Sat" : ""
            guard raw.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(raw), range.contains(n) else {
                throw CronIssue("\(name) must be \(range.lowerBound)–\(range.upperBound)\(hint). Use * for any value.")
            }
            return n
        }
        var found = Set<Int>()
        for item in token.split(separator: ",", omittingEmptySubsequences: false) {
            guard !item.isEmpty else { throw CronIssue("\(name) has a missing value before or after a comma.") }
            let parts = item.split(separator: "/", omittingEmptySubsequences: false)
            var step = 1
            if parts.count > 1 {
                guard parts.count == 2, parts[1].allSatisfy({ $0.isASCII && $0.isNumber }),
                      let s = Int(parts[1]), s > 0 else {
                    throw CronIssue("\(name) needs a positive whole number after /, as in */2.")
                }
                step = min(s, range.count)
            }
            var lo = range.lowerBound
            var hi = range.upperBound
            if parts[0] != "*" {
                let ends = parts[0].split(separator: "-", omittingEmptySubsequences: false)
                guard ends.count <= 2, ends.allSatisfy({ !$0.isEmpty }) else {
                    throw CronIssue("\(name) ranges need two values, as in 1-3.")
                }
                lo = try number(ends[0])
                if ends.count == 2 { hi = try number(ends[1]) }
                else if parts.count == 1 { hi = lo }
                guard hi >= lo else { throw CronIssue("\(name) range is backwards. Put the smaller value first.") }
            }
            for v in stride(from: lo, through: hi, by: step) {
                found.insert(index == 4 && v == 7 ? 0 : v)
            }
        }
        return found.sorted()
    }

    init(_ input: String) throws {
        let tokens = Self.fields(input)
        guard tokens.count == 5 else {
            throw CronIssue("Use five fields in order — minute, hour, day, month and weekday. Use * for any value.")
        }
        let v = try tokens.enumerated().map { try Self.parse($1, index: $0) }
        let either = !tokens[2].hasPrefix("*") && !tokens[4].hasPrefix("*")
        let maxDays = [31,29,31,30,31,30,31,31,30,31,30,31]
        if !either && !v[3].contains(where: { maxDays[$0-1] >= v[2][0] }) {
            throw CronIssue("That day never occurs in the selected month. Try an earlier day or change the month.")
        }
        self.tokens = tokens
        values = v
        eitherDay = either
    }

    func next(after now: Date, count: Int = 10, zone: TimeZone = .current) -> [Date] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        var day = cal.startOfDay(for: now)
        var result = [Date]()
        // Even a leap day restricted to one weekday recurs in a 400-year Gregorian cycle.
        let end = cal.date(byAdding: .year, value: 400, to: day) ?? day
        while result.count < count && day < end {
            let c = cal.dateComponents([.day,.month,.weekday], from: day)
            let dom = values[2].contains(c.day!)
            let dow = values[4].contains(c.weekday! - 1)
            if !values[3].contains(c.month!) {
                guard let month = cal.dateInterval(of: .month, for: day) else { break }
                day = month.end
                continue
            }
            guard let tomorrow = cal.dateInterval(of: .day, for: day)?.end, tomorrow > day else { break }
            if eitherDay ? (dom || dow) : (dom && dow) {
                if tomorrow.timeIntervalSince(day) == 86400 {
                    for hour in values[1] where day.addingTimeInterval(Double(hour*3600+3540)) > now {
                        for minute in values[0] {
                            let time = day.addingTimeInterval(Double(hour*3600 + minute*60))
                            if time > now { result.append(time) }
                            if result.count == count { return result }
                        }
                    }
                } else {
                    // Walk actual minutes across offset changes. A skipped minute never
                    // runs and a repeated minute has two distinct UTC instants.
                    var t = max(day, Date(timeIntervalSince1970: (floor(now.timeIntervalSince1970 / 60)+1)*60))
                    while t < tomorrow && result.count < count {
                        let clock = cal.dateComponents([.hour,.minute], from: t)
                        if values[1].contains(clock.hour!), values[0].contains(clock.minute!) { result.append(t) }
                        t.addTimeInterval(60)
                    }
                }
            }
            day = tomorrow
        }
        return result
    }

    static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items.last!
    }
    static func describe(_ numbers: [Int], as label: (Int) -> String = String.init) -> String {
        var runs = [String]()
        var start = 0
        while start < numbers.count {
            var end = start
            while end + 1 < numbers.count && numbers[end+1] == numbers[end]+1 { end += 1 }
            if end - start >= 2 { runs.append(label(numbers[start]) + "–" + label(numbers[end])) }
            else { runs += numbers[start...end].map(label) }
            start = end + 1
        }
        return list(runs)
    }

    var explanation: String {
        let m = values[0], h = values[1], dom = values[2], months = values[3], d = values[4]
        func pad(_ n: Int) -> String { String(format:"%02d", n) }
        var phrase: String
        if m.count * h.count <= 5 {
            phrase = "At " + Self.list(h.flatMap { hour in m.map { pad(hour) + ":" + pad($0) } })
        } else {
            if m.count == 60 { phrase = "Every minute" }
            else if m.first == 0, m.count > 1, Array(stride(from: 0, to: 60, by: m[1])) == m, 60 % m[1] == 0 {
                phrase = "Every \(m[1]) minutes"
            } else if m == [0] { phrase = "On the hour" }
            else { phrase = "At minute" + (m.count > 1 ? "s " : " ") + Self.describe(m) }
            if h.count < 24 {
                if h.count == h.last! - h[0] + 1 {
                    phrase += " from \(pad(h[0])):00 through \(pad(h.last!)):\(pad(m.last!))"
                } else { phrase += " during " + (h.count == 1 ? "hour " : "hours ") + Self.describe(h, as: pad) }
            } else if phrase.hasPrefix("At") { phrase += " of each hour" }
        }
        let all = eitherDay && (dom.count == 31 || d.count == 7)
        if !all && dom.count < 31 { phrase += " on " + (dom.count > 1 ? "days " : "day ") + Self.describe(dom) }
        if !all && d.count < 7 {
            phrase += dom.count == 31 ? " on " : eitherDay ? " or on " : " falling on "
            if d == [1,2,3,4,5] { phrase += "weekdays" }
            else if d == [0,6] { phrase += "weekends" }
            else if d.count == 1 { phrase += Self.fullDays[d[0]] + "s" }
            else { phrase += Self.describe(d) { Self.days[$0] } }
        } else if (all || dom.count == 31) && (h.count < 24 || months.count < 12) {
            phrase += " every day"
        }
        if months.count < 12 { phrase += " in " + Self.describe(months) { Self.months[$0-1] } }
        return phrase + "."
    }
}
