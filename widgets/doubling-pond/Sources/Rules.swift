import Foundation
import DockMagicKit
import Combine

struct Scenario: Codable, Equatable {
    var rate: Double?
    var inflation = false
    var age = ""
    var anchor: Int?
    var target = ""
    static func year(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.component(.year, from: date)
    }
    static func snap(_ value: Double) -> Double {
        guard value.isFinite else { return 0.5 }
        return (min(20,max(0.5,value))*10).rounded()/10
    }
    static func number(_ x: Double) -> String {
        x.formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
    }
    static func ageLabel(_ age:Int, elapsed:Double) -> String {
        let years = number((Double(age)+elapsed).rounded())
        return (elapsed == 0 ? "Age " : "About ") + years
    }
    var period: Double? { rate.map { log(2.0)/log1p($0/100) } }
    var estimate: Double? { rate.map { 72/$0 } }
    var verb: String { inflation ? "halve" : "double" }
    func horizon(_ year: Int) -> Int? {
        guard let end = Int(target), (year...year+120).contains(end) else { return nil }
        return end-year
    }
    func currentAge(_ year: Int) -> Int? {
        guard let a = Int(age), (0...120).contains(a) else { return nil }
        return a + year - (anchor ?? year)
    }
    func count(_ year: Int) -> Int? {
        guard let p = period, let h = horizon(year) else { return nil }
        return Int(floor(Double(h)/p))
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self),as: UTF8.self) }
    static func read(_ raw: String?) throws -> Self {
        guard let raw else { return Self() }
        let data = Data(raw.utf8)
        if let old = try? JSONDecoder().decode(Double.self,from:data), (0.5...20).contains(old) {
            return Self(rate:snap(old))
        }
        struct Record: Decodable {
            var rate:Double?, inflation:Bool?, age:String?, anchor:Int?, target:String?
        }
        let r = try JSONDecoder().decode(Record.self,from:data)
        guard r.rate != nil || r.inflation != nil || r.age != nil || r.target != nil,
              (0.5...20).contains(r.rate ?? 1), (1...9999).contains(r.anchor ?? 1)
        else { throw CocoaError(.coderReadCorrupt) }
        return Self(rate:r.rate.map(snap), inflation:r.inflation ?? false, age:r.age ?? "",anchor:r.anchor,target:r.target ?? "")
    }
}

@MainActor final class PondStore: ObservableObject {
    static let shared = PondStore()
    enum Status { case loading, failed, ready, unsaved }
    @Published var status = Status.loading
    @Published var value = Scenario()
    @Published var year = Scenario.year()
    private let key = "doubling-pond"
    private var writing = false
    private var changes: AnyCancellable?
    init() {
        changes = NotificationCenter.default.publisher(for:.NSCalendarDayChanged)
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.year = Scenario.year() }
        reload()
    }
    func reload() {
        status = .loading
        Task {
            do {
                value = try Scenario.read(try await DM.storageGet(key))
                status = .ready
            } catch { status = .failed }
        }
    }
    func update(_ next:Scenario) {
        guard status == .ready || status == .unsaved else { return }
        value = next
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            repeat {
                let copy = value
                do {
                    try await DM.storageSet(key,copy.encoded())
                    status = .ready
                } catch { status = .unsaved; break }
                if copy == value { break }
            } while true
        }
    }
    func display(_ preview: Bool,_ state:PreviewState?,_ example:String?) -> (Scenario,Status) {
        guard preview else { return (value,status) }
        if state == .loading { return (Scenario(),.loading) }
        if state == .failed { return (Scenario(),.failed) }
        if state == .empty { return (Scenario(),.ready) }
        return (Scenario(rate:example == "Slow growth" ? 0.5 : 6,inflation:example == "Inflation",age:"26",anchor:year,target:String(year+50)),.ready)
    }
}
