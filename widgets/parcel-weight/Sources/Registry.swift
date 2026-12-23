import SwiftUI
import DockMagicKit

struct Parcel: Codable, Equatable {
    let name, version: String
    let bytes, files: Int?
    let dependencies: Int
    let licence: String
    let note: String?
    var date: Date? = nil

    static func url(_ input: String) -> String? {
        let n = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n.utf8.count <= 214, n.range(of: #"^(@[A-Za-z0-9~_-][A-Za-z0-9~_.-]*/)?[A-Za-z0-9~-][A-Za-z0-9~_.-]*$"#, options: .regularExpression) != nil else { return nil }
        return "https://registry.npmjs.org/" + n.replacingOccurrences(of:"/", with:"%2F") + "/latest"
    }
    static func read(_ data: Data, now: Date = Date()) -> Parcel? {
        typealias Object = [String:Any]
        guard let obj = (try? JSONSerialization.jsonObject(with:data)) as? Object,
              let name = obj["name"] as? String, url(name) != nil,
              let v = obj["version"] as? String, !v.isEmpty else { return nil }
        let dist = obj["dist"] as? Object
        func count(_ key:String) -> Int? {
            guard let x = dist?[key] as? NSNumber, CFGetTypeID(x) != CFBooleanGetTypeID(),
                  let i = Int(x.stringValue), i >= 0 else { return nil }
            return i
        }
        let licence = obj["license"] as? String ?? (obj["license"] as? Object)?["type"] as? String
        let note = obj["deprecated"] as? String ?? ((obj["deprecated"] as? Bool) == true ? "No reason given" : "")
        return Parcel(name:name,version:v,bytes:count("unpackedSize"),files:count("fileCount"),
                      dependencies:(obj["dependencies"] as? Object)?.count ?? 0,
                      licence:licence ?? "Unlisted",note:note.isEmpty ? nil : note,date:now)
    }
    static func size(_ bytes:Int?) -> String {
        guard let bytes, bytes >= 0 else { return "Unknown" }
        var value = Double(bytes)
        let units = ["B","kB","MB","GB","TB","PB","EB"]
        var i = 0
        while value >= 999.5 && i < units.count-1 { value /= 1000; i += 1 }
        let digits = i == 0 || value >= 100 ? 0 : (value >= 10 ? 1 : 2)
        let formatted = value.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...digits)))
        return formatted + " " + units[i]
    }
    var size:String { Self.size(bytes) }
}

struct Ledger: Codable {
    var left, right: Parcel?
    var recent: [Parcel] = []
    var draft = ""
    var targetRight = false
    var last: Parcel? { recent.first }
    var tip: Double {
        if left?.bytes == nil && left != nil || right?.bytes == nil && right != nil { return 0 }
        let a = left?.bytes ?? 0, b = right?.bytes ?? 0
        if left == nil || right == nil { return a == b ? 0 : (a > b ? -0.58 : 0.58) }
        return a == b ? 0 : (a > b ? -1 : 1)
    }
    mutating func put(_ parcel:Parcel) {
        if targetRight { right = parcel } else { left = parcel }
        recent.removeAll { $0.name == parcel.name }
        recent.insert(parcel,at:0)
        recent = Array(recent.prefix(6))
        targetRight.toggle()
        draft = ""
    }
    func encode() -> String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(decoding:data,as:UTF8.self)
    }
    static func restore(_ raw:String) -> Ledger? {
        let data = Data(raw.utf8)
        if let state = try? JSONDecoder().decode(Self.self,from:data) { return state }
        if let old = try? JSONDecoder().decode([Parcel].self,from:data) {
            return Ledger(left:old.first,recent:Array(old.prefix(6)),targetRight:!old.isEmpty)
        }
        return nil
    }
}

@MainActor final class PostOffice: ObservableObject {
    static let shared = PostOffice()
    @Published var book = Ledger() { didSet { save() } }
    @Published var ready = false
    @Published var busy = false
    @Published var error = ""
    @Published var storageError = ""
    private var loading = false, saving = false, dirty = false
    private let key = "parcel-weight.v1"
    func load() async {
        guard !loading && !ready else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key), !raw.isEmpty {
                guard let stored = Ledger.restore(raw) else { storageError = "Saved history could not be read."; return }
                book = stored
            }
            storageError = ""
            ready = true
        } catch { storageError = "Could not open history. Reopen to retry." }
    }
    private func save() {
        guard ready else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while dirty {
                dirty = false
                guard let raw = book.encode() else { storageError = "Could not save history."; return }
                do { try await DM.storageSet(key,raw); storageError = "" }
                catch { storageError = "Changes are in memory only." }
            }
        }
    }
    func weigh() {
        guard ready && !busy else { return }
        guard let url = Parcel.url(book.draft) else { error = "Enter a package name like express or @scope/name."; return }
        busy = true
        error = ""
        Task {
            defer { busy = false }
            do {
                let r = try await DM.http(url)
                guard r.status == 200 else {
                    error = r.status == 404 ? "Package not found. Check the name." : "Registry unavailable. Try again."
                    return
                }
                guard !r.truncated, let item = Parcel.read(r.body) else {
                    error = "Could not read this release. Try another package."
                    return
                }
                book.put(item)
            } catch DMError.offline { error = "Offline. Reconnect and weigh again." }
            catch DMError.permissionDenied { error = "Allow registry access in DockMagic." }
            catch { self.error = "Registry unreachable. Check your connection." }
        }
    }
}
