import DockMagicKit
import SwiftUI

struct SentenceRhythm: DockWidget {
    let id = "sentence-rhythm"
    let name = "Sentence Rhythm"
    let symbol = "pianokeys"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 600, height: 604)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Long passage", "Single sentence", "Pointing at a bar", "Save failed"] }
    func tile(_ c: TileContext) -> some View { RhythmTile(c: c) }
    func popup(_ c: PopupContext) -> some View { ScorePopup(c: c) }
}

enum Status { case reading, ready, failed, unsaved, oversized }

struct Archive {
    struct Record: Codable {
        let version: Int?
        let text: String
    }
    enum Failure: Error { case unavailable, newerVersion, oversized }
    private(set) var readable = false
    mutating func read(_ data: Data?) throws -> String {
        readable = false
        var value = ""
        if let data {
            let decoder = JSONDecoder()
            if let plain = try? decoder.decode(String.self, from: data) { value = plain }
            else {
                let record = try decoder.decode(Record.self, from:data)
                guard (0...1).contains(record.version ?? 0) else { throw Failure.newerVersion }
                value = record.text
            }
        }
        readable = true
        return value
    }
    func save(_ text: String) throws -> Data {
        guard readable else { throw Failure.unavailable }
        let data = try JSONEncoder().encode(Record(version: 1, text: text))
        guard data.count <= 5_000_000 else { throw Failure.oversized }
        return data
    }
}

struct Sheet {
    var passage = Passage("")
    var status: Status = .reading
    static let example = "The station fell quiet. A paper cup rolled along the edge of the platform. The wind pushed it back toward my feet. I stopped it with the toe of my boot. Far beyond the bridge, where the tracks curved into the hills, a single light appeared in the rain. At last. The night train was coming home."
    static func preview(_ state: PreviewState?, _ example: String?) -> Sheet {
        if state == .loading { return Sheet() }
        if state == .failed { return Sheet(status: .failed) }
        if state == .empty { return Sheet(status: .ready) }
        let prose = example == "Long passage" ? String(repeating: Self.example + " ", count: 10)
            : example == "Single sentence" ? "Morning came early." : Self.example
        return Sheet(passage: Passage(prose), status: example == "Save failed" ? .unsaved : .ready)
    }
}

final class Manuscript: ObservableObject {
    static let shared = Manuscript()
    @Published private(set) var sheet = Sheet()
    private let filename = "passage.json"
    private var archive = Archive()
    private var writing = false
    private var pending: String?
    private init() { Task { await load() } }

    @MainActor func load() async {
        guard !archive.readable else { return }
        sheet.status = .reading
        do {
            let data = try await DM.dataGet(filename)
            let value = try archive.read(data)
            sheet = Sheet(passage: Passage(value),status: .ready)
        } catch { sheet.status = .failed }
    }
    @MainActor func edit(_ text: String) {
        guard archive.readable else { return }
        sheet = Sheet(passage: Passage(text,after: sheet.passage),status: .ready)
        write()
    }
    @MainActor func write() {
        guard archive.readable else { return }
        pending = sheet.passage.text
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while let value = pending {
                pending = nil
                var result = Status.ready
                do { try await DM.dataSet(filename, archive.save(value)) }
                catch Archive.Failure.oversized { result = .oversized }
                catch { result = .unsaved }
                if pending == nil && sheet.status != result { sheet.status = result }
            }
            writing = false
        }
    }
}
