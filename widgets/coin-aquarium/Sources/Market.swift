import Foundation
import Combine
import DockMagicKit

struct Coin: Identifiable {
    let id: String
    let ticker: String
    let name: String
    init(_ id: String, _ ticker: String, _ name: String) {
        self.id = id
        self.ticker = ticker
        self.name = name
    }
    static let list: [Coin] = [
        Coin("bitcoin","BTC","Bitcoin"), Coin("ethereum","ETH","Ethereum"),
        Coin("solana","SOL","Solana"), Coin("dogecoin","DOGE","Dogecoin"),
        Coin("cardano","ADA","Cardano"), Coin("ripple","XRP","XRP"),
        Coin("litecoin","LTC","Litecoin"), Coin("chainlink","LINK","Chainlink"),
        Coin("avalanche-2","AVAX","Avalanche"), Coin("polkadot","DOT","Polkadot"),
        Coin("stellar","XLM","Stellar"), Coin("monero","XMR","Monero"),
        Coin("bitcoin-cash","BCH","Bitcoin Cash"), Coin("shiba-inu","SHIB","Shiba Inu"),
        Coin("sui","SUI","Sui"), Coin("tron","TRX","TRON"),
        Coin("the-open-network","TON","Toncoin"), Coin("near","NEAR","NEAR"),
        Coin("uniswap","UNI","Uniswap"), Coin("aave","AAVE","Aave"),
        Coin("cosmos","ATOM","Cosmos"), Coin("hedera-hashgraph","HBAR","Hedera"),
        Coin("algorand","ALGO","Algorand"), Coin("zcash","ZEC","Zcash"),
        Coin("pepe","PEPE","Pepe"), Coin("aptos","APT","Aptos"),
        Coin("filecoin","FIL","Filecoin"), Coin("arbitrum","ARB","Arbitrum"),
        Coin("ethereum-classic","ETC","Ethereum Classic"), Coin("tezos","XTZ","Tezos")
    ]
    static func find(_ id: String) -> Coin? { list.first { $0.id == id } }
}

enum Money {
    static let codes = ["USD","EUR","GBP","JPY","CAD","AUD","CHF","CNY","HKD","INR","KRW","SGD","VND","BRL","MXN","NZD","PHP","THB","IDR","ZAR","TRY","SEK","NOK","PLN"]
    static func unit(_ code: String) -> String {
        ["USD":"$","EUR":"€","GBP":"£","JPY":"¥","VND":"₫","INR":"₹","KRW":"₩","CAD":"C$","AUD":"A$","BRL":"R$","SGD":"S$","HKD":"HK$","PHP":"₱","THB":"฿","TRY":"₺","NZD":"NZ$","CNY":"CN¥"][code] ?? code + " "
    }
    static func number(_ value: Double, digits: Int, minimum: Int = 0, grouping: Bool = true) -> String {
        let f = NumberFormatter()
        f.locale = Locale.current
        f.numberStyle = .decimal
        f.usesGroupingSeparator = grouping
        f.minimumFractionDigits = minimum
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value:value)) ?? String(value)
    }
    static func price(_ value: Double, _ code: String, tile: Bool = false) -> String {
        let digits = value < 1 && value > 0 ? min(14, Int(ceil(-log10(value))) + (tile ? 1 : 3)) : (tile && value >= 100 ? 0 : 2)
        if value > 0 && value < 1e-12 { return unit(code) + String(format:"%.2g",value) }
        return unit(code) + number(value, digits: digits, minimum: !tile && value >= 1 ? 2 : 0)
    }
    static func short(_ v: Double, _ code: String, precise: Bool = false) -> String {
        let u = unit(code)
        for (factor,suffix) in [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"K")] where v >= factor {
            return u + number(v/factor,digits:precise ? 1 : 0,grouping:false) + suffix
        }
        if v < 0.01 { return "<" + u + number(0.01,digits:2) }
        return u + number(v,digits:v >= 100 ? 0 : 2)
    }
    static func smallest(_ v: Double,_ code: String) -> String {
        let unit = unit(code).trimmingCharacters(in:.whitespaces)
        if v < 0.01 { return "<" + unit + "1" }
        if v < 1 { return v >= 0.995 ? unit + "1" : unit + String(number(v,digits:2).dropFirst()) }
        if v < 1000 { return unit + number(v,digits:0) }
        return short(v,code).replacingOccurrences(of:" ",with:"")
    }
    static func change(_ v: Double?) -> String {
        guard let v else { return "No data" }
        let sign = v > 0 ? "+" : v < 0 ? "−" : ""
        return sign + (v != 0 && abs(v) < 0.01 ? "<" + number(0.01,digits:2) : number(abs(v),digits:2)) + "%"
    }
    static func parse(_ raw: String, locale: Locale = .current) -> Double? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        let parts = s.components(separatedBy:locale.decimalSeparator ?? ".")
        guard parts.count <= 2 else { return nil }
        let groups = parts[0].components(separatedBy:locale.groupingSeparator ?? ",")
        let integers = groups.joined()
        guard groups.count == 1 || (1...3).contains(groups[0].count) && groups.dropFirst().allSatisfy({$0.count == 3}),
              (parts.count == 1 || !(parts.last ?? "").isEmpty),
              (groups + Array(parts.dropFirst())).allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let v = Double(([integers] + parts.dropFirst()).joined(separator:".")), v.isFinite, v > 0 else { return nil }
        return v
    }
}

