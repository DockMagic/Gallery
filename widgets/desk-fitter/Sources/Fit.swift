import Foundation
import Combine
import DockMagicKit

enum Measure: String, CaseIterable {
    case height, knee, elbow, eye, arm, chair, desk, screen, distance
    var range: ClosedRange<Int> {
        switch self {
        case .height: 100...250
        case .knee: 20...85
        case .elbow: 10...50
        case .eye: 40...120
        case .arm: 30...130
        default: 1...350
        }
    }
    func parse(_ raw: String) -> Double? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard s.utf8.count <= 32, parts.count == 1 || (parts.count == 2 && parts[1].count <= 2),
              s.allSatisfy({ "0123456789.".contains($0) }), let x = Double(s),
              Double(range.lowerBound) <= x, x <= Double(range.upperBound) else { return nil }
        return x
    }
}

struct Fit: Equatable {
    var fields: [String:String] = [:]
    subscript(_ m: Measure) -> String {
        get { fields[m.rawValue] ?? "" }
        set { fields[m.rawValue] = newValue.isEmpty ? nil : newValue }
    }
    func bad(_ m: Measure) -> Bool { !self[m].isEmpty && m.parse(self[m]) == nil }
    // Rounded adult median ratios, with a separate shoe allowance for barefoot stature.
    func length(_ m: Measure) -> Double? {
        if !self[m].isEmpty { return m.parse(self[m]) }
        guard let h = Measure.height.parse(self[.height]) else { return nil }
        switch m {
        case .knee: return h * 0.24 + 2
        case .elbow: return h * 0.14
        case .eye: return h * 0.46
        case .arm: return h * 0.44
        default: return nil
        }
    }
    func target(_ m: Measure) -> Int? {
        if m == .distance { return length(.arm).map { Int($0.rounded()) } }
        guard let seat = length(.knee) else { return nil }
        if m == .chair { return Int(seat.rounded()) }
        guard let offset = length(m == .desk ? .elbow : .eye) else { return nil }
        if m == .screen, let e = length(.elbow), offset <= e { return nil }
        return Int((seat + offset + 1e-9).rounded())
    }
    func estimated(_ m: Measure) -> Bool {
        if m == .distance { return self[.arm].isEmpty }
        return self[.knee].isEmpty || (m == .desk && self[.elbow].isEmpty) || (m == .screen && self[.eye].isEmpty)
    }
    func advice(_ m: Measure) -> String {
        if bad(m) { return "Enter 1–350 cm" }
        guard let t = target(m) else {
            switch m {
            case .distance: return "About an arm’s length"
            case .screen: return "Level with your eyes"
            case .desk: return "Level with your elbows"
            default: return "Back of knee in shoes"
            }
        }
        guard let actual = length(m) else { return "Enter current size" }
        let gap = t - Int(actual.rounded())
        if gap == 0 { return "On target" }
        let amount = "\(abs(gap)) cm"
        if m == .distance { return (gap > 0 ? "Move farther " : "Move closer ") + amount }
        if m == .desk && gap < 0, let elbow = length(.elbow), let knee = length(.knee) {
            let seat = actual - elbow
            let rest = Int((seat - knee + 1e-9).rounded())
            let chair = Int((seat + 1e-9).rounded())
            let alternative = "Lower \(amount), or set the chair to \(chair) cm"
            return rest > 0 ? alternative + " and add a \(rest) cm footrest" : alternative
        }
        if m == .screen && gap > 0 {
            return "Raise \(amount) • use a stand or a book"
        }
        if m == .chair && gap < 0 { return "Lower \(amount) or add a footrest" }
        return (gap > 0 ? "Raise " : "Lower ") + amount
    }

    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(fields), as: UTF8.self)
    }
    static func read(_ raw: String?) throws -> Fit {
        guard let raw else { return Fit() }
        return Fit(fields: try JSONDecoder().decode([String:String].self, from: Data(raw.utf8)))
    }
    static let example = Fit(fields:["height":"175","knee":"45","elbow":"24","chair":"41","desk":"75","screen":"118","distance":"85"])
}

enum SheetState { case loading, failed, ready, unsaved }
@MainActor final class Notebook: ObservableObject {
    static let shared = Notebook()
    @Published var fit = Fit()
    @Published var state = SheetState.loading
    @Published var undo: Fit?
    private let key = "desk-fitter.measurements"
    private var writing = false
    init() { load() }
    func load() {
        state = .loading
        Task {
            do {
                fit = try Fit.read(try await DM.storageGet(key))
                state = .ready
            } catch { state = .failed }
        }
    }
    func change(_ next: Fit) {
        guard state == .ready || state == .unsaved else { return }
        if Measure.allCases.contains(where: { !fit[$0].isEmpty && next[$0].isEmpty }) {
            undo = fit
        } else if var previous = undo {
            // Keep edits in unrelated fields when restoring a deletion.
            for m in Measure.allCases where next[m] != fit[m] { previous[m] = next[m] }
            undo = previous == next ? nil : previous
        }
        fit = next
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let snapshot = fit
                    try await DM.storageSet(key, snapshot.encode())
                    if snapshot == fit { state = .ready; break }
                }
            } catch { state = .unsaved }
        }
    }
}
