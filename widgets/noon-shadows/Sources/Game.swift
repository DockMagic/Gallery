import SwiftUI
import DockMagicKit

struct Round: Codable {
    static let pillars = [CGPoint(x:100,y:89), CGPoint(x:412,y:89), CGPoint(x:256,y:192), CGPoint(x:100,y:295), CGPoint(x:412,y:295)]
    var pos = CGPoint(x:192,y:240)
    var fruit = CGPoint(x:334,y:117)
    var heading = -0.55
    var angle = 2.5
    var heat = 0.0
    var score = 0
    var best = 0
    var started = false
    var ended: Bool { heat >= 1 }
    var level: Double { Double(score/5) }
    var speed: Double { 0.22 + 1.1 * level/(level+6) }
    var length: Double { 53 + 78/(1+level/5) }
    var shaded: Bool {
        Self.pillars.contains { p in
            let x = Double(pos.x-p.x), y = Double(pos.y-p.y)
            let t = min(length,max(0,x*cos(angle)+y*sin(angle)))
            return hypot(x-t*cos(angle),y-t*sin(angle)) <= 24
        }
    }
    static func valid(_ p: CGPoint, radius: Double) -> Bool {
        (20...492).contains(p.x) && (20...364).contains(p.y) &&
        pillars.allSatisfy { hypot(p.x-$0.x,p.y-$0.y) >= radius }
    }
    mutating func spawn() {
        for _ in 0..<80 {
            let p = CGPoint(x:Double.random(in:24...488),y:Double.random(in:24...360))
            if Self.valid(p,radius:46) && hypot(pos.x-p.x,pos.y-p.y)>68 { fruit=p; return }
        }
        fruit = CGPoint(x:pos.x<256 ? 464:48,y:192)
    }
    mutating func advance(_ seconds: Double, dx: Double, dy: Double) {
        guard started, !ended, seconds>0, seconds<=0.5, abs(dx)<=1, abs(dy)<=1 else { return }
        let steps = Int(ceil(seconds*90))
        let dt = seconds/Double(steps)
        for _ in 0..<steps {
            angle = (angle + speed*dt).truncatingRemainder(dividingBy:2 * .pi)
            if dx != 0 || dy != 0 {
                heading = atan2(dy,dx)
                let d = 182*dt/hypot(dx,dy)
                let x = min(480,max(32,pos.x+dx*d)), y = min(352,max(32,pos.y+dy*d))
                if Self.valid(CGPoint(x:x,y:pos.y),radius:34) { pos.x=x }
                if Self.valid(CGPoint(x:pos.x,y:y),radius:34) { pos.y=y }
            }
            heat = min(1,max(0,heat + (shaded ? -dt/6 : dt/3)))
            if heat > 0.999999999 { heat=1; break }
            if hypot(pos.x-fruit.x,pos.y-fruit.y)<23 {
                if score<Int.max { score+=1 }
                best=max(best,score)
                spawn()
            }
        }
    }
    var saved: String? {
        guard let data=try? JSONEncoder().encode(self) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String?) -> Round {
        guard let raw else { return Round() }
        let data=Data(raw.utf8)
        if let r=try? JSONDecoder().decode(Self.self,from:data),
           Self.valid(r.pos,radius:34), Self.valid(r.fruit,radius:46),
           (0...1).contains(r.heat), r.score>=0, r.best>=r.score,
           abs(r.angle)<10, abs(r.heading)<7 { return r }
        let old = try? JSONSerialization.jsonObject(with:data) as? [String:Any]
        return Round(best:max(0, Int(raw) ?? (old?["best"] as? Int) ?? 0))
    }
    static func display(_ n:Int)->String {
        n>999 ? "999+" : String(max(0,n))
    }
    static func sample(_ empty:Bool)->Round {
        empty ? Round() : Round(pos:CGPoint(x:205,y:136),heat:0.42,score:7,best:18,started:true)
    }
}

@MainActor final class Session: ObservableObject {
    static let shared = Session()
    @Published var game = Round()
    @Published var ready=false
    @Published var failed=false
    private var loading=false
    private var pending:Task<Void,Never>?
    func load() async {
        guard !ready && !loading else { return }
        loading=true
        defer { loading=false }
        do {
            let raw=try await DM.storageGet("noon-round")
            game=Round.read(raw)
            ready=true
            failed=false
        } catch { failed=true }
    }
    @Published var running = false
    var keys = Set<KeyEquivalentCode>()
    enum KeyEquivalentCode { case left,right,up,down }
    var last = 0.0
    func save() {
        guard ready, let s=game.saved else { return }
        let previous=pending
        pending=Task {
            await previous?.value
            do { try await DM.storageSet("noon-round",s); failed=false }
            catch { failed=true }
        }
    }
    func pause() {
        keys.removeAll()
        if running { running=false; save() }
    }
    func toggle() {
        guard ready else { return }
        if running { pause(); return }
        if game.ended || !game.started {
            var r=Round(best:game.best,started:true)
            r.spawn()
            game=r
        }
        last=ProcessInfo.processInfo.systemUptime
        running=true
        save()
    }
    func tick() {
        guard running else { return }
        let now=ProcessInfo.processInfo.systemUptime
        let dt=now-last
        last=now
        if dt>0.5 { pause(); return }
        let old=game.score
        func down(_ k:KeyEquivalentCode)->Double { keys.contains(k) ? 1:0 }
        game.advance(dt,dx:down(.right)-down(.left),dy:down(.down)-down(.up))
        if game.ended { pause() }
        else if old != game.score { save() }
    }
}
