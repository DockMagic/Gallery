import Foundation

enum Category: String, CaseIterable, Codable {
    case vfr = "VFR", mvfr = "MVFR", ifr = "IFR", lifr = "LIFR"

    static func classify(_ ceiling: Int?, miles: Double) -> Self? {
        let feet = ceiling ?? Int.max
        guard feet >= 0, miles.isFinite, miles >= 0 else { return nil }
        if feet < 500 || miles < 1 { return .lifr }
        if feet < 1000 || miles < 3 { return .ifr }
        if feet <= 3000 || miles <= 5 { return .mvfr }
        return .vfr
    }

    var rule: String {
        switch self {
        case .lifr: "Below 500 ft or under 1 mile"
        case .ifr: "Below 1,000 ft or under 3 miles"
        case .mvfr: "3,000 ft or lower, or 5 miles or less"
        case .vfr: "Above 3,000 ft or no ceiling, and over 5 miles"
        }
    }
}

func matches(_ s: String, _ expression: String) -> Bool {
    s.range(of: "^" + expression + "$", options: .regularExpression) != nil
}

func printNumber(_ value: Double) -> String {
    let f = NumberFormatter()
    f.locale = Locale(identifier: "en_US")
    f.numberStyle = .decimal
    f.maximumFractionDigits = 2
    return f.string(from: NSNumber(value: value)) ?? "unknown"
}

struct Visibility {
    let miles: Double
    let qualifier: String
    var comparison: Double {
        if qualifier == "<" { return miles.nextDown }
        if qualifier == ">" { return miles.nextUp }
        return miles
    }
    var label: String { qualifier + printNumber(miles) + " mi" }

    static func parse(_ token: String) -> Self? {
        if token == "CAVOK" || token == "9999" || token == "9999NDV" {
            return Self(miles: 10000 / 1609.344, qualifier: "≥")
        }
        if matches(token, "[0-9]{4}(NDV)?"), let m = Double(token.prefix(4)) {
            return Self(miles: max(50, m) / 1609.344, qualifier: m == 0 ? "<" : "")
        }
        guard token.hasSuffix("SM") else { return nil }
        var s = String(token.dropLast(2))
        let q = s.hasPrefix("M") ? "<" : s.hasPrefix("P") ? ">" : ""
        if !q.isEmpty { s.removeFirst() }
        var parts = s.split(separator: " ")
        guard parts.count == 1 || parts.count == 2 else { return nil }
        var whole = 0.0
        if parts.count == 2 {
            guard let w = Double(parts.removeFirst()), w >= 0, w <= 100 else { return nil }
            whole = w
        }
        guard let last = parts.first else { return nil }
        let pair = last.components(separatedBy: "/")
        guard pair.count <= 2, let n = Double(pair[0]), n >= 0, n <= 100,
              let d = Double(pair.count == 2 ? pair[1] : "1"), d >= 1, d <= 100 else { return nil }
        return Self(miles: whole + n / d, qualifier: q)
    }
}

