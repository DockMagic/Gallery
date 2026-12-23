import Foundation
import SwiftUI
import DockMagicKit

struct Leg: Codable, Equatable {
    var km = ""
    var climb = ""
    var distance: Double? { Plan.number(km, 0...1000) }
    var rise: Double? { Plan.number(climb, 0...20000) }
    var minutes: Double? {
        guard let d = distance, let h = rise, d+h > 0 else { return nil }
        return 12*d + h/10
    }
}

struct Plan: Codable, Equatable {
    var legs: [Leg] = []
    var start = "08:00"
    var sunset = "18:00"
    var rest = "30"
    var margin = "30"
    var pace = "1"
    var tomorrow: Bool? = false
    var version: Int? = 1
    static let example = Plan(legs:[Leg(km:"4.5",climb:"160"), Leg(km:"3",climb:"420"), Leg(km:"6",climb:"40")],start:"10:30")
    static func number(_ s:String, _ range:ClosedRange<Double>) -> Double? {
        let t = s.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")
        guard t.allSatisfy({"0123456789.".contains($0)}), let x = Double(t), range.contains(x) else { return nil }
        return x
    }
    static func clock(_ s:String) -> Int? {
        let p = s.split(separator:":",omittingEmptySubsequences:false)
        guard p.count == 2, (1...2).contains(p[0].count), p[1].count == 2,
              p.joined().allSatisfy({"0123456789".contains($0)}),
              let h = Int(p[0]), h < 24, let m = Int(p[1]), m < 60 else { return nil }
        return h*60+m
    }
    static func time(_ m:Int) -> String {
        String(format:"%02d:%02d",m%1440/60,m%60) + (m >= 1440 ? " +\(m/1440)d" : "")
    }
    static func duration(_ m:Int) -> String {
        let t = abs(m)
        return (t >= 1440 ? "\(t/1440)d " : "") + (t%1440 >= 60 ? "\(t%1440/60)h " : "") + "\(t%60)m"
    }
    var result: Estimate? {
        guard !legs.isEmpty, legs.count <= 100, let a = Self.clock(start), let b = Self.clock(sunset),
              let f = Self.number(pace,0.1...10), let r = Self.number(rest,0...1440),
              let buffer = Self.number(margin,0...1440) else { return nil }
        var sum = 0.0
        for leg in legs {
            guard let m = leg.minutes else { return nil }
            sum += m
        }
        let end = b + (tomorrow == true ? 1440 : 0)
        let budget = end - a - Int(ceil(buffer))
        let elapsed = max(1,Int(ceil(sum*f+r-1e-9))) 
        return Estimate(arrival:a+elapsed, turn:budget > 0 ? a+budget/2 : nil, spare:budget-elapsed, elapsed:elapsed, daylight:end-a-elapsed)
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String) throws -> Plan {
        let data = Data(raw.utf8)
        var p:Plan
        if let old = try? JSONDecoder().decode([Leg].self,from:data) { p = Plan(legs:old) }
        else { p = try JSONDecoder().decode(Self.self,from:data) }
        guard (p.version ?? 1) == 1 else { throw CocoaError(.fileReadCorruptFile) }
        p.version = 1
        return p
    }
}

struct Estimate {
    let arrival:Int
    let turn:Int?
    let spare:Int
    let elapsed:Int
    let daylight:Int
    func arrivalDate(on date:Date, calendar:Calendar) -> Date? {
        calendar.date(byAdding:.day,value:arrival/1440,to:calendar.startOfDay(for:date)).flatMap {
            calendar.date(bySettingHour:arrival%1440/60,minute:arrival%60,second:0,of:$0)
        }
    }
    var status:String {
        if daylight < 0 { return Plan.duration(daylight)+" after sunset" }
        if spare < 0 { return Plan.duration(-spare)+" into margin" }
        return Plan.duration(spare)+" to spare"
    }
}

enum Phase { case loading, failed, ready, unsaved }
final class Book: ObservableObject {
    static let shared = Book()
    @Published var plan = Plan()
    @Published var phase = Phase.loading
    private var busy = false
    private var saving = false
    private let key = "trail-time.plan"
    @MainActor func load() async {
        guard !busy, phase == .loading || phase == .failed else { return }
        busy = true
        phase = .loading
        defer { busy = false }
        do {
            if let s = try await DM.storageGet(key) { plan = try Plan.read(s) }
            phase = .ready
        } catch { phase = .failed }
    }
    @MainActor func save() {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                while true {
                    let copy = plan
                    try await DM.storageSet(key,try copy.encode())
                    if plan == copy { phase = .ready; break }
                }
            } catch { phase = .unsaved }
        }
    }
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> (Plan,Phase) {
        if !preview { return (plan,phase) }
        if example == "Overnight" {
            var p = Plan.example
            p.start = "22:30"
            p.tomorrow = true
            p.sunset = "03:00"
            return (p,.ready)
        }
        switch state {
        case .loading: return (Plan(),.loading)
        case .failed: return (Plan(),.failed)
        case .empty: return (Plan(),.ready)
        default: return (.example,.ready)
        }
    }
}
