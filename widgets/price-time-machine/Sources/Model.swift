import Foundation
import SwiftUI
import DockMagicKit

enum IndexBook {
    static func decode(_ data: Data, country: String) throws -> [Int:Double] {
        struct Notice: Decodable {
            struct Message: Decodable { let id: String }
            let message: [Message]?
            let pages, total: Int?
        }
        // Some unsupported country codes return a notice, others a zero-page envelope.
        if let list = try? JSONDecoder().decode([Notice?].self, from:data),
           let meta = list.first ?? nil,
           meta.message?.first?.id == "120" || (meta.pages == 0 && meta.total == 0) {
            return [:]
        }
        struct Response: Decodable {
            struct Meta: Decodable { let pages: Int }
            struct Row: Decodable {
                struct Code: Decodable { let id: String }
                let country, indicator: Code
                let date: String
                let value: Double?
            }
            let rows: [Row]
            init(from decoder: Decoder) throws {
                var list = try decoder.unkeyedContainer()
                guard try list.decode(Meta.self).pages == 1 else { throw URLError(.badServerResponse) }
                rows = try list.decode([Row].self)
            }
        }
        var result = [Int:Double]()
        for row in try JSONDecoder().decode(Response.self, from:data).rows {
            guard row.country.id == country, row.indicator.id == "FP.CPI.TOTL",
                  let y = Int(row.date), (1000...9999).contains(y) else { throw URLError(.cannotParseResponse) }
            if let v = row.value, v > 0 { result[y] = v }
        }
        return result
    }
    static func ranges(_ years: [Int]) -> String {
        var groups = [String]()
        var start = 0
        for i in years.indices {
            if i+1 == years.count || years[i+1] != years[i]+1 {
                groups.append(start == i ? String(years[i]) : "\(years[start])–\(years[i])")
                start = i+1
            }
        }
        return groups.joined(separator:", ")
    }
    static let english = Locale(identifier:"en_US")
    static func name(_ code:String) -> String { english.localizedString(forRegionCode:code) ?? code }
    static let countries = Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 }.sorted { name($0) < name($1) }
    static func number(_ input:String) -> Double? {
        let s = input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard s.range(of:#"^(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})*)(?:\.[0-9]{1,2})?$"#,options:.regularExpression) != nil,
              let n = Double(s.replacingOccurrences(of:",",with:"")), n > 0, n <= 1e15 else { return nil }
        return n
    }
    static func tileMoney(_ n:Double) -> String {
        if n >= 1e15 { return String(format:"%.2g",n) }
        for (unit, suffix) in [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"K")] where n >= unit {
            return money(n/unit)+suffix
        }
        return money(n)
    }
    static func money(_ n:Double) -> String {
        n.formatted(.number.locale(english).precision(.fractionLength(2)))
    }
    static func percent(_ n:Double) -> String {
        if abs(n) < 0.00000001 { return "0%" }
        let sign = n < 0 ? "−" : "+"
        if abs(n) < 0.05 { return sign + "<0.1%" }
        let v = abs(n).formatted(.number.locale(english).precision(.fractionLength(0...1)))
        return sign + v + "%"
    }
}

