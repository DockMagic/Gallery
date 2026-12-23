import SwiftUI
import DockMagicKit

enum Instrument: String, Codable, CaseIterable {
    case guitar = "Guitar", bass = "Bass", uke = "Ukulele"
    var tuning: [Int] {
        switch self {
        case .guitar: return [4,11,7,2,9,4]
        case .bass: return [7,2,9,4]
        case .uke: return [9,4,0,7]
        }
    }
    var count: Int { tuning.count * 12 }
    func pitch(_ index: Int) -> Int? {
        guard (0..<count).contains(index) else { return nil }
        return (tuning[index/12] + index%12 + 1)%12
    }
}
let notes = ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
enum Pattern: String, CaseIterable {
    case single = "One note", major = "Major pentatonic", minor = "Minor pentatonic"
    func includes(_ pitch: Int, root: Int) -> Bool {
        guard notes.indices.contains(root), notes.indices.contains(pitch) else { return false }
        let offset = (pitch-root+12)%12
        switch self {
        case .single: return offset == 0
        case .major: return [0,2,4,7,9].contains(offset)
        case .minor: return [0,3,5,7,10].contains(offset)
        }
    }
}
struct Record: Codable {
    var attempts = 0
    var hits = 0
    var seconds = 0.0
    var accuracy: Double { Double(hits)/Double(max(1, attempts)) }
    var mean: Double { seconds/Double(max(1, attempts)) }
    var strength: Double { accuracy * min(1,Double(attempts)/3) * min(1,3/max(3,mean)) }
    var weight: Double { 0.08 + pow(1-strength,2) * (attempts == 0 ? 1 : 1.6) }
    mutating func add(_ hit: Bool, time: Double) {
        if attempts >= 100_000_000 {
            attempts /= 2
            hits /= 2
            seconds /= 2
        }
        attempts += 1
        hits += hit ? 1 : 0
        seconds += time.isFinite ? min(60,max(0,time)) : 60
    }
}
func responseTime(_ start: Date, _ end: Date) -> Double {
    let t = end.timeIntervalSince(start)
    return t.isFinite && t >= 0 ? min(t,60) : 60
}
struct ProgressBook: Codable {
    var version: Int? = 1
    var instrument: Instrument = .guitar
    var records: [String:Record] = [:]
    func key(_ i: Int) -> String { instrument.rawValue + String(i) }
    func record(_ i: Int) -> Record { records[key(i)] ?? Record() }
    mutating func answer(_ i: Int, hit: Bool, time: Double) {
        guard instrument.pitch(i) != nil else { return }
        records[key(i),default:Record()].add(hit,time:time)
    }
    var mastery: Int {
        let sum = (0..<instrument.count).reduce(0.0) { $0 + record($1).strength }
        return Int((100*sum/Double(instrument.count)).rounded(.down))
    }
    func draw(except previous: Int = -1) -> Int {
        let pool = (0..<instrument.count).filter { $0 != previous }
        var ticket = Double.random(in: 0..<pool.reduce(0.0) { $0 + record($1).weight })
        for i in pool {
            ticket -= record(i).weight
            if ticket < 0 { return i }
        }
        return pool.first ?? 0
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw: String?) throws -> Self {
        guard let raw else { return Self() }
        var book = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard (book.version ?? 1) == 1, book.records.values.allSatisfy({
            (0...100_000_000).contains($0.attempts) && (0...$0.attempts).contains($0.hits) &&
            (0...Double($0.attempts)*60).contains($0.seconds)
        }) else { throw CocoaError(.fileReadCorruptFile) }
        book.version = 1
        return book
    }
}
final class AtlasStore: ObservableObject {
    static let shared = AtlasStore()
    @Published var book = ProgressBook()
    @Published var state: String = "Loading"
    private let key = "fret-atlas.progress"
    private var writing = false
    private var pending = false
    init(preview: Bool = false, face: PreviewState? = nil) {
        if preview {
            if face == .loading { return }
            if face == .failed { state = "Error"; return }
            state = ""
            if face != .empty {
                for i in 0..<72 where i%9 != 0 {
                    for j in 0..<5 { book.answer(i,hit:j >= (i*7%11)/4,time:Double(i*5%7)+1) }
                }
            }
        } else { load() }
    }
    func load() {
        state = "Loading"
        Task { @MainActor in
            do {
                book = try ProgressBook.read(try await DM.storageGet(key))
                state = ""
            } catch { state = "Error" }
        }
    }
    func save() {
        pending = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while pending {
                pending = false
                do { try await DM.storageSet(key,book.encoded()); state = "" }
                catch { state = "Unsaved"; return }
            }
        }
    }
}
