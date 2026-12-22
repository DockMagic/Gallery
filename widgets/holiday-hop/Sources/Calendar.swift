import SwiftUI
import Combine
import DockMagicKit

let english = Locale(identifier:"en_US")
func country(_ code:String)->String { english.localizedString(forRegionCode:code) ?? code }
let regions = "AD AG AI AL AM AO AR AT AU AW AX BA BB BD BE BF BG BH BI BJ BL BM BO BQ BR BS BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG ER ES ET FI FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GT GW GY HK HN HR HT HU ID IE IM IQ IS IT JE JM JP KE KH KI KM KN KR KY KZ LC LI LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MN MP MQ MR MS MT MW MX MZ NA NC NE NF NG NI NL NO NR NU NZ PA PE PF PG PH PL PM PN PR PT PW PY RO RS RU RW SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TG TK TN TO TR TT TV TZ UA UG US UY VA VC VE VG VI VN VU WF WS YE ZA ZM ZW".components(separatedBy:" ").sorted { country($0) < country($1) }
var cal: Calendar {
    var c = Calendar(identifier:.gregorian)
    c.locale = english
    c.timeZone = .current
    return c
}
func label(_ date:Date,_ pattern:String)->String {
    let f = DateFormatter()
    f.locale = english
    f.calendar = cal
    f.dateFormat = pattern
    return f.string(from:date)
}
func shift(_ date:Date,_ n:Int)->Date { cal.date(byAdding:.day,value:n,to:date)! }
func days(_ a:Date,_ b:Date)->Int {
    cal.dateComponents([.day],from:cal.startOfDay(for:a),to:cal.startOfDay(for:b)).day!
}
struct Holiday:Codable {
    let date:String
    let name:String
    let global:Bool
    let types:[String]
    var day:Date? {
        let p = date.split(separator:"-").compactMap { Int($0) }
        guard p.count == 3, let d = cal.date(from:DateComponents(year:p[0],month:p[1],day:p[2])),
              label(d,"yyyy-MM-dd") == date else { return nil }
        return cal.startOfDay(for:d)
    }
    static func parse(_ data:Data) throws -> [Holiday] {
        let all = try JSONDecoder().decode([Holiday].self,from:data)
        return all.filter { $0.global && $0.types.contains("Public") && $0.day != nil && !$0.name.isEmpty }
    }
}
struct Entry:Identifiable {
    let date:Date
    let name:String
    let code:String
    let count:Int
    var weekend = 0
    var leave:Date?
    var id:String { code + label(date,"yyyyMMdd") }
    static func list(_ holidays:[Holiday],_ code:String,_ today:Date)->[Entry] {
        var names = [Date:Set<String>]()
        for h in holidays {
            if let d = h.day { names[d,default:[]].insert(h.name) }
        }
        func rest(_ d:Date)->Bool { [1,7].contains(cal.component(.weekday,from:d)) || names[d] != nil }
        return names.keys.sorted().compactMap { d in
            let n = days(today,d)
            guard n >= 0 else { return nil }
            var e = Entry(date:d,name:names[d]!.sorted().joined(separator:" · "),code:code,count:n)
            var start = d, end = d
            while rest(shift(start,-1)) { start = shift(start,-1) }
            while rest(shift(end,1)) { end = shift(end,1) }
            let length = days(start,end)+1
            if length >= 3 && (0..<length).contains(where:{ cal.component(.weekday,from:shift(start,$0)) == 7 }) {
                e.weekend = length
            }
            if length < 4 {
                for sign in [-1,1] {
                    let gap = shift(sign == -1 ? start:end,sign)
                    guard days(today,gap) > 0 else { continue }
                    var far = gap
                    while rest(shift(far,sign)) { far = shift(far,sign) }
                    if length+1+abs(days(gap,far)) == 4 { e.leave = gap; break }
                }
            }
            return e
        }
    }
}
struct Book:Codable {
    var home = regions.contains(Locale.current.region?.identifier ?? "") ? Locale.current.region!.identifier : ""
    var other = ""
    var cache = [String:[Holiday]]()
    var stamps = [String:Date]()
    var burst = ""
    var codes:[String] { [home,other].filter { !$0.isEmpty } }
    func rows(_ now:Date)->[Entry] {
        codes.flatMap { Entry.list(cache[$0] ?? [],$0,now) }.sorted { $0.date < $1.date }
    }
    func fresh(_ code:String,_ now:Date)->Bool { stamps[code].map { days($0,now)==0 } ?? false }
}
@MainActor final class Planner:ObservableObject {
    static let shared = Planner()
    @Published var book = Book()
    @Published var rows = [Entry]()
    @Published var busy = false
    @Published var failed = Set<String>()
    @Published var ready = false
    private var saving:Task<Void,Never>?
    private var bag = Set<AnyCancellable>()
    private init(){
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in
            Task { @MainActor in self?.recalculate() }
        }.store(in:&bag)
        Task {
            if let s = try? await DM.storageGet("calendar"), let b = try? JSONDecoder().decode(Book.self,from:Data(s.utf8)) { book = b }
            recalculate()
            ready = true
        }
    }
    func recalculate(){ rows = book.rows(Date()) }
    func save(){
        guard let data = try? JSONEncoder().encode(book) else { return }
        let previous = saving
        saving = Task {
            await previous?.value
            try? await DM.storageSet("calendar",String(decoding:data,as:UTF8.self))
        }
    }
    func select(_ code:String,_ second:Bool){
        if second { book.other = code }
        else { book.home = code; if book.other == code { book.other = "" } }
        recalculate()
        save()
        Task { await load() }
    }
    func load() async {
        while !ready { try? await Task.sleep(for:.milliseconds(30)); if Task.isCancelled { return } }
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let now = Date(), year = cal.component(.year,from:Date())
        for code in book.codes where !book.fresh(code,now) {
            do {
                var items = [Holiday]()
                for y in year...year+1 {
                    let r = try await DM.http("https://date.nager.at/api/v3/PublicHolidays/\(y)/\(code)")
                    guard r.status == 200 else { throw URLError(.badServerResponse) }
                    items += try Holiday.parse(r.body)
                }
                book.cache[code] = items
                book.stamps[code] = now
                failed.remove(code)
                if book.cache.count > 12, let key = book.stamps.filter({ !book.codes.contains($0.key) }).min(by:{ $0.value < $1.value })?.key {
                    book.cache[key] = nil
                    book.stamps[key] = nil
                }
                recalculate()
                save()
            } catch { failed.insert(code) }
        }
    }
}
