import Foundation
import DockMagicKit
import Combine

enum Format: String, CaseIterable {
    case base = "Base64", url = "URL", html = "HTML", hex = "Hex"

    struct Issue: Error { let message: String; init(_ s: String) { message = s } }

    func convert(_ text: String, decode: Bool) throws -> String {
        if text.isEmpty { return "" }
        if !decode {
            switch self {
            case .base: return Data(text.utf8).base64EncodedString()
            case .url:
                let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
                guard let s = text.addingPercentEncoding(withAllowedCharacters: safe) else { throw Issue("Unable to encode this text.") }
                return s
            case .html:
                let escape: [Unicode.Scalar:String] = ["&":"&amp;", "<":"&lt;", ">":"&gt;", "\"":"&quot;", "'":"&#39;"]
                var result = ""
                for u in text.unicodeScalars { result += escape[u] ?? String(u) }
                return result
            case .hex:
                let digits = Array("0123456789ABCDEF".utf8)
                var bytes = [UInt8]()
                for b in text.utf8 { bytes.append(digits[Int(b >> 4)]); bytes.append(digits[Int(b & 15)]) }
                return String(decoding: bytes, as: UTF8.self)
            }
        }
        let data: Data
        switch self {
        case .base:
            var s = text.filter { !$0.isWhitespace }
            if !s.contains("=") { s += String(repeating: "=", count: (4 - s.utf8.count % 4) % 4) }
            guard !s.isEmpty, let d = Data(base64Encoded: s), d.base64EncodedString() == s else {
                throw Issue("Invalid Base64. Check the characters and padding.")
            }
            data = d
        case .hex:
            let s = text.filter { !$0.isWhitespace }
            guard !s.isEmpty, s.utf8.count % 2 == 0 else { throw Issue("Hex needs two digits per byte.") }
            var d = Data()
            for i in stride(from: 0, to: s.utf8.count, by: 2) {
                let start = s.utf8.index(s.utf8.startIndex, offsetBy: i)
                let pair = s.utf8[start...].prefix(2)
                guard pair.allSatisfy({ $0 != 43 && $0 != 45 }), let b = UInt8(String(decoding: pair, as: UTF8.self), radix: 16) else { throw Issue("Use hex digits 0–9 and A–F only.") }
                d.append(b)
            }
            data = d
        case .url:
            guard let s = text.removingPercentEncoding else { throw Issue("Invalid URL encoding. Check % escapes and UTF-8.") }
            return s
        case .html:
            var result = ""
            var rest = text[...]
            while let amp = rest.firstIndex(of: "&") {
                result += rest[..<amp]
                let tail = rest[amp...].dropFirst()
                guard let end = tail.firstIndex(of: ";") else { throw Issue("End each HTML entity with a semicolon.") }
                let name = String(tail[..<end])
                if name.hasPrefix("#") {
                    let hex = name.hasPrefix("#x") || name.hasPrefix("#X")
                    let digits = name.dropFirst(hex ? 2 : 1)
                    guard digits.first != "+", let n = UInt32(digits, radix: hex ? 16 : 10), n > 0, let u = Unicode.Scalar(n) else { throw Issue("Invalid HTML character number.") }
                    result.unicodeScalars.append(u)
                } else {
                    guard let entities else { throw Issue("HTML names are unavailable. Use numeric references instead.") }
                    guard let value = entities[name] else { throw Issue("Unknown HTML entity name.") }
                    result += value
                }
                rest = tail[end...].dropFirst()
            }
            return result + rest
        }
        guard let s = String(data: data, encoding: .utf8) else { throw Issue("Decoded bytes aren’t valid UTF-8 text.") }
        return s
    }
}

final class RingModel: ObservableObject {
    static let shared = RingModel()
    @Published var mode = Format.base
    @Published var decode = false
    @Published var input = ""
    @Published var turn = 0
    private var save: Task<Void,Never>?
    init() {
        Task { @MainActor in
            if let value = try? await DM.storageGet("ring.mode"), turn == 0, input.isEmpty {
                (mode, decode) = Self.settings(value)
            }
        }
    }
    static func settings(_ value: String) -> (Format,Bool) {
        (Format(rawValue: String(value.prefix(while: { $0 != ":" }))) ?? .base, value.hasSuffix(":decode"))
    }
    func select(_ format: Format, _ reverse: Bool) {
        mode = format
        decode = reverse
        turn += 1
        let value = format.rawValue + (reverse ? ":decode" : ":encode")
        let pending = save
        save = Task {
            await pending?.value
            try? await DM.storageSet("ring.mode", value)
        }
    }
}
