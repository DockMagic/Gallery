import SwiftUI
import Combine
import DockMagicKit

struct Round: Codable {
    var elapsed=0.0
    var score=0
    var best=0
    var started=false
    var active:Bool { started && elapsed<30 }
    var layouts=[[Int]]()
    var hits=[Int:Double]()
    var cycle:Double { elapsed.truncatingRemainder(dividingBy:6) }
    var wave:Bool { cycle>=5.2 && elapsed<29.2 }
    var index:Int { min(19,Int(elapsed/6)*4+min(3,Int(cycle/1.3))) }
    var age:Double { cycle-Double(index%4)*1.3 }
    var span:Double { index==19 ? 2.1:1.3 }
    mutating func start(){
        self=Round(best:best,started:true)
        for _ in 0..<5 {
            var deck=Array(0..<9).shuffled()
            for _ in 0..<4 {
                layouts.append(Array(deck.prefix(3)))
                deck=Array(deck.dropFirst(3))+Array(deck.prefix(3))
                deck=Array(deck.prefix(6).shuffled())+Array(deck.suffix(3))
            }
        }
    }
    func kind(_ slot:Int)->Int {
        if !started || !active { return [1,0,-1,0,1,0,-1,0,1][slot] }
        guard !wave,let k=layouts[index].firstIndex(of:slot) else{return 0}
        return k==2 ? -1:1
    }
    mutating func advance(_ dt:Double){
        guard active,dt>0,dt<=1.5 else{return}
        let old=index
        elapsed=min(30,elapsed+dt)
        if old != index || !active || wave { hits.removeAll() }
    }
    mutating func tap(_ slot:Int){
        guard active,age<span-0.08,hits[slot]==nil,kind(slot) != 0 else{return}
        score=max(0,score+kind(slot))
        hits[slot]=elapsed
    }
    mutating func finishIfNeeded(){
        if started && !active { best=max(best,score) }
    }
    static func decode(_ raw:String?) -> Round {
        guard let raw,let r=try? JSONDecoder().decode(Round.self,from:Data(raw.utf8)),
              (0...30).contains(r.elapsed),(0...40).contains(r.score),(0...40).contains(r.best),
              !r.started || (r.layouts.count==20 && r.layouts.allSatisfy({$0.count==3 && Set($0).count==3 && $0.allSatisfy((0...8).contains)}))
        else{return Round()}
        return r
    }
}
final class RecordScore:ObservableObject { @Published var value=0 }
final class PoolModel:ObservableObject {
    static let shared=PoolModel()
    let record=RecordScore()
    @Published var round=Round() {
        didSet { if record.value != round.best { record.value=round.best } }
    }
    @Published var ready=false
    @Published var error=false
    private var saving:Task<Void,Never>?
    init(){ load() }
    func load(){
        error=false
        Task { @MainActor in
            do {
                round=Round.decode(try await DM.storageGet("pool"))
                ready=true
            } catch { self.error=true }
        }
    }
    func save(){
        guard ready,let data=try? JSONEncoder().encode(round) else{return}
        let previous=saving
        saving=Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet("pool",String(decoding:data,as:UTF8.self)); self.error=false }
            catch { self.error=true }
        }
    }
}
