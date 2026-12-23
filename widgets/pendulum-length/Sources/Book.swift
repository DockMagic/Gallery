import Foundation
import DockMagicKit
import Combine

func number(_ s:String, _ range:ClosedRange<Double>) -> Double? {
    let raw = s.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
    guard raw.allSatisfy({ "0123456789.".contains($0) }), let d = Double(raw), range.contains(d) else {return nil}
    return d
}
func fmt(_ x:Double)->String {
    if abs(x) >= 10000 || (x != 0 && abs(x)<0.01) {return String(format:"%.2g",x).replacingOccurrences(of:"e+0",with:"e").replacingOccurrences(of:"e-0",with:"e-")}
    return String(format:"%.2f",x)
}
let lengths = 1.0...1000.0
let times = 0.1...600.0
let factor = 4 * Double.pi * Double.pi
struct Trial:Codable, Identifiable {
    var id = UUID()
    var cm:Double
    var seconds:Double
    var m:Double {cm/100}
    var period:Double {seconds/10}
    var squared:Double {period*period}
    var g:Double {factor*m/squared}
    var error:Double {abs(g-9.81)/9.81*100}
    var valid:Bool {lengths.contains(cm) && times.contains(seconds)}
}
struct PlotAxis {
    let step: Double
    let count: Int
    let decimals: Int
    var maximum: Double { step * Double(count) }
    init(_ peak: Double) {
        // Allow quarter divisions alongside the 1, 2, 5 sequence.
        let target = peak / 4.5
        let power = floor(log10(target))
        let scale = pow(10.0, power)
        let unit = [1.0, 2, 2.5, 5, 10].first { $0 * scale >= target } ?? 10
        step = unit * scale
        count = max(1, Int(ceil(peak / step)))
        decimals = max(0, -Int(power) + (unit == 2.5 ? 1 : unit == 10 ? -1 : 0))
    }
    func label(_ index: Int) -> String {
        index == 0 ? "0" : String(format:"%.*f", decimals, Double(index)*step)
    }
}

