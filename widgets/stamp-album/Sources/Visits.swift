import Foundation
import SwiftUI
import DockMagicKit

enum Atlas {
    static let groups = [
        "Europe":"AL AD AT BY BE BA BG HR CZ DK EE FO FI FR DE GI GR GG VA HU IS IE IM IT JE LV LI LT LU MT MD MC ME NL MK NO PL PT RO RU SM RS SK SI ES SJ SE CH UA GB AX XK",
        "Asia":"AF AM AZ BH BD BT BN KH CN CY GE HK IN ID IR IQ IL JP JO KZ KW KG LA LB MO MY MV MN MM NP KP OM PK PS PH QA SA SG KR LK SY TW TJ TH TL TR TM AE UZ VN YE",
        "Africa":"DZ AO BJ BW BF BI CV CM CF TD KM CG CD CI DJ EG GQ ER SZ ET GA GM GH GN GW KE LS LR LY MG MW ML MR MU YT MA MZ NA NE NG RE RW SH ST SN SC SL SO ZA SS SD TZ TG TN UG EH ZM ZW IO TF",
        "North America":"AI AG AW BS BB BZ BM BQ CA KY CR CU CW DM DO SV GL GD GP GT HT HN JM MQ MX MS NI PA PR BL KN LC MF PM VC SX TT TC US VG VI",
        "South America":"AR BO BR CL CO EC FK GF GY PY PE SR UY VE GS BV",
        "Oceania":"AS AU CX CC CK FJ PF GU KI MH FM NR NC NZ NU NF MP PW PG PN WS SB TK TO TV UM VU WF HM",
        "Antarctica":"AQ"
    ]
    static let english = Locale(identifier:"en_US")
    static func name(_ code:String)->String { english.localizedString(forRegionCode:code) ?? "Unknown country" }
    static let regions = groups.flatMap { key,value in value.split(separator:" ").map{(String($0),key)} }
    static let codes = regions.map{$0.0}.sorted{name($0)<name($1)}
    static var cal: Calendar {
        var c = Calendar(identifier:.gregorian)
        c.locale = english
        c.timeZone = TimeZone(secondsFromGMT:0) ?? .current
        return c
    }
    static func day(_ y:Int,_ m:Int,_ d:Int)->Date {
        cal.date(from:DateComponents(year:y,month:m,day:d)) ?? .distantPast
    }
    static var today:Date {
        var local = Calendar(identifier:.gregorian)
        local.timeZone = .autoupdatingCurrent
        return cal.date(from:local.dateComponents([.year,.month,.day],from:Date())) ?? Date()
    }
    static func label(_ d:Date,_ format:String="d MMM yyyy")->String {
        let f = DateFormatter()
        f.locale = english
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.dateFormat = format
        return f.string(from:d)
    }
    static func nights(_ rows:[Visit])->[Int:Int] {
        var counts = [Int:Int]()
        var last = Date.distantPast
        for v in rows.sorted(by:{$0.start<$1.start}) where v.valid {
            var cursor = max(last,v.start)
            while cursor < v.end {
                let y = cal.component(.year,from:cursor)
                let stop = min(day(y+1,1,1),v.end)
                guard stop > cursor else { break }
                counts[y,default:0] += cal.dateComponents([.day],from:cursor,to:stop).day ?? 0
                cursor = stop
            }
            last = max(last,v.end)
        }
        return counts
    }
    static func csv(_ rows:[Visit])->String {
        func quote(_ s:String)->String {
            let risk = s.trimmingCharacters(in:.whitespacesAndNewlines).first.map{"=+-@".contains($0)} ?? false
            return "\"" + (risk ? "'" : "") + s.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        return "Country,City,Arrival,Departure,Memory\r\n" + rows.map{
            [name($0.code),$0.city,label($0.start),label($0.end),$0.note].map(quote).joined(separator:",")
        }.joined(separator:"\r\n")
    }
}
struct Visit: Codable, Identifiable, Equatable {
    var id = UUID()
    var code = ""
    var city = ""
    var start = Atlas.today
    var end = Atlas.today
    var note = ""
    // Old albums used point offsets from one of four starting locations.
    var center:CGPoint?
    var x:Double?
    var y:Double?
    var angle:Double?
    var tilt:Double { min(12,max(-12,angle ?? (seed%2==0 ? -6:6))) }