struct Trip: Codable, Identifiable {
    var id = UUID()
    var country = ""
    var amount = ""
    var from = 0
    var to = 0
    var title = ""
    var label:String { title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? IndexBook.name(country) : title }
    func result(_ prices:[Int:Double]) -> ResultPrice? {
        guard let n = IndexBook.number(amount), let a = prices[from], let b = prices[to],
              a > 0, b > 0, (1000...9999).contains(from), (1000...9999).contains(to) else { return nil }
        let r = b/a
        guard r > 0, (n*r).isFinite, (100/r).isFinite else { return nil }
        return ResultPrice(value:n*r, ratio:r, years:to-from)
    }
}
struct ResultPrice {
    let value, ratio:Double
    let years:Int
    var power:Double { (1/ratio-1)*100 }
    var buyingWords:String {
        let percentage = IndexBook.percent(power)
        if percentage == "0%" { return "Same power" }
        return String(percentage.dropFirst()) + (power < 0 ? " less" : " more")
    }
    var annual:Double? { years == 0 ? nil : (pow(ratio,1/Double(years))-1)*100 }
    var groceries:Double { (8 / ratio).rounded() }
    var scale:CGFloat { 0.8 - 0.2*tanh(log(ratio)*2.5) }
}
struct Ledger: Codable {
    var lastComplete:Trip?
    var draft = Trip() {
        willSet {
            if draft.result(prices) != nil { lastComplete = draft }
        }
    }
    var tileTrip:Trip? {
        if draft.result(prices) != nil { return draft }
        if let lastComplete, lastComplete.result(cache[lastComplete.country] ?? [:]) != nil {
            return lastComplete
        }
        return saved.first { $0.result(cache[$0.country] ?? [:]) != nil }
    }
    var saved = [Trip]()
    var cache = [String:[Int:Double]]()
    var prices:[Int:Double] { cache[draft.country] ?? [:] }
    var years:[Int] { prices.keys.sorted() }
    mutating func save() {
        guard draft.result(prices) != nil else { return }
        saved.removeAll { $0.id == draft.id }
        saved.insert(draft,at:0)
    }
    mutating func remove(_ id:UUID) {
        saved.removeAll { $0.id == id }
        if draft.id == id { draft = saved.first ?? Trip() }
        if lastComplete?.id == id { lastComplete = nil }
    }
    mutating func select(_ code:String) {
        draft.country = code
        draft.from = 0
        draft.to = 0
        defaults()
    }
    mutating func defaults() {
        let list = years
        if draft.from == 0 { draft.from = list.dropLast().last ?? list.last ?? 0 }
        if draft.to == 0 { draft.to = list.last ?? 0 }
    }
    static func preview(_ state:PreviewState?, example:String? = nil) -> Ledger {
        var book = Ledger()
        if state == .empty { return book }
        book.draft.country = "US"
        if state == .failed || state == .loading { return book }
        book.cache["US"] = [2024:143.857336014607,2023:139.735793563259,2022:134.21120616846,2021:124.266413825837,2020:118.690501577197,2019:117.244195476228,2018:115.15730322479,2017:112.411557302307,2016:110.067008934269,2015:108.695721960693,2014:108.566932118963,2013:106.833848874866,2012:105.291504532867,2011:103.156841568622,2010:100,2009:98.3864199710624,2008:98.7374773853445,2007:95.0869923788515,2006:92.4497050827274,2005:89.5605323721101,2004:86.6216781201727,2003:84.3630788186188,2002:82.490466876552,2001:81.2025684592531,2000:78.9707207568715,1999:76.3911022652489,1998:74.755433058709,1997:73.6127576083458,1996:71.9312285175104,1995:69.8828203523109,1994:67.9758134970225,1993:66.2484245218916,1992:64.3490609806524,1991:62.4573407534626,1990:59.9197604891109,1989:56.8509698983362,1988:54.2331348364675,1987:52.1082935307754,1986:50.2662548449057,1985:49.3299488738723,1984:47.6407764689876,1983:45.6764447583298,1982:44.254788345169,1981:41.6980997956942,1980:37.7923663165264,1979:33.2828110274677,1978:29.9159311887722,1977:27.7949115401048,1976:26.0980958211709,1975:24.6802610650346,1974:22.612744614712,1973:20.3617886272072,1972:19.1770749495732,1971:18.5694314826577,1970:17.8051000777325,1969:16.8229342224036,1968:15.9515964207889,1967:15.2980930695778,1966:14.8853541109182,1965:14.4496852101108,1964:14.2242074456579,1963:14.0445895655005,1962:13.8726149993923,1961:13.7082837473334,1960:13.5630607803976]
        book.draft = Trip(country:"US",amount:"100",from:2010,to:2024,title:"Groceries")
        switch example {
        case "Neutral": book.draft.to = 2010
        case "Sparse": book.draft.from = 1983
        case "Heaped": book.draft.from = 2024; book.draft.to = 2000
        default: break
        }
        book.save()
        return book
    }
}

@MainActor final class Machine: ObservableObject {
    static let shared = Machine()
    @Published var book = Ledger() { didSet { persist() } }
    @Published var ready = false
    @Published var busy = Set<String>()
    @Published var unavailable = Set<String>()
    @Published var failed = Set<String>()
    @Published var warning = ""
    private var writing = false
    private var dirty = false
    private var reading = false
    private let file = "comparisons.json"
    func load() async {
        guard !ready, !reading else { return }
        reading = true
        defer { reading = false }
        do {
            if let data = try await DM.dataGet(file) {
                book = try JSONDecoder().decode(Ledger.self,from:data)
            }
            warning = ""
            ready = true
            let code = book.draft.country
            if !code.isEmpty && book.cache[code] == nil { fetch(code) }
        } catch { warning = "Cannot read local comparisons. Original file kept." }
    }
    func persist() {
        guard ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(file, JSONEncoder().encode(book))
                    warning = ""
                } catch { warning = "Changes not stored. Local storage unavailable or full." }
            }
            writing = false
        }
    }
    func fetch(_ code:String) {
        guard IndexBook.countries.contains(code), busy.insert(code).inserted else { return }
        failed.remove(code)
        unavailable.remove(code)
        Task {
            defer { busy.remove(code) }
            do {
                let r = try await DM.http("https://api.worldbank.org/v2/country/\(code)/indicator/FP.CPI.TOTL?format=json&per_page=200")
                guard r.status == 200, !r.truncated else { throw URLError(.badServerResponse) }
                let values = try IndexBook.decode(r.body,country:code)
                if values.isEmpty {
                    unavailable.insert(code)
                    if book.cache[code]?.isEmpty == false { return }
                }
                book.cache[code] = values
                if book.draft.country == code { book.defaults() }
            } catch { failed.insert(code) }
        }
    }
}
