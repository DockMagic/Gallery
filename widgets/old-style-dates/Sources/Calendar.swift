import Foundation

struct RecordDate: Equatable {
    static let months = "January February March April May June July August September October November December".components(separatedBy:" ")
    static let weekdays = "Monday Tuesday Wednesday Thursday Friday Saturday Sunday".components(separatedBy:" ")
    var year:Int
    var month:Int
    var day:Int
    var julian:Bool
    var britain:Bool = true

    var length:Int {
        guard (1...12).contains(month) else { return 0 }
        let leap = year % 4 == 0 && (julian || year % 100 != 0 || year % 400 == 0)
        return [31,leap ? 29:28,31,30,31,30,31,31,30,31,30,31][month-1]
    }
    var valid:Bool { (1...9999).contains(year) && day > 0 && day <= length }
    var reform:Bool { britain ? year == 1752 && month == 9 : year == 1582 && month == 10 }
    var omitted:ClosedRange<Int> { britain ? 3...13 : 5...14 }
    var skipped:Bool { reform && omitted.contains(day) }
    var localMonth:RecordDate {
        var r = self
        r.day = 1
        r.julian = britain ? (year,month) <= (1752,9) : (year,month) <= (1582,10)
        return r
    }
    var civilDays:[Int] { (1...max(1,localMonth.length)).filter { !reform || !omitted.contains($0) } }
    // March-based integer Julian day number, evaluated at noon.
    var number:Int {
        guard valid || (year == 10000 && day > 0 && day <= length) else { return 0 }
        let a = (14-month)/12
        let y = year+4800-a
        let m = month+12*a-3
        let base = day+(153*m+2)/5+365*y+y/4
        return julian ? base-32083 : base-y/100+y/400-32045
    }
    var other:RecordDate {
        let a = number+32044
        let b = (4*a+3)/146097
        let c = julian ? a-146097*b/4 : number+32082
        let d = (4*c+3)/1461
        let e = c-1461*d/4
        let m = (5*e+2)/153
        return RecordDate(year:(julian ? 100*b:0)+d-4800+m/10,month:m+3-12*(m/10),day:e-(153*m+2)/5+1,julian:!julian,britain:britain)
    }
    var label:String { "\(day) \(Self.months[month-1]) \(year == 0 ? "1 BC" : String(year))" }
    var encoded:String { "\(year),\(month),\(day),\(julian),\(britain)" }
    static func read(_ value:String)->Self? {
        let p = value.components(separatedBy:",")
        guard p.count == 5, let y=Int(p[0]),let m=Int(p[1]),let d=Int(p[2]),let j=Bool(p[3]),let b=Bool(p[4]) else { return nil }
        let r = Self(year:y,month:m,day:d,julian:j,britain:b)
        return r.valid ? r:nil
    }
    static func today(_ date:Date = Date(), zone:TimeZone = .current)->Self {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year,.month,.day],from:date)
        return Self(year:c.year ?? 1,month:c.month ?? 1,day:c.day ?? 1,julian:false)
    }
}

extension RecordDate {
    var localDate: Self {
        let firstNew = Self(year:britain ? 1752:1582, month:britain ? 9:10,
                            day:omitted.upperBound+1, julian:false, britain:britain)
        return (number < firstNew.number) == julian ? self : other
    }

    // The reform month itself contains dates in both calendars.
    func cell(_ value:Int) -> Self? {
        var result = localMonth
        result.day = value
        if result.skipped { return nil }
        if result.reform { result.julian = value < omitted.lowerBound }
        return result.valid ? result:nil
    }

    var gap:Int {
        guard valid || (year == 10000 && day > 0 && day <= length) else { return 0 }
        let y = year - (month < 3 ? 1:0)
        return abs(y/100 - y/400 - 2)
    }

    var englishDual:String? {
        let old = julian ? self:other
        guard britain, (2...1751).contains(old.year), (old.month,old.day) < (3,25) else { return nil }
        return "\(old.day) \(Self.months[old.month-1]) \(old.year-1)/\(old.year)"
    }
}
