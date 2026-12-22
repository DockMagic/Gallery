import Foundation
import DockMagicKit
import Combine

struct Block: Codable {
    let id: String
    let height: Int
    let timestamp: Double
    let tx_count: Int
}
struct Load: Codable {
    let medianFee: Double
    let nTx: Int
}
struct Rates: Codable {
    let hourFee, halfHourFee, fastestFee: Double
    var values: [Double] { [hourFee, halfHourFee, fastestFee] }
}
struct Adjustment: Codable {
    let estimatedRetargetDate: Double
    let remainingBlocks: Int
    let difficultyChange: Double
    var date: Date { Date(timeIntervalSince1970: estimatedRetargetDate / 1000) }
    var progress: Double { 1 - Double(remainingBlocks) / 2016 }
}

enum FeedError: Error { case unavailable }

struct Reading: Codable {
    let blocks: [Block]
    let queue: [Load]
    let fees: Rates
    let change: Adjustment
    let fetched: Date

    static func parse(_ blocks: Data, _ pending: Data, _ fees: Data, _ difficulty: Data, now: Date) throws -> Reading {
        let d = JSONDecoder()
        let recent = try d.decode([Block].self, from: blocks).sorted { $0.height > $1.height }
        let loads = try d.decode([Load].self, from: pending).filter { $0.nTx != 0 }
        let r = Reading(blocks: Array(recent.prefix(3)), queue: Array(loads.prefix(2)),
                        fees: try d.decode(Rates.self, from: fees),
                        change: try d.decode(Adjustment.self, from: difficulty), fetched: now)
        guard r.valid else { throw FeedError.unavailable }
        return r
    }

    var valid: Bool {
        !blocks.isEmpty && blocks.count <= 3 && queue.count <= 2 &&
        blocks.allSatisfy { !$0.id.isEmpty && (1...99999999).contains($0.height) &&
            (1...9999999).contains($0.tx_count) && (1...10000000000).contains($0.timestamp) } &&
        queue.allSatisfy { (1...99999999).contains($0.nTx) } &&
        (fees.values + queue.map(\.medianFee)).allSatisfy { (0...999999).contains($0) } &&
        (0...2016).contains(change.remainingBlocks) &&
        (1e12...1e13).contains(change.estimatedRetargetDate) && abs(change.difficultyChange) < 1000
    }

    func advances(_ previous: Reading?) -> Bool {
        guard let prior = previous?.blocks.first, let tip = blocks.first else { return false }
        return tip.height > prior.height && tip.id != prior.id
    }

    var saved: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func restore(_ text: String?) -> Reading? {
        guard let text, let r = try? JSONDecoder().decode(Reading.self, from: Data(text.utf8)), r.valid else { return nil }
        return r
    }

    static func demo(_ now: Date) -> Reading {
        let blocks = [152, 645, 1360].enumerated().map { index, age in
            Block(id: "sample-\(index)", height: 981201-index,
                  timestamp: now.timeIntervalSince1970 - Double(age), tx_count: [3182,2576,4013][index])
        }
        return Reading(blocks: blocks, queue: [Load(medianFee: 16.3, nTx: 3421), Load(medianFee: 8.25, nTx: 2916)],
                       fees: Rates(hourFee: 8, halfHourFee: 12, fastestFee: 18),
                       change: Adjustment(estimatedRetargetDate: (now.timeIntervalSince1970 + 379200) * 1000,
                                          remainingBlocks: 591, difficultyChange: -5.21), fetched: now)
    }
}

enum Display {
    static func fee(_ value: Double) -> String {
        if value > 0 && value < 0.01 { return "<0.01" }
        return value.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never).precision(.fractionLength(0...2)))
    }
    static func tileFee(_ value: Double, width: CGFloat) -> String {
        let text = fee(value)
        let digits = width < 45 ? 3 : width < 58 ? 4 : width < 77 ? 5 : 7
        if text.count <= digits { return text }
        if value < 1 { return "<1" }
        let rounded = Int(value.rounded())
        let whole = String(rounded)
        if whole.count <= digits { return whole }
        if rounded >= 100000 && digits == 3 { return ">9k" }
        return "\(rounded/1000)k"
    }
    static func duration(_ seconds: Double) -> String {
        let minutes = Int(max(0, seconds)) / 60
        if minutes < 1 { return "<1 min" }
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) hr" + (minutes % 60 > 0 ? " \(minutes % 60) min" : "") }
        let days = hours / 24
        return "\(days) " + (days == 1 ? "day" : "days") + (hours % 24 > 0 ? " \(hours % 24) hr" : "")
    }
    static func localTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier:"en_US")))
    }
    static func age(_ seconds: Double) -> String {
        seconds < 60 ? "Just now" : duration(seconds) + " ago"
    }
    static func countdown(_ seconds: Double) -> String {
        seconds <= 0 ? "Due now" : duration(seconds)
    }
}

final class Plant: ObservableObject {
    static let shared = Plant()
    @Published var reading: Reading?
    @Published var issue: String?
    @Published var busy = false
    @Published var cycle = 0
    private var restored = false
    private var bag = Set<AnyCancellable>()
    private let cacheKey = "block-conveyor.last"
    private init() {
        DM.refreshes.filter { $0 == "block-conveyor" }.receive(on: RunLoop.main)
            .sink { _ in Task { await Plant.shared.load() } }.store(in: &bag)
    }

    private func get(_ path: String) async throws -> Data {
        let response = try await DM.http("https://mempool.space/api/" + path)
        guard response.status == 200, !response.truncated else { throw FeedError.unavailable }
        return Data(response.text.utf8)
    }

    @MainActor func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !restored {
            reading = Reading.restore(try? await DM.storageGet(cacheKey))
            restored = true
            if reading != nil { issue = "Saved reading" }
        }
        do {
            async let blocks = get("blocks")
            async let queue = get("v1/fees/mempool-blocks")
            async let fees = get("v1/fees/recommended")
            async let difficulty = get("v1/difficulty-adjustment")
            let parts = try await (blocks, queue, fees, difficulty)
            let next = try Reading.parse(parts.0, parts.1, parts.2, parts.3, now: Date())
            let moved = next.advances(reading)
            reading = next
            issue = nil
            if moved { cycle += 1 }
            if let text = next.saved { try? await DM.storageSet(cacheKey, text) }
        } catch {
            switch error {
            case DMError.permissionDenied: issue = "Network access needed"
            case DMError.offline: issue = "Offline"
            default: issue = "Update failed"
            }
            DM.retryRefresh("block-conveyor")
        }
    }
}
