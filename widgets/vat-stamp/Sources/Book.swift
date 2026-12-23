import Foundation
import SwiftUI
import DockMagicKit

let countries = ["AT Austria","BE Belgium","BG Bulgaria","HR Croatia","CY Cyprus","CZ Czechia","DK Denmark","EE Estonia","FI Finland","FR France","DE Germany","EL Greece","HU Hungary","IE Ireland","IT Italy","LV Latvia","LT Lithuania","LU Luxembourg","MT Malta","NL Netherlands","XI Northern Ireland","PL Poland","PT Portugal","RO Romania","SK Slovakia","SI Slovenia","ES Spain","SE Sweden"]

func cleaned(_ country:String,_ raw:String)->String? {
    guard countries.contains(where:{$0.hasPrefix(country+" ")}), raw.utf8.count <= 4096 else {return nil}
    var s = raw.filter{!$0.isWhitespace}
    guard s.allSatisfy({$0.isASCII && ($0.isNumber || $0.isLetter || (country=="IE" && "*+".contains($0)))}) else{return nil}
    s = s.uppercased()
    for _ in 0..<2 where s.hasPrefix(country) || (country=="EL" && s.hasPrefix("GR")) {s.removeFirst(2)}
    guard (2...14).contains(s.count), s.contains(where:{$0.isNumber}) else{return nil}
    return s
}

enum Mark:String,Codable {
    case valid="Valid", invalid="Invalid", unavailable="Unavailable", offline="Offline", checking="Checking", empty="Ready", locked="Paused"
}
struct Stamp: Codable,Identifiable {
    var id = UUID()
    var client:UUID
    var vat:String
    var date = Date()
    var mark:Mark
    var name:String?
    var address:String?
    var reason:String?
    var reference:String?
    var serviceDate:String?
    var time:String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "dd MMM yyyy · HH:mm"
        return f.string(from:date)
    }
    struct Reply:Decodable {
        let isValid:Bool
        let userError:String
        let name,address,originalVatNumber,vatNumber,requestIdentifier,requestDate:String?
    }
    static func parse(_ body:String,status:Int,client:UUID,vat:String)->Stamp {
        var result = Stamp(client:client,vat:vat,mark:.unavailable,reason:"No verdict from VIES. Try again later.")
        guard status==200, let r = try? JSONDecoder().decode(Reply.self,from:Data(body.utf8)),
              (r.originalVatNumber ?? r.vatNumber)?.uppercased() == String(vat.dropFirst(2)) else{return result}
        func field(_ s:String?)->String? {
            guard let v=s?.trimmingCharacters(in:.whitespacesAndNewlines), !v.isEmpty,v != "---" else{return nil}
            return v
        }
        result.serviceDate=field(r.requestDate)
        result.reference=field(r.requestIdentifier)
        switch (r.isValid,r.userError) {
        case (true,"VALID"):
            result.mark = .valid
            result.name=field(r.name)
            result.address=field(r.address)
            result.reason=nil
        case (false,"INVALID"):
            result.mark = .invalid
            result.reason="VIES returned an invalid result."
        case (_,"MS_UNAVAILABLE"): result.reason="National service unavailable. Recheck later."
        case (_,"INVALID_INPUT"): result.reason="Check the country and number format."
        default: break
        }
        return result
    }
}

