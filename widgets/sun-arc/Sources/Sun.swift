import Foundation

struct Place: Codable, Equatable {
    var name:String
    var lat, lon:Double
    var zone:String
    init(_ name:String,_ lat:Double,_ lon:Double,_ zone:String) {
        self.name=name; self.lat=lat; self.lon=lon; self.zone=zone
    }
    var calendar:Calendar {
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=TimeZone(identifier:zone) ?? .current
        return cal
    }
    func stamp(_ date:Date,_ format:String="HH:mm")->String {
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX")
        f.timeZone=calendar.timeZone
        f.dateFormat=format
        return f.string(from:date)
    }
    static func parse(_ s:String,_ limit:Double)->Double? {
        let raw=s.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".").replacingOccurrences(of:"−",with:"-")
        guard raw.allSatisfy({"0123456789.-+".contains($0)}), let v=Double(raw), abs(v)<=limit else{return nil}
        return v
    }
    static let cities:[Place]=[
        Place("London",51.507,-0.128,"Europe/London"),
        Place("Bangkok",13.756,100.502,"Asia/Bangkok"),
        Place("Berlin",52.52,13.405,"Europe/Berlin"),
        Place("Cairo",30.044,31.236,"Africa/Cairo"),
        Place("Cape Town",-33.925,18.424,"Africa/Johannesburg"),
        Place("Delhi",28.614,77.209,"Asia/Kolkata"),
        Place("Dubai",25.205,55.271,"Asia/Dubai"),
        Place("Hanoi",21.028,105.854,"Asia/Ho_Chi_Minh"),
        Place("Ho Chi Minh City",10.776,106.701,"Asia/Ho_Chi_Minh"),
        Place("Los Angeles",34.052,-118.244,"America/Los_Angeles"),
        Place("Mexico City",19.433,-99.133,"America/Mexico_City"),
        Place("New York",40.713,-74.006,"America/New_York"),
        Place("Paris",48.857,2.352,"Europe/Paris"),
        Place("Rio de Janeiro",-22.907,-43.173,"America/Sao_Paulo"),
        Place("Singapore",1.352,103.82,"Asia/Singapore"),
        Place("Sydney",-33.869,151.209,"Australia/Sydney"),
        Place("Tokyo",35.676,139.65,"Asia/Tokyo"),
        Place("Toronto",43.653,-79.383,"America/Toronto")
    ]
    // Approximate apparent ecliptic longitude, then equatorial coordinates and local hour angle.
    func altitude(_ date:Date)->Double {
        let d=date.timeIntervalSince1970/86400-10957.5
        let r=Double.pi/180
        let g=(357.529+0.98560028*d)*r
        let l=(280.459+0.98564736*d+1.915*sin(g)+0.020*sin(2*g))*r
        let e=(23.439-0.00000036*d)*r
        let dec=asin(sin(e)*sin(l))
        let h=(280.46061837+360.98564736629*d+lon)*r-atan2(cos(e)*sin(l),cos(l))
        let v=sin(lat*r)*sin(dec)+cos(lat*r)*cos(dec)*cos(h)
        return asin(min(1,max(-1,v)))/r
    }
}
struct SolarDay {
    let start,end:Date
    var rise:Date?, set:Date?
    var gold=[DateInterval](), blue=[DateInterval]()
    var starts=[Date]()
    init(_ p:Place,_ date:Date) {
        let span=p.calendar.dateInterval(of:.day,for:date)!
        start=span.start; end=span.end
        var t=start, a=p.altitude(t)
        var warm:Date? = (-4..<6).contains(a) ? t:nil
        var cool:Date? = (-6 ..< -4).contains(a) ? t:nil
        while t<end {
            let next=min(end,t.addingTimeInterval(300)), b=p.altitude(next)
            let up=b>a
            for level in (up ? [-6,-4,-0.833,6]:[6,-0.833,-4,-6]) where (a<level) != (b<level) {
                var lo=t, hi=next
                for _ in 0..<14 {
                    let mid=lo.addingTimeInterval(hi.timeIntervalSince(lo)/2)
                    if (p.altitude(mid)<level)==up { lo=mid } else { hi=mid }
                }
                if level == -0.833 {
                    if up {rise=hi} else {set=hi}
                    continue
                }
                if level == -4 || level == 6 {
                    if let w=warm {gold.append(DateInterval(start:w,end:hi)); warm=nil}
                    else {warm=hi; starts.append(hi)}
                }
                if level == -6 || level == -4 {
                    if let c=cool {blue.append(DateInterval(start:c,end:hi)); cool=nil}
                    else {cool=hi}
                }
            }
            t=next; a=b
        }
        if let w=warm {gold.append(DateInterval(start:w,end:end))}
        if let c=cool {blue.append(DateInterval(start:c,end:end))}
    }
    // Polar daylight or darkness can last months. Search only on a cache miss.
    func nextSeason(_ p:Place)->Date? {
        var cursor=end
        for _ in 0..<370 {
            let candidate=SolarDay(p,cursor)
            if let event=candidate.starts.first {return event}
            cursor=candidate.end
        }
        return nil
    }
    func minutes(_ p:Place,_ now:Date)->Int? {
        if gold.contains(where:{$0.contains(now)}) {return 0}
        let target=starts.first{$0>now} ?? SolarDay(p,end).starts.first
        return target.map{Int(ceil($0.timeIntervalSince(now)/60))}
    }
}
