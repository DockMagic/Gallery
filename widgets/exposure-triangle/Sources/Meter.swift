import Foundation
import Combine
import DockMagicKit

struct Pair: Equatable {
    let a, t: Int
    var aperture: String { "f/" + Meter.stops[a] }
    var shutter: String { t < 3 ? ["4s","2s","1s"][t] : "1/\(Meter.speeds[t])" }
    func slow(_ lens: Int?) -> Bool { lens.map { Meter.speeds[t] < $0 } ?? false }
}

enum Hold: String, Codable, CaseIterable {
    case free = "Free", aperture = "Aperture", shutter = "Shutter"
}

struct Meter: Codable, Equatable {
    static let stops = ["1.4","2","2.8","4","5.6","8","11","16","22","32"]
    static let speeds = [0,0,1,2,4,8,15,30,60,125,250,500,1000,2000,4000,8000]
    static let skies = ["Bright sun","Hazy","Cloudy","Overcast","Open shade"]
    static let films = [6,12,16,20,25,32,40,50,64,80,100,125,160,200,250,320,400,500,640,800,1000,1250,1600,2000,2500,3200,4000,5000,6400]
    static let lenses = [10,12,14,15,16,17,18,19,20,21,24,25,26,28,30,32,35,38,40,42,43,45,48,50,52,55,58,60,65,70,75,80,85,90,95,100,105,110,120,125,135,150,180,200,210,250,300,350,400,500,600,800,1000]
    var iso: Int?
    var sky: Int?
    var lens: Int?
    var hold: Hold?
    var target: Int?
    var savedAt: Date?
    var version: Int?

    var base: Int? {
        guard let sky, Self.skies.indices.contains(sky) else { return nil }
        return 7 - sky
    }
    var pairs: [Pair] {
        guard let iso, Self.films.contains(iso), let base else { return [] }
        func distance(_ i: Int) -> Double { abs(log2(Double(Self.speeds[i])/Double(iso))) }
        guard let reference = (2..<Self.speeds.count).min(by: {distance($0)<distance($1)}) else { return [] }
        return Self.stops.indices.compactMap { a in
            let t = reference + base - a
            return Self.speeds.indices.contains(t) ? Pair(a:a,t:t) : nil
        }
    }
    var mode: Hold { hold ?? .free }
    var selected: Pair? {
        let all = pairs
        if let target {
            return all.first { mode == .shutter ? $0.t == target : $0.a == target }
        }
        guard let base else { return nil }
        let safe = all.filter { !$0.slow(lens) }
        return (safe.isEmpty ? all : safe).min { abs($0.a-base) < abs($1.a-base) }
    }
    mutating func choose(_ p: Pair) { target = mode == .shutter ? p.t : p.a }
    mutating func lock(_ h: Hold) {
        let p = selected
        hold = h
        target = nil
        if h != .free, let p { choose(p) }
    }
    mutating func adjust() { if mode == .free { target = nil } }
    func encoded(at date: Date = Date()) throws -> String {
        var copy = self
        copy.savedAt = date
        copy.version = 1
        return String(decoding: try JSONEncoder().encode(copy), as: UTF8.self)
    }
    static func read(_ raw: String) throws -> Meter {
        let m = try JSONDecoder().decode(Self.self, from: Data(raw.utf8))
        guard (0...1).contains(m.version ?? 0),
              m.iso.map(films.contains) ?? true, m.lens.map(lenses.contains) ?? true,
              m.sky == nil || m.base != nil,
              m.target.map((m.mode == .shutter ? speeds.indices : stops.indices).contains) ?? true
        else { throw CocoaError(.fileReadCorruptFile) }
        return m
    }
}

enum Phase { case loading, failed, ready, unsaved }
final class Roll: ObservableObject {
    static let shared = Roll()
    @Published var meter = Meter()
    @Published var phase = Phase.loading
    private var writing = false
    private let key = "sunny-sixteen"
    private init() { Task { await load() } }
    @MainActor func load() async {
        phase = .loading
        do {
            if let raw = try await DM.storageGet(key) { meter = try Meter.read(raw) }
            phase = .ready
        } catch { phase = .failed }
    }
    @MainActor func save(_ next: Meter) {
        guard phase == .ready || phase == .unsaved else { return }
        meter = next
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let snapshot = meter
                    try await DM.storageSet(key, snapshot.encoded())
                    if meter == snapshot { phase = .ready; break }
                }
            } catch { phase = .unsaved }
        }
    }
}
