import Foundation
import DockMagicKit
import SwiftUI

struct Job: Codable, Hashable, Identifiable {
    var id = UUID()
    var name = ""
    var mm = false
    var linked = true
    var weighted = false
    var fields = ["","","","","1/4","1/4","1/4","1/4","0"]
    static func blank(mm:Bool) -> Job {
        var job = Job(mm:mm)
        if mm {for i in 4...7 {job.fields[i] = "6"}}
        return job
    }
    var isBlank:Bool {
        var baseline = Job.blank(mm:mm)
        baseline.id = id
        return self == baseline
    }
    mutating func useSeparateOverlaps() {
        guard linked, fields.count == 9 else {return}
        let common = fields[4]
        for i in 5...7 {fields[i] = common}
        linked = false
    }
    var title:String { name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "Untitled print" : name }
    var unit:String { mm ? "mm" : "in" }
    static func number(_ raw:String) -> Double? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard !s.isEmpty, s.allSatisfy({ "0123456789 ./".contains($0) }) else {return nil}
        let parts = s.split(separator:" ")
        guard let last = parts.last, parts.count <= 2 else {return nil}
        let f = last.split(separator:"/",omittingEmptySubsequences:false)
        guard let first = f.first, let a = Double(first), f.count <= 2 else {return nil}
        var n = a
        if f.count == 2 {
            guard let b = Double(f[1]), b > 0 else {return nil}
            n /= b
            if parts.count == 2 {
                guard let w = Double(parts[0]), w.rounded() == w, n < 1 else {return nil}
                n += w
            }
        } else if parts.count != 1 {return nil}
        return n.isFinite && n <= 1_000_000 ? n : nil
    }
    func show(_ n:Double) -> String {
        guard n.isFinite, abs(n) <= 2_000_000 else {return "—"}
        if mm {return String(format:"%.2f",n).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)}
        let ticks = Int((abs(n)*16).rounded())
        var a = ticks%16, b = 16
        while a > 0 && a%2 == 0 {a /= 2; b /= 2}
        let whole = ticks/16
        return (n < 0 && ticks > 0 ? "−":"") + (a == 0 ? "\(whole)" : (whole > 0 ? "\(whole) ":"") + "\(a)/\(b)")
    }
    mutating func switchUnits() {
        let fresh = fields.prefix(4).allSatisfy{$0.isEmpty}
        fields = fields.enumerated().map { i,s in
            if fresh && (4...7).contains(i) && s == (mm ? "6":"1/4") {return mm ? "1/4":"6"}
            guard let n = Self.number(s) else {return s}
            let x = mm ? n/25.4 : n*25.4
            return String(format:"%.8f",x).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)
        }
        mm.toggle()
    }
    var cut:Cut {
        guard fields.count == 9 else {return Cut(issue:"Check job data")}
        var inputs = fields
        if linked {for i in 5...7 {inputs[i] = inputs[4]}}
        if !weighted {inputs[8] = "0"}
        if inputs.prefix(4).contains("") {return Cut(issue:"Enter frame and artwork sizes")}
        let v = inputs.compactMap(Self.number)
        guard v.count == 9, v.prefix(4).allSatisfy({$0 > 0}) else {return Cut(issue:"Check sizes and fractions")}
        let w = v[2]-v[4]-v[5], h = v[3]-v[6]-v[7]
        let x = (v[0]-v[2])/2, y = (v[1]-v[3])/2
        guard x >= 0, y >= v[8] else {return Cut(issue:"Art won’t fit • check size or lift")}
        guard w >= (mm ? 0.01:0.0625), h >= (mm ? 0.01:0.0625) else {return Cut(issue:"Window too small • check overlap")}
        let edges = [x+v[5],x+v[4],y+v[6]-v[8],y+v[7]+v[8]]
        let thin = edges.contains{$0 < (mm ? 12.7:0.5)}
        let scale = mm ? 100.0:16
        let rounded = (edges+[w,h]).contains{abs($0*scale-($0*scale).rounded()) > 0.000001}
        return Cut(issue:thin ? "Thin border • under " + (mm ? "12.7 mm":"1/2 in") : "", board:[v[0],v[1]], window:[w,h], back:edges, rounded:rounded)
    }
}
struct Cut:Hashable {
    var issue:String
    var board:[Double] = []
    var window:[Double] = []
    var back:[Double] = []
    var rounded = false
    var valid:Bool { !window.isEmpty }
    func size(_ j:Job)->String {window.map(j.show).joined(separator:" × ")+" "+j.unit}
}
struct Book:Codable,Equatable {
    var draft = Job()
    var saved:[Job] = []
    var needsDiscardConfirmation:Bool {
        if let original = saved.first(where:{$0.id == draft.id}) {return original != draft}
        return !draft.isBlank
    }
    mutating func save(){
        guard draft.cut.valid else {return}
        saved.removeAll{$0.id == draft.id}
        saved.insert(draft,at:0)
    }
    mutating func delete(_ id:UUID){
        saved.removeAll{$0.id == id}
        if draft.id == id {draft = saved.first ?? Job()}
    }
    func encode() throws -> String {String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
    static func read(_ s:String)throws -> Book {
        let data = Data(s.utf8)
        var b:Book
        if let old = try? JSONDecoder().decode([Job].self,from:data){
            b = Book(draft:old.first ?? Job(),saved:old)
        } else {b = try JSONDecoder().decode(Book.self,from:data)}
        guard ([b.draft]+b.saved).allSatisfy({$0.fields.count == 9}), Set(b.saved.map(\.id)).count == b.saved.count else {throw CocoaError(.fileReadCorruptFile)}
        return b
    }
    static func sample(_ thin:Bool)->Book {
        var j = Job()
        j.name = thin ? "Panorama":"Blue Ridge"
        j.fields = thin ? ["20","10","20","7","1/4","0","0","0","0"]:["16","20","11","14","1/4","1/4","1/4","1/4","1/2"]
        j.weighted = !thin
        return Book(draft:j,saved:[j])
    }
}
@MainActor final class Store:ObservableObject {
    static let shared = Store()
    @Published var ready = false
    @Published var failed = false
    @Published var writeError = false
    @Published var book = Book() {didSet {if ready {persist()}}}
    private var busy = false
    private let key = "mat.jobs"
    func load() async {
        guard !ready && !busy else {return}
        busy = true
        failed = false
        defer {busy = false}
        do {
            if let s = try await DM.storageGet(key){book = try Book.read(s)}
            ready = true
        } catch {failed = true}
    }
    func persist(){
        guard !busy else {return}
        busy = true
        Task {
            var snapshot:Book
            repeat {
                snapshot = book
                do {try await DM.storageSet(key,snapshot.encode()); writeError = false}
                catch {writeError = true}
            } while snapshot != book
            busy = false
        }
    }
}
