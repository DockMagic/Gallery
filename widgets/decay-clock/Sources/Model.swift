import SwiftUI
import DockMagicKit
import Combine

let durations = ["seconds","minutes","hours","days","years"]
let factors = [1.0,60,3600,86400,31557600]
let units = ["Bq","kBq","MBq","GBq","µCi","mCi","Ci"]
let presets = ["F-18","Tc-99m","P-32","I-131","Co-60","Cs-137","C-14","Custom"]
let lives = ["109.8","6.01","14.3","8.02","5.27","30.1","5730"]
let scales = [1,2,3,3,4,4,4]
let english = Locale(identifier:"en_US_POSIX")
func clean(_ s:String)->String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
func positive(_ s:String, locale:Locale = .current)->Double? {
    var t = clean(s)
    if locale.decimalSeparator == "," && t.contains(",") { t = t.replacingOccurrences(of:",",with:".") }
    guard t.allSatisfy({"0123456789.eE+-".contains($0)}), let v = Double(t), v.isFinite, v > 0 else {return nil}
    return v
}
func percent(_ f:Double)->String {
    f < 0.01 ? "<1%" : "\(Int((min(1,f)*100).rounded()))%"
}
func dayText(_ d:Date)->String {
    let formatter = DateFormatter()
    formatter.locale = english
    formatter.dateFormat = "MMM d, yyyy  ·  HH:mm"
    return formatter.string(from:d)
}
var calendar:Calendar { var c = Calendar(identifier:.gregorian); c.timeZone = .current; return c }
func minute(_ d:Date)->Date { Date(timeIntervalSince1970:floor(d.timeIntervalSince1970/60)*60) }
let lastDate = Date(timeIntervalSince1970:253402214400)
struct Sample: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var isotope = "F-18"
    var custom = ""
    var amount = ""
    var unit = "MBq"
    var reference = minute(Date())
    var life = ""
    var scale = "hours"
    var label:String { isotope == "Custom" ? clean(custom) : isotope }
    var period:(String,String) {
        if let i = presets.firstIndex(of:isotope), i < lives.count { return (lives[i],durations[scales[i]]) }
        return (clean(life),scale)
    }
    var half:Double {
        guard let i = durations.firstIndex(of:period.1) else { return 0 }
        return (positive(period.0,locale:english) ?? 0)*factors[i]
    }
    func issue(_ now:Date)->String? {
        if clean(name).isEmpty {return "Enter a sample name."}
        if !presets.contains(isotope) || label.isEmpty {return "Enter an isotope."}
        if !half.isFinite || half < 1e-9 || half > 1e100 {return "Use a half-life from 1 ns to 1e100 seconds."}
        if positive(amount,locale:english) == nil || !units.contains(unit) {return "Use a positive activity, such as 2.5 or 1e6."}
        if reference > now || reference.timeIntervalSince1970 < -62135510400 {return "Choose a reference time in the past."}
        return nil
    }
    func fraction(_ d:Date)->Double { exp2(-max(0,d.timeIntervalSince(reference))/half) }
    func activity(_ d:Date)->String {
        let v = positive(amount,locale:english) ?? 0
        let n = max(0,d.timeIntervalSince(reference))/half
        let a = n > 1000 ? exp2(log2(v)-n) : v*exp2(-n)
        let str = a == 0 ? "<5e-324" : (a < 0.01 || a >= 1e6 ? String(format:"%.3g",a) : a.formatted(.number.locale(english).precision(.fractionLength(0...2))))
        return str+" "+unit
    }
}
struct Shelf: Codable {
    var items:[Sample] = []
    var selected:UUID?
    var draft:Sample?
    var current:Sample? { items.first{$0.id == selected} ?? items.first }
    mutating func commit(_ sample:Sample) {
        if let i = items.firstIndex(where:{$0.id == sample.id}) {items[i] = sample} else {items.append(sample)}
        selected = sample.id
        draft = nil
    }
    func encode() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func read(_ raw:String?) throws -> Shelf {
        guard let raw else {return Shelf()}
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let s:Shelf
        if let old = try? decoder.decode([Sample].self,from:data) {s = Shelf(items:old)}
        else {s = try decoder.decode(Shelf.self,from:data)}
        guard Set(s.items.map(\.id)).count == s.items.count,
              s.items.allSatisfy({$0.issue(lastDate) == nil}),
              s.draft.map({$0.reference <= lastDate && $0.reference.timeIntervalSince1970 >= -62135510400}) ?? true
        else {throw CocoaError(.fileReadCorruptFile)}
        return s
    }
}
@MainActor final class Store:ObservableObject {
    static let shared = Store()
    @Published var shelf = Shelf()
    @Published var status = "Loading"
    @Published var error = ""
    private var writing = false
    private var revision = 0
    private let key = "isotope-shelf"
    init(){load()}
    func load(){
        status = "Loading"
        Task {
            do {shelf = try Shelf.read(try await DM.storageGet(key)); status = ""}
            catch {status = "Read error"}
        }
    }
    func save(_ next:Shelf){
        guard let raw = try? next.encode(), raw.utf8.count <= 480000 else {error = "Storage full. Shorten the entry."; return}
        shelf = next
        revision += 1
        guard !writing else {return}
        writing = true
        Task {
            defer {writing = false}
            while true {
                let current = revision
                do {try await DM.storageSet(key,try shelf.encode()); error = ""}
                catch {self.error = "Unsaved changes. Retry."}
                if revision == current {break}
            }
        }
    }
    func change(_ edit:(inout Shelf)->Void){var s = shelf; edit(&s); save(s)}
}

enum DialInput {
    static func year(_ text:String) -> Int? {
        guard text.utf8.count == 4, text.utf8.allSatisfy({(48...57).contains($0)}),
              let y = Int(text), y > 0 else {return nil}
        return y
    }
    static func time(_ text:String,on date:Date,using cal:Calendar = calendar)->Date? {
        guard text.utf8.count == 5, text.dropFirst(2).first == ":",
              (text.prefix(2)+text.suffix(2)).utf8.allSatisfy({(48...57).contains($0)}),
              let h = Int(text.prefix(2)),let m = Int(text.suffix(2)), h < 24,m < 60 else {return nil}
        var parts = cal.dateComponents([.era,.year,.month,.day],from:date)
        parts.hour = h
        parts.minute = m
        guard let d = cal.date(from:parts), cal.isDate(d,inSameDayAs:date),
              cal.component(.hour,from:d) == h,cal.component(.minute,from:d) == m else {return nil}
        return d
    }
    static func clock(_ date:Date)->String {
        String(format:"%02d:%02d",calendar.component(.hour,from:date),calendar.component(.minute,from:date))
    }
}
