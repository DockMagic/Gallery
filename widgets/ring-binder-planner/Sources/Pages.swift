import Foundation
import Combine
import DockMagicKit

enum Dates {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .autoupdatingCurrent
        cal.firstWeekday = 2
        return cal
    }
    static func key(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year,.month,.day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    static func date(_ key: String) -> Date? {
        let pieces = key.components(separatedBy: "-").compactMap { Int($0) }
        guard pieces.count == 3, let day = calendar.date(from: DateComponents(year: pieces[0], month: pieces[1], day: pieces[2], hour: 12)), self.key(day) == key else { return nil }
        return day
    }
    // Build date formats once so searching thousands of pages stays responsive.
    private static let formats: [String:DateFormatter] = {
        let patterns = ["d","EEE","EEEE","MMM","MMM d","MMMM d","MMMM yyyy","MMM d, yyyy",
                        "EEE, MMM d, yyyy","EEEE, MMM d","EEEE MMMM d","EEEE, MMMM d"]
        return Dictionary(uniqueKeysWithValues:patterns.map { ($0,formatter($0)) })
    }()
    static func label(_ date: Date, _ pattern: String) -> String {
        (formats[pattern] ?? formatter(pattern)).string(from:date)
    }
    private static func formatter(_ pattern:String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = pattern
        return f
    }
    static func add(_ date: Date, _ days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }
    static func week(_ date: Date) -> [Date] {
        let start = (calendar.component(.weekday, from: date) + 5) % 7
        return (0..<7).map { add(date,$0-start) }
    }
    static func month(_ date: Date) -> [Date] {
        let first = add(date,1-calendar.component(.day, from: date))
        let monday = week(first)[0]
        return (0..<42).map { add(monday,$0) }
    }
    static func time(_ hour: Int) -> String {
        guard hour >= 0 else { return "Anytime" }
        return "\(hour % 12 == 0 ? 12 : hour % 12) \(hour < 12 ? "AM" : "PM")"
    }
    static var demo: Date { date("2026-05-14")! }
}

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var text = ""
    var hour = -1
    var done = false
    var pending: Bool { !text.clean.isEmpty && !done }
}
struct Page: Codable {
    var priorities = (0..<3).map { _ in Entry() }
    var events: [Entry] = []
    var notes = ""
    var items: [Entry] {
        (priorities + events.sorted { $0.hour < $1.hour }).filter { !$0.text.clean.isEmpty }
    }
    var empty: Bool { items.isEmpty && notes.clean.isEmpty }
    mutating func take(_ id: UUID) -> Entry? {
        if let n = priorities.firstIndex(where: { $0.id == id }) {
            let old = priorities[n]
            priorities[n] = Entry()
            return old
        }
        guard let n = events.firstIndex(where: { $0.id == id }) else { return nil }
        return events.remove(at: n)
    }
    mutating func put(_ entry: Entry) {
        if entry.hour < 0, let i = priorities.firstIndex(where: { $0.text.clean.isEmpty }) {
            priorities[i] = entry
        } else { events.append(entry) }
    }
}
struct Checklist: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var items: [Entry] = []
    var title: String { name.clean.isEmpty ? "Untitled list" : name.clean }
}
struct ResultLine: Identifiable {
    var id = UUID()
    var date: Date?
    var list: UUID?
    var label: String
    var text: String
}
struct Book: Codable {
    var pages: [String: Page] = [:]
    var lists: [Checklist] = []
    subscript(_ date: Date) -> Page {
        get { pages[Dates.key(date)] ?? Page() }
        set { pages[Dates.key(date)] = newValue }
    }
    @discardableResult mutating func move(_ id: UUID, from: Date, to: Date) -> Bool {
        guard Dates.key(from) != Dates.key(to), let entry = self[from].take(id) else { return false }
        self[to].put(entry)
        return true
    }
    mutating func carry(_ day: Date) -> Int {
        let open = self[day].items.filter(\.pending)
        for item in open { move(item.id, from: day, to: Dates.add(day,1)) }
        return open.count
    }
    func next(_ now: Date) -> (String,String)? {
        let today = Dates.key(now)
        let hour = Dates.calendar.component(.hour, from: now)
        for key in pages.keys.filter({ $0 >= today }).sorted() {
            guard let page = pages[key], let day = Dates.date(key) else { continue }
            let first = page.events.filter { $0.pending && $0.hour >= (key == today ? hour : 0) }.min { $0.hour < $1.hour }
            if let event = first ?? page.items.first(where: { $0.hour < 0 && $0.pending }) {
                let when = event.hour < 0 ? "Priority" : Dates.time(event.hour)
                return (key == today ? when : Dates.label(day,"MMM d") + " · " + when, event.text)
            }
        }
        return nil
    }
    func search(_ query: String) -> [ResultLine] {
        guard !query.clean.isEmpty else { return [] }
        func matches(_ s: String) -> Bool {
            s.range(of: query.clean, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        var hits = [ResultLine]()
        for key in pages.keys.sorted(by: >) {
            guard let day = Dates.date(key), let page = pages[key], !page.empty else { continue }
            let title = Dates.label(day,"EEE, MMM d, yyyy")
            let all = matches(key + " " + title + " " + Dates.label(day, "EEEE MMMM d"))
            for item in page.items {
                let tag = item.hour < 0 ? "Priority" : Dates.time(item.hour)
                if all || matches(item.text + " " + tag) {
                    hits.append(ResultLine(date: day, label: title + " · " + tag, text: item.text))
                }
            }
            if !page.notes.clean.isEmpty && (all || matches(page.notes) || matches("Notes")) {
                hits.append(ResultLine(date: day,label: title + " · Notes",text: page.notes))
            }
        }
        for list in lists {
            if matches(list.title) { hits.append(ResultLine(list: list.id,label: "List",text: list.title)) }
            for item in list.items where matches(item.text) {
                hits.append(ResultLine(list: list.id,label: list.title,text: item.text))
            }
        }
        return hits
    }
    static var sample: Book {
        var book = Book()
        let day = Dates.demo
        book[day].priorities = [Entry(text:"Send the first draft",done:true),Entry(text:"Choose paper samples"),Entry(text:"Book a studio visit")]
        book[day].events = [Entry(text:"Morning walk",hour:7,done:true),Entry(text:"Sketch ideas",hour:9,done:true),Entry(text:"Design review",hour:14),Entry(text:"Pick up prints",hour:16),Entry(text:"Dinner on the terrace",hour:19)]
        book[day].notes = "Try the warm ivory stock for the cover.\nBring a few swatches to the studio."
        for (n,s) in [(-3,"Plan the week"),(-2,"Market"),(-1,"Pottery class"),(1,"Library"),(2,"Hike the ridge"),(3,"Sunday brunch"),(8,"Gallery opening"),(-10,"Drawing class")] {
            book[Dates.add(day,n)].events = [Entry(text:s,hour:10)]
        }
        book.lists = [Checklist(name:"Studio supplies",items:[Entry(text:"Watercolor paper",done:true),Entry(text:"India ink"),Entry(text:"Soft pencils")]), Checklist(name:"Weekend trips",items:[Entry(text:"The lake trail")])]
        return book
    }
    func encoded() throws -> Data {
        var clean = self
        clean.pages = pages.filter { !$0.value.empty }
        return try JSONEncoder().encode(clean)
    }
    static func decode(_ data: Data) throws -> Book {
        let book = try JSONDecoder().decode(Book.self,from:data)
        guard book.pages.allSatisfy({ Dates.date($0.key) != nil && $0.value.priorities.count == 3 }) else { throw CocoaError(.fileReadCorruptFile) }
        return book
    }
}

@MainActor final class BinderStore: ObservableObject {
    static let shared = BinderStore()
    @Published var book = Book() { didSet { save() } }
    @Published var ready = false
    @Published var loadFailed = false
    @Published var saveFailed = false
    private let file = "binder.json"
    private var saving = false
    private var dirty = false
    private var previewOnly = false
    init(preview: Book? = nil) {
        if let preview { previewOnly = true; book = preview; ready = true }
        else { Task { await load() } }
    }
    func load() async {
        guard !ready else { return }
        loadFailed = false
        do {
            if let data = try await DM.dataGet(file) { book = try Book.decode(data) }
            ready = true
        } catch { loadFailed = true }
    }
    func save() {
        guard ready, !previewOnly else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(file,book.encoded())
                    saveFailed = false
                } catch { saveFailed = true }
            }
            saving = false
        }
    }
}
