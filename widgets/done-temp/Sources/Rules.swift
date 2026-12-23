import Foundation
import DockMagicKit
import SwiftUI

enum Food: String, CaseIterable {
    case poultry, ground, cuts, fish, eggs, leftovers
    var name: String {
        switch self {
        case .poultry: "Poultry"
        case .ground: "Ground meat"
        case .cuts: "Whole cuts"
        case .fish: "Fish"
        case .eggs: "Egg dishes"
        case .leftovers: "Leftovers"
        }
    }
    var detail: String {
        switch self {
        case .poultry: "Includes ground poultry"
        case .ground: "Beef, pork or lamb"
        case .cuts: "Beef, pork or lamb · Rest 3 min"
        case .fish: "Whole fish or fillets"
        case .eggs: "Quiche or frittata"
        case .leftovers: "Reheat throughout"
        }
    }
    func degrees(_ f: Bool) -> Int {
        switch self {
        case .poultry, .leftovers: f ? 165 : 74
        case .ground, .eggs: f ? 160 : 71
        case .cuts, .fish: f ? 145 : 63
        }
    }
}

struct Settings: Codable, Equatable {
    var food: String?
    var fahrenheit: Bool? = false
    var reading: String? = ""
    var version: Int? = 1
    var pin: Food? { food.flatMap(Food.init(rawValue:)) }
    var f: Bool { fahrenheit == true }
    var unit: String { f ? "°F" : "°C" }
    var target: String { pin.map { String($0.degrees(f)) + unit } ?? "" }
    var raw: String { reading ?? "" }
    mutating func choose(_ item: Food?) {
        if item != pin { reading = "" }
        food = item?.rawValue
    }
    mutating func changeUnit(_ new: Bool) {
        if f != new { reading = "" }
        fahrenheit = new
    }
    enum Result { case empty, invalid, low, reached, rest }
    func dialAngle(_ value: Double) -> Double {
        let degrees = (value - (f ? 160 : 70)) * (f ? 3 : 6)
        return min(130, max(-130, degrees))
    }
    var targetAngle: Double? { pin.map { dialAngle(Double($0.degrees(f))) } }
    var readingAngle: Double? { measurement.map(dialAngle) }
    var measurement: Double? {
        guard pin != nil, raw.utf8.count <= 64 else { return nil }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.wholeMatch(of: #/[+-]?[0-9]{1,3}([.,][0-9]{1,2})?/#) != nil,
              let n = Double(s.replacingOccurrences(of: ",", with: ".")),
              (f ? -58...572 : -50...300).contains(n) else { return nil }
        return n
    }
    var result: Result {
        guard let pin else { return .empty }
        guard raw.utf8.count <= 64 else { return .invalid }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return .empty }
        guard let n = measurement else { return .invalid }
        if n < Double(pin.degrees(f)) { return .low }
        return pin == .cuts ? .rest : .reached
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func restore(_ value: String?) throws -> Self {
        guard let value else { return Self() }
        if let old = Food(rawValue: value) { return Self(food: old.rawValue) }
        let s = try JSONDecoder().decode(Self.self, from: Data(value.utf8))
        guard (s.version ?? 0) <= 1, s.food == nil || s.pin != nil else { throw CocoaError(.coderReadCorrupt) }
        return s
    }
}

@MainActor final class Kitchen: ObservableObject {
    static let shared = Kitchen()
    @Published var state = Settings()
    @Published var ready = false
    @Published var failed = false
    private var busy = false
    private let key = "done-temp.settings"
    func load() async {
        guard !ready, !busy else { return }
        busy = true
        failed = false
        defer { busy = false }
        do {
            state = try Settings.restore(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }
    func update(_ next: Settings) {
        guard ready else { return }
        var limited = next
        if limited.raw.utf8.count > 4096 { limited.reading = "Too long" }
        state = limited
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            repeat {
                let snapshot = state
                do {
                    try await DM.storageSet(key, snapshot.encoded())
                    failed = false
                } catch { failed = true }
                if snapshot == state { break }
            } while true
        }
    }
}