struct Quote: Codable {
    let value: Double
    let cap: Double?
    let change: Double?
    let week: [Double]
    let time: Date
    func stale(_ now: Date) -> Bool { now.timeIntervalSince(time) > 900 }
    static func decode(_ data: Data, ids: [String], now: Date) throws -> [String:Quote] {
        struct Row: Decodable {
            struct Series: Decodable { let price: [Double?]? }
            let id: String
            let current_price, market_cap, price_change_percentage_24h, price_change_percentage_24h_in_currency: Double?
            let sparkline_in_7d: Series?
            let last_updated: String?
        }
        let date = ISO8601DateFormatter()
        date.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var out: [String:Quote] = [:]
        for r in try JSONDecoder().decode([Row].self, from:data) where ids.contains(r.id) {
            guard let p = r.current_price, p > 0, let stamp = r.last_updated,
                  let time = date.date(from:stamp) ?? ISO8601DateFormatter().date(from:stamp),
                  time <= now.addingTimeInterval(300) else { continue }
            let week = (r.sparkline_in_7d?.price ?? []).compactMap { $0 }.filter { $0 > 0 }
            out[r.id] = Quote(value:p,cap:r.market_cap,change:r.price_change_percentage_24h_in_currency ?? r.price_change_percentage_24h,week:Array(week.suffix(168)),time:time)
        }
        return out
    }
}

struct Watch: Codable {
    var above = true
    var text = ""
    var pendingAbove: Bool?
    var target: Double?
    var reached: Double?
    mutating func check(_ q: Quote, now: Date) -> Bool {
        guard let goal = target, !q.stale(now), above ? q.value >= goal : q.value <= goal else { return false }
        reached = q.value
        target = nil
        return true
    }
}

