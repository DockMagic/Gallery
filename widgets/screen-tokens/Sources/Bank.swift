import Foundation
import Combine
import DockMagicKit
import AVFoundation

struct Entry: Codable {
    var date: Date
    var child: Int
    var label: String
    var delta: Int
    var id: UUID? = UUID()
}

struct Pocket: Codable {
    var name = ""
    var start = 0
    var carry = 0
    var paid = 0
    var end: Date?
    var alertFailed: Bool?
}

struct Bank: Codable {
    var version: Int? = 1
    var monday = week(Date())
    var kids = [Pocket(),Pocket()]
    var jobs = [String]()
    var log = [Entry]()
    var edits: [String:String]?
    var drafts: [String]? = ["","","","",""]
    static func week(_ date: Date, _ calendar: Calendar = Calendar.current) -> Date {
        let day = calendar.startOfDay(for: date)
        let offset = (calendar.component(.weekday, from: day)+5)%7
        return calendar.date(byAdding:.day,value:-offset,to:day) ?? day
    }
    static func number(_ raw:String) -> Int? {
        let s = clean(raw)
        guard s.allSatisfy({$0.isASCII && $0.isNumber}), let n = Int(s), (0...10080).contains(n) else { return nil }
        return n
    }
    static func clean(_ s:String) -> String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
    func balance(_ i:Int) -> Int {
        guard kids.indices.contains(i) else { return 0 }
        return max(0, kids[i].start + kids[i].carry + log.filter{$0.child == i}.reduce(0){$0+$1.delta})
    }
    func minutes(_ i:Int, short:Bool=false) -> String {
        let total=balance(i)*15
        if total<1000 { return String(total)+(short ? "m":" min") }
        let hours=(total+30)/60
        if hours<1000 { return String(hours)+(short ? "h":" hr") }
        return String((total+720)/1440)+(short ? "d":" days")
    }
    mutating func roll(_ now:Date, _ cal:Calendar = Calendar.current) {
        let next = Self.week(now,cal)
        let days = cal.dateComponents([.day],from:cal.startOfDay(for:monday),to:next).day ?? 0
        guard days >= 4 else { return }
        for i in kids.indices {
            kids[i].carry = min(4,balance(i) + min(4,max(0,(days+3)/7-1))*kids[i].start)
            kids[i].paid = 0
        }
        log = []
        monday = next
    }
    mutating func configure(_ names:[String], _ starts:[String]) -> Bool {
        let n = names.map(Self.clean)
        let s = starts.compactMap(Self.number)
        guard n.count == 2, s.count == 2, !n.contains(""), n[0].lowercased() != n[1].lowercased() else { return false }
        for i in kids.indices where balance(i)+s[i]<kids[i].start { return false }
        for i in kids.indices { kids[i].name=n[i]; kids[i].start=s[i] }
        return true
    }
    func validJob(_ job:String, excluding original:String? = nil) -> Bool {
        !job.isEmpty && !jobs.contains { $0 != original && $0.lowercased()==job.lowercased() }
    }
    mutating func rename(_ original:String, to raw:String) -> Bool {
        let job=Self.clean(raw)
        guard let index=jobs.firstIndex(of:original),validJob(job,excluding:original) else {return false}
        jobs[index]=job
        edits?[original]=nil
        return true
    }
    mutating func add(_ raw:String) -> Bool {
        let job = Self.clean(raw)
        guard validJob(job) else {return false}
        jobs.append(job)
        return true
    }
    mutating func record(_ i:Int, job:String? = nil, now:Date = Date()) -> Bool {
        roll(now)
        guard kids.indices.contains(i), !kids[i].name.isEmpty else {return false}
        if let job {
            guard jobs.contains(job) else {return false}
        } else {
            guard balance(i)>0 else {return false}
            kids[i].paid += 1
        }
        log.append(Entry(date:now,child:i,label:job ?? "Spent 15 min",delta:job == nil ? -1 : 1))
        return true
    }
    mutating func begin(_ i:Int, now:Date = Date()) -> Date? {
        roll(now)
        guard kids.indices.contains(i), kids[i].paid>0, (kids[i].end ?? .distantPast)<=now else {return nil}
        kids[i].paid -= 1
        kids[i].alertFailed = false
        let end = now.addingTimeInterval(900)
        kids[i].end = end
        return end
    }
    enum UndoResult:Equatable {
        case removed, stopped(Int), insufficient, missing
    }
    mutating func undo(_ id:UUID?, now:Date = Date()) -> UndoResult {
        roll(now)
        guard let id, let index=log.firstIndex(where:{$0.id==id}) else {return .missing}
        let entry=log[index]
        let i=entry.child
        var result=UndoResult.removed
        if entry.delta>0 {
            guard balance(i)>0 else {return .insufficient}
        } else {
            // Blocks start in purchase order. The newest spends are still queued.
            let newer=log.dropFirst(index+1).filter{$0.child==i && $0.delta<0}.count
            if newer < kids[i].paid {
                kids[i].paid -= 1
            } else if newer == kids[i].paid, let end=kids[i].end,
                      end.addingTimeInterval(-900)>=monday {
                kids[i].end=nil
                kids[i].alertFailed=false
                if end>now {result = .stopped(i)}
            }
        }
        log.remove(at:index)
        return result
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 460000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ raw:String) throws -> Bank {
        var b = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard (b.version ?? 0)<=1,b.kids.count==2,b.log.count<50000,
              b.kids.allSatisfy({(0...10080).contains($0.start) && (0...4).contains($0.carry) && (0...50000).contains($0.paid)}),
              b.log.allSatisfy({(0...1).contains($0.child) && [-1,1].contains($0.delta)}) else {throw CocoaError(.fileReadCorruptFile)}
        var ids=Set<UUID>()
        for index in b.log.indices {
            if let id=b.log[index].id,ids.insert(id).inserted {continue}
            let fresh=UUID()
            b.log[index].id=fresh
            ids.insert(fresh)
        }
        if b.drafts?.count != 5 { b.drafts = b.kids.map{$0.name} + b.kids.map{String($0.start)} + [""] }
        return b
    }
    static var example:Bank {
        var b = Bank()
        b.drafts=["Poppy","Milo","6","4",""]
        _ = b.configure(["Poppy","Milo"],["6","4"])
        b.jobs=["Set the table","Water the plants","Put toys away"]
        _ = b.record(0,job:b.jobs[0])
        _ = b.record(1)
        return b
    }
}

