import Foundation
import DockMagicKit
import Combine

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct Setup: Codable {
    var stock = "", camera = "", iso = "400", count = "36", shift = "0"
    var limit: Int { Int(count.clean) ?? 0 }
    var error: String? {
        if stock.clean.isEmpty || camera.clean.isEmpty { return "Enter a film stock and camera." }
        guard let speed = Int(iso.clean), speed > 0 else { return "ISO needs a positive whole number." }
        guard (1...999).contains(limit) else { return "Use 1 to 999 exposures." }
        return nil
    }
}
struct Shot: Codable {
    var aperture = "", shutter = "", lens = "", note = ""
    var time: Date?
    var valid: Bool { [aperture,shutter,lens,note].contains { !$0.clean.isEmpty } }
}
struct Roll: Codable, Identifiable {
    var id = UUID()
    var setup: Setup
    var loaded = Date()
    var frames = [Shot]()
    var draft = Shot()
    var status: String?
    var full: Bool { frames.count >= setup.limit }
    mutating func log(_ date: Date = Date()) {
        guard status == nil, !full, draft.valid else { return }
        draft.time = date
        frames.append(draft)
        draft.time = nil
        draft.note = ""
    }
    static func stamp(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }
    var csvName: String { "Roll-\(Self.stamp(loaded).prefix(10))-\(id.uuidString.prefix(8)).csv" }
    var csvData: Data { Data(csv.utf8) }
    var csv: String {
        func field(_ s: String) -> String {
            let dangerous = s.clean.first.map { "=+-@".contains($0) } ?? false
            let prefix = dangerous && Double(s.clean) == nil ? "'" : ""
            return "\"" + prefix + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let base = [id.uuidString,Self.stamp(loaded),setup.stock,setup.iso,setup.camera,setup.count,setup.shift,status ?? "Loaded"]
        var output = "Roll,Loaded UTC,Stock,ISO,Camera,Exposures,Push or pull,Status,Frame,Shot UTC,Aperture,Shutter,Lens,Notes\r\n"
        for i in 0..<max(1,frames.count) {
            let f = frames.isEmpty ? Shot() : frames[i]
            let row = base + [frames.isEmpty ? "" : String(i+1),f.time.map(Self.stamp) ?? "",f.aperture,f.shutter,f.lens,f.note]
            output += row.map(field).joined(separator:",") + "\r\n"
        }
        return output
    }
}
struct Book: Codable {
    var version: Int? = 1
    var rolls = [Roll]()
    var current: UUID?
    var setup: Setup? = Setup()
    var active: Roll? { rolls.first { $0.id == current && $0.status == nil } }
    mutating func load() {
        guard var s = setup, s.error == nil else { return }
        s.iso = Int(s.iso.clean).map(String.init) ?? s.iso
        s.count = String(s.limit)
        s.stock = s.stock.clean
        s.camera = s.camera.clean
        if s.shift.clean.isEmpty { s.shift = "0" }
        let r = Roll(setup:s)
        rolls.insert(r, at:0)
        current = r.id
        setup = Setup()
    }
    mutating func finish(_ id: UUID) {
        guard let i = rolls.firstIndex(where: { $0.id == id && $0.status == nil }) else { return }
        rolls[i].status = "Finished"
        if current == id { current = rolls.first { $0.status == nil }?.id }
    }
    func encoded() throws -> Data { try PropertyListEncoder().encode(self) }
    static func read(_ data: Data) throws -> Book {
        var b = try PropertyListDecoder().decode(Book.self,from:data)
        guard (b.version ?? 0) <= 1, Set(b.rolls.map(\.id)).count == b.rolls.count,
              b.rolls.allSatisfy({ $0.setup.error == nil && $0.frames.count <= $0.setup.limit })
        else { throw CocoaError(.fileReadCorruptFile) }
        if b.active == nil { b.current = b.rolls.first { $0.status == nil }?.id }
        if b.setup == nil { b.setup = Setup() }
        return b
    }
}
final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var book = Book()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var writing = false, dirty = false
    private let key = "rollnotes.plist"
    private init() { reload() }
    func reload() {
        failed = false
        Task { @MainActor in
            do {
                if let data = try await DM.dataGet(key) { book = try Book.read(data) }
                ready = true
            } catch { failed = true }
        }
    }
    func change(_ edit: (inout Book)->Void) {
        guard ready else { return }
        edit(&book)
        save()
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(key, book.encoded())
                    unsaved = false
                } catch { unsaved = true }
            }
            writing = false
        }
    }
}
