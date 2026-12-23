import Foundation
import SwiftUI
import DockMagicKit
import AVFoundation

enum Lift:String,Codable,CaseIterable { case squat="Squat", bench="Bench", deadlift="Deadlift" }
let days = Calendar(identifier:.gregorian)
func shift(_ date:Date,_ n:Int)->Date {
    days.date(byAdding:.day,value:n,to:days.startOfDay(for:date)) ?? date
}
func kg(_ x:Double)->String { String(format:"%.0f",x.rounded()) + " kg" }

struct Attempt:Codable,Identifiable {
    var id = UUID()
    var lift:Lift
    var date:Date
    var weight:Double
    var reps:Int
    var estimate:Double { reps == 1 ? weight : weight * Double(30 + reps) / 30 }
    var reliable:Bool { reps <= 12 }
    var valid:Bool { (1...9999).contains(weight) && (1...9999).contains(reps) && abs(date.timeIntervalSince1970)<1e11 }
    static func parse(_ w:String,_ r:String,lift:Lift,date:Date)->Attempt? {
        let a=w.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        let b=r.trimmingCharacters(in:.whitespacesAndNewlines)
        guard a.allSatisfy({$0.isNumber || $0=="."}), (a.split(separator:".",omittingEmptySubsequences:false).last?.count ?? 0)<=2 || !a.contains("."),
              b.allSatisfy({$0.isNumber}),let x=Double(a),let n=Int(b),date<=Date() else{return nil}
        let set=Attempt(lift:lift,date:date,weight:x,reps:n)
        return set.valid ? set:nil
    }
}
struct Book:Codable {
    var sets:[Attempt]=[]
    var lift:Lift = .squat
    var weight=""
    var reps=""
    var editing:UUID?
    var day:Date?
    var history:[Attempt] { sets.reversed().filter{$0.lift==lift}.sorted{$0.date>$1.date} }
    var good:[Attempt] { history.filter(\.reliable) }
    var best:Double? { good.map(\.estimate).max() }
    func change(_ today:Date)->Int? {
        let end=shift(today,-55)
        guard let old=good.filter({$0.date<end}).map(\.estimate).max(),let best else{return nil}
        return Int(best.rounded()-old.rounded())
    }
    func load(_ percent:Int)->Double { ((best ?? 0)*Double(percent)/100).rounded() }
    var inputError:String? {
        let badWeight = !weight.isEmpty && Attempt.parse(weight,"1",lift:lift,date:Date()) == nil
        let badReps = !reps.isEmpty && Attempt.parse("1",reps,lift:lift,date:Date()) == nil
        if badWeight && badReps {return "Check weight (1–9999 kg) and reps (1–9999 whole)."}
        if badWeight {return "Weight must be 1–9999 kg with up to 2 decimals."}
        if badReps {return "Reps must be a whole number from 1 to 9999."}
        return nil
    }
    var candidate:Attempt? { Attempt.parse(weight,reps,lift:lift,date:min(day ?? Date(),Date())) }
    mutating func clear(){ weight="";reps="";day=nil;editing=nil }
    mutating func save()->Bool {
        guard var s=candidate else{return false}
        let record=s.reliable && s.estimate>(best ?? 0)
        if let editing {
            guard let i=sets.firstIndex(where:{$0.id==editing}) else{return false}
            s.id=editing
            sets[i]=s
        } else {sets.append(s)}
        clear()
        return record
    }
    func encoded()->String? {
        guard let data=try? JSONEncoder().encode(self),data.count<490000 else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String)->Book? {
        let decoder=JSONDecoder(), data=Data(raw.utf8)
        var b=Book()
        if let current=try? decoder.decode(Book.self,from:data){b=current}
        else if let legacy=try? decoder.decode([Attempt].self,from:data){b.sets=legacy}
        else{return nil}
        guard b.sets.allSatisfy(\.valid), Set(b.sets.map(\.id)).count==b.sets.count,
              abs(b.day?.timeIntervalSince1970 ?? 0)<1e11 else{return nil}
        return b
    }
}
@MainActor final class Log:ObservableObject {
    static let shared=Log()
    static let demo=Log(true)
    @Published var book=Book()
    @Published var loading=false
    var revision=0
    var pending:Task<Void,Never>?
    @Published var failed=false
    @Published var warning=false
    @Published var today=Date()
    @Published var strike=0
    @Published var record=false
    var target:Double?
    var player:AVAudioPlayer?
    let key="max-lift.book"
    init(_ preview:Bool=false){
        if preview {
            book.lift = .deadlift
            for (i,w) in [90,95,92,100,105,100,110,115,120].enumerated(){
                book.sets.append(Attempt(lift:.deadlift,date:shift(Date(),(i-8)*8),weight:Double(w),reps:5))
            }
        } else { reload() }
    }
    func reload(){
        loading=true
        Task {
            defer {loading=false}
            do {
                if let raw=try await DM.storageGet(key) {
                    guard let saved=Book.read(raw) else{failed=true;return}
                    book=saved
                }
                failed=false
            } catch {failed=true}
        }
    }
    func update(_ edit:(inout Book)->Void){
        guard !failed,!loading else{return}
        var next=book
        edit(&next)
        guard let raw=next.encoded() else{warning=true;return}
        warning=false
        book=next
        revision += 1
        let serial=revision
        let previous=pending
        pending=Task {
            await previous?.value
            do {
                try await DM.storageSet(key,raw)
                if serial==revision {warning=false}
            } catch {warning=true}
        }
    }
    func submit(){
        target=book.candidate?.estimate
        var win=false
        update{win=$0.save()}
        guard !warning else{return}
        record=win
        strike += 1
        if win,let url=DMResources.url("Bell.wav"){
            player=try? AVAudioPlayer(contentsOf:url)
            let chime=player
            Task {
                try? await Task.sleep(for:.milliseconds(410))
                chime?.play()
            }
        }
        let token=strike
        Task {
            try? await Task.sleep(for:.seconds(2))
            if strike==token {record=false}
        }
    }
}
