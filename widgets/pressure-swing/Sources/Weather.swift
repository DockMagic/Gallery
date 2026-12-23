import Foundation
import SwiftUI
import DockMagicKit
import Combine

struct Town: Codable, Equatable {
    let name:String
    let latitude, longitude:Double
    var admin1:String?
    var country:String?
    var label:String { [name,admin1,country].compactMap{$0}.joined(separator:", ") }
    var valid:Bool { !name.isEmpty && label.utf8.count <= 512 && abs(latitude)<=90 && abs(longitude)<=180 }
    static func search(_ query:String)->String? {
        let q=query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard q.count>=2, q.utf8.count<=300, let part=q.addingPercentEncoding(withAllowedCharacters:.alphanumerics) else{return nil}
        return "https://geocoding-api.open-meteo.com/v1/search?name=\(part)&count=5&language=en"
    }
    struct Matches:Decodable {let results:[Town]?}
}
func trend(_ d:Int)->String {
    if (-9...9).contains(d){return "Steady"}
    return d>30 ? "Rising fast" : d < -30 ? "Falling fast" : d>0 ? "Rising" : "Falling"
}
func decimal(_ n:Int)->String {String(format:"%.1f",Double(n)/10)}
func stamp(_ date:Date)->String {
    let f=DateFormatter()
    f.locale=Locale(identifier:"en_US_POSIX")
    f.dateFormat="MMM d, yyyy · HH:mm"
    return f.string(from:date)
}
struct Series:Codable {
    let hour:Date
    let values:[Int]
    var valid:Bool {values.count==97 && values.allSatisfy{(8000...11500).contains($0)} && abs(hour.timeIntervalSince1970)<1e11}
    var reading:String {valid ? decimal(values[48]) : "—"}
    var delta:Int {valid ? values[48]-values[45] : 0}
    var change:String {(delta>0 ? "+" : "")+decimal(delta)}
    var level:Double {valid ? min(0.97,max(0.04,Double(values[48]-9800)/600)) : 0}
    func expiresIn(_ now:Date)->TimeInterval? {
        stale(now) ? nil : hour.addingTimeInterval(3600).timeIntervalSince(now)
    }
    func stale(_ now:Date)->Bool {!(0..<3600).contains(now.timeIntervalSince(hour))}
    struct Response:Decodable {
        struct Hours:Decodable {let time:[Double];let pressure_msl:[Double?]}
        let hourly:Hours
    }
    static func parse(_ data:Data, at now:Date)throws->Series {
        let h=try JSONDecoder().decode(Response.self,from:data).hourly
        let t=floor(now.timeIntervalSince1970/3600)*3600
        guard h.time.count==h.pressure_msl.count,let i=h.time.firstIndex(of:t),i>=48,i+48<h.time.count else{throw URLError(.badServerResponse)}
        var a=[Int]()
        for j in i-48...i+48 {
            guard h.time[j]==t+Double(j-i)*3600,let p=h.pressure_msl[j],(800...1150).contains(p) else{throw URLError(.cannotParseResponse)}
            a.append(Int((p*10).rounded()))
        }
        return Series(hour:Date(timeIntervalSince1970:t),values:a)
    }
}
struct Pin:Codable {
    let time:Date, town:Town, text:String
    var context:String?
}
struct Book:Codable {
    var town:Town?
    var series:Series?
    var pins:[Pin]=[]
    var draft="",query=""
    enum CodingKeys:String,CodingKey {case town,series,pins,draft,query}
    init(){}
    init(from decoder:Decoder)throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        town=try c.decodeIfPresent(Town.self,forKey:.town)
        if town?.valid == false {throw URLError(.badURL)}
        series=try? c.decode(Series.self,forKey:.series)
        if series?.valid != true || town==nil {series=nil}
        pins=try c.decodeIfPresent([Pin].self,forKey:.pins) ?? []
        draft=try c.decodeIfPresent(String.self,forKey:.draft) ?? ""
        query=try c.decodeIfPresent(String.self,forKey:.query) ?? ""
    }
    var clean:String {draft.trimmingCharacters(in:.whitespacesAndNewlines)}
    var canPin:Bool {town != nil && !clean.isEmpty && clean.count<=180 && clean.utf8.count<=1024}
    mutating func pin(_ date:Date){
        guard canPin,let town else{return}
        var context:String?
        if let s=series,!s.stale(date){context="\(s.reading) hPa · \(trend(s.delta)) (\(s.change) in 3 h)"}
        pins.insert(Pin(time:date,town:town,text:clean,context:context),at:0)
        draft=""
    }
    static func example(_ state:PreviewState?)->Book {
        var b=Book()
        if state == .empty{return b}
        b.town=Town(name:"Whitby",latitude:54.49,longitude:-0.61,country:"United Kingdom")
        if state == .failed || state == .loading{return b}
        let h=Date(timeIntervalSince1970:1782907200)
        let v=(0...96).map { i -> Int in
            let x=Double(i-48)
            return 10142+Int(52*sin(x/7)+12*sin(x/2.8))
        }
        b.series=Series(hour:h,values:v)
        if let t=b.town {b.pins=[Pin(time:h.addingTimeInterval(-21600),town:t,text:"Good catch by the pier",context:decimal(v[42])+" hPa · "+trend(v[42]-v[39]))]}
        return b
    }
}

