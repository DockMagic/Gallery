import SwiftUI
import DockMagicKit
import Combine

final class Store:ObservableObject {
    static let shared=Store()
    @Published var data=Cottage() {didSet{if ready && !preview {Task { @MainActor in save() }}}}
    @Published var ready=false; @Published var busy=false; @Published var looking=false
    @Published var notice=""; @Published var storage=""; @Published var matches=[Place]()
    private var writing=false,dirty=false
    private let key="pipe-frost-v1"
    var preview=false
    @MainActor func save(){
        dirty=true
        guard !writing else{return}
        writing=true
        Task {
            while dirty {
                dirty=false
                do {
                    let raw=try JSONEncoder().encode(data)
                    guard raw.count<500000 else {storage="Storage full. Shorten your list to save.";break}
                    try await DM.storageSet(key,String(decoding:raw,as:UTF8.self))
                    storage=""
                }catch{storage="Changes couldn’t be saved. Try again."}
            }
            writing=false
        }
    }
    @MainActor func load() async {
        guard !preview else{return}
        if let loading {await loading.value;return}
        loading=Task { await read() }
        await loading?.value
        loading=nil
    }
    private var loading:Task<Void,Never>?
    @MainActor private func read() async {

        if !ready {
            do{
                if let raw=try await DM.storageGet(key){
                    data=try JSONDecoder().decode(Cottage.self,from:Data(raw.utf8))
                }
                storage=""
                ready=true
            }catch{storage="Couldn’t read saved settings.";return}
        }

    }
    @MainActor func refresh() async {
        await load()
        guard ready,!busy,!preview,let p=data.place else{return}
        busy=true
        defer{busy=false}
        do{
            let r=try await DM.http(p.url)
            guard r.status==200 else{throw URLError(.badServerResponse)}
            let w=try JSONDecoder().decode(Weather.self,from:Data(r.text.utf8))
            let now=Date(), list=w.nights(now:now)
            guard list.count==8 else{throw URLError(.cannotParseResponse)}
            var d=data
            d.zone=w.timezone
            d.nights=list
            d.failed=false
            d.fetched=now
            d.prepare(now)
            data=d
        }catch{
            data.failed=true
            DM.retryRefresh("pipe-frost")
        }
    }
    @MainActor func search(){
        matches=[]
        guard !looking,let url=Place.search(data.query) else{notice="Enter a town or postcode (2–300 bytes).";return}
        looking=true
        notice=""
        Task{
            defer{looking=false}
            do{
                let r=try await DM.http(url)
                guard r.status==200 else{throw URLError(.badServerResponse)}
                let response=try JSONDecoder().decode(Matches.self,from:Data(r.text.utf8))
                matches=(response.results ?? []).filter{$0.valid}
                if matches.isEmpty{notice="No matches. Try a nearby town."}
            }catch{notice="Search failed. Check your connection and retry."}
        }
    }
    @MainActor func choose(_ p:Place){
        guard !busy else{return}
        matches=[]
        data.query=""
        if p != data.place {
            data.place=p
            data.nights=[]
            data.fetched=nil
            data.failed=false
            data.spell=nil
        }
        Task{await refresh()}
    }
    static func example(_ state:PreviewState?,_ example:String?)->Store {
        let m=Store()
        m.preview=true
        m.ready=true
        if state == .empty{return m}
        m.data.place=Place(name:"Braemar",latitude:57,longitude:-3,admin1:"Scotland")
        if state == .loading{m.busy=true;return m}
        if state == .failed{m.data.failed=true;return m}
        m.data.chores=[Chore(text:"Drain outside tap",done:true),Chore(text:"Lag loft pipes"),Chore(text:"Leave heating low")]
        let base=Date(timeIntervalSince1970:1798048800)
        m.data.nights=[1.5,-1,-4.6,-3.2,0.8,2,-0.5].enumerated().map{i,t in
            let start=base.addingTimeInterval(Double(i)*86400)
            return Night(start:start,end:start.addingTimeInterval(43200),low:t,hours:[0,4,11,8,0,0,2][i])
        }
        if example=="Light frost" || example=="Deep frost" {
            for i in m.data.nights.indices {
                m.data.nights[i].low = Double(i+1)
                m.data.nights[i].hours = 0
            }
            m.data.nights[2].low = example=="Light frost" ? -1 : -10
            m.data.nights[2].hours = example=="Light frost" ? 3 : 12
        }
        m.data.failed=example=="Old forecast"
        m.data.fetched=base
        return m
    }
}
