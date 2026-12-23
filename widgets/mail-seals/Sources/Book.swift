import DockMagicKit
import SwiftUI
import Combine

extension Domain {
    static let seals = ["MX","SPF","DMARC"]
    func grade(_ kind:String)->Grade {
        records?.first{$0.kind == kind}?.grade ?? .unknown
    }
    var grades:[Grade] { Self.seals.map { grade($0) } }
    var priority:Int {
        grades.reduce(0){ $0 + ($1 == .missing ? 5 : $1 == .cracked ? 4 : 0) }
    }
    var badge:Grade {
        let values=grades
        return [.missing,.cracked,.unknown].first{values.contains($0)} ?? .whole
    }
}
struct CheckSummary {
    let answered:[Domain]
    let unchecked:[Domain]
    var chips:[Domain] { unchecked + answered }
    var weakCount:Int { answered.filter(\.weak).count }
    var worst:Domain? { answered.first }
    var needsRetry:Bool { answered.isEmpty && !unchecked.isEmpty }
    init(_ ledger:Ledger, failed:Set<String>) {
        unchecked=ledger.domains.filter{failed.contains($0.id)}
        answered=ledger.ranked.filter{!failed.contains($0.id)}
    }
    static func preview(_ ledger:Ledger, allFailed:Bool, mixed:Bool)->CheckSummary {
        CheckSummary(ledger,failed:allFailed ? Set(ledger.domains.map(\.id)) : mixed ? ["example.org"]:[])
    }
}
struct Ledger:Codable {
    var ranked:[Domain] { domains.sorted{ $0.priority > $1.priority } }
    var domains:[Domain] = []
    var draft:String? = nil
    var key:String? = nil
    var editing:String? = nil
    static func read(_ text:String)throws->Ledger {
        let data = Data(text.utf8)
        if let old = try? JSONDecoder().decode([String].self,from:data) {
            let entries = old.compactMap{ Domain.make($0) }
            guard entries.count == old.count else {throw CocoaError(.fileReadCorruptFile)}
            return Ledger(domains:entries)
        }
        return try JSONDecoder().decode(Self.self,from:data)
    }
    func encoded()throws->String {
        var value = self
        var data = try JSONEncoder().encode(value)
        if data.count > 480000 {
            for i in value.domains.indices { value.domains[i].records=nil;value.domains[i].checked=nil }
            data = try JSONEncoder().encode(value)
        }
        return String(decoding:data,as:UTF8.self)
    }
    var count:Int { domains.filter(\.weak).count }
    static var example:Ledger {
        let records = [Record.parse("MX",["10 mail.example.org."]),Record.parse("SPF",["v=spf1 mx ~all"]),Record.parse("DMARC",[])]
        let date=Date(timeIntervalSince1970:1798060800)
        let good=[records[0],Record.parse("SPF",["v=spf1 mx -all"]),Record.parse("DMARC",["v=DMARC1; p=reject"])]
        return Ledger(domains:[Domain(id:"example.org",records:records,checked:date),
            Domain(id:"example.net",records:good,checked:date),
            Domain(id:"example.com",records:[good[0],records[1],good[2]],checked:date)])
    }
}
@MainActor final class Book:ObservableObject {
    static let shared = Book()
    @Published var ledger = Ledger()
    @Published var ready=false
    @Published var loading=false
    @Published var broken=false
    @Published var saveError=false
    @Published var failed:Set<String>=[]
    @Published var selected=""
    @Published var notice=""
    @Published var arrivals:[String:Date]=[:]
    @Published var tileArrival:Date?
    var run=UUID()
    var saving=false
    var revision=0
    init(){load()}
    func load(){
        broken=false
        Task {
            do {
                if let s = try await DM.storageGet("ledger") {ledger = try Ledger.read(s)}
                selected=ledger.editing ?? ledger.domains.first?.id ?? ""
                ready=true
                refresh()
            } catch { broken=true }
        }
    }
    func persist(){
        revision &+= 1
        guard !saving else{return}
        saving=true
        Task {
            while true {
                let current=revision
                do {try await DM.storageSet("ledger",ledger.encoded());saveError=false}
                catch {saveError=true}
                if current == revision {break}
            }
            saving=false
        }
    }
    func edit(_ d:Domain?){
        ledger.editing=d?.id;ledger.draft=d?.id;ledger.key=d?.selector;notice="";persist()
    }
    func commit(){
        guard let d=Domain.make(ledger.draft ?? "",ledger.key ?? "") else {notice="Use a full domain and an optional valid selector. Use ASCII or punycode.";return}
        guard !ledger.domains.contains(where:{$0.id == d.id && $0.id != ledger.editing}) else {notice="That domain is already saved.";return}
        if let i=ledger.domains.firstIndex(where:{$0.id == ledger.editing}) {ledger.domains[i]=d}
        else {ledger.domains.append(d)}
        failed.remove(ledger.editing ?? "");selected=d.id;edit(nil);refresh()
    }
    func delete(_ id:String){
        arrivals[id]=nil;tileArrival=nil;ledger.domains.removeAll{$0.id == id}
        if ledger.editing == id {edit(nil)}
        selected=ledger.domains.first?.id ?? "";failed.remove(id);persist()
        if loading {refresh()}
    }
    var summary:CheckSummary {
        let pending=loading ? Set(ledger.domains.map(\.id)).subtracting(arrivals.keys) : []
        return CheckSummary(ledger,failed:failed.union(pending))
    }
    func refresh(only id:String? = nil){
        let token=UUID();run=token
        if let id { arrivals[id]=nil } else { arrivals=[:] }
        tileArrival=nil
        let items=ledger.domains.filter{id == nil || $0.id == id}
        loading = !items.isEmpty
        guard loading else{return}
        Task {
            for d in items {
                guard Domain.make(d.id,d.selector ?? "")?.id == d.id,Domain.make(d.id,d.selector ?? "")?.selector == d.selector else {failed.insert(d.id);continue}
                var records=[Record]()
                var lookupFailed=false
                for (kind,name) in d.queries {
                    guard token == run else{return}
                    do {
                        let r=try await DM.http("https://dns.google/resolve?name="+name+"&type="+(kind=="MX" ? "MX":"TXT"))
                        guard r.status==200, !r.truncated,let record=try JSONDecoder().decode(Reply.self,from:r.body).read(kind) else {throw URLError(.badServerResponse)}
                        records.append(record)
                    } catch {
                        lookupFailed=true
                        records.append(d.records?.first{$0.kind==kind} ?? Record(kind:kind,grade:.unknown,summary:"DNS unavailable",raw:""))
                    }
                }
                guard token==run,let i=ledger.domains.firstIndex(where:{$0.id==d.id}) else{return}
                ledger.domains[i].records=records
                if lookupFailed {failed.insert(d.id)}
                else {
                    failed.remove(d.id)
                    let now=Date()
                    ledger.domains[i].checked=now
                    arrivals[d.id]=now
                }
                persist()
            }
            if token==run {
                loading=false
                if items.contains(where:{arrivals[$0.id] != nil}) {tileArrival=Date()}
            }
        }
    }
}
