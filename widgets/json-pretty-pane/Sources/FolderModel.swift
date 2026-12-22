import Foundation
import DockMagicKit
import Combine

struct Archive {
    var enabled = false
    var entries = [String]()
    mutating func record(_ source: String) -> Bool {
        guard enabled, !source.isEmpty else { return false }
        guard source.utf8.count <= 900_000 else { return false }
        entries.removeAll { $0.utf8.elementsEqual(source.utf8) }
        entries.insert(source, at: 0)
        entries = Array(entries.prefix(5))
        return true
    }
    mutating func toggle(_ on: Bool) {
        enabled = on
        if !on { entries = [] }
    }
    func encode() throws -> Data? {
        if !enabled { return nil }
        return try PropertyListEncoder().encode(entries.map { Data($0.utf8) })
    }
    static func read(_ data: Data?) throws -> Archive {
        guard let data else { return Archive() }
        let bytes = try PropertyListDecoder().decode([Data].self, from: data)
        return Archive(enabled: true, entries: bytes.map { String(decoding:$0,as:UTF8.self) })
    }
}

final class FolderModel: ObservableObject {
    static let shared = FolderModel()
    @Published var archive = Archive()
    @Published var ready = false
    @Published var source = ""
    @Published var document = Document()
    @Published var notice = ""
    @Published var storageWarning = ""
    @Published var revision = 0
    private var pending: Task<Void, Never>?
    private let file = "json-folder-history.plist"
    private var writing = false
    private var dirty = false
    private var loading = false

    init(example: String? = nil) {
        if let example {
            ready = example != "loading"
            if example == "empty" || !ready { return }
            let sample = #"{"project":"Moonrise","active":true,"orbit":{"radius":1737.4,"unit":"km","tilt":6.68},"phases":["new","full"],"next":null}"#
            let broken = "{\n  \"project\": \"Moonrise\",\n  \"orbit\": {\n    \"radius\": 1737.4,\n    \"unit\": \"km\",\n  }\n}"
            edit(example == "broken" ? broken : sample, paste: true)
            archive.enabled = true
            _ = archive.record(broken)
            _ = archive.record(sample)
        }
    }
    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            archive = try Archive.read(try await DM.dataGet(file))
            storageWarning = ""
        } catch {
            storageWarning = "Could not read history. Retry in History."
        }
        ready = true
    }
    func edit(_ input: String, paste: Bool = false, restore: Bool = false) {
        let parsed = Document.read(input)
        document = parsed
        source = paste && parsed.valid ? parsed.pretty : input
        revision += 1
        notice = ""
        if paste && !restore && archive.enabled && !input.isEmpty {
            if archive.record(input) { save() }
            else { notify("Over 900 KB · skipped history") }
        }
    }
    func format(minify: Bool) {
        guard document.valid else { return }
        source = minify ? document.mini : document.pretty
        revision += 1
    }
    func notify(_ text: String) {
        pending?.cancel()
        notice = text
        pending = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled { self?.notice = "" }
        }
    }
    func copy(_ text: String, what: String) {
        Task { @MainActor in
            do { try await DM.copy(text); notify("\(what) copied") }
            catch { notify("Could not copy \(what.lowercased())") }
        }
    }
    func export() {
        let data = Data(source.utf8)
        Task { @MainActor in
            do { try await DM.saveFile(name: "document.json", data: data); notify("File saved") }
            catch DMError.cancelled {}
            catch DMError.permissionDenied { notify("File saving requires permission") }
            catch { notify("Could not save file") }
        }
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(file, try archive.encode())
                    storageWarning = ""
                } catch { storageWarning = "History changes were not saved. Retry in History." }
            }
        }
    }
}
