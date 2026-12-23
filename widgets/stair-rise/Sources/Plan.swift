import Foundation
import Combine
import DockMagicKit

enum Measure {
    static func hundredths(_ raw: String, locale: Locale = .current) -> Int? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.utf8.count <= 32 else { return nil }
        let grouping = locale.groupingSeparator ?? ","
        if !grouping.isEmpty, s.contains(grouping) {
            let whole = s.components(separatedBy: locale.decimalSeparator ?? ".").first ?? ""
            let parts = whole.components(separatedBy: grouping)
            if parts.count > 1, let head = parts.first, (1...3).contains(head.count),
               parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                s = parts.joined() + s.dropFirst(whole.count)
            }
        }
        s = s.replacingOccurrences(of: ",", with: ".")
        let chunks = s.components(separatedBy: ".")
        guard chunks.count <= 2, let whole = chunks.first, !whole.isEmpty,
              chunks.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let mm = Int(whole), (1...99999).contains(mm) else { return nil }
        let fraction = chunks.count == 2 ? chunks[1] : ""
        guard fraction.count <= 2, let tail = Int((fraction + "00").prefix(2)) else { return nil }
        return mm * 100 + tail
    }

    static func label(_ value: Double) -> String {
        guard value.isFinite else { return "—" }
        if value > 0 && value < 0.005 { return "<0.01" }
        return value.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
    }
}

struct Flight: Equatable {
    let heightUnits: Int
    let lengthUnits: Int
    let steps: Int
    var height: Double { Double(heightUnits) / 100 }
    var available: Double { Double(lengthUnits) / 100 }
    var treads: Int { steps - 1 }
    var rise: Double { height / Double(steps) }
    // All going targets share a denominator of steps × 100. Keeping the cap
    // exact lets a fractional rise land on 700 without a rounding error.
    private var minimumGoing: Int { 15000 * steps }
    private var comfortCap: Int { 70000 * steps - 2 * heightUnits }
    var shortOnSpace: Bool { lengthUnits < 15000 * treads }
    private var runNumerator: Int {
        let preferred = max(25000 * steps, 63000 * steps - 2 * heightUnits)
        let target = max(minimumGoing, min(preferred, comfortCap))
        return min(lengthUnits * steps, target * treads)
    }
    var going: Double { Double(runNumerator) / Double(100 * steps * treads) }
    var run: Double { Double(runNumerator) / Double(100 * steps) }
    var spare: Double { Double(lengthUnits * steps - runNumerator) / Double(100 * steps) }
    var pitch: Double { atan2(rise, going) * 180 / .pi }
    var stringer: Double { hypot(height, run) }
    var comfort: Double { 2 * rise + going }
    // Compare integer hundredths before division, even on the two inclusive boundaries.
    var verdict: String {
        if comfortCap < minimumGoing { return "High" }
        let total = 2 * heightUnits * treads + runNumerator
        if shortOnSpace || total < 55000 * steps * treads { return "Low" }
        return "Pass"
    }
    var comfortText: String {
        let total = 2 * heightUnits * treads + runNumerator
        if total < 55000 * steps * treads && comfort >= 549.995 { return "<550" }
        if total > 70000 * steps * treads && comfort <= 700.005 { return ">700" }
        return Measure.label(comfort)
    }
}

struct LayoutPlan: Equatable {
    let height: Int
    let length: Int
    let nearest: Int
    let chosen: Int
    func flight(_ count: Int) -> Flight {
        Flight(heightUnits: height, lengthUnits: length, steps: min(999, max(2, count)))
    }
    var active: Flight { flight(chosen) }
    var options: [Flight] {
        let first = max(2, min(997, chosen - 1))
        return (first...(first + 2)).map(flight)
    }
    var passing: ClosedRange<Int>? {
        // With more steps the rise decreases and the room per tread shrinks.
        let first = (2...999).first { flight($0).verdict != "High" }
        guard let first, flight(first).verdict == "Pass" else { return nil }
        let after = (first...999).first { flight($0).verdict == "Low" } ?? 1000
        return first...(after - 1)
    }
}

