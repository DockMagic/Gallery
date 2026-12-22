import Foundation
import Combine
import DockMagicKit

enum Sky: String, Codable, CaseIterable {
    case sunny = "Sunny", breezy = "Breezy", cloudy = "Cloudy", rainy = "Rainy", stormy = "Stormy"

    var score: Int {
        switch self {
        case .sunny: 2
        case .breezy: 1
        case .cloudy: 0
        case .rainy: -1
        case .stormy: -2
        }
    }

    static func nearest(_ mean: Double) -> Sky {
        allCases.first { Double($0.score) == mean.rounded() } ?? .cloudy
    }
}

struct DiaryDates {
    var calendar = Calendar(identifier: .gregorian)
    init(zone: TimeZone = .current) {
        calendar.timeZone = zone
        calendar.locale = Locale(identifier: "en_US")
    }

    func label(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    func day(_ date: Date) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return parts.year! * 10000 + parts.month! * 100 + parts.day!
    }

    func month(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)!.start
    }

    func adding(_ part: Calendar.Component, _ delta: Int, to date: Date) -> Date {
        calendar.date(byAdding: part, value: delta, to: date)!
    }

    func week(ending date: Date) -> [Date] {
        (-6...0).map { adding(.day, $0, to: date) }
    }

    func grid(_ date: Date) -> [Date?] {
        let first = month(date)
        let offset = (calendar.component(.weekday, from: first) + 5) % 7
        let count = calendar.range(of: .day, in: .month, for: first)!.count
        let rows = max(5, (offset + count + 6) / 7)
        return (0..<(rows * 7)).map {
            let i = $0 - offset
            return (0..<count).contains(i) ? adding(.day, i, to: first) : nil
        }
    }
}

struct Reading: Codable, Identifiable, Equatable {
    var id = UUID()
    let day: Int
    let minute: Int
    let sky: Sky
    let reason: String

    init(_ sky: Sky, _ reason: String, at date: Date, dates: DiaryDates) {
        day = dates.day(date)
        minute = dates.calendar.component(.hour, from: date) * 60 + dates.calendar.component(.minute, from: date)
        self.sky = sky
        self.reason = reason.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    var time: String { String(format: "%02d:%02d", minute / 60, minute % 60) }
}

struct Diary: Codable, Equatable {
    var readings: [Reading] = []
    var choice: Sky?
    var draft = ""

    mutating func setDraft(_ text: String) {
        draft = String(text.prefix(32))
    }

    mutating func log(at date: Date, dates: DiaryDates) {
        guard let choice else { return }
        readings.append(Reading(choice, draft, at: date, dates: dates))
        self.choice = nil
        draft = ""
    }

    static func example(_ today: Date, _ dates: DiaryDates, _ sky: Sky) -> Diary {
        var diary = Diary()
        let skies: [Sky] = [.breezy,.sunny,.rainy,.cloudy,.stormy,.sunny,.sunny,.rainy,.breezy,.cloudy,.sunny,.stormy,.breezy]
        for i in 0...62 where i % 11 != 4 {
            let s = i == 62 ? sky : skies[i % skies.count]
            let reasons = s.score > 0 ? ["Walk","Friends","Music","Walk","Friends","Walk"] : ["Sleep","Work","Traffic","Work","Work","Sleep"]
            let date = dates.adding(.day, i-62, to: today)
            diary.readings.append(Reading(s, reasons[i % 6], at: date, dates: dates))
        }
        if sky == .stormy { diary.choice = sky }
        if sky == .rainy {
            diary.readings.append(Reading(.stormy, "A very long reason for this mood", at: dates.adding(.hour, 2, to: today), dates: dates))
            diary.readings.append(Reading(.rainy, "", at: dates.adding(.hour, 6, to: today), dates: dates))
        }
        return diary
    }
}

struct Patterns {
    let days: [Int: [Reading]]
    let averages: [Int: Double]

    init(_ readings: [Reading]) {
        days = Dictionary(grouping: readings, by: { $0.day })
        averages = days.mapValues { items in
            Double(items.reduce(0) { $0 + $1.sky.score }) / Double(items.count)
        }
    }

    // A repeated word on a single day contributes just one day to its count.
    func reasons(month: Int, good: Bool) -> [(word: String, count: Int)] {
        var counts = [String: Int]()
        for (day, items) in days where day / 100 == month {
            let score = Sky.nearest(averages[day]!).score
            guard good ? score > 0 : score < 0 else { continue }
            let words = Set(items.map { $0.reason.lowercased() })
            for word in words where !word.isEmpty { counts[word, default: 0] += 1 }
        }
        return counts.map { (word: $0.key, count: $0.value) }.sorted {
            $0.count == $1.count ? $0.word < $1.word : $0.count > $1.count
        }
    }
}

protocol DiaryStorage: Sendable {
    func read() async throws -> Data?
    func write(_ data: Data) async throws
}

struct LocalDiary: DiaryStorage {
    func read() async throws -> Data? { try await DM.dataGet("diary.json") }
    func write(_ data: Data) async throws { try await DM.dataSet("diary.json", data) }
}

final class Journal: ObservableObject {
    enum Status { case loading, ready, unreadable, unsaved }
    static let shared: Journal = {
        let model = Journal(storage: LocalDiary())
        Task { await model.load() }
        return model
    }()
    private let storage: any DiaryStorage
    @Published private(set) var status = Status.loading
    @Published private(set) var diary = Diary()
    private(set) var writing = false
    private var revision = 0

    init(storage: any DiaryStorage) { self.storage = storage }

    @MainActor func load() async {
        status = .loading
        do {
            if let data = try await storage.read() {
                diary = try JSONDecoder().decode(Diary.self, from: data)
            }
            status = .ready
        } catch { status = .unreadable }
    }

    @MainActor func change(_ edit: (inout Diary) -> Void) {
        guard status == .ready else { return }
        edit(&diary)
        revision += 1
        if !writing {
            writing = true
            Task { await save() }
        }
    }

    @MainActor func save() async {
        // Coalesce edits made during a write. A slow draft can never replace a later log.
        defer { writing = false }
        do {
            while true {
                let pending = revision
                try await storage.write(JSONEncoder().encode(diary))
                if pending == revision { status = .ready; return }
            }
        } catch { status = .unsaved }
    }

    @MainActor func retry() async {
        if status == .unreadable { await load() }
        else if status == .unsaved && !writing { writing = true; await save() }
    }
}
