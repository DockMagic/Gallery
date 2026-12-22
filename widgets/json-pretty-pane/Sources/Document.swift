import Foundation

struct Issue: Error {
    let line: Int
    let column: Int
    let offset: Int   // UTF-16, for the editor
    let message: String
    var limit = false
}

struct Branch: Identifiable {
    enum Kind { case object, array, string, number, boolean, null }
    let id: Int
    let parent: Int?
    let key: String?
    let index: Int
    let depth: Int
    let kind: Kind
    var end: Int
    var count = 0
    var compact: Range<Int>
    var scalar = ""
    var last = false
    var group: Bool { kind == .object || kind == .array }
    var label: String { key ?? (parent == nil ? "Root" : "[\(index)]") }
    var display: String {
        switch kind {
        case .object: return "{ \(count) }"
        case .array: return "[ \(count) ]"
        case .string: return "\"\(scalar)\""
        default: return scalar
        }
    }
}

struct Document {
    var nodes = [Branch]()
    var pretty = ""
    var packed = [UInt8]()
    var keys = 0
    var issue: Issue?
    var valid: Bool { !nodes.isEmpty && issue == nil }
    var mini: String { String(decoding: packed, as: UTF8.self) }

    func path(_ node: Branch) -> String {
        var parts = [String]()
        var current = node
        while let parent = current.parent {
            if let key = current.key {
                if let first = key.utf8.first, !(48...57).contains(first), !key.isEmpty,
                   key.utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 95 }) {
                    parts.append("." + key)
                } else {
                    let data = try? JSONEncoder().encode(key)
                    parts.append("[" + String(decoding: data ?? Data(), as: UTF8.self) + "]")
                }
            } else { parts.append(current.label) }
            current = nodes[parent]
        }
        return "$" + parts.reversed().joined()
    }
    func value(_ node: Branch) -> String {
        node.group ? String(decoding: packed[node.compact], as: UTF8.self) : node.scalar
    }
    func rows(closed: Set<Int>, query: String) -> [Int] {
        if !query.isEmpty {
            var visible = Set<Int>()
            for n in nodes where n.label.localizedCaseInsensitiveContains(query) || n.scalar.localizedCaseInsensitiveContains(query) {
                var id: Int? = n.id
                while let i = id, visible.insert(i).inserted { id = nodes[i].parent }
            }
            return nodes.indices.filter { visible.contains($0) }
        }
        var i = 0
        var result = [Int]()
        while i < nodes.count {
            result.append(i)
            i = closed.contains(i) ? nodes[i].end : i + 1
        }
        return result
    }

    static func read(_ source: String) -> Document {
        if source.utf8.count > 4_000_000 {
            return Document(issue: Issue(line: 1, column: 1, offset: 0, message: "Input exceeds 4 MB", limit: true))
        }
        var parser = Reader(bytes: Array(source.utf8))
        do {
            parser.space()
            if parser.here == nil { return Document() }
            try parser.value(parent: nil, key: nil, index: 0, depth: 0)
            parser.space()
            if parser.here != nil { throw parser.problem("Extra text after the JSON value") }
            parser.doc.nodes[0].last = true
            return parser.doc
        } catch let issue as Issue { return Document(issue: issue) }
        catch { return Document(issue: parser.problem("Invalid JSON")) }
    }
}

