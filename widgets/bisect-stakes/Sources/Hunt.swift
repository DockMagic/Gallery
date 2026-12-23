import Foundation
import SwiftUI
import DockMagicKit

enum Verdict: String, Codable { case good, bad, skip }
struct Hunt: Codable, Equatable {
    var count = ""
    var names = ""
    var moves: [Verdict] = []
    var total: Int? {
        let s = count.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.allSatisfy({$0.isASCII && $0.isNumber}), let n = Int(s), n < Int.max else { return nil }
        return n+1
    }
    var lines: [String] {
        var a = names.split(omittingEmptySubsequences:false, whereSeparator: \.isNewline).map { $0.trimmingCharacters(in:.whitespaces) }
        while a.last == "" { a.removeLast() }
        return a
    }
    var valid: Bool { guard let total else {return false}; return lines.count <= total }
    func label(_ i:Int) -> String {
        let a = lines
        if a.indices.contains(i), !a[i].isEmpty { return a[i] }
        return i == total.map({$0-1}) ? "First bad" : "Build \(i+1)"
    }
    var range: Search? {
        guard valid, let total else {return nil}
        var s = Search(total)
        for move in moves {
            guard s.apply(move) else {return nil}
        }
        return s
    }
}
struct Search: Equatable {
    let total:Int
    var low = 0
    var high:Int
    var skipped = Set<Int>()
    // Consecutive skips cannot yield a closer test until a boundary changes.
    private var radius = 0
    init(_ n:Int){ total = n; high = n-1 }
    var remaining:Int { high-low+1 }
    var checks:Int { Int.bitWidth - (remaining-1).leadingZeroBitCount }
    var done:Bool { low == high }
    var middle:Int {low + (high-low)/2}
    var next:Int {
        if done {return low}
        for d in radius...skipped.count {
            if d < high-middle && !skipped.contains(middle+d) {return middle+d}
            if d <= middle-low && !skipped.contains(middle-d) {return middle-d}
        }
        return middle
    }
    var revisit:Bool {skipped.contains(next) && !done}
    mutating func apply(_ v:Verdict)->Bool {
        if done {return false}
        let i = next
        switch v {
        case .good: low = i+1
        case .bad: high = i
        case .skip:
            radius = abs(i-middle)
            return skipped.insert(i).inserted
        }
        radius = 0
        return true
    }
}
struct Book: Codable, Equatable {
    var hunt:Hunt?
    var draft:Hunt? = Hunt()
    func encoded()->String? {
        // Keep room for an editable draft alongside the original and its undo history.
        if let draft {
            guard let bytes = try? JSONEncoder().encode(draft), bytes.count <= 190000 else {return nil}
        }
        guard let data = try? JSONEncoder().encode(self), data.count <= 440000 else {return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ string:String)->Book? {
        let data = Data(string.utf8)
        let decoder = JSONDecoder()
        guard let fields = try? JSONSerialization.jsonObject(with:data) as? [String:Any] else {return nil}
        let b:Book
        if fields["count"] != nil, let old = try? decoder.decode(Hunt.self,from:data) {
            b = Book(hunt:old,draft:nil)
        } else {
            guard let saved = try? decoder.decode(Book.self,from:data) else {return nil}
            b = saved
        }
        guard b.hunt != nil || b.draft != nil else {return nil}
        if let h = b.hunt, h.range == nil {return nil}
        return b
    }
    static func sample(_ state:PreviewState?, _ example:String?)->Book {
        if state == .empty || state == .loading || state == .failed {return Book()}
        var h = Hunt(count:"11",names:(101...112).map{"release-\($0)"}.joined(separator:"\n"),moves:[.good,.bad])
        if example == "Found" {h.moves += [.good]}
        if example == "Large hunt" {h = Hunt(count:"999",moves:[.bad,.skip])}
        return Book(hunt:h,draft:nil)
    }
}
@MainActor final class Journal:ObservableObject {
    static let shared = Journal()
    @Published var book = Book()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var full = false
    private var pending:String?
    private var writing = false
    private let key = "bisect-stakes"
    init(){load()}
    func load(){
        failed = false
        Task {
            do {
                if let raw = try await DM.storageGet(key) {
                    guard let b = Book.read(raw) else {failed = true;return}
                    book = b
                }
                ready = true
            } catch {failed = true}
        }
    }
    func update(_ b:Book){
        guard ready else {return}
        guard let raw = b.encoded() else {full = true;return}
        full = false
        book = b
        pending = raw
        flush()
    }
    func flush(){
        guard !writing else {return}
        writing = true
        Task {
            while let raw = pending {
                pending = nil
                do {try await DM.storageSet(key,raw); unsaved = false}
                catch {
                    if pending == nil {pending = raw; unsaved = true; break}
                }
            }
            writing = false
        }
    }
}
