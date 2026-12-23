import Foundation

enum Bars: String, Codable, CaseIterable {
    case sd = "SD", sem = "SEM", ci = "95% CI"
}

enum LabError: Error, Equatable {
    case badNumber(String), magnitude, noValues, noName, duplicate, full, large, corrupt

    var message: String {
        switch self {
        case .badNumber(let token): return "Check “\(token.prefix(16))”. Use a decimal point and separate values with spaces or commas."
        case .magnitude: return "Use zero or magnitudes from 1e−140 to 1e150."
        case .noValues: return "Enter at least one measurement."
        case .noName: return "Enter a group name."
        case .duplicate: return "Choose a different group name."
        case .full: return "All six groups are in use. Edit a row to change or delete it."
        case .large: return "This entry is too large to save. Shorten the name or split the values."
        case .corrupt: return "The saved groups could not be opened."
        }
    }
}

enum Figures {
    static let locale = Locale(identifier: "en_US_POSIX")

    private static func scientific(_ magnitude: Double) -> Bool {
        magnitude >= 100000 || magnitude < 0.0001
    }

    // Fixed notation needs one more decimal for each leading fractional zero.
    private static func places(_ magnitude: Double) -> Int {
        if magnitude >= 1 { return 2 }
        if magnitude >= 0.1 { return 3 }
        if magnitude >= 0.01 { return 4 }
        if magnitude >= 0.001 { return 5 }
        return 6
    }

    static func number(_ x: Double, digits: Int = 2) -> String {
        guard x.isFinite else { return "—" }
        if x == 0 { return "0" }
        if scientific(abs(x)) {
            let bits = String(format: "%.*e", locale: locale, digits, x).lowercased().split(separator: "e")
            if bits.count == 2, let exponent = Int(bits[1]) {
                return trim(String(bits[0])) + "e" + String(exponent)
            }
        }
        let precision = max(digits, places(abs(x)))
        return trim(String(format: "%.*f", locale: locale, precision, x))
    }

    static func readout(_ mean: Double, margin: Double?) -> (mean: String, margin: String?) {
        let center = number(mean)
        guard let margin else { return (center, nil) }
        let spread = number(margin)
        guard abs(mean) < 1, margin < 1, !scientific(abs(mean)), !scientific(margin) else {
            return (center, spread)
        }
        // Align small measurements only when the margin retains at least two
        // significant digits. Round directly from the unrounded measurement.
        let decimals = places(abs(mean))
        guard places(margin) <= decimals + 1 else { return (center, spread) }
        return (String(format: "%.*f", locale: locale, decimals, mean),
                String(format: "%.*f", locale: locale, decimals, margin))
    }

    static func exported(_ x: Double) -> String {
        // Preserve the former eight mantissa decimals when switching to fixed notation.
        let extra = abs(x) < 0.01 && !scientific(abs(x)) ? places(abs(x)) - 2 : 0
        return number(x, digits: 8 + extra)
    }

    private static func trim(_ input: String) -> String {
        var s = input
        if s.contains(".") {
            while s.last == "0" { s.removeLast() }
            if s.last == "." { s.removeLast() }
        }
        return s == "-0" ? "0" : s
    }

    static func parse(_ text: String) throws -> [Double] {
        let tokens = text.replacingOccurrences(of: "−", with: "-")
            .split { $0.isWhitespace || $0 == "," || $0 == ";" }
        guard !tokens.isEmpty else { throw LabError.noValues }
        return try tokens.map { token in
            guard token.allSatisfy({ "0123456789.eE+-".contains($0) }), let x = Double(token) else {
                throw LabError.badNumber(String(token.prefix(18)))
            }
            let nonzero = token.prefix { $0 != "e" && $0 != "E" }.contains { "123456789".contains($0) }
            guard x.isFinite, abs(x) <= 1e150, !nonzero || abs(x) >= 1e-140 else { throw LabError.magnitude }
            return x
        }
    }

