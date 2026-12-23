import Foundation

enum Lunar {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }
    // Geocentric elongation in turns. Principal longitude terms from
    // Meeus, Astronomical Algorithms ch. 25 and 47, near J2000.
    static func phase(_ date: Date) -> Double {
        let t = ((date.timeIntervalSince1970 + 69) / 86400 - 10957.5) / 36525
        let d = 297.8501921 + 445267.1114034*t - 0.0018819*t*t
        let m = 357.5291092 + 35999.0502909*t - 0.0001536*t*t
        let p = 134.9633964 + 477198.8675055*t + 0.0087414*t*t
        let f = 93.272095 + 483202.0175233*t - 0.0036539*t*t
        func s(_ x: Double) -> Double { sin(x * .pi / 180) }
        let e = 1 - 0.002516*t
        var a = d + 6.288774*s(p) + 1.274027*s(2*d-p) + 0.658314*s(2*d)
        a += 0.213618*s(2*p) - 0.185116*e*s(m) - 0.114332*s(2*f)
        a += 0.058793*s(2*d-2*p) + 0.057066*e*s(2*d-m-p) + 0.053322*s(2*d+p)
        a += 0.045758*e*s(2*d-m) - 0.040923*e*s(m-p) - 0.034720*s(d)
        a -= 0.030383*e*s(m+p) - 0.015327*s(2*d-2*f) + 0.012528*s(p+2*f)
        a += 0.01098*s(p-2*f) + 0.010675*s(4*d-p) + 0.010034*s(3*p)
        a += 0.008548*s(4*d-2*p) - 0.007888*s(2*d+m-p) - 0.006766*s(2*d+m)
        a -= 0.005163*s(d-p) - 0.004987*s(d+m) - 0.004036*s(2*d-m+p)
        a += 0.003994*s(2*d+2*p) + 0.003862*s(4*d) + 0.003665*s(2*d-3*p)
        a -= (1.914602 - 0.004817*t)*s(m) + 0.019993*s(2*m) + 0.000289*s(3*m)
        let turns = (a + 0.00569)/360
        return turns - floor(turns)
    }

    static func next(_ target: Double, after date: Date) -> Date {
        let delta = target - phase(date)
        let period = 29.530589 * 86400
        var guess = date.addingTimeInterval((delta > 0 ? delta : delta + 1)*period)
        for _ in 0..<9 {
            let error = phase(guess) - target
            guess.addTimeInterval((error.rounded() - error)*period)
        }
        return guess
    }

    static func name(_ phase: Double) -> String {
        let i = Int((phase*4).rounded())
        if abs(phase - Double(i)/4) < 0.018 {
            return ["New Moon","First Quarter","Full Moon","Last Quarter","New Moon"][i]
        }
        return ["Waxing Crescent","Waxing Gibbous","Waning Gibbous","Waning Crescent"][Int(phase*4)]
    }
    static func days(_ from: Date, _ to: Date, _ c: Calendar) -> Int {
        c.dateComponents([.day], from: c.startOfDay(for: from), to: c.startOfDay(for: to)).day ?? 0
    }
    static func month(_ date: Date, _ c: Calendar) -> [Date] {
        let start = c.dateInterval(of: .month, for: date)!.start
        return c.range(of: .day, in: .month, for: start)!.map {
            let day = c.date(byAdding: .day, value: $0-1, to: start)!
            return c.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }
    }
    static func interpolate(_ position: Double,_ dates: [Date]) -> Date {
        let index = min(Double(dates.count-1),max(0,position-1))
        let start = dates[Int(index)]
        let end = dates[min(Int(index)+1,dates.count-1)]
        return start.addingTimeInterval(end.timeIntervalSince(start)*(index-floor(index)))
    }
    static func label(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}