@MainActor final class Station:ObservableObject {
    static let shared=Station()
    @Published var book=Book()
    @Published var busy=false; @Published var ready=false; @Published var choosing=false
    @Published var message=""; @Published var warning=""
    @Published var matches=[Town]()
    private var started=false,writing=false,dirty=false
    let file="pressure.json"
    func save() {
        dirty=true
        guard ready,!writing else{return}
        writing=true
        Task {
            defer{writing=false}
            while dirty {
                dirty=false
                do {
                    let data=try JSONEncoder().encode(book)
                    guard data.count<4900000 else{throw URLError(.dataLengthExceedsMaximum)}
                    try await DM.dataSet(file,data)
                    warning=""
                } catch {warning="Changes unsaved. Check storage and retry.";break}
            }
        }
    }
    // Notify both views once when this hourly reading expires, even between refreshes.
    private var expiry:Task<Void,Never>?
    private func scheduleExpiry() {
        expiry?.cancel()
        guard let delay=book.series?.expiresIn(Date()) else{return}
        expiry=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(delay))} catch {return}
            if !Task.isCancelled {self?.objectWillChange.send()}
        }
    }
    func start() async {
        guard !started else{return}
        started=true
        do {
            if let data=try await DM.dataGet(file){book=try JSONDecoder().decode(Book.self,from:data)}
            scheduleExpiry()
            ready=true
            choosing=book.town==nil
            message=""
        }catch{started=false;message="Saved journal unavailable";return}
        await request()
    }
    func select(_ t:Town){
        if t != book.town {book.series=nil;expiry?.cancel()}
        book.town=t
        book.query=""
        matches=[]
        choosing=false
        save()
        Task{await request()}
    }
    func request(search:Bool=false) async {
        guard ready,!busy,search || book.town != nil else{return}
        let url:String
        if search {
            matches=[]
            guard let u=Town.search(book.query) else{message="Enter at least two letters or shorten the name.";return}
            url=u
        }else if let t=book.town {
            url="https://api.open-meteo.com/v1/forecast?latitude=\(t.latitude)&longitude=\(t.longitude)&hourly=pressure_msl&past_days=2&forecast_days=3&timeformat=unixtime"
        }else{return}
        busy=true
        message=""
        defer{busy=false}
        do {
            let r=try await DM.http(url)
            guard r.status==200,!r.truncated else{throw URLError(.badServerResponse)}
            let data=Data(r.text.utf8)
            if search {
                matches=(try JSONDecoder().decode(Town.Matches.self,from:data).results ?? []).filter{$0.valid}
                if matches.isEmpty {message="No towns found. Try another spelling."}
            }else{
                book.series=try Series.parse(data,at:Date())
                scheduleExpiry()
                save()
            }
        }catch{
            switch error {
            case DMError.offline:message="Offline"
            case DMError.permissionDenied:message="Network permission needed"
            default:message=search ? "Search unavailable" : "Pressure unavailable"
            }
            if !search {DM.retryRefresh("pressure-swing")}
        }
    }
}
