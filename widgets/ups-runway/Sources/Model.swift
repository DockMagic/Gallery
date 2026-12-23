import SwiftUI
import Combine
import DockMagicKit

struct Device: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var watts = ""
    var on = true
}

func number(_ raw: String, percent: Bool = false, allowZero: Bool = false) -> Double? {
    var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let local = Locale.current.decimalSeparator ?? "."
    let group: Character = local == "," ? "." : ","
    if s.contains(group) {
        let parts = s.prefix { String($0) != local }.split(separator: group, omittingEmptySubsequences: false)
        if parts.count > 1, let first = parts.first, (1...3).contains(first.count), first != "0",
           parts.dropFirst().allSatisfy({ $0.count == 3 }), s.filter({$0 == group}).count == parts.count - 1 {
            s.removeAll { $0 == group }
        }
    }
    s = s.replacingOccurrences(of: ",", with: ".")
    guard s.allSatisfy({ "0123456789.".contains($0) }), let v = Double(s),
          v <= (percent ? 100 : 1e9), v >= 0.000001 || (allowZero && v == 0 && !s.contains(where: {"123456789".contains($0)})) else { return nil }
    return v
}

func display(_ x: Double) -> String {
    if x >= 1e6 { return String(format:"%.2g", x).replacingOccurrences(of:"e+0",with:"e").replacingOccurrences(of:"e+",with:"e") }
    if x > 0 && x < 0.01 { return "<0.01" }
    return x.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
}
func minutes(_ x: Double) -> String {
    x > 0 && x < 1 ? "<1" : display(x.rounded())
}

enum RuntimeGauge {
    static let cells = 8
    static func level(_ runtime: Double?) -> Double {
        min(120, max(0, runtime ?? 0)) / 15
    }
    static func fraction(_ index: Int, at level: Double) -> Double {
        min(1, max(0, level - Double(index)))
    }
}

struct Plan: Equatable, Codable {
    var wh = "", volts = "", ah = "", rating = "", efficiency = "85", health = "100"
    var indirect = false
    var devices = [Device]()
    var draft = Device()
    var editing: UUID?
    init() {}
    enum CodingKeys: String, CodingKey { case wh, volts, ah, rating, efficiency, health, indirect, devices, draft, editing, version }
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        guard (try box.decodeIfPresent(Int.self, forKey:.version) ?? 0) <= 1, box.contains(.devices) || box.contains(.wh) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Unknown format"))
        }
        func field(_ key: CodingKeys, _ fallback: String = "") throws -> String {
            if let v = try? box.decode(Double.self, forKey:key) { return String(v) }
            return try box.decodeIfPresent(String.self, forKey:key) ?? fallback
        }
        wh = try field(.wh)
        volts = try field(.volts)
        ah = try field(.ah)
        rating = try field(.rating)
        efficiency = try field(.efficiency,"85")
        health = try field(.health,"100")
        indirect = try box.decodeIfPresent(Bool.self,forKey:.indirect) ?? false
        devices = try box.decodeIfPresent([Device].self,forKey:.devices) ?? []
        draft = try box.decodeIfPresent(Device.self,forKey:.draft) ?? Device()
        editing = try box.decodeIfPresent(UUID.self,forKey:.editing)
        guard Set(devices.map(\.id)).count == devices.count, !devices.contains(where: { $0.id == draft.id || number($0.watts) == nil }) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid device"))
        }
    }
    var version = 1
    var energy: Double? {
        if !indirect { return number(wh) }
        guard let v = number(volts), let a = number(ah) else { return nil }
        return v*a
    }
    var usable: Double? {
        guard let e = energy, let f = number(efficiency,percent:true), let h = number(health,percent:true,allowZero:true) else { return nil }
        return e*(f/100)*(h/100)
    }
    var load: Double { devices.filter(\.on).reduce(0) { $0 + (number($1.watts) ?? 0) } }
    var runtime: Double? { load > 0 ? usable.map { $0/load*60 } : nil }
    var high: Bool { number(rating).map { load > $0*0.8 + max(load,$0).ulp*8 } ?? false }
    var canSave: Bool { number(draft.watts) != nil && !draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    mutating func clear() { editing = nil; draft = Device() }
    mutating func commit() {
        guard canSave else { return }
        if let id = editing, let i = devices.firstIndex(where: {$0.id == id}) {
            devices[i].name = draft.name
            devices[i].watts = draft.watts
        } else { devices.append(draft) }
        clear()
    }
    mutating func remove(_ id: UUID) {
        devices.removeAll { $0.id == id }
        if editing == id { clear() }
    }
    mutating func flip(_ id: UUID) -> String? {
        guard let i = devices.firstIndex(where: {$0.id == id}) else { return nil }
        let old = runtime
        devices[i].on.toggle()
        guard !devices[i].on, let old, let now = runtime, now > old else { return nil }
        return "+" + minutes(now-old) + " min"
    }
    static var sample: Plan {
        var p = Plan()
        p.wh = "144"; p.rating = "300"; p.health = "90"
        p.devices = [Device(name:"Router",watts:"18"), Device(name:"Network switch",watts:"75"), Device(name:"Storage server",watts:"42",on:false)]
        return p
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s: String) throws -> Plan { try JSONDecoder().decode(Plan.self,from: Data(s.utf8)) }
}

final class Store: ObservableObject {
    static let shared = Store()
    @Published var plan = Plan()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published private(set) var gain: String?
    @Published private(set) var tileGain: String?
    private var expiry: Task<Void, Never>?
    private var busy = false
    private let key = "backup-watts"
    @MainActor func load() async {
        guard !ready && !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if let raw = try await DM.storageGet(key) { plan = try Plan.read(raw) }
            ready = true; failed = false
        } catch { failed = true }
    }
    @MainActor func change(_ value: Plan, gained: String? = nil) {
        guard ready else { return }
        if plan != value {
            expiry?.cancel()
            gain = gained
            tileGain = gained
            if gained != nil {
                expiry = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(4)) } catch { return }
                    self?.tileGain = nil
                }
            }
        }
        plan = value
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while true {
                let snapshot = plan
                do {
                    try await DM.storageSet(key, snapshot.encoded())
                    unsaved = false
                } catch { unsaved = true }
                if snapshot == plan { break }
            }
        }
    }
}