    // Central probability is the ratio of two integrals of cos(theta)^(df - 1).
    // Evaluate the definite integrals by reduction, then invert by bisection.
    static func critical(_ df: Int) -> Double {
        guard df > 0 else { return 0 }
        let v = Double(df)
        if df > 100 {
            // Student quantile expansion through 1/v^4 for p = 0.975.
            let z = 1.959963984540054
            let a = z * z
            let b = (a + 1) / 4
            let c = (5*a*a + 16*a + 3) / 96
            let d = (((3*a + 19)*a + 17)*a - 15) / 384
            let e = ((((79*a + 776)*a + 1482)*a - 1920)*a - 945) / 92160
            return z * (1 + (b + (c + (d + e/v)/v)/v)/v)
        }
        var low = 0.0
        var high = 13.0
        for _ in 0..<48 {
            let t = (low + high) / 2
            let theta = atan(t / sqrt(v))
            let odd = df % 2 == 1
            var part = odd ? theta : sin(theta)
            var whole = odd ? Double.pi/2 : 1
            let cosine = cos(theta)
            var edge = sin(theta) * cosine * (odd ? 1 : cosine)
            for i in stride(from: odd ? 2 : 3, to: df, by: 2) {
                let m = Double(i)
                part = (edge + (m-1)*part)/m
                whole *= (m-1)/m
                edge *= cosine*cosine
            }
            if part < 0.95 * whole { low = t } else { high = t }
        }
        return (low + high)/2
    }
}

struct Stats {
    let values: [Double]
    let mean: Double
    let median: Double
    let sd: Double?
    let sem: Double?
    let ci: Double?
    let flags: Set<Int>
    var n: Int { values.count }
    func radius(_ mode: Bars) -> Double? {
        switch mode { case .sd: sd; case .sem: sem; case .ci: ci }
    }

    init?(_ input: [Double]) {
        guard let first = input.first, input.allSatisfy({ $0.isFinite && abs($0) <= 1e150 }) else { return nil }
        values = input
        let sorted = input.sorted()
        let mid = input.count/2
        median = input.count % 2 == 1 ? sorted[mid] : (sorted[mid-1] + sorted[mid])/2
        // Compensated summation preserves small terms between opposite large ones.
        func sum(_ xs: [Double]) -> Double {
            var total = 0.0, correction = 0.0
            for x in xs {
                let next = total + x
                correction += abs(total) >= abs(x) ? (total-next)+x : (x-next)+total
                total = next
            }
            return total + correction
        }
        let count = Double(input.count)
        let center = input.allSatisfy { $0 == first } ? first : sum(input)/count
        mean = center
        guard input.count > 1 else {
            sd = nil
            sem = nil
            ci = nil
            flags = []
            return
        }
        // Center near the median before subtracting the mean for tightly clustered measurements.
        let origin = sorted[mid]
        let shifts = input.map { $0 - origin }
        let offset = sum(shifts)/count
        let deviations = shifts.map { $0 - offset }
        let s = sqrt(sum(deviations.map { $0*$0 }) / (count-1))
        let se = s/sqrt(count)
        sd = s
        sem = se
        ci = se * Figures.critical(input.count-1)
        flags = Set(input.indices.filter { abs(deviations[$0]) > 2*s })
    }
}

struct Group: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var raw: String
    var stats: Stats? { (try? Figures.parse(raw)).flatMap(Stats.init) }
}

struct Series: Identifiable {
    let group: Group
    let stats: Stats
    var id: UUID { group.id }
    init?(_ item: Group) {
        guard let summary = item.stats else { return nil }
        group = item
        stats = summary
    }

    static func table(_ groups: [Series]) -> String {
        var rows = ["Group\tn\tMean\tMedian\tSample SD\tSEM\t95% CI lower\t95% CI upper\tFlagged (>2 SD)"]
        for series in groups {
            let s = series.stats
            var name = series.group.name.components(separatedBy: .whitespacesAndNewlines).joined(separator: " ")
            if let first = name.first, "=+-@".contains(first) { name = "'" + name }
            let metrics: [Double?] = [s.mean, s.median, s.sd, s.sem, s.ci.map { s.mean-$0 }, s.ci.map { s.mean+$0 }]
            let data = metrics.map { $0.map(Figures.exported) ?? "" }
            let flags = s.flags.sorted().map { String(s.values[$0]) }.joined(separator: ", ")
            rows.append(([name, String(s.n)] + data + [flags]).joined(separator: "\t"))
        }
        return rows.joined(separator: "\n")
    }
}
