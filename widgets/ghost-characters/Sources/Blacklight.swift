import Foundation

struct GhostFix {
    let tag: String
    let replacement: String

    var action: String {
        switch replacement {
        case "": return "Remove"
        case " ": return "Use space"
        default: return "Use \(replacement)"
        }
    }
}

struct Blacklight {
    static let limit = 65_536
    let id = UUID()
    let points: [Unicode.Scalar]
    let characters: Int
    let bytes: Int
    let ghosts: [Int]
    let fixes: [Int: GhostFix]
    var ghostCountLabel: String {
        String(ghosts.count) + (ghosts.count == 1 ? " ghost" : " ghosts")
    }

    // Only propose substitutions within a word that also has a Latin letter.
    private static let lookalikes: [Unicode.Scalar: String] = [
        "А":"A","В":"B","С":"C","Е":"E","Н":"H","І":"I","Ј":"J","К":"K","М":"M",
        "О":"O","Р":"P","Ѕ":"S","Т":"T","Х":"X","У":"Y","Ү":"Y","Ԍ":"G","Ԛ":"Q",
        "а":"a","с":"c","е":"e","і":"i","ј":"j","о":"o","р":"p","ѕ":"s","х":"x",
        "у":"y","һ":"h","ԁ":"d","ԛ":"q","ӏ":"l","ѵ":"v","ԝ":"w","к":"k","м":"m",
        "т":"t","в":"b","н":"h","г":"r","Ь":"b","Ԝ":"W","Ӏ":"I",
        "Α":"A","Β":"B","Ε":"E","Ζ":"Z","Η":"H","Ι":"I","Κ":"K","Μ":"M","Ν":"N",
        "Ο":"O","Ρ":"P","Τ":"T","Υ":"Y","Χ":"X","Ϲ":"C","Ϝ":"F","Ϻ":"M",
        "α":"a","β":"b","ε":"e","ι":"i","κ":"k","ν":"v","ο":"o","ρ":"p","τ":"t",
        "υ":"u","χ":"x","ϲ":"c","ϳ":"j","γ":"y","σ":"o","ϱ":"p","ϐ":"b"
    ]

    static func direct(_ s: Unicode.Scalar) -> GhostFix? {
        func fix(_ tag: String, _ replacement: String = "") -> GhostFix {
            GhostFix(tag: tag, replacement: replacement)
        }
        switch s.value {
        case 0x20...0x7E: return nil
        case 9: return fix("TAB", " ")
        case 10: return fix("LF")
        case 13: return fix("CR")
        case 0x85: return fix("NEL")
        case 0x2028: return fix("LS")
        case 0x2029: return fix("PS")
        case 0xA0: return fix("NBSP", " ")
        case 0x202F: return fix("NNBSP", " ")
        case 0xFEFF: return fix("BOM")
        case 0x200B: return fix("ZWSP")
        case 0x200C: return fix("ZWNJ")
        case 0x200D: return fix("ZWJ")
        case 0x2060: return fix("WJ")
        case 0xAD: return fix("SHY")
        case 0x61C: return fix("ALM")
        case 0x200E: return fix("LRM")
        case 0x200F: return fix("RLM")
        case 0x202A...0x202E, 0x2066...0x2069: return fix("BIDI")
        case 0x2018...0x201B: return fix(String(s), "'")
        case 0x201C...0x201F: return fix(String(s), "\"")
        case 0x034F, 0x115F, 0x1160, 0x3164, 0xFFA0, 0x2800: return fix("BLANK")
        default:
            switch s.properties.generalCategory {
            case .spaceSeparator: return fix("SPACE", " ")
            case .control: return fix("CTRL")
            case .format: return fix("FMT")
            default: return nil
            }
        }
    }

    init?(_ text: String) {
        guard text.utf8.count <= Self.limit else { return nil }
        points = Array(text.unicodeScalars)
        characters = text.count
        bytes = text.utf8.count
        var changes = [Int: GhostFix]()
        var pending = [(Int, GhostFix)]()
        var latin = false
        for (i, s) in points.enumerated() {
            let p = s.properties
            if let fix = Self.direct(s) {
                changes[i] = fix
                if p.generalCategory == .format || s.value == 0x34F { continue }
            } else if p.isAlphabetic {
                if s.isASCII || p.name?.hasPrefix("LATIN ") == true {
                    if !latin {
                        for (j, fix) in pending { changes[j] = fix }
                        pending.removeAll(keepingCapacity: true)
                    }
                    latin = true
                } else if let replacement = Self.lookalikes[s] {
                    let fix = GhostFix(tag: String(s), replacement: replacement)
                    if latin { changes[i] = fix } else { pending.append((i, fix)) }
                }
                continue
            } else if p.generalCategory == .nonspacingMark || p.generalCategory == .decimalNumber {
                continue
            }
            latin = false
            pending.removeAll(keepingCapacity: true)
        }
        fixes = changes
        ghosts = points.indices.filter { changes[$0] != nil }
    }

