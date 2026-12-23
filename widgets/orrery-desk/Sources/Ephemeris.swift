import Foundation

// A day is a civil date, sampled at noon UTC. Use UTC arithmetic even across DST.
enum SkyDate {
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()
    static let epoch = Date(timeIntervalSince1970: 946728000)
    static let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
    static let range = day(1800,1,1)!...day(2200,12,31)!

    static func day(_ year: Int, _ month: Int, _ date: Int) -> Int? {
        guard (1800...2200).contains(year), (1...12).contains(month), (1...31).contains(date),
              let instant = calendar.date(from: DateComponents(year: year, month: month, day: date, hour: 12)),
              calendar.component(.day, from: instant) == date else { return nil }
        return Int(instant.timeIntervalSince(epoch) / 86400)
    }

    static func today(_ now: Date = Date(), zone: TimeZone = .current) -> Int {
        var local = calendar
        local.timeZone = zone
        let d = local.dateComponents([.year,.month,.day], from: now)
        return day(d.year!, d.month!, d.day!) ?? (now < epoch ? range.lowerBound : range.upperBound)
    }

    static func parse(_ input: String) -> Int? {
        let fields = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "-", omittingEmptySubsequences: false)
        guard fields.count == 3, fields[0].count == 4,
              fields[1].count <= 2, fields[2].count <= 2,
              fields.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let y = Int(fields[0]), let m = Int(fields[1]), let d = Int(fields[2]) else { return nil }
        return day(y,m,d)
    }

    static func label(_ n: Int) -> String {
        let d = calendar.dateComponents([.year,.month,.day], from: epoch.addingTimeInterval(Double(n)*86400))
        return "\(d.day!) \(months[d.month!-1].prefix(3)) \(d.year!)"
    }
    static func limit(_ n: Double) -> Double {
        min(Double(range.upperBound), max(Double(range.lowerBound), n))
    }
}

struct SkyBook: Codable, Equatable {
    private(set) var days: [Int] = []
    mutating func toggle(_ day: Int) {
        guard SkyDate.range.contains(day) else { return }
        if days.contains(day) { days.removeAll { $0 == day } }
        else { days.insert(day, at: 0) }
    }
    func encoded(using encoder: JSONEncoder = JSONEncoder()) throws -> String {
        String(decoding: try encoder.encode(self), as: UTF8.self)
    }
    static func read(_ raw: String?) -> SkyBook? {
        guard let raw else { return SkyBook() }
        guard let book = try? JSONDecoder().decode(Self.self, from: Data(raw.utf8)),
              book.days.allSatisfy(SkyDate.range.contains),
              Set(book.days).count == book.days.count else { return nil }
        return book
    }
}

let turn = Double.pi * 2
struct Crank {
    static let period = 365.25
    static func delta(from: Double, to: Double) -> Double {
        atan2(sin(to-from), cos(to-from)) * period / turn
    }
    static func angle(_ day: Double) -> Double {
        (day / period) * turn - 0.65
    }
    static func pinion(_ angle: Double) -> Double { (.pi - 24 * angle) / 14 }
}

struct Position {
    let longitude: Double
    let distance: Double
}

struct Planet {
    let name: String
    let years: Double
    let size: Double
    let color: Int
    let elements, rates, correction: [Double]

    init(_ name: String, _ years: Double, _ size: Double, _ color: Int,
         _ elements: [Double], _ rates: [Double], _ correction: [Double] = [0,0,0,0]) {
        self.name = name
        self.years = years
        self.size = size
        self.color = color
        self.elements = elements
        self.rates = rates
        self.correction = correction
    }
    var yearText: String {
        years < 2 ? String(format: "%.2f days",years*365.25) : String(format: "%.2f years", years)
    }

    // Long-range Keplerian elements, J2000 ecliptic, tables 2a & 2b
    // https://ssd.jpl.nasa.gov/planets/approx_pos.html
    // Sidereal years from https://ssd.jpl.nasa.gov/planets/phys_par.html
    static let all = [
        Planet("Mercury",0.2408467,6,0xc5bab1,
               [0.38709843,0.20563661,7.00559432,252.25166724,77.45771895,48.33961819],
               [0,0.00002123,-0.00590158,149472.67486623,0.15940013,-0.12214182]),
        Planet("Venus",0.61519726,8,0xffbc63,
               [0.72332102,0.00676399,3.39777545,181.97970850,131.76755713,76.67261496],
               [-0.00000026,-0.00005107,0.00043494,58517.81560260,0.05679648,-0.27274174]),
        Planet("Earth",1.0000174,9,0x209df0,
               [1.00000018,0.01673163,-0.00054346,100.46691572,102.93005885,-5.11260389],
               [-0.00000003,-0.00003661,-0.01337178,35999.37306329,0.31795260,-0.24123856]),
        Planet("Mars",1.8808476,7.5,0xfa5c33,
               [1.52371243,0.09336511,1.85181869,-4.56813164,-23.91744784,49.71320984],
               [0.00000097,0.00009149,-0.00724757,19140.29934243,0.45223625,-0.26852431]),
        Planet("Jupiter",11.862615,14,0xeab47e,
               [5.20248019,0.04853590,1.29861416,34.33479152,14.27495244,100.29282654],
               [-0.00002864,0.00018026,-0.00322699,3034.90371757,0.18199196,0.13024619],
               [-0.00012452,0.06064060,-0.35635438,38.35125]),
        Planet("Saturn",29.447498,11.5,0xf0cc87,
               [9.54149883,0.05550825,2.49424102,50.07571329,92.86136063,113.63998702],
               [-0.00003065,-0.00032044,0.00451969,1222.11494724,0.54179478,-0.25015002],
               [0.00025899,-0.13434469,0.87320147,38.35125]),
        Planet("Uranus",84.016846,9.5,0x68e1de,
               [19.18797948,0.04685740,0.77298127,314.20276625,172.43404441,73.96250215],
               [-0.00020455,-0.00001550,-0.00180155,428.49512595,0.09266985,0.05739699],
               [0.00058331,-0.97731848,0.17689245,7.67025]),
        Planet("Neptune",164.79132,9.5,0x497fff,
               [30.06952752,0.00895439,1.77005520,304.22289287,46.68158724,131.78635853],
               [0.00006447,0.00000818,0.000224,218.46515314,0.01009938,-0.00606302],
               [-0.00041348,0.68346318,-0.10162547,7.67025])
    ]

    func at(_ day: Double) -> Position {
        let t = day / 36525, deg = Double.pi / 180
        func value(_ i: Int) -> Double { elements[i] + t*rates[i] }
        let a = value(0), e = value(1), tilt = value(2)*deg
        let node = value(5)*deg, peri = value(4)*deg - node
        let f = correction[3]*t*deg
        let extra = correction[0]*t*t + correction[1]*cos(f) + correction[2]*sin(f)
        let m = ((value(3) - value(4) + extra)*deg).remainder(dividingBy: turn)
        var u = m
        for _ in 0..<5 { u -= (u - e*sin(u) - m)/(1 - e*cos(u)) }
        let x = a*(cos(u)-e), y = a*sqrt(1-e*e)*sin(u)
        let theta = atan2(y,x) + peri
        let azimuth = node + atan2(sin(theta)*cos(tilt),cos(theta))
        return Position(longitude: azimuth, distance: hypot(x,y))
    }
}
