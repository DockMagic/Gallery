import Foundation
import Network

enum Kind: String, CaseIterable, Codable {
    case A, AAAA, CNAME, MX, TXT, NS

    var code: Int {
        switch self {
        case .A: 1
        case .AAAA: 28
        case .CNAME: 5
        case .MX: 15
        case .TXT: 16
        case .NS: 2
        }
    }

    var hint: String {
        switch self {
        case .A: "IPv4 address"
        case .AAAA: "IPv6 address"
        case .CNAME, .NS: "Fully qualified hostname"
        case .TXT: "Exact text, including letter case"
        case .MX: "Mail host, optionally preceded by its priority"
        }
    }

    func normalized(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, input.utf8.count <= 65535, !input.contains("\0") else { return nil }
        switch self {
        case .A:
            let parts = value.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count == 4, parts.allSatisfy({ part in
                guard let byte = UInt8(part) else { return false }
                return String(byte) == part
            }) else { return nil }
            return value
        case .AAAA:
            guard value.contains(":"), !value.contains("%"), let ip = IPv6Address(value) else { return nil }
            return ip.debugDescription
        case .CNAME, .NS:
            return DNS.host(value)
        case .TXT:
            return value.first == "\"" && value.last == "\"" ? Self.joinChunks(value) : value
        case .MX:
            let parts = value.split(whereSeparator: { $0.isWhitespace })
            if parts.count == 1 { return DNS.host(value) }
            guard parts.count == 2, parts[0].allSatisfy({ $0.isNumber }), let p = UInt16(parts[0]) else { return nil }
            if parts[1] == ".", p == 0 { return "0 ." }
            guard let host = DNS.host(String(parts[1])) else { return nil }
            return "\(p) \(host)"
        }
    }

    static func joinChunks(_ text: String) -> String {
        var result = ""
        var inside = false
        var escaping = false
        for character in text {
            if escaping { result.append(character); escaping = false }
            else if character == "\"" { inside.toggle() }
            else if inside && character == "\\" { escaping = true }
            else if inside { result.append(character) }
            else if !character.isWhitespace { return text }
        }
        return inside || escaping ? text : result
    }
}

struct Target: Codable, Equatable, Hashable {
    var host: String
    var kind: Kind
    var expected: String
    var editValue: String {
        guard kind == .TXT, kind.normalized(expected) != expected else { return expected }
        let escaped = expected.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
    var query: String { "https://dns.google/resolve?name=\(host)&type=\(kind.rawValue)" }
    func accepts(_ value: String) -> Bool {
        if kind == .MX, !expected.contains(" ") { return value.hasSuffix(" " + expected) }
        return expected.utf8.elementsEqual(value.utf8)
    }
}

struct Draft: Codable, Equatable {
    var id: UUID?
    var host = ""
    var kind = Kind.A
    var value = ""

    var target: Target? {
        guard let host = DNS.host(host), let expected = kind.normalized(value) else { return nil }
        return Target(host: host, kind: kind, expected: expected)
    }

    var issue: String? {
        if DNS.host(host) == nil { return "Enter a valid host without a scheme or path. Use Punycode for international names." }
        if kind.normalized(value) == nil { return "Check the expected value. " + kind.hint + " required." }
        return nil
    }
}

struct Answer: Codable, Equatable {
    var values: [String]
    var ttl: Int?
    var missing: Bool = false
    var lines: String {
        if missing { return "Name not found" }
        if values.isEmpty { return "No record of this type" }
        return values.map { $0.isEmpty ? "\"\"" : $0 }.joined(separator: "\n")
    }
    func sameData(_ other: Answer) -> Bool {
        missing == other.missing && values.count == other.values.count &&
        zip(values, other.values).allSatisfy { $0.utf8.elementsEqual($1.utf8) }
    }
}

enum DNS {
    static func host(_ input: String) -> String? {
        var h = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.last == "." { h.removeLast() }
        guard (1...253).contains(h.utf8.count), h.utf8.allSatisfy({ $0 < 128 }) else { return nil }
        for part in h.split(separator: ".", omittingEmptySubsequences: false) {
            guard (1...63).contains(part.count), part.first != "-", part.last != "-",
                  part.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
        }
        return h.lowercased()
    }

    struct Row: Decodable {
        let name: String
        let type: Int
        let TTL: Int
        let data: String
    }
    struct Packet: Decodable {
        let Status: Int
        let TC: Bool?
        let Answer: [Row]?
        let Authority: [Row]?
    }
    enum Issue: Error { case invalid, refused }

    static func parse(_ text: String, for target: Target) throws -> Answer {
        let packet = try JSONDecoder().decode(Packet.self, from: Data(text.utf8))
        guard packet.TC != true else { throw Issue.invalid }
        guard packet.Status == 0 || packet.Status == 3 else { throw Issue.refused }
        let rows = packet.Answer ?? []
        var owner = target.host
        if target.kind != .CNAME {
            var aliases: [String:String] = [:]
            for row in rows where row.type == 5 {
                if let from = host(row.name), let to = host(row.data) { aliases[from] = to }
            }
            var visited = Set<String>()
            while let next = aliases[owner] {
                guard visited.insert(owner).inserted else { throw Issue.invalid }
                owner = next
            }
        }
        var values: [String] = []
        var ttl: Int?
        if packet.Status == 0 {
            for row in rows where row.type == target.kind.code && host(row.name) == owner {
                guard (0...2147483647).contains(row.TTL) else { throw Issue.invalid }
                if target.kind == .TXT {
                    values.append(Kind.joinChunks(row.data))
                } else if let value = target.kind.normalized(row.data), target.kind != .MX || value.contains(" ") {
                    values.append(value)
                } else { throw Issue.invalid }
                ttl = min(ttl ?? row.TTL, row.TTL)
            }
        }
        if values.isEmpty, let soa = packet.Authority?.first(where: { $0.type == 6 }),
           let last = soa.data.split(whereSeparator: { $0.isWhitespace }).last,
           let minimum = Int(last), minimum >= 0, (0...2147483647).contains(soa.TTL) {
            ttl = min(soa.TTL, minimum)
        }
        values.sort { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        return Answer(values: values, ttl: ttl, missing: packet.Status == 3)
    }
}
