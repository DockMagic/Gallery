import Foundation
import SwiftUI
import DockMagicKit

struct Tray: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var days: Int
    var dates: [Date] = []
    var skips: [Date]? = []
    var out: Date?
    var done: Bool { dates.count >= days }
    static func limit(_ n: Int) -> Int { min(14,max(7,n)) }
    static func clean(_ s: String) -> String {
        s.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
    }
    static func minutes(_ index: Int, _ length: Int) -> Int {
        let steps = limit(length)-1
        return 120 + Int((1320 * Double(min(steps,max(0,index))) / Double(steps)).rounded())
    }
    func duration(_ i: Int) -> String {
        let m = Self.minutes(i,days)
        return "\(m/60)h" + (m%60 == 0 ? "" : " \(m%60)m")
    }
    var hours: String { duration(dates.count) }
    var due: Date? { out?.addingTimeInterval(Double(Self.minutes(dates.count,days))*60) }
    func nextDeadline(after now: Date) -> Date? {
        guard !done, let due, due > now else { return nil }
        return due
    }
    var angle: Double { 5 + 77 * Double(min(dates.count,Self.limit(days)))/Double(Self.limit(days)) }
    func skipped(_ now: Date) -> Bool { skips?.last.map { Calendar.current.isDate($0,inSameDayAs:now) } ?? false }
    func rested(_ now: Date) -> Bool { dates.last.map { Calendar.current.isDate($0,inSameDayAs:now) } ?? false }
    func planned(_ i:Int, _ now:Date) -> Date {
        if dates.indices.contains(i) { return dates[i] }
        if let out { return Calendar.current.date(byAdding:.day,value:min(14,max(0,i))-dates.count,to:out) ?? out }
        let shift = skipped(now) || rested(now) ? 1 : 0
        return Calendar.current.date(byAdding:.day,value:min(14,max(0,i))-dates.count+shift,to:now) ?? now
    }
    mutating func skip(_ now:Date) {
        guard !done, !rested(now), !skipped(now) else { return }
        out = nil
        skips = (skips ?? []) + [now]
    }
    mutating func tick(_ now:Date) {
        guard !done, !skipped(now), !rested(now) else { return }
        dates.append(out ?? now)
        out = nil
    }
    func status(_ now:Date) -> String {
        if done { return "Finished" }
        if let due {
            let next = Calendar.current.isDate(now,inSameDayAs:due) ? "" : " tomorrow"
            return due <= now ? "Bring in now!" : "Bring in " + clock(due) + next
        }
        if skipped(now) { return "Skipped today" }
        if rested(now) { return "Done today" }
        return "Today"
    }
}
func clock(_ date:Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f.string(from:date)
}
func stamp(_ date:Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "MMM d"
    return f.string(from:date)
}
struct Draft: Codable {
    var edit: UUID?
    var name = ""
    var days = 7
}
struct Journal: Codable {
    var trays:[Tray] = []
    var selected:UUID?
    var alerts:Bool? = true
    var draft:Draft?
    var pending:[String]? = []
    var active:Tray? { trays.first { $0.id == selected && !$0.done } ?? trays.first { !$0.done } }
    var current:Tray? { trays.first { $0.id == selected } ?? active ?? trays.first }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ value:String) throws -> Journal {
        let data = Data(value.utf8)
        let decoder = JSONDecoder()
        var book:Journal
        if let old = try? decoder.decode([Tray].self,from:data) { book = Journal(trays:old) }
        else { book = try decoder.decode(Self.self,from:data) }
        guard Set(book.trays.map(\.id)).count == book.trays.count else { throw CocoaError(.coderReadCorrupt) }
        for i in book.trays.indices {
            let t = book.trays[i]
            guard t.dates.count <= 14, ([t.out].compactMap{$0}+t.dates+(t.skips ?? [])).allSatisfy({ abs($0.timeIntervalSince1970) < 253402300800 }) else { throw CocoaError(.coderReadCorrupt) }
            book.trays[i].days = max(t.dates.count,Tray.limit(t.days))
            if t.done { book.trays[i].out = nil }
            if Tray.clean(t.name).isEmpty { book.trays[i].name = "Unnamed tray" }
        }
        if let d = book.draft { book.draft?.days = Tray.limit(d.days) }
        return book
    }
}
@MainActor final class Garden:ObservableObject {
    static let shared = Garden()
    @Published var book = Journal()
    @Published var phase = "Loading"
    @Published var warning = ""
    @Published var alarmError = ""
    @Published var lift = 0
    var scheduled = [UUID:Tray]()
    var loading = false
    var writing = false
    var dirty = false
    var syncing = false
    var again = false
    func load() async {
        guard !loading, !phase.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            if let s = try await DM.storageGet("garden") { book = try Journal.read(s) }
            phase = ""
            sync()
        } catch { phase = "Load failed" }
    }
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet("garden",try book.encode())
                    warning = ""
                } catch { warning = "Changes unsaved. Check storage." }
            }
            writing = false
        }
    }
    func change(_ tray:Tray, delete:Bool = false, tick:Bool = false) {
        if let i = book.trays.firstIndex(where:{$0.id == tray.id}) {
            if book.trays[i].out != nil {
                book.pending = Array(Set((book.pending ?? []) + [tray.id.uuidString]))
            }
            if delete { book.trays.remove(at:i) } else { book.trays[i] = tray }
        } else if !delete { book.trays.append(tray) }
        book.selected = delete ? book.active?.id : tray.id
        if tick { lift &+= 1 }
        save()
        sync()
    }
    func sync() {
        again = true
        guard !syncing else { return }
        syncing = true
        Task {
            while again {
                again = false
                var issue = ""
                for id in book.pending ?? [] {
                    do {
                        try await DM.cancelNotification(id:id)
                        if let key = UUID(uuidString:id) { scheduled[key] = nil }
                        book.pending?.removeAll { $0 == id }
                        save()
                    } catch { issue = "Couldn’t cancel an earlier alert." }
                }
                for tray in book.trays {
                    guard let end = tray.due, end > Date() else { continue }
                    do {
                        if book.alerts == false { try await DM.cancelNotification(id:tray.id.uuidString); scheduled[tray.id] = nil }
                        else if scheduled[tray.id] == tray { continue }
                        else { try await DM.scheduleNotification(id:tray.id.uuidString,title:"Bring in \(tray.name)",body:"Outdoor time is up. Tick the day in Harden Off.",at:end); scheduled[tray.id] = tray }
                    } catch { issue = book.alerts == false ? "Couldn’t cancel alerts." : "Some alerts are off. Check permission or limits." }
                }
                alarmError = issue
            }
            syncing = false
        }
    }
}
