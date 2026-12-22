import Foundation
import DockMagicKit
import SwiftUI

enum Sky {
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static let names = ["Wolf","Snow","Worm","Pink","Flower","Strawberry","Buck","Sturgeon","Harvest","Hunter’s","Beaver","Cold"]
    static func label(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = pattern
        return f.string(from: date)
    }
    static func s(_ d: Double) -> Double { sin(d * .pi / 180) }
    static let period = 29.530588853
    static let epoch = 2451550.09765
    static func jd(_ date: Date) -> Double { date.timeIntervalSince1970/86400 + 2440587.5 }
    // Truncated Meeus conjunction/opposition series. Half-integer cycles are full.
    static func event(_ k: Double) -> Date {
        let full = k != floor(k)
        let t = k/1236.85, q = t*t
        let e = 1 - 0.002516*t - 0.0000074*q
        let m = 2.5534 + 29.10535670*k - 0.0000014*q
        let p = 201.5643 + 385.81693528*k + 0.0107582*q
        let f = 160.7108 + 390.67050284*k - 0.0016118*q
        var d = epoch + period*k + 0.0001337*q - 69.2/86400
        d -= (full ? 0.40614 : 0.40720)*s(p)
        d += (full ? 0.17302 : 0.17241)*e*s(m)
        d += (full ? 0.01614 : 0.01608)*s(2*p) + 0.0104*s(2*f)
        d += 0.00736*e*s(p-m) - 0.00514*e*s(p+m) + 0.00209*e*e*s(2*m)
        d += -0.00111*s(p-2*f) - 0.00057*s(p+2*f) + 0.00056*e*s(2*p+m)
        d += -0.00042*s(3*p) + 0.00042*e*s(m+2*f) + 0.00038*e*s(m-2*f)
        d -= 0.00024*e*s(2*p-m) + 0.00017*s(124.7746-1.5637558*k)
        d += 0.000325*s(299.77+0.107408*k)
        return Date(timeIntervalSince1970:(d-2440587.5)*86400)
    }
    static func next(_ date: Date) -> Date {
        let k = floor((jd(date)-epoch)/period - 0.5)+0.5
        for i in 0...1 {
            let moon = event(k+Double(i))
            if moon >= date { return moon }
        }
        return event(k+2)
    }
    static func days(_ date: Date) -> Int {
        let start = cal.startOfDay(for:date)
        return cal.dateComponents([.day], from:start,to:next(start)).day ?? 0
    }
    static func evening(_ moon: Date) -> Date {
        cal.date(bySettingHour:19,minute:0,second:0,of:moon)!
    }
    static func name(_ date: Date) -> String {
        let m = cal.component(.month,from:date)
        if cal.component(.day,from:date) >= 30 && cal.isDate(next(cal.dateInterval(of:.month,for:date)!.start), inSameDayAs:date) == false { return "Blue Moon" }
        if m == 9 || m == 10 {
            let equinox = cal.date(from: DateComponents(year:cal.component(.year,from:date),month:9,day:23))!
            let harvest = next(equinox.addingTimeInterval(-16*86400))
            let following = next(harvest.addingTimeInterval(86400))
            let closest = abs(harvest.timeIntervalSince(equinox)) < abs(following.timeIntervalSince(equinox)) ? harvest : following
            if cal.isDate(date,inSameDayAs:closest) { return "Harvest Moon" }
            if m == 9 { return "Corn Moon" }
        }
        return names[m-1]+" Moon"
    }
}

struct Reading {
    let date: Date
    let angle, age: Double
    let full, fresh: Bool
    var light: Int { Int((50*(1-cos(angle))).rounded()) }
    var title: String {
        if full { return "Full Moon" }
        if fresh { return "New Moon" }
        let x = angle / Double.pi
        if abs(x-0.5)<0.036 { return "First Quarter" }
        if abs(x-1.5)<0.036 { return "Last Quarter" }
        return (x<1 ? "Waxing " : "Waning ") + (x<0.5 || x>1.5 ? "Crescent" : "Gibbous")
    }
    init(_ day: Date) {
        let c = Sky.cal
        date = c.date(bySettingHour:12,minute:0,second:0,of:day)!
        let j = Sky.jd(date)
        var k = floor((j-Sky.epoch)/Sky.period)
        if Sky.event(k)>date { k -= 1 }
        if Sky.event(k+1)<=date { k += 1 }
        let start = Sky.event(k)
        age = date.timeIntervalSince(start)/86400
        full = c.isDate(Sky.event(k+0.5),inSameDayAs:date)
        fresh = c.isDate(start,inSameDayAs:date) || c.isDate(Sky.event(k+1),inSameDayAs:date)
        // Lunar elongation at local noon, including the main periodic terms.
        let t = j-2451545
        let d = 297.8501921 + 12.19074912*t
        let p = 134.9633964 + 13.06499295*t
        let m = 357.5291092 + 0.98560028*t
        var a = d + 6.289*Sky.s(p) - 1.915*Sky.s(m)
        a += 1.274*Sky.s(2*d-p) + 0.658*Sky.s(2*d) + 0.214*Sky.s(2*p)
        a -= 0.114*Sky.s(186.544+26.45870*t) + 0.059*Sky.s(2*d-2*p)
        angle = (a-360*floor(a/360)) * .pi/180
    }
}

@MainActor final class Bells: ObservableObject {
    static let shared = Bells()
    @Published var saved = Set<Int>()
    @Published var busy = false
    @Published var problem = ""
    static let key = "almanac.evenings"
    nonisolated static func parse(_ value:String, now:Date) -> Set<Int> {
        Set(value.split(separator:",").compactMap { Int($0) }.filter { $0 > Int(now.timeIntervalSince1970) })
    }
    nonisolated static func encode(_ values:Set<Int>) -> String { values.sorted().map(String.init).joined(separator:",") }
    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do { saved = Self.parse(try await DM.storageGet(Self.key) ?? "",now:.now) }
        catch { problem = "Couldn’t read reminders. Reopen to retry." }
    }
    func toggle(_ date:Date, name:String) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let stamp = Int(date.timeIntervalSince1970)
        let id = "moon-\(stamp)"
        problem = ""
        do {
            if saved.contains(stamp) {
                try await DM.cancelNotification(id:id)
                saved.remove(stamp)
            } else {
                try await DM.scheduleNotification(id:id,title:name,body:"Look for tonight’s full moon.",at:date)
                saved.insert(stamp)
            }
            do { try await DM.storageSet(Self.key,Self.encode(saved)) }
            catch { problem = "Reminder changed but couldn’t save its status." }
        } catch { problem = saved.contains(stamp) ? "Couldn’t cancel. Check notifications." : "Reminder off. Check notification access." }
    }
}
