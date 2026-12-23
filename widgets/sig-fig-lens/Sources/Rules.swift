import Foundation
import DockMagicKit
import SwiftUI

enum Rule: String {
    case digit = "Nonzero\ncounts"
    case inner = "Between\ncounts"
    case end = "Decimal tail\ncounts"
    case lead = "Leading\nskip"
    case unsure = "Whole tail\nuncertain"
    case point = "Point"
    case sign = "Sign"
    case measured = "Known\nprecision"
    case filler = "Place\nholder"
    var counts: Bool { self == .digit || self == .inner || self == .end || self == .measured }
}
struct Reading {
    let value: String
    let rules: [Rule]
    let places: Int
    let digits: [Int]
    var count: Int { rules.filter(\.counts).count }
    var uncertain: Int { rules.filter { $0 == .unsure }.count }
    var label: String { uncertain == 0 ? String(count) : "\(count)–\(count + uncertain)" }
    init?(_ value: String, known: Int? = nil) {
        let chars = Array(value)
        let plain = chars.first == "-" ? Array(chars.dropFirst()) : chars
        guard plain.allSatisfy({ "0123456789.".contains($0) }), plain.filter({$0 == "."}).count <= 1 else {return nil}
        let nums = plain.compactMap(\.wholeNumberValue)
        guard !nums.isEmpty else {return nil}
        self.value = value
        digits = nums
        let dot = chars.firstIndex(of: ".")
        places = dot.map { chars.count - $0 - 1 } ?? 0
        let first = chars.firstIndex { "123456789".contains($0) }
        let last = chars.lastIndex { "123456789".contains($0) } ?? -1
        rules = chars.indices.map { i in
            if chars[i] == "." { return .point }
            if chars[i] == "-" { return .sign }
            if chars[i] != "0" { return .digit }
            guard let first else {
                if let dot, i > dot { return .end }
                return i == chars.count-1 ? .measured : .lead
            }
            if i < first { return .lead }
            if i < last { return .inner }
            if let known { return i-first < known ? .measured : .filler }
            return dot == nil ? .unsure : .end
        }
    }
}
struct Work {
    static func normalize(_ text:String) -> String? {
        guard text.contains(",") else { return text }
        let unsigned = text.hasPrefix("-") ? String(text.dropFirst()) : text
        let parts = unsigned.components(separatedBy:".")
        let groups = (parts.first ?? "").components(separatedBy:",")
        guard parts.count <= 2, groups.count > 1,
              (1...3).contains(groups.first?.count ?? 0),
              groups.dropFirst().allSatisfy({$0.count == 3}),
              groups.allSatisfy({$0.allSatisfy(\.isNumber)}),
              !parts.dropFirst().contains(where:{$0.contains(",")}) else {return nil}
        return text.replacingOccurrences(of:",",with:"")
    }
    var scientific: String? {
        guard terms.count > 1, let a = answer, a.places == 0,
              a.value.count > 1, a.value.last == "0" else {return nil}
        var coefficient = String(a.value.prefix(a.count))
        if coefficient.count > 1 { coefficient.insert(".",at:coefficient.index(after:coefficient.startIndex)) }
        let superscripts = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        let power = String(a.value.count-1).compactMap(\.wholeNumberValue).map {superscripts[$0]}
        return coefficient + " × 10" + String(power)
    }
    var terms = [Reading]()
    var answer: Reading?
    var note = ""
    var issue = ""
    var product = false
    init(_ source: String) {
        guard source.utf8.count <= 512 else { issue = "Use up to 512 bytes per expression."; return }
        let s = source.lowercased().replacingOccurrences(of:"x",with:"*").replacingOccurrences(of:"×",with:"*")
        product = s.contains("*")
        let parts = s.components(separatedBy: product ? "*" : "+")
        for part in parts {
            guard let text = Self.normalize(part.trimmingCharacters(in:.whitespacesAndNewlines)) else {
                issue = "Use commas only to group thousands and a point for decimals."; return
            }
            if let term = Reading(text) { terms.append(term) }
        }
        guard terms.count == parts.count, parts.count <= 16 else {
            issue = "Enter a number, a sum or a product with up to 16 terms."; return
        }
        if terms.count == 1 { answer = terms.first; return }
        guard !s.contains("-") else { issue = "Use positive terms for calculations."; return }
        let low = terms.map(\.count).min() ?? 1
        if product ? terms.map({$0.count+$0.uncertain}).min() != low : terms.contains(where:{$0.uncertain > 0}) {
            issue = "Ambiguous " + (product ? "product" : "sum") + ". Check the precision first. Add a decimal point only if all trailing zeros count."; return
        }
        let scale = product ? terms.reduce(0){$0+$1.places} : terms.map(\.places).max() ?? 0
        var a = [product ? 1 : 0]
        for t in terms {
            let b = Array(t.digits.reversed())
            let shift = product ? 0 : scale-t.places
            var out = Array(repeating:0,count:a.count+b.count+shift+1)
            if product {
                for i in a.indices { for j in b.indices { out[i+j] += a[i]*b[j] } }
            } else {
                for i in a.indices { out[i] += a[i] }
                for j in b.indices { out[j+shift] += b[j] }
            }
            for i in 0..<(out.count-1) { out[i+1] += out[i]/10; out[i] %= 10 }
            while out.count > 1 && out.last == 0 { out.removeLast() }
            a = out
        }
        let places = terms.map(\.places).min() ?? 0
        let cut = product ? max(0,a.count-low) : scale-places
        if cut > 0 {
            while a.count <= cut { a.append(0) }
            let up = a[cut-1] >= 5
            for i in 0..<cut { a[i] = 0 }
            if up {
                a.append(0)
                var i = cut
                while a[i] == 9 { a[i] = 0; i += 1 }
                a[i] += 1
                if a.last == 0 { a.removeLast() }
            }
        }
        let p = product ? (a == [0] ? low : max(0,scale+low-a.count)) : places
        var str = String(a.reversed().map(String.init).joined().dropLast(max(0,scale-p)))
        str = String(repeating:"0",count:max(0,p+1-str.count))+str
        if p > 0 { str.insert(".",at:str.index(str.endIndex,offsetBy:-p)) }
        answer = Reading(str,known: p == 0 ? (product ? low : str.count) : nil)
        note = product ? "Fewest significant figures · \(low)" : "Fewest decimal places · \(places)"
    }
}
struct Sheet: Codable, Equatable {
    var input = ""
    var quiz = false
    var index = 0
    var score = 0
    var guess = ""
    var checked = false
    static let round = [0,1,3,4,5,6,7,8,9,10]
    var order = Sheet.round.shuffled()
    static let problems = ["0.00450","107.02","4.00","1200.","0.090","12.11 + 18.0 + 1.013","2.5 × 3.42","0.003 + 2.10","3.20 × 2.0","5.01 × 1.1","1200"]
    var question: String { Self.problems[order[index]] }
    var key: String {
        let w = Work(question)
        return w.terms.count == 1 ? w.answer?.label ?? "" : w.answer?.value ?? ""
    }
    var correct: Bool {
        let response = guess.trimmingCharacters(in:.whitespaces).lowercased()
        if key.contains("–") {
            return response == "ambiguous" || response.replacingOccurrences(of:" ",with:"").replacingOccurrences(of:"-",with:"–") == key
        }
        return Work.normalize(response) == key
    }
    mutating func advance() {
        if !checked {
            guard !guess.trimmingCharacters(in:.whitespaces).isEmpty else { return }
            checked = true
            if correct {score += 1}
        } else {
            if index == 9 { index = 0; score = 0; order = Sheet.round.shuffled() } else { index += 1 }
            checked = false; guess = ""
        }
    }
    static func decode(_ raw:String?) throws -> Sheet {
        guard let raw else { return Sheet() }
        let data = Data(raw.utf8)
        if let legacy = try? JSONDecoder().decode([String:String].self,from:data),
           legacy.count == 1, let input = legacy["input"] { return Sheet(input:input) }
        let s = try JSONDecoder().decode(Sheet.self,from:data)
        guard [Self.round,Array(0..<10)].contains(s.order.sorted()), (0..<10).contains(s.index), (0...10).contains(s.score) else {throw CocoaError(.fileReadCorruptFile)}
        return s
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
}
@MainActor final class Book: ObservableObject {
    static let shared = Book()
    @Published var page = Sheet() { didSet { save() } }
    @Published var ready = false
    @Published var failed = false
    private var writing = false
    init() { Task { await read() } }
    func read() async {
        guard !ready else { save(); return }
        failed = false
        do { page = try Sheet.decode(try await DM.storageGet("sheet")); ready = true }
        catch { failed = true }
    }
    func save() {
        guard ready, !writing else {return}
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let current = page
                    try await DM.storageSet("sheet",try current.encoded())
                    failed = false
                    if current == page { break }
                }
            } catch { failed = true }
        }
    }
}
