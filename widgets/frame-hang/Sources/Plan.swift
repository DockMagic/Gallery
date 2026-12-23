import Foundation
import DockMagicKit
import SwiftUI

func cm(_ value: Double) -> String {
    value.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
}

func measure(_ raw: String, locale: Locale = .current) -> Double? {
    var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let sep = locale.decimalSeparator ?? "."
    let group = locale.groupingSeparator ?? ","
    if group != sep && s.contains(group) {
        let parts = s.components(separatedBy: sep)[0].components(separatedBy: group)
        if !(s.components(separatedBy: sep).dropFirst().first?.contains(group) ?? false) && parts.count > 1 && (1...3).contains(parts[0].count) && parts[0] != "0" && parts.dropFirst().allSatisfy({$0.count == 3}) {
            s = s.replacingOccurrences(of: group, with: "")
        } else if !s.contains(sep) && [",","."].contains(group) {
            s = s.replacingOccurrences(of: group, with: sep)
        } else { return nil }
    }
    s = s.replacingOccurrences(of: sep, with: ".")
    guard s.allSatisfy({"0123456789.".contains($0)}), let n = Double(s), n <= 1000000,
          (s.components(separatedBy: ".").dropFirst().first?.count ?? 0) <= 2 else { return nil }
    return n
}

struct Picture: Codable, Identifiable, Equatable {
    var id = UUID()
    var width = "", height = "", drop = ""
    enum CodingKeys: CodingKey { case width, height, drop }
}
struct Mark {
    let x, y, w, h, drop: Double
}
struct Layout {
    var marks: [Mark] = []
    var wall = 0.0
    var span = 0.0
    var issue = ""
    var over: Bool { span - wall > 0.000001 }
}
struct Plan: Codable, Equatable {
    var wall = "", gap = "5", centre = "145"
    var frames: [Picture] = []
    static func read(_ data: Data) throws -> Plan {
        let decoder = JSONDecoder()
        if let p = try? decoder.decode(Plan.self, from:data) { return p }
        struct Legacy: Decodable { let wall: String; let gap: String; let frames: [Picture]; let centre: String? }
        let old = try decoder.decode(Legacy.self, from:data)
        return Plan(wall:old.wall,gap:old.gap,centre:old.centre ?? "145",frames:old.frames)
    }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    var layout: Layout {
        guard !frames.isEmpty else { return Layout() }
        guard let wall = measure(wall), wall > 0, let gap = measure(gap), let centre = measure(centre), centre > 0 else {
            return Layout(issue:"Enter wall width, gap and centre height.")
        }
        var dims: [(Double,Double,Double)] = []
        var span = Double(frames.count-1)*gap
        for (i,f) in frames.enumerated() {
            guard let w = measure(f.width), w > 0, let h = measure(f.height), h > 0, let d = measure(f.drop) else {
                return Layout(issue:"Check frame \(i+1) · Enter width, height and drop.")
            }
            guard d <= h else { return Layout(issue:"Frame \(i+1) · Drop exceeds frame height.") }
            guard h/2 <= centre else { return Layout(issue:"Frame \(i+1) reaches below the floor.") }
            dims.append((w,h,d))
            span += w
        }
        var left = (wall-span)/2
        var result = Layout(wall:wall,span:span)
        for (w,h,d) in dims {
            result.marks.append(Mark(x:left+w/2,y:centre+h/2-d,w:w,h:h,drop:d))
            left += w+gap
        }
        return result
    }
    static let example = Plan(wall:"240",gap:"10",frames:[
        Picture(width:"42",height:"54",drop:"8"),Picture(width:"66",height:"44",drop:"6"),Picture(width:"42",height:"54",drop:"9")])
}

enum Phase { case loading, ready, failed, unsaved }
final class Gallery: ObservableObject {
    static let shared = Gallery()
    @Published var plan = Plan() { didSet { if phase == .ready || phase == .unsaved { save() } } }
    @Published var phase = Phase.loading
    private var writing = false
    private var revision = 0
    private init() { Task { await load() } }
    @MainActor func load() async {
        phase = .loading
        do {
            let raw = try await DM.storageGet("gallery")
            plan = try raw.map { try Plan.read(Data($0.utf8)) } ?? Plan()
            phase = .ready
        } catch { phase = .failed }
    }
    func save() {
        revision &+= 1
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while true {
                let n = revision
                do {
                    try await DM.storageSet("gallery",plan.saved())
                    phase = .ready
                } catch { phase = .unsaved }
                if revision == n { break }
            }
        }
    }
}