struct Report: Codable, Equatable {
    let station: String
    let raw: String
    let observed: Date
    let ceiling: Int?
    let skyKnown: Bool
    let miles: Double?
    let qualifier: String
    var visibility: Visibility? { miles.map { Visibility(miles: $0, qualifier: qualifier) } }
    var category: Category? {
        guard let vis = visibility else { return ceiling.map { $0 < 500 } == true ? .lifr : nil }
        guard skyKnown || vis.comparison < 1 else { return nil }
        return Category.classify(ceiling, miles: vis.comparison)
    }
    var ceilingLabel: String {
        guard skyKnown else { return "Unknown" }
        return ceiling.map { printNumber(Double($0)) + " ft" } ?? "None"
    }
    var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "dd MMM  HH:mm'Z'"
        return f.string(from: observed).uppercased()
    }
    var staleAt: Date { observed.addingTimeInterval(90 * 60) }

    // The tile changes just once. The age label switches to whole days after 24 hours.
    func nextChange(after now: Date, showsAge: Bool) -> Date? {
        guard showsAge else { return now < staleAt ? staleAt : nil }
        let elapsed = max(0, now.timeIntervalSince(observed))
        let step: TimeInterval = elapsed < 86400 ? 60 : 86400
        return observed.addingTimeInterval((floor(elapsed / step) + 1) * step)
    }

    func age(_ now: Date) -> String {
        let minutes = max(0, now.timeIntervalSince(observed) / 60)
        if minutes < 1 { return "Just now" }
        if minutes < 60 { return "\(Int(minutes)) min ago" }
        if minutes < 1440 { return "\(Int(minutes / 60)) h \(Int(minutes) % 60) min ago" }
        return printNumber(floor(minutes / 1440)) + " d ago"
    }
    var groups: [String] { Self.split(raw) }
    static func split(_ raw: String) -> [String] {
        var result = [String]()
        for word in raw.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            if word.hasSuffix("SM"), word.contains("/"), let prior = result.last,
               matches(prior,"[0-9]{1,2}") {
                result.removeLast()
                result.append(prior + " " + word)
            } else { result.append(word) }
        }
        return result
    }

    static func parse(_ json: String, stations: [String]) throws -> [String: Report] {
        guard let rows = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String:Any]] else {
            throw ParseIssue.malformed
        }
        var reports = [String:Report]()
        for row in rows {
            guard let station = row["icaoId"] as? String, stations.contains(station),
                  let raw = row["rawOb"] as? String, raw.utf8.count <= 4096,
                  let epoch = row["obsTime"] as? Double, (1...4102444800).contains(epoch) else { continue }
            let tokens = split(raw)
            guard tokens.prefix(4).contains(station), tokens.count >= 3,
                  tokens.prefix(6).contains(where: { matches($0,"[0-9]{6}Z") }),
                  !tokens.contains("NIL") else { continue }
            let obs = tokens.prefix { !["RMK","TEMPO","BECMG","NOSIG","PROB30","PROB40"].contains($0) }
            var vis = obs.lazy.compactMap(Visibility.parse).first
            if vis == nil, let v = row["visib"] {
                let value = String(describing: v)
                vis = Visibility.parse(value.replacingOccurrences(of: "+", with: "") + "SM")
                if value.hasSuffix("+"), let miles = vis?.miles {
                    vis = Visibility(miles: miles, qualifier: "≥")
                }
            }
            var heights = [Int]()
            var known = obs.contains { ["CAVOK","NSC","NCD","CLR","SKC"].contains($0) }
            var missing = false
            for word in obs {
                let prefix = word.hasPrefix("VV") ? "VV" : String(word.prefix(3))
                guard ["VV","OVC","BKN","SCT","FEW"].contains(prefix) else { continue }
                known = true
                if prefix == "FEW" || prefix == "SCT" { continue }
                let digits = word.dropFirst(prefix.count).prefix(3)
                if digits.count == 3, let h = Int(digits), h >= 0 { heights.append(h * 100) }
                else { missing = true }
            }
            if let vv = row["vertVis"] as? Int, (0...100000).contains(vv) {
                heights.append(vv)
                known = true
            }
            for layer in row["clouds"] as? [[String:Any]] ?? [] {
                guard let cover = layer["cover"] as? String else { continue }
                if ["BKN","OVC","VV"].contains(cover), let h = layer["base"] as? Int,
                   (0...100000).contains(h) { heights.append(h); known = true }
                if ["FEW","SCT","CLR","SKC","NSC","NCD"].contains(cover) { known = true }
            }
            let date = Date(timeIntervalSince1970: epoch)
            if let prior = reports[station], prior.observed > date { continue }
            reports[station] = Report(station: station, raw: raw, observed: date,
                ceiling: heights.min(), skyKnown: known && !missing,
                miles: vis?.miles, qualifier: vis?.qualifier ?? "")
        }
        if reports.isEmpty && !rows.isEmpty { throw ParseIssue.malformed }
        return reports
    }
    enum ParseIssue: Error { case malformed }
}
