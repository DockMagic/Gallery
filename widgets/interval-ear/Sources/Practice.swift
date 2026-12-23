import SwiftUI
import DockMagicKit
import AVFoundation

let names = ["Landing","Minor second","Major second","Minor third","Major third","Perfect fourth","Tritone","Perfect fifth","Minor sixth","Major sixth","Minor seventh","Major seventh","Octave"]
let order = [2,7,12,5,4,3,9,1,10,8,11,6]
enum Direction: String, CaseIterable, Codable {
    case up = "Up", down = "Down", together = "Together"
    func steps(_ gap:Int) -> [Int] { self == .down ? [gap,0] : [0,gap] }
}
struct Round: Codable {
    var root:Int
    var gap:Int
    var mode:Direction
    var guess:Int?
}
struct Practice: Codable {
    var level = 3
    var window = [Bool]()
    var misses = [String:Int]()
    var round:Round?
    var unlocked:Int?
    var available:[Int] { order.prefix(level).sorted() }
    var right:Int { window.filter{$0}.count }
    var pairs:[(Int,Int,Int)] {
        misses.compactMap { key,value -> (Int,Int,Int)? in
            let p = key.split(separator:"/").compactMap{Int($0)}
            guard p.count == 2, available.contains(p[0]), available.contains(p[1]), p[0] != p[1], value > 0, key == "\(p[0])/\(p[1])" else {return nil}
            return (p[0],p[1],value)
        }.sorted{$0.2 > $1.2}
    }
    mutating func answer(_ n:Int) {
        guard let r = round, r.guess == nil, available.contains(n), available.contains(r.gap) else {return}
        round?.guess = n
        if n != r.gap {
            let k = "\(r.gap)/\(n)"
            if misses[k,default:0] < Int.max { misses[k,default:0] += 1 }
        }
        window = Array((window + [n == r.gap]).suffix(10))
        if level < 12 && window.count == 10 && right >= 8 { unlocked = order[level]; level += 1; window = [] }
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s:String?) throws -> Practice {
        guard let s else {return Practice()}
        var p = try JSONDecoder().decode(Practice.self,from:Data(s.utf8))
        guard (3...12).contains(p.level), p.pairs.count == p.misses.count else {throw CocoaError(.fileReadCorruptFile)}
        p.window = Array(p.window.suffix(10))
        if let r = p.round, !(53...65).contains(r.root) || !p.available.contains(r.gap) || !p.available.contains(r.guess ?? r.gap) {p.round = nil}
        if p.unlocked != order[p.level-1] || p.level == 3 {p.unlocked = nil}
        return p
    }
}
enum Tone {
    static func hz(_ midi:Int)->Double {440 * pow(2,(Double(midi)-69)/12)}
    static func wav(_ r:Round, _ gap:Int)->Data {
        let notes = r.mode.steps(gap).map{hz(r.root+$0)}
        let delay = r.mode == .together ? 0 : 13230
        let frames = delay+12128
        var data = Data()
        func tag(_ s:String){data.append(contentsOf:s.utf8)}
        func word(_ n:Int){data.append(UInt8(truncatingIfNeeded:n)); data.append(UInt8(truncatingIfNeeded:n>>8))}
        func long(_ n:Int){word(n);word(n>>16)}
        tag("RIFF");long(36+frames*2);tag("WAVEfmt ");long(16);word(1);word(1);long(22050);long(44100);word(2);word(16);tag("data");long(frames*2)
        func voice(_ i:Int,_ f:Double)->Double {
            guard i>=0 && i<12128 else{return 0}
            let t = Double(i)/22050
            let x = t*f*2*Double.pi
            return (sin(x)+0.18*sin(2*x)+0.06*sin(3*x))*min(1,t*65,(0.55-t)*9)*exp(-1.65*t)
        }
        for i in 0..<frames {word(Int(11000*(voice(i,notes[0])+voice(i-delay,notes[1]))))}
        return data
    }
}
struct Beam {
    let mode:Direction
    let gap:Int
    var start = Date()
    var secondOn = false
    func lights(_ step:Int, at elapsed:Double)->Bool {
        let notes = mode.steps(gap)
        return step == notes.first || (step == notes.last && (mode == .together || secondOn || elapsed >= 0.6))
    }
}
@MainActor final class Tutor:ObservableObject {
    static let shared = Tutor()
    @Published var p = Practice()
    @Published var state = "Loading"
    @Published var beam:Beam?
    @Published var saving = false
    @Published var silent = false
    var player:AVAudioPlayer?
    let key = "ear-ladder.practice"
    init(){load()}
    func load(){
        state = "Loading"
        Task {
            do {p = try Practice.read(try await DM.storageGet(key)); state = ""}
            catch {state = "Read error"}
        }
    }
    func save(){
        saving = true
        Task {
            do {try await DM.storageSet(key,p.encoded()); state = ""}
            catch {state = "Save error"}
            saving = false
        }
    }
    func play(_ mode:Direction, new:Bool = false, compare:Int? = nil){
        guard beam == nil, !saving else{return}
        if new || p.round == nil {
            p.round = Round(root:Int.random(in:53...65),gap:p.available.randomElement() ?? 2,mode:mode)
        }
        guard let r = p.round else{return}
        let n = compare ?? r.gap
        do {
            let a = try AVAudioPlayer(data:Tone.wav(r,n))
            player = a
            guard a.play() else {throw CocoaError(.fileReadUnknown)}
            p.unlocked = nil
            silent = false
            beam = Beam(mode:r.mode,gap:n)
            Task {
                if r.mode != .together {
                    try? await Task.sleep(for:.milliseconds(600))
                    beam?.secondOn = true
                }
                try? await Task.sleep(for:.milliseconds(550))
                beam = nil
                player = nil
            }
            save()
        } catch {silent = true}
    }
}