@MainActor final class Vault: ObservableObject {
    static let shared = Vault()
    @Published var bank = Bank()
    @Published var status = "Loading"
    @Published var warning = ""
    @Published var drops = [0,0]
    private var audio: AVAudioPlayer?
    private var writer:Task<Void,Never>?
    private var day:AnyCancellable?
    init() {
        day = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).sink { _ in
            Task { @MainActor in self.refresh() }
        }
        load()
    }
    func load() {
        status="Loading"
        Task {
            do {
                if let s = try await DM.storageGet("screen-bank") { bank = try Bank.read(s) }
                status=""
                refresh()
            } catch { status="Read error" }
        }
    }
    func refresh() {
        if status.isEmpty, Bank.week(Date()) != bank.monday { change { $0.roll(Date()) } }
    }
    @discardableResult func change(_ action:(inout Bank)->Void) -> Bool {
        guard status.isEmpty else {return false}
        var next=bank
        next.roll(Date())
        action(&next)
        guard let raw=try? next.encoded() else { warning="Storage full. Shorten entries or remove jobs."; return false }
        bank=next
        let previous=writer
        writer=Task {
            await previous?.value
            do { try await DM.storageSet("screen-bank",raw); warning="" }
            catch { warning="Changes unsaved. Retry saving." }
        }
        return true
    }
    func spend(_ i:Int, quiet:Bool) {
        var done=false
        if change({done=$0.record(i)}),done,!quiet {
            drops[i] += 1
            if let url=DMResources.url("clink.wav") {
                audio=try? AVAudioPlayer(contentsOf:url)
                if let audio { audio.play(atTime:audio.deviceCurrentTime+0.45) }
            }
        }
    }
    func undo(_ id:UUID?) -> String {
        var result=Bank.UndoResult.missing
        guard change({result=$0.undo(id)}) else {return "Couldn’t undo this entry."}
        switch result {
        case .insufficient: return "That token was spent. Undo a spend for this child first."
        case .missing: return "This entry is no longer in the week log."
        case .stopped(let i): updateAlert(i,deadline:nil)
        case .removed: break
        }
        return ""
    }
    private var alerts=[Int:Task<Void,Never>]()
    func timer(_ i:Int, stop:Bool) {
        var deadline:Date?
        guard change({ if stop { $0.kids[i].end=nil; $0.kids[i].alertFailed=false }
                       else {deadline=$0.begin(i)} }) else {return}
        if stop || deadline != nil {updateAlert(i,deadline:deadline)}
    }
    private func updateAlert(_ i:Int,deadline:Date?) {
        let previous=alerts[i]
        alerts[i]=Task {
            await previous?.value
            let id="screen-block-\(i)"
            do {
                if let deadline {
                    try await DM.scheduleNotification(id:id,title:"Screen Tokens",body:"\(bank.kids[i].name) • 15 minutes are up.",at:deadline)
                } else {try await DM.cancelNotification(id:id)}
            } catch {
                if bank.kids[i].end==deadline {change { $0.kids[i].alertFailed=true }}
            }
        }
    }
}
