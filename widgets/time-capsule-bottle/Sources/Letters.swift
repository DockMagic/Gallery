import SwiftUI
import Combine
import DockMagicKit

func coastCalendar(_ zone: String) -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: zone) ?? .current
    return cal
}
func stamp(_ date: Date, _ zone: String = TimeZone.current.identifier) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.timeZone = coastCalendar(zone).timeZone
    f.dateFormat = "MMM d, yyyy"
    return f.string(from: date)
}
struct Letter: Identifiable, Codable {
    var id = UUID()
    var text: String
    var sent: Date
    var due: Date
    var zone = TimeZone.current.identifier
    var opened: Date?
    var alertID: String { "coast-\(Int(due.timeIntervalSince1970))" }
    func days(_ now: Date) -> Int {
        let cal = coastCalendar(zone)
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: due)).day ?? 0)
    }
}
struct Journal: Codable {
    var letters = [Letter]()
    var draft = ""
    var date = Calendar.current.date(byAdding:.month,value:1,to:Date())!
    var alerts = true
    var queued = Set<String>()
    var pending: [Letter] { letters.filter { $0.opened == nil }.sorted { $0.due < $1.due } }
    var archive: [Letter] { letters.filter { $0.opened != nil }.sorted { $0.opened! > $1.opened! } }
    mutating func seal(_ now: Date) -> Bool {
        let due = Calendar.current.startOfDay(for:date)
        guard due > now, !draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return false }
        letters.append(Letter(text:draft,sent:now,due:due))
        draft = ""
        return true
    }
    mutating func open(_ id: UUID, at now: Date) -> Letter? {
        guard let i = letters.firstIndex(where:{$0.id == id}), letters[i].due <= now else { return nil }
        if letters[i].opened == nil { letters[i].opened = now }
        return letters[i]
    }
    func targets(_ now: Date) -> [Letter] {
        guard alerts else { return [] }
        var seen = Set<String>()
        return pending.filter { $0.due.timeIntervalSince(now) <= 30*86400 && seen.insert($0.alertID).inserted }
    }
}
@MainActor final class Logbook: ObservableObject {
    static let shared = Logbook()
    @Published var book = Journal()
    @Published var ready = false
    @Published var failed = false
    @Published var saveError = false
    @Published var alertError = false
    @Published var now = Date()
    private var loading = false
    private var saving = false
    private var dirty = false
    private var syncing = false
    private var again = false
    private var bag = Set<AnyCancellable>()
    init() {
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in self?.tick() }.store(in:&bag)
    }
    func load() async {
        guard !loading else { return }
        if ready { tick(); return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            if let data = try await DM.dataGet("letters.json") {
                book = try JSONDecoder().decode(Journal.self,from:data)
            }
            ready = true
            tick()
        } catch { failed = true }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet("letters.json",JSONEncoder().encode(book))
                    saveError = false
                } catch { saveError = true }
            }
        }
    }
    func tick() {
        now = Date()
        guard ready else { return }
        if syncing { again = true; return }
        syncing = true
        Task {
            defer { syncing = false; if again { again = false; tick() } }
            let targets = book.targets(now)
            let obsolete = book.queued.subtracting(targets.map(\.alertID))
            var trouble = false
            for id in obsolete {
                do {
                    try await DM.cancelNotification(id:id)
                    book.queued.remove(id)
                    save()
                } catch { trouble = true }
            }
            for letter in targets where !book.queued.contains(letter.alertID) {
                guard book.alerts else { break }
                do {
                    let body = "Mail has washed ashore. Open your letter in Time Capsule."
                    if letter.due <= Date() {
                        try await DM.notify(title:"Time Capsule",body:body,sound:true)
                    } else {
                        try await DM.scheduleNotification(id:letter.alertID,title:"Time Capsule",body:body,at:letter.due)
                    }
                    book.queued.insert(letter.alertID)
                    save()
                } catch { trouble = true; break }
            }
            alertError = trouble
        }
    }
}
