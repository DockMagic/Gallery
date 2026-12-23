import Foundation

struct Release: Comparable {
    // This is the largest exact integer accepted for each core component.
    static let limit = 9_007_199_254_740_991
    let core: [Int]
    let pre: [String]

    var base: String { core.map(String.init).joined(separator: ".") }
    var label: String { base + (pre.isEmpty ? "" : "-" + pre.joined(separator: ".")) }

    static func digits(_ s: String) -> Bool {
        !s.isEmpty && s.utf8.allSatisfy { (48...57).contains($0) }
    }
    static func < (a: Self, b: Self) -> Bool {
        if a.core != b.core { return a.core.lexicographicallyPrecedes(b.core) }
        if a.pre.isEmpty || b.pre.isEmpty { return !a.pre.isEmpty && b.pre.isEmpty }
        for (x,y) in zip(a.pre,b.pre) where x != y {
            let n = digits(x)
            if n != digits(y) { return n }
            if n && x.count != y.count { return x.count < y.count }
            return x.utf8.lexicographicallyPrecedes(y.utf8)
        }
        return a.pre.count < b.pre.count
    }
}

struct RuleIssue: Error {
    var message: String
    init(_ text: String) { message = text }
}

struct Pattern {
    let value: Release
    let count: Int

    init(_ raw: String, exact: Bool = false) throws {
        guard raw.utf8.count <= 256 else { throw RuleIssue("Version exceeds 256 bytes.") }
        let token = raw.hasPrefix("v") ? String(raw.dropFirst()) : raw
        let plus = token.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false)
        let dash = (plus.first ?? "").split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let parts = (dash.first ?? "").split(separator: ".", omittingEmptySubsequences: false)
        let format = RuleIssue(exact ? "Use major.minor.patch." : "Check the range syntax and version numbers.")
        guard (1...3).contains(parts.count) else { throw format }
        var numbers = [Int]()
        for part in parts {
            if !exact && ["x","X","*"].contains(String(part)) { break }
            guard Release.digits(String(part)), part.count == 1 || part.first != "0" else { throw format }
            guard let n = Int(part), n <= Release.limit else { throw RuleIssue("Version number is too large.") }
            numbers.append(n)
        }
        if numbers.count < 3 {
            guard !exact, dash.count == 1, plus.count == 1 else { throw format }
            for part in parts.dropFirst(numbers.count) {
                guard ["x","X","*"].contains(String(part)) || (Release.digits(String(part)) && (part.count == 1 || part.first != "0")) else { throw format }
            }
        }
        func suffix(_ text: Substring, pre: Bool) throws -> [String] {
            let ids = text.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            for id in ids {
                guard !id.isEmpty, id.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 }) else { throw format }
                if pre && Release.digits(id) && id.count > 1 && id.first == "0" { throw format }
            }
            return ids
        }
        if plus.count == 2 { _ = try suffix(plus[1], pre: false) }
        let ids = dash.count == 2 ? try suffix(dash[1], pre: true) : []
        count = numbers.count
        value = Release(core: numbers + Array(repeating: 0, count: 3-count), pre: ids)
    }

    func next(_ index: Int) -> Release {
        var result = value.core
        result[index] += 1
        for i in (index+1)..<3 { result[i] = 0 }
        return Release(core: result, pre: [])
    }
}

struct Bound {
    let value: Release
    let inclusive: Bool
    // A generated exclusive end excludes the entire next core, including its prereleases.
    var wholeCore = false
    var key: Release { wholeCore ? Release(core: value.core, pre: ["0"]) : value }
}

struct Choice {
    var lower: Bound?
    var upper: Bound?
    var named = Set<[Int]>()

    mutating func add(_ v: Release, low: Bool, inclusive: Bool, whole: Bool = false) {
        let edge = Bound(value: v, inclusive: inclusive, wholeCore: whole)
        if let old = low ? lower : upper {
            if edge.key == old.key && inclusive { return }
            if low ? old.key > edge.key : old.key < edge.key { return }
        }
        if low { lower = edge } else { upper = edge }
    }

    mutating func apply(_ op: String, _ p: Pattern) {
        let v = p.value
        if !v.pre.isEmpty { named.insert(v.core) }
        if p.count == 0 {
            if op == ">" || op == "<" { add(v, low: false, inclusive: false, whole: true) }
            return
        }
        let partial = p.count < 3
        switch op {
        case ">=": add(v, low: true, inclusive: true)
        case ">": add(partial ? p.next(p.count-1) : v, low: true, inclusive: partial)
        case "<": add(v, low: false, inclusive: false, whole: partial)
        case "<=": add(partial ? p.next(p.count-1) : v, low: false, inclusive: !partial, whole: partial)
        default:
            add(v, low: true, inclusive: true)
            if op == "^" || op == "~" || partial {
                var index = p.count-1
                if op == "^" { index = min(index, v.core.firstIndex(where: { $0 != 0 }) ?? 2) }
                if op == "~" { index = min(index, 1) }
                add(p.next(index), low: false, inclusive: false, whole: true)
            } else {
                add(v, low: false, inclusive: true)
            }
        }
    }

