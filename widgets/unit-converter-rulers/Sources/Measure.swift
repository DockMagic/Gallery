import Foundation
import DockMagicKit
import SwiftUI

enum Kind: String, Codable, CaseIterable {
    case length = "Length", weight = "Weight", temperature = "Temperature", volume = "Volume"
    case data = "Data size", speed = "Speed", web = "Pixels & rem", printSize = "Print sizes"

    func units(_ setting: Int) -> [(String, Double)] {
        switch self {
        case .length: return [("in",2.54),("cm",1),("mm",0.1),("m",100),("km",100000),("ft",30.48),("yd",91.44),("mi",160934.4)]
        case .weight: return [("kg",1),("lb",0.45359237),("g",0.001),("mg",0.000001),("oz",0.028349523125),("stone",6.35029318),("t",1000)]
        case .temperature: return [("°C",1),("°F",5/9),("K",1)]
        case .volume: return [("L",1),("US gal",3.785411784),("mL",0.001),("US cup",0.2365882365),("US fl oz",0.0295735295625),("UK gal",4.54609)]
        case .data: return [("GB",1e9),("GiB",1073741824),("bit",0.125),("B",1),("kB",1000),("MB",1e6),("TB",1e12),("KiB",1024),("MiB",1048576),("TiB",1099511627776)]
        case .speed: return [("km/h",1),("mph",1.609344),("m/s",3.6),("kn",1.852)]
        case .web: return [("px",1),("rem",Double(setting))]
        case .printSize: return [("px",1/Double(setting)),("in",1),("mm",1/25.4),("cm",1/2.54),("pt",1/72)]
        }
    }
    var presets: [Int] {
        switch self {
        case .web: return [10,12,14,15,16,18,20,24,32]
        case .printSize: return [72,96,150,200,240,300,360,600,1200]
        default: return []
        }
    }
}
func digits(_ value: Double, _ precision: Int = 12) -> String {
    String(format: "%.*g", Int32(precision), value == 0 ? 0 : value)
}
func parseValue(_ raw: String) -> Double? {
    let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of:"−",with:"-").replacingOccurrences(of:",",with:".")
    guard !s.lowercased().contains("x"), let n = Double(s), n.isFinite,
          n == 0 || (1e-50...1e50).contains(abs(n)) else { return nil }
    return n
}
struct Pair: Codable, Equatable {
    var kind = Kind.length
    var a = 0
    var b = 1
    var setting = 1
    init(_ kind: Kind = .length) {
        self.kind = kind
        setting = kind == .web ? 16 : kind == .printSize ? 300 : 1
    }
    var units: [(String, Double)] { kind.units(setting) }
    var valid: Bool {
        (kind.presets.isEmpty ? setting == 1 : kind.presets.contains(setting)) &&
        units.indices.contains(a) && units.indices.contains(b) && a != b
    }
    var from: String { units[a].0 }
    var to: String { units[b].0 }
    var config: String { kind == .web ? "\(setting) px root" : kind == .printSize ? "\(setting) PPI" : "" }
    var label: String { from + " → " + to + (config.isEmpty ? "" : " · " + config) }
    var ratio: Double { units[a].1 / units[b].1 }
    func convert(_ x: Double) -> Double {
        guard kind == .temperature else { return x * ratio }
        let c = a == 1 ? (x - 32) * 5 / 9 : a == 2 ? x - 273.15 : x
        let result = b == 1 ? c * 9 / 5 + 32 : b == 2 ? c + 273.15 : c
        return abs(result) < 1e-12 && abs(x) > 1 ? 0 : result
    }
}
struct Reading: Codable, Equatable {
    var pair = Pair()
    var raw = "12"
    var result: Double? { parseValue(raw).map(pair.convert) }
}
struct Book: Codable, Equatable {
    var current = Reading()
    var pinned = Reading()
    var favorites = [Pair]()
    var valid: Bool {
        current.pair.valid && pinned.pair.valid && pinned.result != nil && favorites.allSatisfy(\.valid)
    }
    mutating func star() {
        if let i = favorites.firstIndex(of:current.pair) { favorites.remove(at:i) }
        else { favorites.append(current.pair) }
    }
    mutating func reverse() {
        guard let n = current.result, parseValue(digits(n,15)) != nil else { return }
        current.raw = digits(n,15)
        let p = current.pair
        current.pair.a = p.b
        current.pair.b = p.a
    }
}
@MainActor final class Instrument: ObservableObject {
    static let shared = Instrument()
    @Published var book = Book() {
        didSet {
            guard ready, !dragging else { return }
            save()
        }
    }
    @Published var ready = false
    @Published var failed = false
    var dragging = false
    private var writer: Task<Void,Never>?
    let key = "ruler.convert.1"
    init() { Task { await load() } }
    func load() async {
        do {
            if let s = try await DM.storageGet(key) {
                let stored = try JSONDecoder().decode(Book.self,from:Data(s.utf8))
                guard stored.valid else { failed = true; return }
                book = stored
            }
            ready = true
            failed = false
        } catch { failed = true }
    }
    func save() {
        writer?.cancel()
        writer = Task {
            try? await Task.sleep(for:.milliseconds(120))
            guard !Task.isCancelled else { return }
            do {
                let data = try JSONEncoder().encode(book)
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                failed = false
            } catch { failed = true }
        }
    }
}