    func position(slot:Int, in size:CGSize, drag:CGSize = .zero) -> CGPoint {
        let home = CGPoint(x:slot%2 == 0 ? 142:426,y:slot<2 ? 64.5:193.5)
        let fraction = center ?? CGPoint(
            x:(home.x + (x ?? (slot%2 == 0 ? -12:12)))/568,
            y:(home.y + (y ?? 0))/258)
        let radians = abs(tilt) * .pi / 180
        let halfWidth = 88*cos(radians) + 44*sin(radians)
        let halfHeight = 44*cos(radians) + 88*sin(radians)
        func bound(_ value:Double, _ length:Double, _ half:Double) -> Double {
            let inset = min(length/2,half+3)
            return min(length-inset,max(inset,value))
        }
        return CGPoint(x:bound(fraction.x*size.width+drag.width,size.width,halfWidth),
                       y:bound(fraction.y*size.height+drag.height,size.height,halfHeight))
    }

    mutating func place(slot:Int, in size:CGSize, drag:CGSize) {
        guard size.width>0,size.height>0 else { return }
        let point = position(slot:slot,in:size,drag:drag)
        center = CGPoint(x:point.x/size.width,y:point.y/size.height)
        x=nil
        y=nil
    }
    var country:String { Atlas.name(code) }
    var seed:Int { country.utf8.reduce(17){($0*131+Int($1)) % 100003} }
    var valid:Bool {
        Atlas.codes.contains(code) && !city.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        start >= Atlas.day(1,1,1) && end < Atlas.day(10000,1,1) && start <= end &&
        [start,end].allSatisfy{Atlas.cal.startOfDay(for:$0)==$0}
    }
    static let samples = ["JP","PT","VN","NZ"].enumerated().map { i,c in
        Visit(code:c,city:["Kyoto","Porto","Hoi An","Nelson"][i],start:Atlas.day(2025-i,4+i,9),end:Atlas.day(2025-i,4+i,14+i),note:["Rain on the bamboo roof","Blue tiles by the river","Lanterns in the dusk","The quiet harbour"][i])
    }
}
struct Ledger:Codable {
    var version = 1
    var rows:[Visit] = []
    var draft:Visit?
    var ordered:[Visit] { rows.reversed().sorted{$0.end > $1.end} }
    var count:Int { Set(rows.map{$0.code}).count }
    func encode() throws ->Data {
        let data = try JSONEncoder().encode(self)
        guard data.count < 4900000 else { throw AlbumError.full }
        return data
    }
    static func read(_ data:Data)throws->Self {
        let decoder = JSONDecoder()
        let book:Self
        if let old = try? decoder.decode([Visit].self,from:data) { book = Ledger(rows:old) }
        else { book = try decoder.decode(Self.self,from:data) }
        guard book.version <= 1, book.rows.allSatisfy({$0.valid}), Set(book.rows.map{$0.id}).count == book.rows.count else { throw AlbumError.invalid }
        if let d = book.draft {
            guard d.start >= Atlas.day(1,1,1), d.end < Atlas.day(10000,1,1), d.start <= d.end else { throw AlbumError.invalid }
        }
        return book
    }
}
enum AlbumError:Error { case invalid, full }
@MainActor final class Album:ObservableObject {
    static let shared = Album()
    @Published var book = Ledger() { didSet { save() } }
    @Published var loading = true
    @Published var failed = false
    @Published var warning = ""
    @Published var impact:UUID?
    private var writing = false
    private var dirty = false
    private let key = "visits.json"
    init(){ load() }
    func load(){
        loading = true
        Task {
            do {
                if let data = try await DM.dataGet(key) { book = try Ledger.read(data) }
                failed = false
            } catch { failed = true }
            loading = false
        }
    }
    func save(){
        guard !loading, !failed else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(key,book.encode())
                    warning = ""
                } catch AlbumError.full { warning = "Album full. Shorten your entry." }
                catch { warning = "Changes unsaved" }
            }
            writing = false
        }
    }
}