struct Draft: Codable, Equatable {
    var height = ""
    var length = ""
    var preferred = ""
    var count: Int?
    var version: Int? = 1

    var blank: Bool { height.isEmpty && length.isEmpty && preferred.isEmpty }
    var issue: String? {
        for (name, raw) in [("Total height", height), ("Available length", length), ("Preferred rise", preferred)] {
            if !raw.isEmpty && Measure.hundredths(raw) == nil {
                return "\(name) needs 1–99999.99 mm, up to two decimals."
            }
        }
        if let h = Measure.hundredths(height), let p = Measure.hundredths(preferred), h > 999 * p {
            return "Increase the preferred rise to fit within 999 steps."
        }
        return nil
    }
    var plan: LayoutPlan? {
        guard let h = Measure.hundredths(height), let l = Measure.hundredths(length),
              let p = Measure.hundredths(preferred), h <= 999 * p else { return nil }
        let n = max(2, h / p)
        let closest = abs(h - p*n) * (n + 1) < abs(h - p*(n + 1)) * n ? n : min(999, n + 1)
        let chosen = count.flatMap { (2...999).contains($0) ? $0 : nil } ?? closest
        return LayoutPlan(height: h, length: l, nearest: closest, chosen: chosen)
    }
    enum ReadError: Error { case unsupported }
    static func decode(_ raw: String?) throws -> Draft {
        guard let raw else { return Draft() }
        var result = try JSONDecoder().decode(Draft.self, from: Data(raw.utf8))
        guard (0...1).contains(result.version ?? 0) else { throw ReadError.unsupported }
        result.version = 1
        return result
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}

enum SheetState: Equatable {
    case loading, failed, ready(Draft)
    var draft: Draft? {
        if case .ready(let draft) = self { return draft }
        return nil
    }
    var message: String {
        switch self {
        case .loading: return "Loading"
        case .failed: return "Read error"
        case .ready(let d): return d.issue != nil ? "Check input" : d.blank ? "Add sizes" : "Finish sizes"
        }
    }
    static func preview(_ state: PreviewState?, _ example: String?) -> SheetState {
        if state == .failed { return .failed }
        if state == .loading { return .loading }
        if state == .empty { return .ready(Draft()) }
        if example == "Garden" { return .ready(Draft(height:"600", length:"1200", preferred:"150")) }
        if example == "Loft" { return .ready(Draft(height:"1440", length:"1960", preferred:"180", count:6)) }
        if example == "Long flight" { return .ready(Draft(height:"5100", length:"8300", preferred:"170")) }
        if example == "Limit" { return .ready(Draft(height:"99999.99",length:"99999.99",preferred:"101")) }
        if example == "Invalid" { return .ready(Draft(height:"-700", length:"1200", preferred:"150")) }
        return .ready(Draft(height:"1440", length:"1960", preferred:"180"))
    }
}

@MainActor
final class PlanBook: ObservableObject {
    static let shared = PlanBook()
    @Published private(set) var state = SheetState.loading
    @Published private(set) var unsaved = false
    private var reading = false
    private var writing = false
    private var pending: Draft?
    private let read: () async throws -> String?
    private let write: (String) async throws -> Void
    init(read: @escaping () async throws -> String? = { try await DM.storageGet("stair-rise.plan") },
         write: @escaping (String) async throws -> Void = { try await DM.storageSet("stair-rise.plan", $0) }) {
        self.read = read
        self.write = write
    }
    func load() async {
        guard state.draft == nil, !reading else { return }
        reading = true
        state = .loading
        defer { reading = false }
        do { state = .ready(try Draft.decode(await read())) }
        catch { state = .failed }
    }
    func edit(_ draft: Draft) {
        guard state.draft != nil, state.draft != draft else { return }
        state = .ready(draft)
        pending = draft
        Task { await flush() }
    }
    func flush() async {
        guard state.draft != nil, !writing else { return }
        writing = true
        defer { writing = false }
        while let next = pending {
            pending = nil
            do {
                try await write(next.encoded())
                if unsaved { unsaved = false }
            } catch {
                unsaved = true
                if pending == nil { pending = next; return }
            }
        }
    }
}
