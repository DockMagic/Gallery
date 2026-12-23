import Foundation
import Combine
import DockMagicKit

struct Entry: Codable, Equatable {
    let child, thing: String
    let date: Date
    var retiredChild: Bool? = nil
    var retiredHook: Bool? = nil
    func stamp(zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "MMM d, yyyy · HH:mm"
        return f.string(from: date)
    }
}
struct Book: Codable, Equatable {
    var version: Int? = 2
    var kids = [String]()
    var hooks = [String]()
    var lines = [String:[String]]()
    var absent: [String:Set<String>]? = [:]
    var selected: String?
    var history = [Entry]()
    var nameDraft: String?
    var hookDraft: String?
    var previousLine: [String]?
    var displaced: Entry?
    var editTarget: String?
    var editChild: Bool?
    var editDraft: String?

    mutating func undo() {
        guard let e = history.first, let prior = previousLine,
              prior.count == kids.count, Set(prior) == Set(kids),
              lines[e.thing]?.last == e.child else { return }
        lines[e.thing] = prior
        selected = e.thing
        history.removeFirst()
        if let displaced { history.append(displaced) }
        previousLine = nil
        displaced = nil
    }
    mutating func clearEdit() {
        editTarget = nil
        editChild = nil
        editDraft = nil
    }
    func canRename(_ old:String, to raw:String, child:Bool) -> Bool {
        let list = child ? kids : hooks
        let s = Self.clean(raw)
        return list.contains(old) && s != old && Self.valid(s,child:child) &&
            !list.contains { $0 != old && $0.caseInsensitiveCompare(s) == .orderedSame }
    }
    mutating func rename(_ old:String, to raw:String, child:Bool) {
        guard canRename(old,to:raw,child:child) else { return }
        let s = Self.clean(raw)
        func changed(_ value:String) -> String { value == old ? s:value }
        func updated(_ e:Entry) -> Entry {
            Entry(child:child && e.retiredChild != true ? changed(e.child):e.child,
                  thing:!child && e.retiredHook != true ? changed(e.thing):e.thing,
                  date:e.date,retiredChild:e.retiredChild,retiredHook:e.retiredHook)
        }
        if child {
            kids = kids.map(changed)
            for h in hooks {
                lines[h] = lines[h]?.map(changed)
                if absent?[h]?.remove(old) != nil { absent?[h]?.insert(s) }
            }
            previousLine = previousLine?.map(changed)
        } else {
            hooks = hooks.map(changed)
            lines[s] = lines.removeValue(forKey:old)
            let a = absent?.removeValue(forKey:old)
            absent?[s] = a
            selected = selected.map(changed)
        }
        history = history.map(updated)
        displaced = displaced.map(updated)
        clearEdit()
    }
    mutating func delete(_ s:String, child:Bool) {
        guard (child ? kids:hooks).contains(s) else { return }
        if child {
            kids.removeAll { $0 == s }
            for h in hooks {
                lines[h]?.removeAll { $0 == s }
                absent?[h]?.remove(s)
            }
            previousLine?.removeAll { $0 == s }
        } else {
            hooks.removeAll { $0 == s }
            lines[s] = nil
            absent?[s] = nil
            if selected == s { selected = nil }
        }
        func archived(_ e:Entry) -> Entry {
            var copy = e
            if child && e.child == s { copy.retiredChild = true }
            if !child && e.thing == s { copy.retiredHook = true }
            return copy
        }
        history = history.map(archived)
        displaced = displaced.map(archived)
        if (child ? history.first?.child:history.first?.thing) == s {
            previousLine = nil
            displaced = nil
        }
        clearEdit()
    }
    var focus: String { selected ?? hooks.first ?? "" }
    var ready: Bool { !kids.isEmpty && !hooks.isEmpty }
    func away(_ hook:String) -> Set<String> { absent?[hook] ?? [] }
    func next(_ hook:String) -> String? { lines[hook]?.first { !away(hook).contains($0) } }
    static func clean(_ raw:String) -> String {
        raw.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
    }
    static func valid(_ s:String, child:Bool) -> Bool {
        s.utf8.count <= 80 && s.count <= (child ? 16 : 24) && clean(s) == s &&
        s.contains(where: { $0.isLetter || $0.isNumber }) &&
        !s.unicodeScalars.contains { $0.properties.isBidiControl || $0.properties.generalCategory == .control }
    }
    func problem(_ raw:String, child:Bool) -> String? {
        let s = Self.clean(raw)
        let list = child ? kids : hooks
        if list.count >= (child ? 16 : 24) { return child ? "Limit of 16 children reached." : "Limit of 24 privileges reached." }
        if !Self.valid(s,child:child) { return child ? "Use a name up to 16 characters with a letter or number." : "Use up to 24 characters with a letter or number." }
        if list.contains(where: { $0.caseInsensitiveCompare(s) == .orderedSame }) { return "Already added. Try a different name." }
        return nil
    }
    mutating func add(_ raw:String, child:Bool = true) {
        guard problem(raw,child:child) == nil else { return }
        let s = Self.clean(raw)
        if child {
            kids.append(s)
            previousLine?.insert(s,at:0)
            for h in hooks { lines[h]?.insert(s,at:0) }
            nameDraft = nil
        } else {
            hooks.append(s)
            lines[s] = Array(kids.reversed())
            selected = s
            hookDraft = nil
        }
    }
    mutating func toggle(_ s:String) {
        guard kids.contains(s), ready else { return }
        let h = focus
        var a = away(h)
        if !a.insert(s).inserted { a.remove(s) }
        if absent == nil { absent = [:] }
        absent?[h] = a
    }
    static func safe(_ date:Date) -> Bool { (-62135596800..<253402300800).contains(date.timeIntervalSince1970) }
    mutating func use(_ s:String, at date:Date = Date()) {
        let h = focus
        guard let i = lines[h]?.firstIndex(of:s), !away(h).contains(s), Self.safe(date) else { return }
        previousLine = lines[h]
        displaced = history.count == 20 ? history.last:nil
        lines[h]?.remove(at:i)
        lines[h]?.append(s)
        history.insert(Entry(child:s,thing:h,date:date),at:0)
        history = Array(history.prefix(20))
    }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    enum Failure: Error { case invalid }
    static func read(_ raw:String) throws -> Book {
        var b = try JSONDecoder().decode(Book.self,from:Data(raw.utf8))
        let names = Set(b.kids)
        guard [1,2].contains(b.version ?? 1), b.kids.count <= 16, b.hooks.count <= 24,
              names.count == b.kids.count, Set(b.hooks).count == b.hooks.count,
              b.kids.allSatisfy({ valid($0,child:true) }), b.hooks.allSatisfy({ valid($0,child:false) }),
              Set(b.lines.keys) == Set(b.hooks), b.selected.map(b.hooks.contains) ?? true,
              b.lines.values.allSatisfy({ $0.count == names.count && Set($0) == names }),
              (b.absent ?? [:]).allSatisfy({ b.hooks.contains($0.key) && $0.value.isSubset(of:names) }),
              b.history.count <= 20, b.history.allSatisfy({ safe($0.date) && valid($0.child,child:true) && valid($0.thing,child:false) }),
              (b.nameDraft ?? "").utf8.count <= 512, (b.hookDraft ?? "").utf8.count <= 512
        else { throw Failure.invalid }
        if let prior = b.previousLine {
            guard let e = b.history.first, prior.count == names.count, Set(prior) == names,
                  b.lines[e.thing] == prior.filter({ $0 != e.child }) + [e.child] else { throw Failure.invalid }
        }
        if let e = b.displaced {
            guard b.history.count == 20, safe(e.date), valid(e.child,child:true), valid(e.thing,child:false) else { throw Failure.invalid }
        }
        b.version = 2
        b.absent = b.absent ?? [:]
        return b
    }
    static let example:Book = {
        var b = Book()
        for s in ["Leo","Ivy","Mia"] { b.add(s) }
        for s in ["Front seat","Film pick","Lift button"] { b.add(s,child:false) }
        let date = Date(timeIntervalSince1970:1775131200)
        b.use("Mia",at:date)
        b.use("Ivy",at:date.addingTimeInterval(60))
        b.selected = "Film pick"
        b.use("Mia",at:date.addingTimeInterval(3600))
        b.selected = "Front seat"
        b.toggle("Leo")
        return b
    }()
}

final class Keeper: ObservableObject {
    static let shared = Keeper()
    @Published var book = Book()
    @Published var state = "Loading"
    private var writing = false
    private let key = "turn-keeper"
    private init() { load() }
    func load() {
        state = "Loading"
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
                state = ""
            } catch { state = "Read error" }
        }
    }
    func edit(_ change:(inout Book)->Void) {
        guard state.isEmpty else { return }
        var copy = book
        change(&copy)
        book = copy
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        state = ""
        Task { @MainActor in
            defer { writing = false }
            do {
                while true {
                    let snapshot = book
                    try await DM.storageSet(key,try snapshot.saved())
                    if snapshot == book { break }
                }
            } catch { state = "Unsaved" }
        }
    }
    func display(_ preview:Bool,_ face:PreviewState?) -> (Book,String) {
        guard preview else { return (book,state) }
        switch face {
        case .empty: return (Book(),"")
        case .failed: return (Book(),"Read error")
        case .loading: return (Book(),"Loading")
        default: return (.example,"")
        }
    }
}