struct Fit {
    let slope:Double
    let intercept:Double
    var gravity:Double? {slope > 0 && (factor/slope).isFinite ? factor/slope:nil}
    init?(_ a:[Trial]) {
        guard let first=a.first,a.contains(where:{$0.cm != first.cm}) else{return nil}
        let x=a.reduce(0){$0+$1.m}/Double(a.count)
        let y=a.reduce(0){$0+$1.squared}/Double(a.count)
        let xx=a.reduce(0){$0+($1.m-x)*($1.m-x)}
        guard xx>0 else{return nil}
        slope=a.reduce(0){$0+($1.m-x)*($1.squared-y)}/xx
        intercept=y-slope*x
    }
}
struct Book:Codable {
    var rows=[Trial]()
    var length=""
    var start:Date?
    var end:Date?
    var edit:UUID?
    var correction=""
    var duration=""
    var cm:Double? {number(length,lengths)}
    var theoretical:Double {sqrt(factor*(cm ?? rows.last?.cm ?? 100)/100/9.81)}
    func elapsed(_ now:Date)->Double {now.timeIntervalSince(start ?? now)}
    mutating func stop(_ now:Date)->Bool {
        guard let cm, start != nil else{return false}
        let t=Trial(cm:cm,seconds:elapsed(now))
        start=nil
        guard t.valid else{return false}
        rows.append(t)
        return true
    }
    mutating func beginEdit(_ trial: Trial) {
        edit = trial.id
        correction = fmt(trial.cm)
        duration = fmt(trial.seconds)
    }
    mutating func revise()->Bool {
        guard let i=rows.firstIndex(where:{$0.id==edit}),let l=number(correction,lengths),let s=number(duration,times) else{return false}
        if correction != fmt(rows[i].cm) { rows[i].cm=l }
        if duration != fmt(rows[i].seconds) { rows[i].seconds=s }
        edit=nil
        return true
    }
    var csv:String {
        (["Length (m),10 swings (s),Period (s),Period squared (s^2),Gravity (m/s^2),Difference from 9.81 (%)"] + rows.map{r in
            [r.m,r.seconds,r.period,r.squared,r.g,r.error].map{String(format:"%.10g",$0)}.joined(separator:",")
        }).joined(separator:"\r\n")
    }
    func encode() throws ->String {String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
    static func read(_ raw:String)throws ->Book {
        let d=Data(raw.utf8)
        let decoder=JSONDecoder()
        let b:Book
        if let current=try? decoder.decode(Book.self,from:d){b=current}
        else {b=Book(rows:try decoder.decode([Trial].self,from:d))}
        guard b.rows.allSatisfy(\.valid),Set(b.rows.map(\.id)).count==b.rows.count,
              b.start == nil || b.cm != nil, b.edit == nil || b.rows.contains(where:{$0.id==b.edit})
        else {throw CocoaError(.fileReadCorruptFile)}
        return b
    }
}
struct LengthSwing {
    let cm: Double
    let start: Date
    var period: Double { sqrt(factor * cm / 100 / 9.81) }
    var duration: Double { 3 * period }
    func angle(_ now: Date) -> Double {
        let cycles = max(0, now.timeIntervalSince(start) / period)
        let remaining = min(1, max(0, 3 - cycles))
        return 0.49 * cos(2 * .pi * cycles) * remaining * remaining * (3 - 2 * remaining)
    }
}

@MainActor final class Lab:ObservableObject {
    static let shared=Lab()
    @Published var book=Book(){didSet{if ready {save()}}}
    @Published var ready=false
    @Published var failed=false
    @Published var unsaved=false
    @Published var notice=""
    @Published var settling:Book?
    @Published private(set) var demonstration: LengthSwing?
    private var previewTask: Task<Void,Never>?
    func previewLength(reduceMotion: Bool) {
        previewTask?.cancel()
        demonstration = nil
        guard !reduceMotion, book.start == nil, let cm = book.cm else { return }
        settling = nil
        previewTask = Task {
            do {
                try await Task.sleep(for: .milliseconds(250))
                let swing = LengthSwing(cm: cm, start: Date())
                demonstration = swing
                try await Task.sleep(for: .seconds(swing.duration))
                demonstration = nil
            } catch { return }
        }
    }
    private var writing=false
    private var pending=false
    init(){load()}
    func load(){
        failed=false
        Task {
            do {
                if let raw=try await DM.storageGet("trials"){book=try Book.read(raw)}
                ready=true
                scheduleExpiry()
            }catch{failed=true}
        }
    }
    func save(){
        pending=true
        guard !writing else{return}
        writing=true
        Task {
            while pending {
                pending=false
                do {try await DM.storageSet("trials",book.encode());unsaved=false}
                catch {unsaved=true}
            }
            writing=false
        }
    }
    private var expiry:Task<Void,Never>?
    private func scheduleExpiry(){
        guard let start=book.start else{return}
        expiry=Task {
            let remaining=max(0,min(600,600+start.timeIntervalSinceNow))
            do {try await Task.sleep(for:.seconds(remaining))}catch{return}
            if book.start==start {tap(cancel:true);notice="Ten minutes passed. Please time again."}
        }
    }
    func tap(cancel:Bool=false){
        let now=Date()
        notice=""
        if book.start == nil {
            guard book.cm != nil,book.rows.count<3000 else{notice="Export and delete trials to make room.";return}
            previewTask?.cancel()
            demonstration = nil
            settling=nil
            book.start=now
            scheduleExpiry()
        }else{
            expiry?.cancel()
            settling=book
            if cancel {book.start=nil}
            else if !book.stop(now){notice="Outside 0.1–600 s. Please time again."}
            Task {
                try? await Task.sleep(for:.milliseconds(700))
                if settling?.end == now {settling=nil}
            }
            settling?.end=now
        }
    }
    var moving:Book? {book.start == nil ? settling:book}
}
extension Book {
    func angle(_ now:Date)->Double {
        let fade=max(0,1-now.timeIntervalSince(end ?? now)/0.68)
        return 0.49*cos(2 * .pi * elapsed(now)/theoretical)*fade*fade
    }
}
