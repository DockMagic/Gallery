import SwiftUI
import DockMagicKit

@MainActor final class Latitude: ObservableObject {
    static let shared = Latitude()
    nonisolated static func read(_ s: String?) -> Double {
        guard let x = Double(s ?? ""), (-90...90).contains(x) else { return 45 }
        return x
    }
    @Published var degrees = 45.0
    private var save: Task<Void,Never>?
    private init() {
        Task {
            let value = try? await DM.storageGet("season.latitude")
            if save == nil { degrees = Self.read(value) }
        }
    }
    func set(_ x:Double) {
        degrees = x
        let previous = save
        save = Task {
            await previous?.value
            try? await DM.storageSet("season.latitude",String(x))
        }
    }
}

struct Solar {
    // Meeus, Astronomical Algorithms, chapter 27. March is quarter zero.
    static let terms: [(Double,Double,Double)] = [
        (485,324.96,1934.136),(203,337.23,32964.467),(199,342.08,20.186),
        (182,27.85,445267.112),(156,73.14,45036.886),(136,171.52,22518.443),
        (77,222.54,65928.934),(74,296.72,3034.906),(70,243.58,9037.513),
        (58,119.81,33718.147),(52,297.17,150.678),(50,21.02,2281.226),
        (45,247.54,29929.562),(44,325.15,31555.956),(29,60.93,4443.417),
        (18,155.12,67555.328),(17,288.79,4562.452),(16,198.04,62894.029),
        (14,199.76,31436.921),(12,95.39,14577.848),(12,287.11,31931.756),
        (12,320.81,34777.259),(9,227.73,1222.114),(8,15.45,16859.074)]
    static func turn(_ year:Int, _ q:Int) -> Date {
        let y = Double(year-2000)/1000
        let a = [
            [2451623.80984,365242.37404,0.05169,-0.00411,-0.00057],
            [2451716.56767,365241.62603,0.00325,0.00888,-0.00030],
            [2451810.21715,365242.01767,-0.11575,0.00337,0.00078],
            [2451900.05952,365242.74049,-0.06223,-0.00823,0.00032]
        ][q]
        let jd = a.reversed().reduce(0.0){$0*y+$1}
        let t = (jd-2451545)/36525
        let w = (35999.373*t-2.47) * .pi/180
        var sum = 0.0
        for (amp,b,c) in terms { sum += amp*cos((b+c*t) * .pi/180) }
        let correction = 0.00001*sum/(1+0.0334*cos(w)+0.0007*cos(2*w))
        return Date(timeIntervalSince1970:(jd-2440587.5+correction)*86400-69.184)
    }
    let date:Date
    let next:Date
    let season:Int
    let fraction:Double
    let latitude:Double
    static let names = ["Spring","Summer","Autumn","Winter"]
    var name:String { Self.names[season] }
    var event:String { Self.names[(season+1)%4] + (season%2 == 0 ? " solstice" : " equinox") }
    var sentence:String {
        if latitude == 0 { return season%2 == 0 ? "The Sun is farthest from the equator, yet your days stay nearly even." : "The noon Sun passes right overhead as it crosses the equator." }
        if abs(latitude) >= 66 { return season%2 == 0 ? "The Sun reaches the turning point of its yearly path across your sky." : "The Sun crosses the equator as your part of the world turns toward " + (season == 1 ? "winter." : "summer.") }
        return ["The year’s longest day arrives, then daylight starts to slip away.",
                "Day and night nearly balance as the Sun crosses the equator into autumn.",
                "After the shortest day of the year, the light begins to return.",
                "Day and night nearly balance as the Sun crosses the equator into spring."][season]
    }
    init(_ now:Date, _ lat:Double) {
        date = now
        latitude = lat
        let y = Calendar(identifier:.gregorian).component(.year, from:now)
        var i = -1
        while i < 4 && Solar.turn(y+(i+1)/4,(i+1)%4) <= now { i += 1 }
        let start = Solar.turn(i<0 ? y-1 : y,(i+4)%4)
        next = Solar.turn(y+(i+1)/4,(i+1)%4)
        fraction = now.timeIntervalSince(start)/next.timeIntervalSince(start)
        season = (i+4+(lat<0 ? 2:0))%4
    }
    var countdown:String {
        let minutes = Int(ceil(next.timeIntervalSince(date)/60))
        let days = minutes/1440
        if days > 0 { return "\(days) day" + (days == 1 ? "" : "s") + " \(minutes/60%24)h" }
        return minutes < 60 ? "\(minutes) min" : "\(minutes/60)h \(minutes%60) min"
    }
    // Solar declination and sunrise hour angle with standard horizon refraction.
    static func daylight(_ noon:Date,_ lat:Double) -> Int {
        let d = noon.timeIntervalSince1970/86400-10957.5
        let rad = Double.pi/180
        let g = (357.529+0.98560028*d)*rad
        let l = (280.459+0.98564736*d+1.915*sin(g)+0.020*sin(2*g))*rad
        let dec = asin(sin((23.439-0.00000036*d)*rad)*sin(l))
        let p = lat*rad
        let x = (sin(-0.833*rad)-sin(p)*sin(dec))/(cos(p)*cos(dec))
        return Int((acos(max(-1,min(1,x)))*1440 / .pi).rounded())
    }
    var week:[(String,Int)] {
        let cal = Calendar(identifier:.gregorian)
        let noon = cal.date(bySettingHour:12,minute:0,second:0,of:date)!
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "EEE"
        return (0...7).map { i in
            let day = cal.date(byAdding:.day,value:i,to:noon)!
            return (i == 0 ? "Today":f.string(from:day),Self.daylight(day,latitude))
        }
    }
    var local:String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy · h:mm a"
        return f.string(from:next)
    }
}
