import SwiftUI
import DockMagicKit
import Combine
import ImageIO

var cal: Calendar { Calendar(identifier: .gregorian) }
func day(_ d: Date) -> Date { cal.startOfDay(for:d) }
func shift(_ d:Date,_ n:Int,_ unit:Calendar.Component = .day)->Date {
    cal.date(byAdding:unit,value:n,to:day(d)) ?? day(d)
}
func stamp(_ d:Date)->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "MMM d, yyyy"
    return f.string(from:d)
}
func money(_ cents:Decimal)->String {
    let f = NumberFormatter()
    f.locale = .current
    f.numberStyle = .decimal
    f.minimumFractionDigits = 2
    f.maximumFractionDigits = 2
    return f.string(from:NSDecimalNumber(decimal:cents/100)) ?? "Unavailable"
}
func priceCents(_ raw:String, locale:Locale = .current)->Int? {
    let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
    guard s.count <= 24 else {return nil}
    let parts = s.components(separatedBy:locale.decimalSeparator ?? ".")
    let groups = (parts.first ?? "").components(separatedBy:locale.groupingSeparator ?? ",")
    let whole = groups.joined()
    let frac = parts.count == 2 ? parts[1] : "00"
    guard parts.count <= 2, groups.count == 1 || ((groups.first?.count ?? 0) <= 3 && groups.dropFirst().allSatisfy{$0.count == 3}),
          groups.first != "", whole.count <= 12, (1...2).contains(frac.count),
          (whole+frac).allSatisfy({$0.isASCII && $0.isNumber}) else {return nil}
    return Int(whole+frac+(frac.count == 1 ? "0":""))
}
struct Due {
    let date:Date
    let kind:String
    var reminder:Date {
        let d = kind == "Return" ? shift(date,-3) : shift(date,-1,.month)
        return cal.date(bySettingHour:9,minute:0,second:0,of:d) ?? d
    }
    func left(_ now:Date)->String {
        let n = cal.dateComponents([.day],from:day(now),to:date).day ?? 0
        return n == 0 ? "Today" : n == 1 ? "1 day" : "\(n) days"
    }
}
struct Slip: Codable,Identifiable {
    var id = UUID()
    var item = "", shop = "", price = "", days = "30", months = "12", location = ""
    var bought = cal.dateComponents([.year,.month,.day],from:Date())
    var returned:Bool?
    var photo:String?
    var cents:Int?
    var date:Date {
        get {cal.date(from:bought) ?? Date()}
        set {bought = cal.dateComponents([.year,.month,.day],from:newValue)}
    }
    var issue:String? {
        if item.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || shop.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {return "Enter an item and shop."}
        if priceCents(price) == nil {return "Use a price up to 12 digits with at most two decimals."}
        if day(date) > day(Date()) {return "Choose a purchase date through today."}
        guard let d = Int(days), (0...36500).contains(d), let m = Int(months), (0...1200).contains(m) else {return "Use 0–36500 days and 0–1200 months."}
        return nil
    }
    var deadlines:[Due] {
        var list = [Due]()
        if let n = Int(days), (1...36500).contains(n) {list.append(Due(date:shift(date,n),kind:"Return"))}
        if let n = Int(months), (1...1200).contains(n) {list.append(Due(date:shift(date,n,.month),kind:"Warranty"))}
        return list.sorted{$0.date < $1.date}
    }
    func next(_ now:Date)->Due? {returned == true ? nil : deadlines.first{$0.date >= day(now)}}
    var total:Decimal {Decimal(cents ?? priceCents(price) ?? 0)}
}
struct Notice:Codable,Equatable {
    var date:Date
    var body:String
}
struct Book:Codable {
    var slips:[Slip] = []
    var draft:Slip?
    var muted:Bool?
    var queued:[String:Notice]?
    var recovered:Decimal {slips.filter{$0.returned == true}.reduce(Decimal.zero){$0+$1.total}}
    func sorted(_ now:Date,_ query:String = "")->[Slip] {
        let rows = slips.filter{query.isEmpty || [$0.item,$0.shop,$0.location,stamp($0.date)].joined(separator:" ").localizedCaseInsensitiveContains(query)}
        let ranked:[(Slip,Date)] = rows.map{($0,$0.next(now)?.date ?? Date.distantFuture)}
        let ordered = ranked.sorted{a,b in a.1 == b.1 ? a.0.date > b.0.date : a.1 < b.1}
        return ordered.map{$0.0}
    }
    func notices(_ now:Date)->[String:Notice] {
        var result = [String:Notice]()
        if muted != true {
            for s in slips where s.returned != true {
                for d in s.deadlines where d.reminder > now && d.reminder.timeIntervalSince(now) < 30*86400 {
                    result[s.id.uuidString+d.kind] = Notice(date:d.reminder,body:"\(s.item.prefix(90)) • \(d.kind) ends \(stamp(d.date))")
                }
            }
        }
        return result
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 500000 else {throw CocoaError(.fileWriteOutOfSpace)}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ str:String)throws->Book {
        let data = Data(str.utf8)
        if let old = try? JSONDecoder().decode([Slip].self,from:data){return Book(slips:old)}
        return try JSONDecoder().decode(Book.self,from:data)
    }
    static func demo(_ now:Date)->Book {
        var b = Book()
        for (name,shop,p,n) in [("Kettle","Kitchen Supply",4995,28),("Desk lamp","Light Studio",8400,19),("Rain boots","Outdoor Market",5950,11),("Hand mixer","Kitchen Supply",3900,62),("Linen shirt","Cloth Hall",3200,32)] {
            var s = Slip(item:name,shop:shop,price:money(Decimal(p)),location:"Blue folder",cents:p)
            s.date = shift(now,-n)
            s.returned = name == "Linen shirt"
            b.slips.append(s)
        }
        return b
    }
}
@MainActor final class Store:ObservableObject {
    static let shared = Store()
    @Published var motion = SlipMotion()
    @Published var book = Book()
    @Published var status = "Loading"
    @Published var warning = ""
    @Published var photoError = ""
    @Published var alertError = ""
    @Published var now = Date()
    private var writing = false, dirty = false, sync = false
    private var trash = Set<String>()
    private var bag = Set<AnyCancellable>()
    init(){
        for name in [Notification.Name.NSCalendarDayChanged,Notification.Name.NSSystemTimeZoneDidChange,NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.publisher(for:name).receive(on:RunLoop.main).sink{[weak self] _ in self?.tick()}.store(in:&bag)
        }
        Task {await load()}
    }
    func tick(){
        now = Date()
        if status.isEmpty {save(true)}
    }
    func load() async {
        status = "Loading"
        do {
            if let str = try await DM.storageGet("spike"){book = try Book.read(str)}
            status = ""
            tick()
        } catch {status = "Read error"}
    }
    func save(_ reconcile:Bool = false){
        guard status.isEmpty else{return}
        dirty = true
        sync = sync || reconcile
        guard !writing else{return}
        writing = true
        Task {
            defer {writing = false}
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet("spike",book.encoded())
                    warning = ""
                } catch {warning = "Changes unsaved. Check storage or shorten the slip."; sync = true; continue}
                if dirty {continue}
                for key in trash {
                    if !book.slips.contains(where:{$0.photo == key}) && book.draft?.photo != key {
                        do {try await DM.dataSet(key,nil);trash.remove(key)} catch {photoError = "Couldn’t remove the old photo."}
                    }
                }
                if sync {
                    sync = false
                    await reconcileAlerts()
                }
            }
        }
    }
    func reconcileAlerts() async {
        let desired = book.notices(Date())
        let keys = desired.keys.sorted{(desired[$0]?.date ?? .distantFuture) < (desired[$1]?.date ?? .distantFuture)}
        let active = Set(keys.prefix(40))
        let old = book.queued ?? [:]
        var queue = old.filter{$0.value.date > Date()}
        alertError = keys.count > 40 ? "Only the next 40 alerts can be scheduled." : ""
        do {
            for k in queue.keys where !active.contains(k) || desired[k] != queue[k] {
                try await DM.cancelNotification(id:k)
                queue[k] = nil
            }
            for k in keys.prefix(40) where queue[k] == nil {
                if let n = desired[k] {
                    try await DM.scheduleNotification(id:k,title:"Return Spike",body:n.body,at:n.date)
                    queue[k] = n
                }
            }
        } catch {alertError = "Alerts incomplete. Check notification access and retry."}
        if queue != old {book.queued = queue; dirty = true}
    }
    func change(_ s:Slip?,id:UUID){
        let original = book.slips.first{$0.id == id}
        motion = SlipMotion(leaving:s == nil || (s?.returned == true && original?.returned != true))
        if let photo = book.slips.first(where:{$0.id == id})?.photo {trash.insert(photo)}
        book.slips.removeAll{$0.id == id}
        if let s {book.slips.insert(s,at:0)}
        save(true)
    }
    func draft(_ s:Slip?){
        if let key = book.draft?.photo, key != s?.photo {trash.insert(key)}
        book.draft = s
        save()
    }
    func pick(_ id:UUID) async {
        photoError = ""
        do {
            let file = try await DM.pickFile()
            let key = UUID().uuidString+".jpg"
            guard let src = CGImageSourceCreateWithData(file.data as CFData,nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:2400] as CFDictionary),
                  let data = NSBitmapImageRep(cgImage:cg).representation(using:.jpeg,properties:[.compressionFactor:0.82]),data.count < 5000000 else {photoError = "Choose a smaller, readable picture.";return}
            try await DM.dataSet(key,data)
            guard var s = book.draft,s.id == id else {try await DM.dataSet(key,nil);return}
            s.photo = key
            draft(s)
        } catch {photoError = "Photo unavailable. Check file access or storage."}
    }
}
