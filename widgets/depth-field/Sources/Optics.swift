import Foundation
import SwiftUI
import DockMagicKit

enum Sensor: String, Codable, CaseIterable {
    case full = "Full frame", crop = "APS-C", micro = "Micro Four Thirds"
    var circle: Double {
        switch self { case .full: 0.03; case .crop: 0.02; case .micro: 0.015 }
    }
}
func decimal(_ x: Double, _ digits: Int = 2) -> String {
    x.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never).precision(.fractionLength(0...digits)))
}
func metres(_ x: Double) -> String {
    if !x.isFinite { return "∞" }
    if x >= 10000000 { return String(format:"%.1g",x) + " m" }
    if x >= 1000 { return decimal(x/1000, x >= 100000 ? 0 : 2) + " km" }
    return decimal(x, x < 1 ? 3 : x >= 100 ? 0 : 2) + " m"
}
struct Limits {
    let h, near, far, focus: Double
    var range: String { metres(near) + " – " + metres(far) }
    init(_ f: Double, _ n: Double, _ c: Double, _ d: Double) {
        let base = f*f/(n*c)/1000
        let shift = d-f/1000
        h = base + f/1000
        near = d*base/(base+shift)
        far = d >= h ? .infinity : d*base/(h-d)
        focus = d
    }
}
struct Lens: Codable, Equatable {
    var sensor = Sensor.full
    var focal = "", stop = "", distance = ""
    static let portrait = Lens(focal:"50",stop:"2.8",distance:"3")
    static let landscape = Lens(sensor:.crop,focal:"24",stop:"11",distance:"8")
    static func number(_ s:String) -> Double? {
        let t = s.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard t.utf8.count <= 32, t.allSatisfy({ "0123456789.".contains($0) }),
              let x = Double(t), x.isFinite else { return nil }
        return x
    }
    var blank: Bool { focal.isEmpty && stop.isEmpty && distance.isEmpty }
    var issue: String? {
        if blank { return "Enter your lens settings to see the sharp range." }
        guard let f = Self.number(focal), (1...2000).contains(f) else { return "Enter a focal length from 1 to 2000 mm." }
        guard let n = Self.number(stop), (0.5...128).contains(n) else { return "Enter an aperture from f/0.5 to f/128." }
        guard let d = Self.number(distance), (0.01...100000).contains(d), d > f/1000 else { return "Focus beyond the focal length, within 0.01–100000 m." }
        return nil
    }
    var limits: Limits? {
        guard issue == nil, let f = Self.number(focal), let n = Self.number(stop), let d = Self.number(distance) else { return nil }
        return Limits(f,n,sensor.circle,d)
    }
    var title: String { "\(sensor.rawValue)   ·   \(focal) mm   ·   f/\(stop)   ·   \(distance) m" }
}
struct Book: Codable, Equatable {
    var draft = Lens()
    var saved = [Lens]()
    var version: Int? = 1
    static func read(_ raw: String) throws -> Book {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        if let lens = try? decoder.decode(Lens.self,from:data) { return Book(draft:lens) }
        let book = try decoder.decode(Book.self,from:data)
        guard (book.version ?? 0) <= 1 else { throw CocoaError(.coderReadCorrupt) }
        return book
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
}
@MainActor final class Library: ObservableObject {
    static let shared = Library()
    @Published var book = Book()
    @Published var ready = false
    @Published var failed = false
    private var reading = false
    private var writing = false
    func load() async {
        guard !ready, !reading else { return }
        reading = true
        failed = false
        defer { reading = false }
        do {
            if let raw = try await DM.storageGet("focus-zone") { book = try Book.read(raw) }
            ready = true
        } catch { failed = true }
    }
    func commit(_ next:Book) {
        guard ready else { return }
        book = next
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            repeat {
                let snapshot = book
                do {
                    try await DM.storageSet("focus-zone",snapshot.encode())
                    failed = false
                } catch { failed = true }
                if snapshot == book { break }
            } while true
        }
    }
}