struct Ledger:Codable {
    var entries:[Stamp]=[]
    var clients:[Stamp] {
        var seen=Set<UUID>()
        return entries.filter{seen.insert($0.client).inserted}
    }
    var csv:String {
        func quote(_ s:String)->String {
            let risk = s.trimmingCharacters(in:.whitespacesAndNewlines).first.map{"=+-@".contains($0)} ?? false
            return "\"" + (risk ? "'" : "") + s.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        let iso=ISO8601DateFormatter()
        var lines=["Checked UTC,VAT,Result,Registered name,Address,Note,VIES timestamp,Reference,Client ID"]
        for e in entries.reversed() {
            let row=[iso.string(from:e.date),e.vat,e.mark.rawValue,e.name ?? "",e.address ?? "",e.reason ?? "",e.serviceDate ?? "",e.reference ?? "",e.client.uuidString]
            lines.append(row.map(quote).joined(separator:","))
        }
        return lines.joined(separator:"\r\n")
    }
    static func read(_ data:Data)throws->Ledger {
        let d=JSONDecoder()
        if let current=try? d.decode(Self.self,from:data){return current}
        return Ledger(entries:try d.decode([Stamp].self,from:data))
    }
}
struct Draft:Codable {
    var country="IE"
    var number=""
    var editing:UUID?
    var vat:String? {cleaned(country,number).map{country+$0}}
}
@MainActor final class Book:ObservableObject {
    static let shared=Book()
    @Published var ledger=Ledger()
    @Published var draft=Draft()
    @Published var pending:String?
    @Published var lastStrike:UUID?
    @Published var ready=false
    @Published var warning=""
    @Published var unsaved=false
    private var loading=false
    private var writing=false
    private var revision=0
    func load() async {
        guard !ready,!loading else{return}
        loading=true
        defer{loading=false}
        do {
            if let data=try await DM.dataGet("ledger.json"){ledger=try Ledger.read(data)}
            if let s=try await DM.storageGet("draft"){draft=try JSONDecoder().decode(Draft.self,from:Data(s.utf8))}
            if let id=draft.editing,!ledger.entries.contains(where:{$0.client==id}){draft.editing=nil}
            ready=true
            warning=""
        } catch {warning="Cannot read saved data. Editing paused."}
    }
    func update(_ d:Draft) {
        draft=d
        revision += 1
        guard !writing else{return}
        writing=true
        Task {
            defer{writing=false}
            while true {
                let n=revision
                do {try await DM.storageSet("draft",String(decoding:try JSONEncoder().encode(draft),as:UTF8.self))}
                catch {warning="Draft could not be saved."}
                if n==revision {break}
            }
        }
    }
    func save() async {
        do {
            try await DM.dataSet("ledger.json",try JSONEncoder().encode(ledger))
            unsaved=false
            warning=""
        } catch {unsaved=true; warning="History unsaved. Export CSV before quitting."}
    }
    func check(_ vat:String,editing:UUID?=nil,submitted:Bool=false) {
        guard ready,pending==nil,!unsaved else{return}
        let client=editing ?? ledger.clients.first{$0.vat==vat}?.client ?? UUID()
        pending=vat
        Task {
            var e=Stamp(client:client,vat:vat,mark:.unavailable)
            do {
                let url="https://ec.europa.eu/taxation_customs/vies/rest-api/ms/\(vat.prefix(2))/vat/\(vat.dropFirst(2))"
                let r=try await DM.http(url)
                e=Stamp.parse(r.truncated ? "" : r.text,status:r.status,client:client,vat:vat)
            } catch DMError.offline {e.mark = .offline; e.reason="No connection. Recheck when online."}
            catch DMError.permissionDenied {e.reason="Allow network access to check VIES."}
            catch {e.reason="Could not reach VIES. Try again later."}
            e.date=Date()
            ledger.entries.insert(e,at:0)
            if submitted {update(Draft(country:String(vat.prefix(2))))}
            await save()
            pending=nil
            lastStrike=e.id
        }
    }
    func remove(_ id:UUID) {
        ledger.entries.removeAll{$0.client==id}
        if draft.editing==id {update(Draft())}
        pending="Saving"
        Task {await save(); pending=nil}
    }
    func export() {
        let data=Data(("\u{feff}"+ledger.csv).utf8)
        Task {
            do {_ = try await DM.saveFile(name:"VAT Stamp.csv",data:data)}
            catch DMError.cancelled {}
            catch {warning="CSV could not be saved. Check file access."}
        }
    }
}