// Keep the source tokens intact, including escapes, repeated members and arbitrary-precision numbers.
private struct Reader {
    let bytes: [UInt8]
    var i = 0
    var doc = Document()
    var here: UInt8? { i < bytes.count ? bytes[i] : nil }
    func problem(_ message: String, limit: Bool = false) -> Issue {
        let prefix = String(decoding: bytes[..<i], as: UTF8.self)
        let lines = prefix.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" || $0 == "\r" })
        return Issue(line: lines.count, column: (lines.last?.count ?? 0) + 1, offset: prefix.utf16.count, message: message, limit: limit)
    }
    mutating func space() {
        while let b = here, b == 32 || b == 9 || b == 10 || b == 13 { i += 1 }
    }
    mutating func emit(_ range: Range<Int>) {
        doc.packed.append(contentsOf: bytes[range])
        doc.pretty += String(decoding: bytes[range], as: UTF8.self)
    }
    mutating func punctuation() {
        emit(i..<i+1)
        i += 1
        space()
    }
    mutating func newline(_ depth: Int) {
        doc.pretty += "\n" + String(repeating: "  ", count: depth)
    }
    mutating func string() throws -> String {
        let start = i
        i += 1
        var escaped = false
        while let b = here {
            if b == 34 {
                i += 1
                emit(start..<i)
                if !escaped { return String(decoding: bytes[start+1..<i-1], as: UTF8.self) }
                guard let s = try? JSONDecoder().decode(String.self, from: Data(bytes[start..<i])) else {
                    i = start
                    throw problem("Invalid Unicode escape pair")
                }
                return s
            }
            if b < 32 { throw problem("Escape control characters inside strings") }
            if b == 92 {
                escaped = true
                i += 1
                guard let escape = here else { throw problem("Incomplete escape") }
                if escape == 117 {
                    for _ in 0..<4 {
                        i += 1
                        guard let x = here, (48...57).contains(x) || (65...70).contains(x) || (97...102).contains(x) else {
                            throw problem("Expected a hexadecimal digit")
                        }
                    }
                } else if ![34,47,92,98,102,110,114,116].contains(escape) { throw problem("Unknown escape") }
            }
            i += 1
        }
        throw problem("Missing closing quote")
    }
    var digit: Bool { here.map { (48...57).contains($0) } ?? false }
    mutating func digits() throws {
        if !digit { throw problem("Expected a digit") }
        while digit { i += 1 }
    }
    mutating func atom(_ kind: Branch.Kind) throws -> String {
        let start = i
        if kind == .number {
            if here == 45 { i += 1 }
            if here == 48 {
                i += 1
                if digit { throw problem("Unexpected leading zero") }
            } else { try digits() }
            if here == 46 { i += 1; try digits() }
            if here == 69 || here == 101 {
                i += 1
                if here == 43 || here == 45 { i += 1 }
                try digits()
            }
        } else {
            let word = here == 110 ? "null" : (here == 116 ? "true" : "false")
            for byte in word.utf8 {
                if here != byte { throw problem("Expected \(word)") }
                i += 1
            }
        }
        emit(start..<i)
        return String(decoding: bytes[start..<i], as: UTF8.self)
    }
    mutating func value(parent: Int?, key: String?, index: Int, depth: Int) throws {
        let id = doc.nodes.count
        guard depth <= 128, id < 50000 else { throw problem("Limit of 128 levels or 50,000 values reached", limit: true) }
        let kind: Branch.Kind
        switch here {
        case 123: kind = .object
        case 91: kind = .array
        case 34: kind = .string
        case 45, .some(48...57): kind = .number
        case 116, 102: kind = .boolean
        case 110: kind = .null
        default: throw problem("Expected a JSON value")
        }
        let start = doc.packed.count
        doc.nodes.append(Branch(id: id, parent: parent, key: key, index: index, depth: depth, kind: kind, end: id+1, compact: start..<start))
        if kind == .object || kind == .array {
            let object = kind == .object
            let close: UInt8 = object ? 125 : 93
            punctuation()
            var count = 0
            if here != close {
                while true {
                    newline(depth + 1)
                    var name: String?
                    if object {
                        guard here == 34 else { throw problem("Expected a double-quoted key") }
                        name = try string()
                        doc.keys += 1
                        space()
                        guard here == 58 else { throw problem("Missing colon after key") }
                        punctuation()
                        doc.pretty += " "
                    }
                    let child = doc.nodes.count
                    try value(parent: id, key: name, index: count, depth: depth + 1)
                    count += 1
                    space()
                    if here == close { doc.nodes[child].last = true; break }
                    guard here == 44 else { throw problem(object ? "Expected a comma or }" : "Expected a comma or ]") }
                    let comma = i
                    punctuation()
                    if here == close { i = comma; throw problem("Remove the trailing comma") }
                }
                newline(depth)
            }
            punctuation()
            doc.nodes[id].count = count
        } else {
            let scalar = kind == .string ? try string() : try atom(kind)
            doc.nodes[id].scalar = scalar
        }
        doc.nodes[id].end = doc.nodes.count
        doc.nodes[id].compact = start..<doc.packed.count
        if doc.pretty.utf8.count > 4_000_000 { throw problem("Formatted text exceeds 4 MB", limit: true) }
    }
}

extension Document {
    func trunks(_ node: Branch) -> Set<Int> {
        var lines = Set<Int>()
        var current = node
        while let parent = current.parent {
            current = nodes[parent]
            if !current.last && current.depth > 0 { lines.insert(current.depth-1) }
        }
        return lines
    }
}
