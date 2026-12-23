import Foundation

enum Reader {
    static let words = [
        "METAR":"A routine weather observation at an airport.",
        "SPECI":"A special observation issued between routine reports.",
        "AUTO":"An automated report without human intervention.",
        "COR":"A correction to a previous observation.",
        "CAVOK":"Visibility at least 10 km, no significant weather or low clouds, and no towering cumulus or cumulonimbus.",
        "CLR":"The station detected no clouds below 12,000 ft.",
        "SKC":"Clear sky.", "NSC":"No significant cloud reported.", "NCD":"No cloud detected.",
        "NSW":"No significant weather.", "NOSIG":"No significant change expected in the next two hours.",
        "TEMPO":"Temporary changes are expected.", "BECMG":"Conditions are expected to change as follows.",
        "RMK":"Remarks follow, with extra details from the station.",
        "AO1":"Automated station without a sensor to distinguish precipitation types.",
        "AO2":"Automated station with a sensor that distinguishes precipitation types.",
        "$":"The automated station needs maintenance.", "SLPNO":"Sea-level pressure is unavailable.",
        "PWINO":"The precipitation type sensor is unavailable.", "PNO":"Precipitation amount unavailable.",
        "RVRNO":"Runway visual range unavailable.", "FZRANO":"Freezing rain sensor unavailable.",
        "TSNO":"Thunderstorm data unavailable.", "VISNO":"Visibility sensor unavailable.",
        "CHINO":"Cloud height sensor unavailable.", "WS":"Wind shear.", "ALL":"All", "RWY":"Runways.",
        "PK":"Peak value.", "WND":"Wind.", "VIS":"Visibility.", "SFC":"At the surface.",
        "CIG":"Ceiling height.", "TWR":"Control tower.", "V":"Varies to", "MOV":"Moving toward",
        "DSNT":"Distant from the station.", "LTG":"Lightning.", "OCNL":"Occasional.", "FRQ":"Frequent.",
        "CB":"Cumulonimbus cloud.", "TCU":"Towering cumulus cloud.", "WSHFT":"Wind shift.",
        "////":"Visibility unavailable.", "/////KT":"Wind unavailable.", "RERA":"Recent rain."
    ]
    static let weather = [
        "MI":"shallow","BC":"patches of","PR":"partial","DR":"low drifting","BL":"blowing",
        "SH":"showers","TS":"thunderstorm","FZ":"freezing","DZ":"drizzle","RA":"rain","SN":"snow",
        "SG":"snow grains","IC":"ice crystals","PL":"ice pellets","GR":"hail","GS":"small hail or snow pellets",
        "UP":"unidentified precipitation","BR":"mist","FG":"fog","FU":"smoke","VA":"volcanic ash",
        "DU":"widespread dust","SA":"sand","HZ":"haze","PY":"spray","PO":"dust or sand whirls",
        "SQ":"squall","FC":"funnel cloud","SS":"sandstorm","DS":"dust storm"
    ]

    static func meaning(_ text: String, station: String, remark: Bool = false) -> String {
        let s = text.hasSuffix("=") ? String(text.dropLast()) : text
        if s == station { return "The airport identifier for this report is \(station)." }
        if let answer = words[s] { return answer }
        if matches(s,"[0-9]{6}Z") {
            return "Observed on day \(s.prefix(2)) of the month at \(s.dropFirst(2).prefix(2)):\(s.dropFirst(4).prefix(2)) UTC."
        }
        if s == "00000KT" || s == "00000MPS" { return "Calm wind." }
        if matches(s,"(VRB|[0-9]{3})P?[0-9]{2,3}(GP?[0-9]{2,3})?(KT|MPS|KMH)") {
            let dir = s.hasPrefix("VRB") ? "Variable wind" : "Wind from \(s.prefix(3))° true"
            let unit = s.hasSuffix("KT") ? "knots" : s.hasSuffix("KMH") ? "km/h" : "m/s"
            let speed = s.dropFirst(3).dropLast(unit == "knots" ? 2 : 3).components(separatedBy:"G")
                .map { $0.hasPrefix("P") ? "over " + $0.dropFirst() : String(Int($0) ?? 0) }
            return "\(dir) at " + speed.joined(separator: " \(unit), gusting to ") + " \(unit)."
        }
        if matches(s, "[0-9]{3}V[0-9]{3}") { return "Wind direction varies from \(s.prefix(3))° to \(s.suffix(3))° true." }
        if matches(s,"(FEW|SCT|BKN|OVC|VV)([0-9]{3}|///)(CB|TCU|///)?") {
            let p = s.hasPrefix("VV") ? "VV" : String(s.prefix(3))
            let amount = ["FEW":"A few clouds","SCT":"Scattered clouds","BKN":"Broken cloud cover (5–7 eighths)","OVC":"Overcast sky","VV":"Vertical visibility into an obscured sky"][p] ?? "Clouds"
            let height = Int(s.dropFirst(p.count).prefix(3)).map { " at " + printNumber(Double($0 * 100)) + " ft above ground" } ?? ", height unknown"
            return amount + height + (s.hasSuffix("CB") ? ". Cumulonimbus." : s.hasSuffix("TCU") ? ". Towering cumulus." : ".")
        }
        if matches(s,"M?[0-9]{2}/(M?[0-9]{2}|//)?") {
            let pair = s.components(separatedBy:"/")
            let vals = pair.map { Int($0.replacingOccurrences(of:"M",with:"-")).map { "\($0)°C" } ?? "unavailable" }
            return "Air temperature \(vals[0]). Dew point \(vals[1])."
        }
        if matches(s,"[AQ][0-9]{4}"), let n = Int(s.suffix(4)) {
            return "Altimeter setting " + (s.first == "Q" ? "\(n) hPa." : String(format:"%.2f inches of mercury.", Double(n)/100))
        }
        if matches(s,"R[0-9]{2}[LRC]?/[MP]?[0-9]{4}(V[MP]?[0-9]{4})?(FT)?[UDN]?") {
            let pair = s.dropFirst().components(separatedBy: "/")
            let trend = ["U":" Rising.","D":" Falling.","N":" Steady."][String(s.suffix(1))] ?? ""
            let range = pair[1].prefix { !"FUDN".contains($0) }.replacingOccurrences(of:"V",with:" to ").replacingOccurrences(of:"M",with:"less than ").replacingOccurrences(of:"P",with:"more than ")
            return "Runway \(pair[0]) visual range \(range)" + (s.contains("FT") ? " ft." : " metres.") + trend
        }
        if remark, let a = remarkText(s) { return a }
        if let vis = Visibility.parse(s) {
            if !s.hasSuffix("SM") {
                return "Visibility " + (s.hasPrefix("9999") ? "at least 10 km" : s.hasPrefix("0000") ? "under 50 metres" : "\(s.prefix(4)) metres") + " (\(vis.label))."
            }
            let q = ["<":"less than ",">":"more than "][vis.qualifier] ?? ""
            return "Visibility \(q)\(printNumber(vis.miles)) statute " + (vis.miles == 1 ? "mile." : "miles.")
        }
        if matches(s, "(FM|TL|AT)[0-9]{4}") {
            let label = ["FM":"From","TL":"Until","AT":"At"][String(s.prefix(2))] ?? ""
            return "\(label) \(s.dropFirst(2).prefix(2)):\(s.suffix(2)) UTC."
        }
        var rest = s[...]
        var phrases = [String]()
        if s == "+FC" { return "Tornado or waterspout." }
        if rest.first == "-" || rest.first == "+" { phrases.append(rest.removeFirst() == "-" ? "light" : "heavy") }
        if rest.hasPrefix("VC") || rest.hasPrefix("RE") { phrases.append(rest.hasPrefix("VC") ? "nearby" : "recent"); rest = rest.dropFirst(2) }
        while let part = weather[String(rest.prefix(2))] {
            if (phrases.last == "thunderstorm" || phrases.last == "showers") { phrases.append("with") }
            phrases.append(part)
            rest = rest.dropFirst(2)
        }
        if rest.isEmpty && !phrases.isEmpty {
            let label = phrases.joined(separator:" ")
            return label.prefix(1).uppercased() + label.dropFirst() + "."
        }
        return remark ? "A station remark this reader cannot translate yet." : "This group is not in the study key yet."
    }

