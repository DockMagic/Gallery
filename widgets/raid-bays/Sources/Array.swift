import SwiftUI
import DockMagicKit

enum Level: Int, Codable, CaseIterable {
    case stripe = 0, mirror = 1, single = 5, dual = 6, pairs = 10
    var minimum: Int {
        switch self {
        case .stripe, .mirror: 2
        case .single: 3
        case .dual, .pairs: 4
        }
    }
    var title: String { "RAID \(rawValue)" }
    func valid(_ n: Int) -> Bool { n >= minimum && (self != .pairs || n.isMultiple(of: 2)) }
    func units(_ n: Int) -> Int {
        guard valid(n) else { return 0 }
        switch self {
        case .stripe: return n
        case .mirror: return 1
        case .single: return n-1
        case .dual: return n-2
        case .pairs: return n/2
        }
    }
}

func driveSize(_ input: String) -> Int? {
    let value = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
    let parts = value.split(separator: ".", omittingEmptySubsequences: false)
    guard value.count <= 20, parts.count <= 2, parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
          let whole = Int(parts[0].isEmpty ? "0" : String(parts[0])), whole <= 1000000 else { return nil }
    let tail = parts.count == 2 ? String(parts[1]) : ""
    guard tail.count <= 3, let fraction = Int(tail.padding(toLength: 3, withPad: "0", startingAt: 0)) else { return nil }
    let gb = whole * 1000 + fraction
    return (1...1000000000).contains(gb) ? gb : nil
}
func tb(_ gb: Int) -> String {
    String(format: "%.3f", Double(gb)/1000).replacingOccurrences(of: "\\.?0+$", with: "", options: .regularExpression)
}
func capacity(_ gb: Int) -> String {
    if gb < 1000 { return "\(gb) GB" }
    let divisor = gb >= 1000000000 ? 1000000000 : gb >= 1000000 ? 1000000 : 1000
    let suffix = divisor == 1000 ? " TB" : divisor == 1000000 ? " PB" : " EB"
    let value = Double(gb)/Double(divisor)
    let digits = value >= 100 ? 0 : value >= 10 ? 1 : 2
    var s = String(format: "%.*f", digits, value)
    if digits > 0 { s = s.replacingOccurrences(of: "\\.?0+$", with: "", options: .regularExpression) }
    return s + suffix
}
struct Drive: Identifiable, Codable, Equatable {
    var id = UUID()
    var gb: Int
    var out = false
}
struct Plan: Codable, Equatable {
    var drives: [Drive] = []
    var level: Level = .single
    var draft = ""
    var edit: UUID?
    var n: Int { drives.count }
    var smallest: Int { drives.map(\.gb).min() ?? 0 }
    var raw: Int { drives.reduce(0) { $0 + $1.gb } }
    var excess: Int { raw - smallest*n }
    var pulled: Int { drives.filter(\.out).count }
    func usable(_ l: Level) -> Int { smallest*l.units(n) }
    func tolerance(_ l: Level) -> Int {
        guard l.valid(n) else { return 0 }
        return l == .pairs ? 1 : n-l.units(n)
    }
    var broken: Int? {
        stride(from: 0, to: n-1, by: 2).first { drives[$0].out && drives[$0+1].out }.map { $0/2+1 }
    }
    func survives(_ l: Level) -> Bool {
        l.valid(n) && (l == .pairs ? broken == nil : pulled <= tolerance(l))
    }
    func encoded() -> String? {
        guard let data = try? JSONEncoder().encode(self), data.count < 490000 else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func read(_ string: String) -> Plan? {
        let data = Data(string.utf8)
        let decoder = JSONDecoder()
        var plan: Plan
        if let p = try? decoder.decode(Plan.self, from: data) { plan = p }
        else if let sizes = try? decoder.decode([Int].self, from: data) {
            plan = Plan(drives: sizes.map { Drive(gb: $0) })
        } else { return nil }
        guard plan.drives.allSatisfy({ (1...1000000000).contains($0.gb) }),
              Set(plan.drives.map(\.id)).count == plan.n, plan.encoded() != nil else { return nil }
        if !plan.drives.contains(where: { $0.id == plan.edit }) { plan.edit = nil }
        return plan
    }
}
enum Lamp: Equatable {
    case healthy, degraded, failed
    var color: Color {
        switch self {
        case .healthy: mintLED
        case .degraded: amber
        case .failed: fault
        }
    }
}

extension Plan {
    func margin(_ level: Level) -> String? {
        guard pulled > 0, survives(level) else { return nil }
        if level == .pairs { return pulled == 1 ? "Partner critical" : "Partners critical" }
        let left = tolerance(level) - pulled
        return left == 0 ? "0 spare" : "\(left) more OK"
    }

    func simulation(_ level: Level) -> String {
        guard level.valid(n) else {
            return level == .pairs ? "Even count ≥ 4" : "Min \(level.minimum) drives"
        }
        if pulled == 0 { return "Ready" }
        if let remaining = margin(level) {
            return "Degraded · " + (level == .pairs ? remaining.lowercased() : remaining)
        }
        if level == .pairs, let pair = broken { return "Pair \(pair) lost" }
        return "Data lost"
    }

    var lamps: [Lamp] {
        let group: Lamp = !level.valid(n) || pulled == 0 ? .healthy : survives(level) ? .degraded : .failed
        return drives.indices.map { i in
            if drives[i].out { return .failed }
            guard level == .pairs else { return group }
            let mate = i ^ 1
            return drives.indices.contains(mate) && drives[mate].out ? .degraded : .healthy
        }
    }

    func sequence(from i: Int) -> [Int] {
        guard drives.indices.contains(i), drives[i].out else { return [] }
        if level == .pairs {
            let mate = i ^ 1
            return drives.indices.contains(mate) ? [i,mate] : [i]
        }
        guard level.valid(n) else { return [i] }
        return [i] + drives.indices.filter { $0 != i && !drives[$0].out }
    }
}

@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var plan = Plan() {
        didSet {
            if oldValue.drives != plan.drives || oldValue.level != plan.level {
                sweep?.cancel()
                sweep = nil
                lights = plan.lamps
            }
            if ready { save() }
        }
    }
    @Published private(set) var lights: [Lamp] = []
    private var sweep: Task<Void, Never>?

    func toggle(_ id: UUID, reduced: Bool) {
        guard let i = plan.drives.firstIndex(where: { $0.id == id }) else { return }
        changed = id
        added = nil
        let before = plan.lamps
        plan.drives[i].out.toggle()
        guard !reduced, plan.drives[i].out else { return }
        let order = plan.sequence(from:i)
        let final = lights
        var start = before
        for j in order where !plan.drives[j].out && before[j] == .degraded && final[j] == .degraded {
            start[j] = .healthy
        }
        lights = start
        sweep = Task {
            for (step,j) in order.enumerated() {
                do { try await Task.sleep(for:.milliseconds(step == 0 ? 300 : 120)) }
                catch { return }
                guard !Task.isCancelled else { return }
                if lights[j] != final[j] { lights[j] = final[j] }
            }
            sweep = nil
        }
    }
    @Published var ready = false
    @Published var error = false
    var changed: UUID?
    var added: UUID?
    private var loading = false
    private var saving = false
    private var pending = false
    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("raid.plan") {
                guard let p = Plan.read(raw) else { error = true; return }
                plan = p
            }
            error = false
            ready = true
        } catch { self.error = true }
    }
    func save() {
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while pending {
                pending = false
                guard let value = plan.encoded() else { error = true; return }
                do { try await DM.storageSet("raid.plan", value); error = false }
                catch { self.error = true }
            }
        }
    }
}