struct Tank: Codable {
    var ids = Coin.list.prefix(5).map(\.id)
    var styles = Dictionary(uniqueKeysWithValues:Coin.list.prefix(5).enumerated().map { ($0.element.id,$0.offset) })
    func style(_ id: String) -> Int { styles[id] ?? 0 }
    var favorite = "bitcoin"
    var currency = "USD"
    var quotes = [String:Quote]()
    var watches = [String:Watch]()
    var checked: Date?
    var failures = 0
    var next: Date?
    var reason = ""
    var muted = false
    var coins: [Coin] { ids.compactMap(Coin.find) }
    var url: String {
        "https://api.coingecko.com/api/v3/coins/markets?vs_currency=\(currency.lowercased())&ids=\(ids.joined(separator:","))&sparkline=true&price_change_percentage=24h"
    }
    func key(_ id: String) -> String { id + ":" + currency }
    func watch(_ id: String) -> Watch { watches[key(id)] ?? Watch() }
    var paused: Bool { watches.contains { !$0.key.hasSuffix(":" + currency) && $0.value.target != nil } }
    mutating func toggle(_ id: String) {
        guard Coin.find(id) != nil else { return }
        if ids.contains(id) {
            ids.removeAll { $0 == id }
            watches = watches.filter { !$0.key.hasPrefix(id + ":") }
            quotes[id] = nil
            styles[id] = nil
        } else if ids.count < 5 {
            styles[id] = (0..<5).first { !styles.values.contains($0) }
            ids.append(id)
        }
        if !ids.contains(favorite) { favorite = ids.first ?? "" }
        checked = nil
    }
    mutating func setCurrency(_ code: String) {
        guard Money.codes.contains(code), currency != code else { return }
        currency = code
        quotes.removeAll()
        checked = nil
    }
    mutating func refused(_ why: String, at now: Date) {
        failures = min(5,failures+1)
        next = now.addingTimeInterval(min(7200,300 * pow(2,Double(failures))))
        reason = why
    }
    mutating func accept(_ fresh: [String:Quote], now: Date) -> [String] {
        var hits = [String]()
        for id in ids {
            guard let q = fresh[id], q.time >= quotes[id]?.time ?? .distantPast else { continue }
            quotes[id] = q
            let k = key(id)
            if watches[k]?.check(q,now:now) == true { hits.append(id) }
        }
        failures = 0
        next = nil
        reason = fresh.count < ids.count ? "Some prices unavailable" : ""
        checked = now
        return hits
    }
    func canFetch(_ now: Date) -> Bool {
        !ids.isEmpty && (next ?? .distantPast) <= now && now.timeIntervalSince(checked ?? .distantPast) >= 295
    }
    static func age(_ time: Date, now: Date) -> String {
        let mins = max(0, Int(now.timeIntervalSince(time)/60))
        if mins < 1 { return "Just now" }
        if mins < 60 { return "\(mins) min ago" }
        if mins < 1440 { return "\(mins/60) hr ago" }
        return mins < 2880 ? "1 day ago" : "\(mins/1440) days ago"
    }
    static func preview(_ state: PreviewState?, example: String?) -> Tank {
        var t = Tank()
        if state == .empty { t.ids = []; t.styles = [:]; t.favorite = ""; return t }
        if state == .loading { return t }
        if state == .failed { t.refused("Feed resting",at:.now); return t }
        for (i,id) in t.ids.enumerated() {
            let v = [67428.15,3518.63,143.58,0.1352,0.422][i]
            let series = (0..<150).map { n -> Double in
                let x = Double(n)
                return v * (0.95 + x/2400 + sin(x/12)*0.012 + sin(x/4)*0.006 + cos(x*1.9)*0.003)
            }
            t.quotes[id] = Quote(value:v,cap:[1.3e12,420e9,70e9,19e9,15e9][i],change:[3.24,-1.68,0.62,-3.12,2.53][i],week:series,time:Date.now.addingTimeInterval(-120))
        }
        if example == "Alert" { t.watches[t.key(t.favorite)] = Watch(text:"70000") }
        return t
    }
}

@MainActor final class AquariumModel: ObservableObject {
    static let shared = AquariumModel()
    @Published var tank = Tank()
    @Published var ready = false
    @Published var issue = ""
    @Published var busy = false
    private var saving = false
    private var dirty = false
    private var restoring = false
    private var ticks: AnyCancellable?
    private init() {
        ticks = DM.refreshes.filter { $0 == "coin-aquarium" }.sink { _ in
            Task { @MainActor in await AquariumModel.shared.load() }
        }
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                do {
                    let bytes = try JSONEncoder().encode(tank)
                    try await DM.storageSet("tank",String(decoding:bytes,as:UTF8.self))
                    issue = ""
                } catch { issue = "Couldn’t save settings" }
            }
            saving = false
        }
    }
    func load() async {
        guard !restoring && !busy else { return }
        if !ready {
            restoring = true
            defer { restoring = false }
            do {
                if let raw = try await DM.storageGet("tank") {
                    tank = try JSONDecoder().decode(Tank.self,from:Data(raw.utf8))
                }
                ready = true
                issue = ""
            } catch { issue = "Can’t read saved settings"; return }
        }
        guard tank.canFetch(.now) else { return }
        busy = true
        let url = tank.url
        defer {
            busy = false
            save()
            if tank.url != url { Task { await load() } }
        }
        do {
            let r = try await DM.http(url)
            guard r.status == 200, !r.truncated else {
                tank.refused(r.status == 429 ? "Rate limit" : "Feed resting",at:.now)
                return
            }
            guard tank.url == url else { return }
            let quotes = try Quote.decode(r.body,ids:tank.ids,now:.now)
            guard !quotes.isEmpty else { tank.refused("No prices",at:.now); return }
            let hits = tank.accept(quotes,now:.now)
            save()
            for id in hits {
                guard let coin = Coin.find(id), let v = tank.watch(id).reached else { continue }
                do {
                    try await DM.notify(title:"Price alert · " + coin.name,body:Money.price(v,tank.currency) + " " + tank.currency,sound:false)
                    tank.muted = false
                } catch { tank.muted = true }
            }
        } catch DMError.permissionDenied { tank.refused("Network access off",at:.now) }
          catch DMError.offline { tank.refused("Offline",at:.now) }
          catch { tank.refused("Feed unavailable",at:.now) }
    }
}