    init(_ raw: String) throws {
        let words = raw.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { throw RuleIssue("Enter a range on both sides of ||.") }
        if words.count == 3 && words[1] == "-" {
            apply(">=", try Pattern(words[0]))
            apply("<=", try Pattern(words[2]))
            return
        }
        var i = 0
        while i < words.count {
            let word = words[i]
            i += 1
            let op = [">=","<=","~>","~","^",">","<","="].first(where: { word.hasPrefix($0) }) ?? ""
            var token = String(word.dropFirst(op.count))
            if token.isEmpty && i < words.count { token = words[i]; i += 1 }
            guard !token.isEmpty else { throw RuleIssue("Add a version after the operator.") }
            apply(op == "~>" ? "~" : op, try Pattern(token))
        }
    }

    var lowText: String { lower.map { ($0.inclusive ? "at least " : "above ") + $0.value.label } ?? "no lower bound" }
    var highText: String { upper.map { ($0.inclusive ? "at most " : "below ") + $0.value.label } ?? "no upper bound" }
    var impossible: Bool {
        if let l = lower, let h = upper {
            return l.key > h.key || (l.key == h.key && !(l.inclusive && h.inclusive))
        }
        return upper?.key == Release(core: [0,0,0], pre: ["0"])
    }
    var bounds: String {
        if impossible { return "No match (\(lowText), \(highText))" }
        if let l = lower, l.value == upper?.value && l.inclusive && upper?.inclusive == true { return "exactly " + l.value.label }
        if lower == nil && upper == nil { return "any stable version" }
        return lowText + " and " + highText
    }
    func rejection(_ v: Release, compact: Bool = false) -> String? {
        if impossible { return "The bounds conflict." }
        if let l = lower, v < l.key || (!l.inclusive && v == l.key) {
            return compact ? lowText : "Must be \(lowText)."
        }
        if let h = upper, v > h.key || (!h.inclusive && v == h.key) {
            if h.wholeCore && v.core == h.value.core && !v.pre.isEmpty { return "\(v.base) prereleases are outside this range." }
            return compact ? highText : "Must be \(highText)."
        }
        if !v.pre.isEmpty && !named.contains(v.core) { return "No \(v.base) prerelease named." }
        return nil
    }
}

struct RangeRule {
    let choices: [Choice]
    init(_ raw: String) throws {
        guard raw.utf8.count <= 4096 else { throw RuleIssue("Keep the range within 4 KB.") }
        let branches = raw.components(separatedBy: "||")
        guard branches.count <= 32 else { throw RuleIssue("Use up to 32 alternatives.") }
        choices = try branches.map(Choice.init)
    }
    var bounds: String { choices.map(\.bounds).joined(separator: "\nOR  ") }
    func match(_ v: Release) -> Int? { choices.firstIndex { $0.rejection(v) == nil } }
    func accepts(_ raw: String) -> Bool {
        guard let v = try? Pattern(raw, exact: true).value else { return false }
        return match(v) != nil
    }
}

struct Ticket {
    let text: String
    var version: Release?
    var branch: Int?
    var error: String?
    var pass: Bool { branch != nil }
    func reason(_ rule: RangeRule) -> String {
        guard let v = version else { return error ?? "Invalid version." }
        if let i = branch {
            let prefix = rule.choices.count > 1 ? "Choice \(i+1) · " : ""
            if !v.pre.isEmpty { return prefix + "Named prerelease in range." }
            let c = rule.choices[i]
            if let l = c.lower, l.value == v { return prefix + (c.upper?.value == v ? "Exact match." : "Meets the lower bound.") }
            if c.upper?.value == v { return prefix + "Meets the upper bound." }
            return prefix + (c.lower == nil && c.upper == nil ? "Stable release." : "Within the bounds.")
        }
        if rule.choices.count == 1 { return rule.choices[0].rejection(v) ?? "" }
        return rule.choices.enumerated().compactMap { i,c in
            c.rejection(v,compact:true).map { "Choice \(i+1) · \($0)" }
        }.joined(separator: "\n")
    }
}

struct Report {
    var rule: RangeRule?
    var issue: String?
    var tickets = [Ticket]()
    var passed = 0
    var summary: String { "\(passed) of \(tickets.count) " + (passed == 1 ? "fits" : "fit") }
    init(_ range: String, _ list: String) {
        if range.allSatisfy(\.isWhitespace) { return }
        do {
            let parsed = try RangeRule(range)
            rule = parsed
            var cached = [String:Ticket]()
            let large = list.utf8.count > 8192
            for item in list.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == ";" }) {
                let text = String(item)
                if large, let known = cached[text] {
                    tickets.append(known)
                    if known.pass { passed += 1 }
                    continue
                }
                var ticket = Ticket(text: text)
                do {
                    let v = try Pattern(ticket.text, exact: true).value
                    ticket.version = v
                    ticket.branch = parsed.match(v)
                    if ticket.pass { passed += 1 }
                } catch { ticket.error = (error as? RuleIssue)?.message }
                if large && cached.count < 1024 { cached[text] = ticket }
                tickets.append(ticket)
            }
        } catch { issue = (error as? RuleIssue)?.message ?? "Invalid range." }
    }
}
