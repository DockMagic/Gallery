import SwiftUI
import DockMagicKit
import Combine

struct Place: Codable, Equatable {
    var level = "A"
    var bay = ""
    var price: String?
    var valid: Bool {
        [level,bay].allSatisfy { !$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && $0.utf8.count <= 2048 }
    }
}
struct Meter: Codable {
    var place = Place()
    var end: Date?
    var paid: Int?
    var minutes: Int?
    var recent: [Place]?
    var alerts: Bool?
    var version: Int?
    var duration: Int { minutes ?? 60 }
    var enabled: Bool { alerts ?? true }
    var active: Bool { end != nil }
    var rate: Double? {
        let s = (place.price ?? "").trimmingCharacters(in:.whitespaces)
        if s.isEmpty { return 0 }
        guard s.range(of:"^[0-9]{1,9}([.,][0-9]{1,2})?$", options:.regularExpression) != nil else { return nil }
        return Double(s.replacingOccurrences(of:",",with:"."))
    }
    var cost: String {
        guard let rate else { return "Check price" }
        return String(format:"%.2f",rate * Double(paid ?? duration) / 60)
    }
    func left(_ now: Date) -> Int {
        guard let end else { return 0 }
        return Int(min(99999999,max(0,ceil(end.timeIntervalSince(now)/60))))
    }
    func urgent(_ now: Date) -> Bool { (end?.timeIntervalSince(now) ?? 600) < 600 }
    func label(_ now: Date) -> String {
        let m = left(now)
        return m == 0 ? "Expired" : "\(m) min"
    }
    func alert(_ now: Date) -> Date? {
        guard enabled, let date = end?.addingTimeInterval(-600), date > now else { return nil }
        return date
    }
    mutating func add(_ n:Int, at now: Date) {
        guard place.valid, (1...1440).contains(n), (0...(100000-n)).contains(paid ?? 0) else { return }
        end = max(now,end ?? now).addingTimeInterval(Double(n)*60)
        paid = (paid ?? 0)+n
    }
    mutating func correctLocation(_ draft: Place) {
        guard active, draft.valid else { return }
        place.level = draft.level
        place.bay = draft.bay
    }
    mutating func clear() {
        recent = [place] + (recent ?? []).filter { $0.level != place.level || $0.bay != place.bay }.prefix(11)
        end = nil
        paid = nil
        place = Place()
    }
    func encode() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 490000 else { throw Failure.invalid }
        return String(decoding:data,as:UTF8.self)
    }
    enum Failure: Error { case invalid }
    static func read(_ raw:String?) throws -> Self {
        guard let raw else { return Self() }
        let m = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard (m.version ?? 1) == 1, (1...1440).contains(m.duration),
              (0...100000).contains(m.paid ?? 0), !m.active || m.place.valid,
              abs(m.end?.timeIntervalSince1970 ?? 0)<253402300799 else { throw Failure.invalid }
        return m
    }
    static func sample(_ example:String?, _ state:PreviewState?, _ now:Date) -> Self {
        if state == .empty || state == .loading || state == .failed { return Self() }
        var m = Meter(place:Place(level:"B",bay:"24",price:"3.50"),recent:[Place(level:"C",bay:"West 12")])
        m.add(60,at:now.addingTimeInterval(example == "Expired" ? -3700 : example == "Urgent" ? -3180 : -1080))
        return m
    }
}

@MainActor final class Garage: ObservableObject {
    static let shared = Garage()
    @Published var meter = Meter()
    @Published var ready = false
    @Published var failed = false
    @Published var saveError = false
    @Published var alertError = false
    var writing = false
    var revision = 0
    var reschedule = false
    init(){ load() }
    func load(){
        failed = false
        Task {
            do {
                meter = try Meter.read(try await DM.storageGet("parking"))
                ready = true
                if meter.active { save(true) }
            } catch { failed = true }
        }
    }
    func save(_ update: Bool = false){
        guard ready else { return }
        revision &+= 1
        reschedule = reschedule || update
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let current = revision
                let value = meter
                do {
                    try await DM.storageSet("parking",try value.encode())
                    saveError = false
                } catch { saveError = true }
                if reschedule && current == revision {
                    reschedule = false
                    alertError = false
                    do {
                        try await DM.cancelNotification(id:"meter")
                        if let at = value.alert(Date()) {
                            try await DM.scheduleNotification(id:"meter",title:"Parked Spot",body:"10 minutes left on your parking meter.",at:at)
                        }
                    } catch { alertError = value.enabled && value.active }
                }
                if current == revision { break }
            }
        }
    }
}

extension Meter {
    func sameDisplay(_ a:Date, _ b:Date, calendar:Calendar = .current) -> Bool {
        guard let end, a != b else { return true }
        guard left(a) == left(b), urgent(a) == urgent(b) else { return false }
        let stop = end.addingTimeInterval(Self.riseDuration)
        guard (a < stop) == (b < stop) else { return false }
        return calendar.isDate(a,inSameDayAs:end) == calendar.isDate(b,inSameDayAs:end)
    }

    static let riseDuration: TimeInterval = 0.38

    func nextChange(after now: Date, animate: Bool, calendar: Calendar = .current) -> Date? {
        guard let end else { return nil }
        let remaining = end.timeIntervalSince(now)
        if remaining <= 0 {
            return animate && remaining > -Self.riseDuration ? end.addingTimeInterval(Self.riseDuration) : nil
        }
        let nextMinute = end.addingTimeInterval(-60 * (ceil(remaining / 60) - 1))
        let next = remaining == 600 ? now.addingTimeInterval(0.05) : nextMinute
        let midnight = calendar.startOfDay(for:end)
        return midnight > now ? min(midnight,next) : next
    }

    func flagProgress(at date: Date) -> Double {
        guard let end else { return 1 }
        return min(1, max(0, date.timeIntervalSince(end) / Self.riseDuration))
    }
}

extension Meter {
    func flagAngle(at date: Date) -> Double {
        let p = flagProgress(at:date)
        if p < 0.72 { return 108 - 116 * sin(p / 0.72 * .pi / 2) }
        return -4 * (1 + cos((p - 0.72) / 0.28 * .pi))
    }

    func expiryText(at now: Date, calendar: Calendar = .current) -> String {
        guard let end else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = calendar.isDate(end,inSameDayAs:now) ? "h:mm a" : "MMM d, h:mm a"
        return "until " + f.string(from:end)
    }
}
