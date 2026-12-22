import Foundation

enum Flag: String, CaseIterable, Codable {
    case all = "g", insensitive = "i", lines = "m", dot = "s"
    var title: String {
        switch self {
        case .all: "Find all"
        case .insensitive: "Ignore case"
        case .lines: "Multiline"
        case .dot: "Dot all"
        }
    }
    var detail: String {
        switch self {
        case .all: "Find every non-overlapping match. Turn off for only the first."
        case .insensitive: "Ignore differences in letter case."
        case .lines: "^ and $ can match the edges of each line."
        case .dot: "A dot also matches line breaks."
        }
    }
}

struct Experiment: Codable, Equatable {
    var pattern = ""
    var text = ""
    var template = ""
    var flags: Set<Flag> = [.all]
    var suffix: String { Flag.allCases.filter(flags.contains).map(\.rawValue).joined() }
    var notation: String { "/\(pattern)/\(suffix)" }
    var options: NSRegularExpression.Options {
        var value: NSRegularExpression.Options = []
        if flags.contains(.insensitive) { value.insert(.caseInsensitive) }
        if flags.contains(.lines) { value.insert(.anchorsMatchLines) }
        if flags.contains(.dot) { value.insert(.dotMatchesLineSeparators) }
        return value
    }
    static let samples = [
        Experiment(pattern: #"(\w+)-(\d+)"#, text: "Slide 01   ALP-042   Pond water\nSlide 02   BIO-107   Fern spores\nSlide 03   ALP-086   Sea salt\nSlide 04   GEL-219   Pollen", template: "$2 / $1"),
        Experiment(pattern: #"(\d{4})-(\d{2})-(\d{2})"#, text: "Collected  2026-03-18\nMounted    2026-03-20\nReviewed   2026-04-09", template: "$3/$2/$1"),
        Experiment(pattern: #"(?<size>\d+)\s*(µm|mm)"#, text: "Pollen    25 µm\nSpore     12 µm\nSeed       4 mm", template: "$1 $2")
    ]
}

struct Reading {
    var matches: [[NSRange]] = []
    var error: String?
    var count: Int { matches.count }

    static func scan(_ item: Experiment, cancelled: () -> Bool = { false }) -> Self {
        guard !item.pattern.isEmpty else { return Self() }
        guard item.pattern.utf8.count <= 2048, item.text.utf8.count <= 24576 else {
            return Self(error: "Use up to 2 KB of pattern and 24 KB of test text.")
        }
        guard let regex = try? NSRegularExpression(pattern: item.pattern, options: item.options) else {
            return Self(error: "Invalid pattern. Check brackets, escapes and repeat counts.")
        }
        var result = Self()
        let start = ProcessInfo.processInfo.systemUptime
        let range = NSRange(location: 0, length: item.text.utf16.count)
        regex.enumerateMatches(in: item.text, options: [.reportProgress, .reportCompletion], range: range) { hit, status, stop in
            if cancelled() || ProcessInfo.processInfo.systemUptime - start > 0.18 {
                result.error = "Search took too long. Simplify the pattern."
            } else if status.contains(.internalError) {
                result.error = "Search stopped. Try a simpler pattern."
            } else if let hit {
                if result.count >= 2000 || (result.count + 1) * hit.numberOfRanges > 24000 {
                    result.error = "Too many results. Narrow the pattern or shorten the text."
                } else {
                    result.matches.append((0..<hit.numberOfRanges).map { hit.range(at: $0) })
                    if !item.flags.contains(.all) { stop.pointee = true }
                }
            }
            if result.error != nil { stop.pointee = true }
        }
        if result.error != nil { result.matches = [] }
        return result
    }

    // Expand references explicitly so an invalid index never reaches the template API.
    func replacing(_ item: Experiment) -> (text: String, error: String?) {
        guard let first = matches.first else { return (item.text, error) }
        enum Piece { case literal(String), group(Int) }
        var parts = [Piece]()
        var literal = ""
        var rest = item.template[...]
        while let ch = rest.popFirst() {
            if ch == "$", rest.first == "$" {
                literal.append("$")
                rest.removeFirst()
            } else if ch == "$", let digit = rest.first, digit.isASCII && digit.isNumber {
                let number = rest.prefix { $0.isASCII && $0.isNumber }
                guard let index = Int(number), index < first.count else { return ("", "Unknown group $\(number.prefix(12)).") }
                if !literal.isEmpty { parts.append(.literal(literal)); literal = "" }
                parts.append(.group(index))
                rest = rest.dropFirst(number.count)
            } else { literal.append(ch) }
        }
        if !literal.isEmpty { parts.append(.literal(literal)) }
        let source = item.text as NSString
        var out = ""
        var cursor = 0
        for hit in matches {
            out += source.substring(with: NSRange(location: cursor, length: hit[0].location - cursor))
            cursor = NSMaxRange(hit[0])
            for part in parts {
                switch part {
                case .literal(let text): out += text
                case .group(let index):
                    if hit[index].location != NSNotFound { out += source.substring(with: hit[index]) }
                }
                if out.utf8.count > 98304 { return ("", "Preview exceeds 96 KB. Shorten the replacement.") }
            }
        }
        return (out + source.substring(from: cursor), nil)
    }
}

struct Breakdown {
    var rows: [(token: String, meaning: String)] = []
    var names: [Int: String] = [:]
    static let guide = [
        (#"\d"#, "One decimal digit"), (#"\w"#, "A word character"), (#"\s"#, "Whitespace"),
        (#"\b"#, "A word boundary"), (".", "One character except a line break"),
        ("[a-z]", "A lowercase letter from a to z"), ("[^0-9]", "Anything except 0 through 9"),
        ("^", "Start of the text"), ("$", "End of the text or before its final line break"),
        ("*", "Zero or more times"), ("+", "One or more times"), ("?", "Zero or one time"),
        ("{2,4}", "Between 2 and 4 times"), ("(abc)", "Capture abc as a group"),
        ("(?:abc)", "Group abc without capturing"), ("a|b", "Either a or b"),
        (#"\1"#, "Repeat the text captured by group 1"), ("(?=abc)", "Require abc next without consuming it")
    ]
    init(_ item: Experiment) {
        let simple = Dictionary(uniqueKeysWithValues: Self.guide)
        let escapes = [#"\D"#: "A non-digit", #"\W"#: "A non-word character", #"\S"#: "A non-whitespace character",
                       #"\B"#: "No word boundary here", #"\n"#: "Line feed", #"\t"#: "Tab", #"\r"#: "Carriage return",
                       #"\A"#: "Start of input", #"\Z"#: "End of input or before the final line break", #"\z"#: "Absolute end of input",
                       #"\R"#: "Any line break", #"\X"#: "One grapheme cluster", #"\G"#: "End of the previous match"]
        var rest = item.pattern[...]
        var group = 0
        var extended = false
        var scopes = [(Bool, Bool, Bool)]()
        var lines = item.flags.contains(.lines), dot = item.flags.contains(.dot)
        let specials = "\\[]().^$|*+?{}"
        while let ch = rest.first {
            let before = rest
            rest.removeFirst()
            func eat(_ end: Character) {
                if let i = rest.firstIndex(of: end) { rest = rest[rest.index(after: i)...] }
                else { rest = rest.suffix(0) }
            }
            func token() -> String { String(before[..<rest.startIndex]) }
            var why = simple[String(ch)] ?? "Literal character"
            switch ch {
            case "#" where extended:
                rest = rest.drop(while: { !$0.isNewline })
                why = "Comment"
            case "\\":
                if let code = rest.popFirst() {
                    if code == "Q" {
                        if let end = rest.range(of: #"\E"#) { rest = rest[end.upperBound...] }
                        else { rest = rest.suffix(0) }
                        why = "Read the enclosed text literally"
                    } else if code.isNumber && code != "0" {
                        why = "Repeat group \(code)"
                    } else if "pPxN".contains(code), rest.first == "{" {
                        eat("}")
                        why = code == "P" ? "Exclude this Unicode property" : "Match this Unicode character or property"
                    } else if code == "k", rest.first == "<" {
                        eat(">")
                        why = "Repeat this named capture"
                    } else if "xuU".contains(code) {
                        rest = rest.dropFirst(code == "x" ? 2 : code == "u" ? 4 : 8)
                        why = "Character with this hexadecimal code"
                    } else {
                        why = simple[token()] ?? escapes[token()] ?? (code.isLetter ? "Special escape" : "Literal \(code)")
                    }
                } else { why = "Incomplete escape" }
            case "[":
                var depth = 1
                while let next = rest.popFirst() {
                    if next == "\\" { _ = rest.popFirst() }
                    else if next == "[" { depth += 1 }
                    else if next == "]" { depth -= 1; if depth == 0 { break } }
                }
                let set = token()
                let content = String(set.dropFirst().dropLast())
                if let meaning = simple[set] { why = meaning }
                else if content.count == 3, content.dropFirst().first == "-" {
                    why = "One character from \(content.prefix(1)) to \(content.suffix(1))"
                } else { why = set.hasPrefix("[^") ? "One character outside this set" : "One character in this set" }
            case "(":
                scopes.append((extended, lines, dot))
                let types = [("?:","Group without capturing"), ("?=","Require the following text ahead"),
                             ("?!","Reject the following text ahead"), ("?<=","Require this before the current position"),
                             ("?<!","Reject this before the current position"), ("?>","Group without backtracking")]
                if let pair = types.first(where: { rest.hasPrefix($0.0) }) {
                    rest = rest.dropFirst(pair.0.count)
                    why = pair.1
                } else if rest.hasPrefix("?<") {
                    group += 1
                    eat(">")
                    let name = String(token().dropFirst(3).dropLast())
                    names[group] = name
                    why = "Start capture \(group) named \(name)"
                } else if rest.hasPrefix("?#") {
                    eat(")")
                    scopes.removeLast()
                    why = "Comment"
                } else if rest.first == "?" {
                    rest.removeFirst()
                    var enabled = true
                    while let f = rest.first, "imsxuwd-".contains(f) {
                        if f == "-" { enabled = false }
                        if f == "x" { extended = enabled }
                        if f == "m" { lines = enabled }
                        if f == "s" { dot = enabled }
                        rest.removeFirst()
                    }
                    if rest.first == ")" { scopes.removeLast(); rest.removeFirst() }
                    else if rest.first == ":" { rest.removeFirst() }
                    why = "Change matching flags"
                } else { group += 1; why = "Start capture \(group)" }
            case ")":
                if let old = scopes.popLast() { (extended, lines, dot) = old }
                why = "End group"
            case "|": why = "Or try the next alternative"
            case "." where dot: why = "One character, including a line break"
            case "^" where lines: why = "Start of a line"
            case "$" where lines: why = "End of a line"
            case "*", "+", "?", "{":
                if ch == "{" {
                    eat("}")
                    let numbers = token().dropFirst().dropLast().split(separator: ",", omittingEmptySubsequences: false)
                    if let low = numbers.first {
                        if numbers.count == 2 { why = numbers[1].isEmpty ? "At least \(low) times" : "From \(low) to \(numbers[1]) times" }
                        else { why = "Exactly \(low) times" }
                    }
                }
                if rest.first == "?" { why += ", as few as possible"; rest.removeFirst() }
                else if rest.first == "+" { why += ", without backtracking"; rest.removeFirst() }
            case "^", "$", ".": break
            default:
                rest = rest.drop(while: { !specials.contains($0) && (!extended || (!$0.isWhitespace && $0 != "#")) && !(extended && ch.isWhitespace) })
                why = extended && ch.isWhitespace ? "Ignored space" : "Literal text"
            }
            rows.append((token(), why))
        }
    }
}
