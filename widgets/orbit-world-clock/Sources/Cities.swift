import Foundation

struct City: Identifiable, Hashable {
    let id: String
    let name: String
    let country: String
    let zone: TimeZone
    let latitude: Double
    let longitude: Double

    init?(_ row: String) {
        let f = row.components(separatedBy: "|")
        guard f.count == 6, f[0].count == 3, !f[1].isEmpty, !f[2].isEmpty,
              let tz = TimeZone(identifier: f[3]),
              let lat = Double(f[4]), (-90...90).contains(lat),
              let lon = Double(f[5]), (-180...180).contains(lon) else { return nil }
        id = f[0]
        name = f[1]
        country = f[2]
        zone = tz
        latitude = lat
        longitude = lon
    }

    static let all = rows.components(separatedBy: "\n").compactMap(City.init)
        .sorted { $0.name.compare($1.name, options: [.diacriticInsensitive]) == .orderedAscending }
    static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func matching(_ query: String) -> [City] {
        let words = query.split(whereSeparator: \.isWhitespace)
        return all.filter { city in
            let haystack = "\(city.name) \(city.country) \(city.id)"
            return words.allSatisfy {
                haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    // Engraved city codes, English names, civil time zones and city centers.
    static let rows = """
    ACC|Accra|Ghana|Africa/Accra|5.56|-0.2
    ADD|Addis Ababa|Ethiopia|Africa/Addis_Ababa|9.03|38.74
    ADL|Adelaide|Australia|Australia/Adelaide|-34.93|138.6
    ALG|Algiers|Algeria|Africa/Algiers|36.75|3.06
    AMS|Amsterdam|Netherlands|Europe/Amsterdam|52.37|4.9
    ANC|Anchorage|USA|America/Anchorage|61.22|-149.9
    ATH|Athens|Greece|Europe/Athens|37.98|23.73
    ATL|Atlanta|USA|America/New_York|33.75|-84.39
    AKL|Auckland|New Zealand|Pacific/Auckland|-36.85|174.76
    AUS|Austin|USA|America/Chicago|30.27|-97.74
    AUH|Abu Dhabi|UAE|Asia/Dubai|24.45|54.38
    BAK|Baku|Azerbaijan|Asia/Baku|40.41|49.87
    BKK|Bangkok|Thailand|Asia/Bangkok|13.76|100.5
    BCN|Barcelona|Spain|Europe/Madrid|41.39|2.17
    BJS|Beijing|China|Asia/Shanghai|39.9|116.41
    BEY|Beirut|Lebanon|Asia/Beirut|33.89|35.5
    BLR|Bengaluru|India|Asia/Kolkata|12.97|77.59
    BER|Berlin|Germany|Europe/Berlin|52.52|13.4
    BOG|Bogotá|Colombia|America/Bogota|4.71|-74.07
    BOS|Boston|USA|America/New_York|42.36|-71.06
    BNE|Brisbane|Australia|Australia/Brisbane|-27.47|153.03
    BRU|Brussels|Belgium|Europe/Brussels|50.85|4.35
    BUD|Budapest|Hungary|Europe/Budapest|47.5|19.04
    BUE|Buenos Aires|Argentina|America/Argentina/Buenos_Aires|-34.6|-58.38
    CAI|Cairo|Egypt|Africa/Cairo|30.04|31.24
    YYC|Calgary|Canada|America/Edmonton|51.05|-114.07
    CPT|Cape Town|South Africa|Africa/Johannesburg|-33.92|18.42
    CAS|Casablanca|Morocco|Africa/Casablanca|33.57|-7.59
    MAA|Chennai|India|Asia/Kolkata|13.08|80.27
    CHI|Chicago|USA|America/Chicago|41.88|-87.63
    CMB|Colombo|Sri Lanka|Asia/Colombo|6.93|79.86
    CPH|Copenhagen|Denmark|Europe/Copenhagen|55.68|12.57
    DAD|Da Nang|Vietnam|Asia/Ho_Chi_Minh|16.05|108.2
    DAL|Dallas|USA|America/Chicago|32.78|-96.8
    DRW|Darwin|Australia|Australia/Darwin|-12.46|130.84
    DEL|Delhi|India|Asia/Kolkata|28.61|77.21
    DEN|Denver|USA|America/Denver|39.74|-104.99
    DET|Detroit|USA|America/Detroit|42.33|-83.05
    DAC|Dhaka|Bangladesh|Asia/Dhaka|23.81|90.41
    DOH|Doha|Qatar|Asia/Qatar|25.29|51.53
    DXB|Dubai|UAE|Asia/Dubai|25.2|55.27
    DUB|Dublin|Ireland|Europe/Dublin|53.35|-6.26
    EDI|Edinburgh|UK|Europe/London|55.95|-3.19
    FRA|Frankfurt|Germany|Europe/Berlin|50.11|8.68
    GVA|Geneva|Switzerland|Europe/Zurich|46.2|6.14
    HAL|Halifax|Canada|America/Halifax|44.65|-63.58
    HAN|Hanoi|Vietnam|Asia/Ho_Chi_Minh|21.03|105.85
    HAV|Havana|Cuba|America/Havana|23.11|-82.37
    HEL|Helsinki|Finland|Europe/Helsinki|60.17|24.94
    SGN|Ho Chi Minh City|Vietnam|Asia/Ho_Chi_Minh|10.78|106.7
    HKG|Hong Kong|China|Asia/Hong_Kong|22.32|114.17
    HNL|Honolulu|USA|Pacific/Honolulu|21.31|-157.86
    HOU|Houston|USA|America/Chicago|29.76|-95.37
    IST|Istanbul|Turkey|Europe/Istanbul|41.01|28.98
    JKT|Jakarta|Indonesia|Asia/Jakarta|-6.21|106.85
    JNB|Johannesburg|South Africa|Africa/Johannesburg|-26.2|28.05
    KHI|Karachi|Pakistan|Asia/Karachi|24.86|67
    KTM|Kathmandu|Nepal|Asia/Kathmandu|27.72|85.32
    KIR|Kiritimati|Kiribati|Pacific/Kiritimati|1.87|-157.43
    CCU|Kolkata|India|Asia/Kolkata|22.57|88.36
    KUL|Kuala Lumpur|Malaysia|Asia/Kuala_Lumpur|3.14|101.69
    KYI|Kyiv|Ukraine|Europe/Kiev|50.45|30.52
    LOS|Lagos|Nigeria|Africa/Lagos|6.52|3.38
    LAS|Las Vegas|USA|America/Los_Angeles|36.17|-115.14
    LIM|Lima|Peru|America/Lima|-12.05|-77.04
    LIS|Lisbon|Portugal|Europe/Lisbon|38.72|-9.14
    LON|London|UK|Europe/London|51.51|-0.13
    LAX|Los Angeles|USA|America/Los_Angeles|34.05|-118.24
    MAD|Madrid|Spain|Europe/Madrid|40.42|-3.7
    MNL|Manila|Philippines|Asia/Manila|14.6|120.98
    MEL|Melbourne|Australia|Australia/Melbourne|-37.81|144.96
    MEX|Mexico City|Mexico|America/Mexico_City|19.43|-99.13
    MIA|Miami|USA|America/New_York|25.76|-80.19
    MIL|Milan|Italy|Europe/Rome|45.46|9.19
    YUL|Montreal|Canada|America/Toronto|45.5|-73.57
    MOW|Moscow|Russia|Europe/Moscow|55.76|37.62
    BOM|Mumbai|India|Asia/Kolkata|19.08|72.88
    MUC|Munich|Germany|Europe/Berlin|48.14|11.58
    NBO|Nairobi|Kenya|Africa/Nairobi|-1.29|36.82
    NYC|New York|USA|America/New_York|40.71|-74
    OSA|Osaka|Japan|Asia/Tokyo|34.69|135.5
    OSL|Oslo|Norway|Europe/Oslo|59.91|10.75
    PAR|Paris|France|Europe/Paris|48.86|2.35
    PER|Perth|Australia|Australia/Perth|-31.95|115.86
    PHL|Philadelphia|USA|America/New_York|39.95|-75.17
    PNH|Phnom Penh|Cambodia|Asia/Phnom_Penh|11.56|104.93
    PHX|Phoenix|USA|America/Phoenix|33.45|-112.07
    PDX|Portland|USA|America/Los_Angeles|45.52|-122.68
    PRG|Prague|Czechia|Europe/Prague|50.08|14.44
    REK|Reykjavik|Iceland|Atlantic/Reykjavik|64.15|-21.94
    RIO|Rio de Janeiro|Brazil|America/Sao_Paulo|-22.91|-43.17
    RUH|Riyadh|Saudi Arabia|Asia/Riyadh|24.71|46.68
    ROM|Rome|Italy|Europe/Rome|41.9|12.5
    SFO|San Francisco|USA|America/Los_Angeles|37.77|-122.42
    SCL|Santiago|Chile|America/Santiago|-33.45|-70.67
    SAO|São Paulo|Brazil|America/Sao_Paulo|-23.55|-46.63
    SEA|Seattle|USA|America/Los_Angeles|47.61|-122.33
    SEL|Seoul|South Korea|Asia/Seoul|37.57|126.98
    SHA|Shanghai|China|Asia/Shanghai|31.23|121.47
    SIN|Singapore|Singapore|Asia/Singapore|1.35|103.82
    STL|St. Louis|USA|America/Chicago|38.63|-90.2
    YYT|St. John's|Canada|America/St_Johns|47.56|-52.71
    STO|Stockholm|Sweden|Europe/Stockholm|59.33|18.07
    SUV|Suva|Fiji|Pacific/Fiji|-18.14|178.45
    SYD|Sydney|Australia|Australia/Sydney|-33.87|151.21
    TPE|Taipei|Taiwan|Asia/Taipei|25.03|121.57
    TLL|Tallinn|Estonia|Europe/Tallinn|59.44|24.75
    THR|Tehran|Iran|Asia/Tehran|35.69|51.39
    TLV|Tel Aviv|Israel|Asia/Jerusalem|32.09|34.78
    TYO|Tokyo|Japan|Asia/Tokyo|35.68|139.69
    TOR|Toronto|Canada|America/Toronto|43.65|-79.38
    TOS|Tromsø|Norway|Europe/Oslo|69.65|18.96
    YVR|Vancouver|Canada|America/Vancouver|49.28|-123.12
    VIE|Vienna|Austria|Europe/Vienna|48.21|16.37
    WAW|Warsaw|Poland|Europe/Warsaw|52.23|21.01
    WAS|Washington DC|USA|America/New_York|38.91|-77.04
    WLG|Wellington|New Zealand|Pacific/Auckland|-41.29|174.78
    RGN|Yangon|Myanmar|Asia/Yangon|16.84|96.2
    ZRH|Zurich|Switzerland|Europe/Zurich|47.38|8.54
    """
}
