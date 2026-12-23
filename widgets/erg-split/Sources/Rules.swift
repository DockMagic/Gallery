import Foundation
import DockMagicKit
import Combine

struct Logbook: Codable {
    var split: Double?
    var best: Double?
    var custom: Int?
    var course: Int?
    var shifts: [Int]?
    var draft: [String:String]?
    var meters: Int { course ?? 2000 }
    var offsets: [Int] { shifts ?? [20,10,-3] }
    static func number(_ input:String) -> Double? {
        let s = input.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")
        guard s.count <= 32, s.allSatisfy({"0123456789.".contains($0)}), let n = Double(s), n > 0, n.isFinite else { return nil }
        return n
    }
    static func duration(_ input:String) -> Double? {
        let parts = input.trimmingCharacters(in:.whitespaces).split(separator:":",omittingEmptySubsequences:false)
        if parts.count == 1 { return number(input) }
        guard (2...3).contains(parts.count) else { return nil }
        var t = 0.0
        for (i,p) in parts.enumerated() {
            guard !p.isEmpty, p.count <= 12, p.allSatisfy({"0123456789".contains($0) || (i == parts.count-1 && ".,".contains($0))}),
                  let v = Double(p.replacingOccurrences(of:",",with:".")), i == 0 || v < 60 else { return nil }
            t = t*60+v
        }
        return t > 0 ? t : nil
    }
    static func clock(_ seconds:Double) -> String {
        guard seconds.isFinite, (0...1e10).contains(seconds) else { return "—" }
        let n = Int((seconds*10).rounded())
        let prefix = n >= 36000 ? String(format:"%d:%02d",n/36000,n/600%60) : String(n/600)
        return prefix + String(format:":%02d",n/10%60) + (n%10 == 0 ? "" : ".\(n%10)")
    }
    static func watts(_ s:Double) -> Double { 2.8 / pow(s/500,3) }
    static func power(_ s:Double) -> String { String(Int(watts(s).rounded())) }
    static func valid(_ s:Double) -> Bool { (30...600).contains(s) }
    func target(_ i:Int) -> Double? {
        guard let best, offsets.indices.contains(i) else { return nil }
        let s = best/4 + Double(offsets[i])
        return Self.valid(s) ? s : nil
    }
    mutating func enter(_ key:String,_ value:String) -> Bool {
        var d = draft ?? [:]
        d[key] = String(value.prefix(64))
        draft = d
        guard value.count <= 64 else { return false }
        switch key {
        case "distance":
            guard let m = Int(value), (1...1000000).contains(m) else { return false }
            custom = m
            course = m
            d["time"] = nil
        case "best":
            guard let t = Self.duration(value), Self.valid(t/4) else { return false }
            best = t
        default:
            var pace = Self.duration(value)
            if key == "watts" { pace = Self.number(value).map { 500*cbrt(2.8/$0) } }
            if key == "time" { pace = pace.map { $0*500/Double(meters) } }
            guard let pace, Self.valid(pace) else { return false }
            split = pace
            for k in ["split","watts","time"] { d[k] = nil }
        }
        d[key] = nil
        draft = d
        return true
    }
    func encode() -> String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String) -> Self? {
        guard let l = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              valid(l.split ?? 120), valid((l.best ?? 480)/4),
              (1...1000000).contains(l.meters), (1...1000000).contains(l.custom ?? 1),
              l.offsets.count == 3, l.offsets.allSatisfy({(-60...60).contains($0)}),
              (l.draft ?? [:]).allSatisfy({["split","time","watts","distance","best"].contains($0.key) && $0.value.count <= 64})
        else { return nil }
        return l
    }
}
final class Crew: ObservableObject {
    static let shared = Crew()
    @Published var book = Logbook()
    @Published var status = "Loading"
    @Published var unsaved = false
    private var writer: Task<Void,Never>?
    init(){ Task { await load() } }
    @MainActor func load() async {
        status = "Loading"
        do {
            let raw = try await DM.storageGet("erg-log")
            if let raw {
                guard let restored = Logbook.read(raw) else { status = "Check data"; return }
                book = restored
            }
            status = ""
        } catch { status = "Retry" }
    }
    func save(_ next:Logbook) {
        guard status.isEmpty else { return }
        book = next
        let previous = writer
        writer = Task { @MainActor in
            await previous?.value
            guard let raw = next.encode() else { unsaved = true; return }
            do { try await DM.storageSet("erg-log",raw); unsaved = false }
            catch { unsaved = true }
        }
    }
}

enum Stroke {
    static func duration(_ pace:Double) -> Double { min(1.55,max(0.58,pace/115)) }
    static func progress(_ frame:Int) -> Double {
        (1-cos(Double(frame%24)*Double.pi/12))/2
    }
    static func angle(_ frame:Int) -> Double { -40+80*progress(frame) }
    static func seat(_ frame:Int) -> Double { 1+27*progress(frame) }
    static func ripple(_ frame:Int) -> Double {
        let step = frame%24
        return (1...12).contains(step) ? Double(step)/13 : 0
    }
}
