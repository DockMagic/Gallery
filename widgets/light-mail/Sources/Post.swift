import SwiftUI
import DockMagicKit

// JPL Table 1, J2000 mean longitude and semimajor axis. Sidereal periods in Julian years.
struct Orbit {
    let name:String
    let radius,years,longitude:Double
    let tint:Color
    init(_ n:String,_ a:Double,_ p:Double,_ l:Double,_ c:Color){
        name=n
        radius=a
        years=p
        longitude=l
        tint=c
    }
    static let epoch = Date(timeIntervalSince1970:946728000)
    static let au = 149597870.7
    static let light = 299792.458
    static let earth = Orbit("Earth",1.00000261,1.0000174,100.46457166,.cyan)
    static let planets = [
        Orbit("Mercury",0.38709927,0.2408467,252.25032350,.gray),
        Orbit("Venus",0.72333566,0.61519726,181.97909950,.yellow),
        earth,
        Orbit("Mars",1.52371034,1.8808476,-4.55343205,.orange),
        Orbit("Jupiter",5.202887,11.862615,34.39644051,Color(red:1,green:0.72,blue:0.48)),
        Orbit("Saturn",9.53667594,29.447498,49.95424423,.yellow),
        Orbit("Uranus",19.18916464,84.016846,313.23810451,.mint),
        Orbit("Neptune",30.06992276,164.79132,-55.12002969,.blue),
        Orbit("Pluto",39.48211675,247.92065,238.92903833,Color(red:0.85,green:0.68,blue:0.64))]
    static let destinations = ["Moon"] + planets.map(\.name).filter{$0 != "Earth"}
    static func color(_ name:String)->Color { planets.first{$0.name==name}?.tint ?? .white }
    func angle(_ date:Date)->Double {
        let turns = date.timeIntervalSince(Self.epoch)/31557600/years
        return (longitude/360 + (turns.isFinite ? turns.truncatingRemainder(dividingBy:1) : 0))*2*Double.pi
    }
    static func distance(_ name:String,_ date:Date)->Double? {
        if name=="Moon" {return 384400}
        guard let p=planets.first(where:{$0.name==name && name != "Earth"}) else{return nil}
        let delta=p.angle(date)-earth.angle(date)
        return hypot(p.radius*cos(delta)-earth.radius,p.radius*sin(delta))*au
    }
}

func duration(_ t:Double)->String {
    guard t.isFinite,t>=0,t<=86400 else{return "Unknown"}
    if t>0 && t<3 {return String(format:"%.1fs",max(0.1,t))}
    let n=Int(ceil(t))
    if n>=3600 {return "\(n/3600)h \(n/60%60)m \(n%60)s"}
    return n>=60 ? "\(n/60)m \(n%60)s" : "\(n)s"
}

struct Letter: Codable, Identifiable {
    var id=UUID()
    var message:String
    let to:String
    let sent:Date
    let delay:Double
    func left(_ now:Date,reply:Bool=false)->Double {
        let total=delay*(reply ? 2:1)
        return min(total,max(0,total-now.timeIntervalSince(sent)))
    }
}

struct Ledger:Codable {
    var version:Int?=1
    var mail=[Letter]()
    var draft=""
    var to="Mars"
    var editing:UUID?
    static func read(_ raw:String)throws->Ledger {
        let data=Data(raw.utf8)
        var book:Ledger
        do {book=try JSONDecoder().decode(Self.self,from:data)}
        catch {book=Ledger(mail:try JSONDecoder().decode([Letter].self,from:data))}
        guard (book.version ?? 0)<=1,Orbit.destinations.contains(book.to),
              Set(book.mail.map(\.id)).count==book.mail.count,
              book.mail.allSatisfy({Orbit.destinations.contains($0.to) && $0.delay>0 && $0.delay<30000 && abs($0.sent.timeIntervalSince1970)<1e11}) else{throw CocoaError(.coderReadCorrupt)}
        if !book.mail.contains(where:{$0.id==book.editing}) {book.editing=nil}
        return book
    }
    func encoded()->String? {
        guard let d=try? JSONEncoder().encode(self),d.count<=480000 else{return nil}
        return String(decoding:d,as:UTF8.self)
    }
    var clean:String {draft.trimmingCharacters(in:.whitespacesAndNewlines)}
    var valid:Bool {!clean.isEmpty && clean.count<=240 && draft.utf8.count<=16000}
    mutating func submit(_ now:Date) {
        guard valid,abs(now.timeIntervalSince1970)<1e11,let km=Orbit.distance(to,now) else{return}
        if let editing,let i=mail.firstIndex(where:{$0.id==editing}) {
            mail[i].message=clean
        } else {
            mail.insert(Letter(message:clean,to:to,sent:now,delay:km/Orbit.light),at:0)
        }
        draft=""
        editing=nil
    }
    mutating func remove(_ id:UUID) {
        mail.removeAll{$0.id==id}
        if editing==id {editing=nil;draft=""}
    }
    func active(_ date:Date)->[Letter]{mail.filter{$0.left(date)>0}}
    func inTransit(_ now:Date)->[Letter] {mail.filter{$0.answer>now}}
    static let returningSample:Ledger = {
        var b=Ledger(draft:"Does the Moon look bright tonight?",to:"Moon")
        b.submit(Date().addingTimeInterval(-7200))
        b.to="Mars"
        b.draft="How cold is it there?"
        let delay=(Orbit.distance("Mars",Date()) ?? 0)/Orbit.light
        b.submit(Date().addingTimeInterval(-1.35*delay))
        return b
    }()
    static let outer:Ledger = {
        var b=Ledger()
        for name in ["Pluto","Uranus","Neptune"] {
            b.to=name
            b.draft="Greetings from Earth!"
            b.submit(Date().addingTimeInterval(-120))
        }
        return b
    }()
    static let sample:Ledger = {
        var b=Ledger(draft:"Hello from our classroom!",to:"Moon")
        b.submit(Date().addingTimeInterval(-3600))
        b.to="Mars"
        b.draft="Can you see our blue planet?"
        b.submit(Date().addingTimeInterval(-(Orbit.distance("Mars",Date()) ?? 0)/Orbit.light*0.42))
        return b
    }()
}

@MainActor final class Post:ObservableObject {
    static let shared=Post()
    @Published var book=Ledger()
    @Published var state="Loading"
    @Published var warning=""
    private var writing=false
    private var pending:String?
    func load() async {
        guard state=="Loading" || state=="Unavailable" else{return}
        state="Reading"
        do {
            if let raw=try await DM.storageGet("light-mail"){book=try Ledger.read(raw)}
            state=""
        } catch {state="Unavailable"}
    }
    func save(_ value:Ledger){
        guard state.isEmpty else{return}
        guard let raw=value.encoded() else{warning="Storage full. Shorten your draft or delete a letter.";return}
        book=value
        warning=""
        pending=raw
        flush()
    }
    func flush(){
        guard !writing else{return}
        writing=true
        Task {
            while let raw=pending {
                pending=nil
                do {try await DM.storageSet("light-mail",raw)}
                catch {pending=pending ?? raw;warning="Changes not saved";break}
            }
            writing=false
        }
    }
}
