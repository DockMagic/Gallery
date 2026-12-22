import SwiftUI
import DockMagicKit

struct Round: Codable {
    var turns = [0,3,1,2,0,3]
    var mirrored = [false,true,false,false,true,false]
    var placed = Array(repeating:false,count:6)
    var seconds = 0.0
    var started = false
    var won:Bool { !placed.contains(false) }
    var valid:Bool {
        turns.count == 6 && mirrored.count == 6 && placed.count == 6 &&
        turns.allSatisfy { (0...3).contains($0) } && (0...99999999).contains(seconds)
    }
    mutating func tick(_ dt:Double) {
        if started && !won && dt > 0 && dt < 3 { seconds = min(seconds+dt,99999999) }
    }
    func matches(_ i:Int,_ delta:P)->Bool {
        !placed[i] && turns[i]==0 && !mirrored[i] && hypot(delta.x,delta.y)<=26
    }
    var elapsed:String {
        let t = Int(seconds)
        return String(format:"%02d:%02d",t/60,t%60)
    }
}
struct Logbook: Codable {
    var index = 0
    var rounds = Array(repeating:Round(),count:reef.count)
    var last:Int?
    var hidden = false
    var current:Round {
        get { rounds[index] }
        set { rounds[index] = newValue }
    }
    static func decode(_ value:String)->Self? {
        guard let book = try? JSONDecoder().decode(Self.self,from:Data(value.utf8)),
              book.rounds.count == reef.count, reef.indices.contains(book.index),
              reef.indices.contains(book.last ?? 0), book.rounds.allSatisfy({$0.valid}) else {return nil}
        return book
    }
    mutating func drop(_ i:Int,_ delta:P) {
        if current.matches(i,delta) {
            current.placed[i] = true
            if current.won { last = index }
        }
    }
}
final class Beach: ObservableObject {
    static let shared = Beach()
    private var ticking = false
    var book = Logbook() {
        willSet { if !ticking { objectWillChange.send() } }
    }
    func advance(_ dt:Double, index:Int) {
        guard index == book.index else {return}
        ticking = true
        book.current.tick(dt)
        ticking = false
        save()
    }
    @Published var ready = false
    @Published var error = false
    private var writer:Task<Void,Never>?
    init() { Task { @MainActor in await load() } }
    @MainActor func load() async {
        do {
            if let raw = try await DM.storageGet("shapes") {
                guard let saved = Logbook.decode(raw) else {error = true; return}
                book = saved
            }
            ready = true
            error = false
        } catch {self.error = true}
    }
    func save() {
        guard ready, let data = try? JSONEncoder().encode(book) else {return}
        let prior = writer
        writer = Task { @MainActor in
            await prior?.value
            do {
                try await DM.storageSet("shapes",String(decoding:data,as:UTF8.self))
                if error {error = false}
            } catch {self.error = true}
        }
    }
}