    func cleaned(skipping: Set<Int>) -> String {
        var result = ""
        result.reserveCapacity(bytes)
        for (i, scalar) in points.enumerated() {
            if let fix = fixes[i], !skipping.contains(i) {
                result.append(fix.replacement)
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    static func code(_ s: Unicode.Scalar) -> String {
        String(format: "U+%04X", s.value)
    }

    static func hex(_ s: Unicode.Scalar) -> String {
        s.utf8.map { String(format: "%02X", $0) }.joined(separator: " ")
    }

    private static let c0 = [
        "NULL", "START OF HEADING", "START OF TEXT", "END OF TEXT", "END OF TRANSMISSION",
        "ENQUIRY", "ACKNOWLEDGE", "ALERT", "BACKSPACE", "CHARACTER TABULATION", "LINE FEED",
        "LINE TABULATION", "FORM FEED", "CARRIAGE RETURN", "SHIFT OUT", "SHIFT IN",
        "DATA LINK ESCAPE", "DEVICE CONTROL ONE", "DEVICE CONTROL TWO", "DEVICE CONTROL THREE",
        "DEVICE CONTROL FOUR", "NEGATIVE ACKNOWLEDGE", "SYNCHRONOUS IDLE", "END OF TRANSMISSION BLOCK",
        "CANCEL", "END OF MEDIUM", "SUBSTITUTE", "ESCAPE", "INFORMATION SEPARATOR FOUR",
        "INFORMATION SEPARATOR THREE", "INFORMATION SEPARATOR TWO", "INFORMATION SEPARATOR ONE"
    ]
    private static let c1 = [
        "PADDING CHARACTER", "HIGH OCTET PRESET", "BREAK PERMITTED HERE", "NO BREAK HERE",
        "INDEX", "NEXT LINE", "START OF SELECTED AREA", "END OF SELECTED AREA",
        "CHARACTER TABULATION SET", "CHARACTER TABULATION WITH JUSTIFICATION", "LINE TABULATION SET",
        "PARTIAL LINE FORWARD", "PARTIAL LINE BACKWARD", "REVERSE LINE FEED", "SINGLE SHIFT TWO",
        "SINGLE SHIFT THREE", "DEVICE CONTROL STRING", "PRIVATE USE ONE", "PRIVATE USE TWO",
        "SET TRANSMIT STATE", "CANCEL CHARACTER", "MESSAGE WAITING", "START OF GUARDED AREA",
        "END OF GUARDED AREA", "START OF STRING", "SINGLE GRAPHIC CHARACTER INTRODUCER",
        "SINGLE CHARACTER INTRODUCER", "CONTROL SEQUENCE INTRODUCER", "STRING TERMINATOR",
        "OPERATING SYSTEM COMMAND", "PRIVACY MESSAGE", "APPLICATION PROGRAM COMMAND"
    ]
    static func name(_ s: Unicode.Scalar) -> String {
        switch s.value {
        case 0...31: return c0[Int(s.value)]
        case 127: return "DELETE"
        case 128...159: return c1[Int(s.value) - 128]
        case 0xFEFF: return "ZERO WIDTH NO-BREAK SPACE (BOM)"
        default:
            if let name = s.properties.name ?? s.properties.nameAlias { return name }
            switch s.properties.generalCategory {
            case .control: return "CONTROL CHARACTER"
            case .privateUse: return "PRIVATE USE"
            default: return "UNASSIGNED"
            }
        }
    }

    func label(_ index: Int) -> String {
        if let fix = fixes[index] { return fix.tag }
        let s = points[index]
        if s == " " { return "␣" }
        if s.properties.isDefaultIgnorableCodePoint { return "VAR" }
        if s.properties.generalCategory == .nonspacingMark { return "◌" + String(s) }
        return String(s)
    }
}

// Store exactly one draft. Encoding its bytes preserves even decomposed text and a leading BOM.
struct GhostDraft: Equatable {
    let text: String
    let checked: Date?
    var skipped: Set<Int>
    static let empty = GhostDraft(text: "", checked: nil)

    init(text: String, checked: Date?, skipped: Set<Int>? = nil) {
        self.text = text
        self.checked = checked
        if let skipped {
            self.skipped = skipped
        } else {
            // Positions refer to scalars, so both halves of CRLF are kept.
            self.skipped = Set(text.unicodeScalars.enumerated().compactMap { i, s in
                switch s.value {
                case 0x0A...0x0D, 0x85, 0x2028, 0x2029: return i
                default: return nil
                }
            })
        }
    }
    private struct Record: Codable {
        let version: Int
        let bytes: Data
        let checked: Date?
        let keep: Data?
    }
    enum Failure: Error { case invalid }
    func encode() throws -> String {
        guard text.utf8.count <= Blacklight.limit else { throw Failure.invalid }
        // One bit per scalar keeps even a fully deselected list small.
        let count = text.unicodeScalars.count
        var bits = Data(count: (count + 7) / 8)
        for position in skipped where (0..<count).contains(position) {
            bits[position / 8] |= 1 << (position % 8)
        }
        let record = Record(version: 2, bytes: Data(text.utf8), checked: checked, keep: bits)
        let data = try JSONEncoder().encode(record)
        return String(decoding: data, as: UTF8.self)
    }
    static func read(_ value: String?) throws -> GhostDraft {
        guard let value, !value.isEmpty else { return .empty }
        guard value.utf8.count <= 512_000 else { throw Failure.invalid }
        let data = Data(value.utf8)
        let decoder = JSONDecoder()
        if let old = try? decoder.decode(String.self, from: data), old.utf8.count <= Blacklight.limit {
            return GhostDraft(text: old, checked: nil)
        }
        let r = try decoder.decode(Record.self, from: data)
        guard r.version == 1 || (r.version == 2 && r.keep != nil),
              r.bytes.count <= Blacklight.limit,
              let text = String(bytes: r.bytes, encoding: .utf8),
              abs(r.checked?.timeIntervalSince1970 ?? 0) < 253402300800 else { throw Failure.invalid }
        // Version 1 selected newline removals automatically. Retain its Keep
        // choices and protect line endings until the user explicitly opts in.
        var draft = GhostDraft(text: text, checked: r.checked, skipped: r.version == 1 ? nil : [])
        if let bits = r.keep {
            let count = text.unicodeScalars.count
            guard bits.count == (count + 7) / 8 else { throw Failure.invalid }
            for i in 0..<count where bits[i / 8] & (1 << (i % 8)) != 0 {
                draft.skipped.insert(i)
            }
        }
        return draft
    }
}
