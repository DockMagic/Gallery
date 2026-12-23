import SwiftUI
import DockMagicKit
import Combine

func sine(_ x: Double) -> Double { sin(x * .pi / 180) }
func days(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 - 10957.5 }
func longitude(_ date: Date) -> Double {
    let d = days(date)
    let m = 357.529 + 0.98560028*d
    return 280.46646 + 0.98564736*d + 1.9146*sine(m) + 0.02*sine(2*m) - 0.00569
}
// Meeus, Astronomical Algorithms 48.4
func phase(_ date: Date) -> Double {
    let t = days(date)/36525
    let d = 297.8501921 + 445267.1114034*t - 0.0018819*t*t
    let m = 357.5291092 + 35999.0502909*t
    let p = 134.9633964 + 477198.8675055*t + 0.0087414*t*t
    let a = d + 6.289*sine(p) - 2.1*sine(m) + 1.274*sine(2*d-p)
    return a + 0.658*sine(2*d) + 0.214*sine(2*p) + 0.11*sine(d)
}
func grade(_ f: Double) -> String { f < 0.25 ? "Great" : f < 0.6 ? "Fair" : "Washed out" }
struct Peak: Identifiable {
    let name: String
    let rate: Int
    let evening: Date
    let angle: Double
    var fraction: Double { (1-sine(angle+90))/2 }
    var rating: String { grade(fraction) }
    var percent: String {
        let n = Int((fraction*100).rounded())
        return (n == 25 && fraction < 0.25) || (n == 60 && fraction < 0.6) ? "<\(n)%" : "\(n)%"
    }
    var id: String { "\(yearOf(evening))-\(name)" }
    var label: String {
        let parts = cal.dateComponents([.month,.day], from: evening)
        return cal.shortMonthSymbols[(parts.month ?? 1)-1] + " \(parts.day ?? 1)"
    }
    func time(_ slot:Int) -> Date {
        cal.date(bySettingHour: 17+slot/4, minute:slot%4*15, second:0, of:evening) ?? evening
    }
    func countdown(_ now:Date) -> String {
        let n = cal.dateComponents([.day], from:cal.startOfDay(for:now), to:evening).day ?? 0
        return n == 0 ? "Tonight" : n == 1 ? "1 day" : "\(n) days"
    }
    static let table:[(String,Int,Int,Double,Int)] = [
        ("Quadrantids",1,3,283.15,80),("Lyrids",4,22,32.32,18),
        ("Eta Aquariids",5,6,45.5,50),("S. Delta Aquariids",7,31,128,25),
        ("Perseids",8,13,140,100),("Orionids",10,21,208,20),
        ("Leonids",11,17,235.27,15),("Geminids",12,14,262.2,150),("Ursids",12,22,270.7,10)]
    static func list(_ year:Int) -> [Peak] {
        table.compactMap { name,month,day,target,rate in
            guard var instant = cal.date(from:DateComponents(year:year,month:month,day:day)) else { return nil }
            for _ in 0..<3 {
                let delta = (target-longitude(instant)).remainder(dividingBy:360)
                instant = instant.addingTimeInterval(delta*86400/0.9856)
            }
            let midnight = cal.startOfDay(for:instant.addingTimeInterval(43200))
            guard let evening = cal.date(byAdding:.day,value:-1,to:midnight) else { return nil }
            return Peak(name:name,rate:rate,evening:evening,angle:phase(midnight))
        }
    }
    static func next(_ now:Date) -> Peak? {
        let y = yearOf(now)
        return list(y).first { $0.evening >= cal.startOfDay(for:now) } ?? list(y+1).first
    }
}
var cal: Calendar {
    var c = Calendar(identifier:.gregorian)
    c.locale = Locale(identifier:"en_US_POSIX")
    c.timeZone = .current
    return c
}
func yearOf(_ date:Date) -> Int { cal.component(.year,from:date) }
func countValue(_ s:String) -> Int? {
    let v = s.trimmingCharacters(in:.whitespacesAndNewlines)
    guard v.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(v), n <= 999999999 else { return nil }
    return n
}
struct Note: Codable, Equatable {
    var count:Int?
    var alarm:Date?
    var draft:String?
}
struct Book: Codable, Equatable {
    var version = 1
    var notes:[String:Note] = [:]
    enum Problem:Error { case invalid }
    static func read(_ raw:String?) throws -> Book {
        guard let raw else { return Book() }
        let data = Data(raw.utf8)
        if let old = try? JSONDecoder().decode([String:Int].self,from:data),old["version"] == nil,old.values.allSatisfy({(0...999999999).contains($0)}) {
            return Book(notes:old.mapValues {Note(count:$0)})
        }
        let b = try JSONDecoder().decode(Book.self,from:data)
        guard b.version == 1, b.notes.values.allSatisfy({(0...999999999).contains($0.count ?? 0)}) else {throw Problem.invalid}
        return b
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
}
@MainActor final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var book:Book?
    @Published var error = ""
    @Published var now = Date()
    @Published var busy = false
    private var saving = false
    private var revision = 0
    private var observers = Set<AnyCancellable>()
    init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:name).sink { _ in Task { @MainActor in self.now = Date() } }.store(in:&observers)
        }
        Task { await load() }
    }
    func load() async {
        guard book == nil, !busy else {return}
        busy = true
        defer {busy = false}
        do { book = try Book.read(try await DM.storageGet("journal")); error = "" }
        catch { self.error = "Couldn’t read your journal." }
    }
    func change(_ key:String,_ edit:(inout Note)->Void) {
        guard var b = book else {return}
        var n = b.notes[key] ?? Note()
        edit(&n)
        b.notes[key] = n == Note() ? nil : n
        book = b
        revision += 1
        Task {await save()}
    }
    func save() async {
        guard !saving else {return}
        saving = true
        defer {saving = false}
        while let b = book {
            let r = revision
            do {try await DM.storageSet("journal",try b.encoded())}
            catch {self.error = "Changes aren’t saved."; return}
            if error == "Changes aren’t saved." {error = ""}
            if revision == r {return}
        }
    }
    func remind(_ peak:Peak,_ date:Date?) async {
        guard book != nil,!busy else {return}
        busy = true
        defer {busy = false}
        let key = peak.id.replacingOccurrences(of:" ",with:"-")
        do {
            if let date {
                guard date > Date() else {error = "Pick a later time.";return}
                try await DM.scheduleNotification(id:key,title:"\(peak.name) tonight",body:"Moon \(peak.percent) lit · \(peak.rating). Bring a blanket!",at:date)
            } else {try await DM.cancelNotification(id:key)}
            error = ""
            change(peak.id){$0.alarm = date}
        } catch {self.error = "Reminder unchanged. Check notification access."}
    }
}