    static func remarkText(_ s: String) -> String? {
        if matches(s, "SLP[0-9]{3}"), let n = Double(s.suffix(3)) {
            return "Sea-level pressure \(String(format:"%.1f", (n >= 500 ? 900 : 1000) + n/10)) hPa."
        }
        func temperature(_ piece: Substring) -> String {
            printNumber((piece.first == "1" ? -1 : 1) * (Double(piece.suffix(3)) ?? 0) / 10) + "°C"
        }
        if matches(s,"T[01][0-9]{3}([01][0-9]{3})?") {
            return "Precise temperature \(temperature(s.dropFirst().prefix(4)))." + (s.count == 9 ? " Dew point \(temperature(s.suffix(4)))." : "")
        }
        if matches(s,"[12][01][0-9]{3}") {
            return "Six-hour " + (s.first == "1" ? "high " : "low ") + temperature(s.suffix(4)) + "."
        }
        if matches(s,"4[01][0-9]{3}[01][0-9]{3}") {
            return "24-hour high \(temperature(s.dropFirst().prefix(4))) and low \(temperature(s.suffix(4)))."
        }
        if matches(s,"5[0-8][0-9]{3}"), let i = Int(s.dropFirst().prefix(1)), let n = Double(s.suffix(3)) {
            let trend = ["rose then fell","rose then levelled or rose slower","rose","ended rising","was steady","fell then rose","fell then levelled or fell slower","fell","ended falling"][i]
            return "Pressure \(trend) over three hours. Net change \(i > 4 && n > 0 ? "−" : "")\(printNumber(n/10)) hPa."
        }
        if matches(s,"[P67][0-9]{4}"), let n = Double(s.suffix(4)) {
            let period = s.first == "P" ? "hour" : s.first == "6" ? "3 or 6 hours" : "24 hours"
            return "Precipitation in the past \(period) was " + (n == 0 ? "a trace." : "\(printNumber(n/100)) inches.")
        }
        if matches(s,"4/[0-9]{3}") { return "Snow depth \(s.suffix(3)) inches." }
        if matches(s,"[0-9]{4}") { return "Time in the remarks, \(s.prefix(2)):\(s.suffix(2)) UTC." }
        if matches(s,"[0-9]{5,6}/[0-9]{2,4}") {
            let pair = s.components(separatedBy:"/")
            return "Peak wind from \(pair[0].prefix(3))° at \(pair[0].dropFirst(3)) knots, recorded at minute \(pair[1].suffix(2)) of the hour."
        }
        if matches(s,"[A-Z]{2,6}[BE][0-9]{2,4}([BE][0-9]{2,4})?") {
            let code = s.prefix { $0.isLetter }.dropLast()
            let event = weather[String(code)] ?? String(code)
            return "\(event.capitalized) timing. B means began and E means ended. Times are UTC minutes or hours and minutes."
        }
        return ["N":"North","S":"South","E":"East","W":"West","NE":"Northeast","NW":"Northwest","SE":"Southeast","SW":"Southwest"][s]
    }
}
