import Foundation
import Combine
import DockMagicKit

struct Channel: Codable, Equatable {
    var name = ""
    var input = ""
    var end: Date?
    var paused: Double?

    static func parse(_ text: String) -> Int? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        var total = 0
        for (i, part) in parts.enumerated() {
            guard part.count <= (i == 0 ? 4 : 2), part.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let n = Int(part), i == 0 || n < 60 else { return nil }
            total = total * 60 + n
        }
        if parts.count == 1 { total *= 60 }
        return (1...86399).contains(total) ? total : nil
    }
    var duration: Int { Self.parse(input) ?? 0 }
    func title(_ i: Int) -> String {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Channel \(i+1)" : t
    }
    static func clock(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return (s >= 3600 ? String(format:"%02d:",s/3600) : "") + String(format:"%02d:%02d",s/60%60,s%60)
    }
    func left(_ now: Date) -> Double { max(0,end?.timeIntervalSince(now) ?? paused ?? Double(duration)) }
    func elapsed(_ now: Date) -> Double { duration == 0 ? 0 : max(0,1-left(now)/Double(duration)) }
    func running(_ now: Date) -> Bool { end.map { $0 > now } ?? false }
    mutating func reset() { end = nil; paused = nil }
    mutating func flip(_ now: Date) {
        guard duration > 0 else { return }
        if end != nil {
            paused = running(now) ? left(now) : nil
            end = nil
        } else {
            end = now.addingTimeInterval(left(now))
            paused = nil
        }
    }
    static func active(_ rows: [Channel], _ now: Date) -> [Int] {
        rows.indices.filter { rows[$0].running(now) }.sorted { rows[$0].left(now) < rows[$1].left(now) }
    }
    static let blank = Array(repeating: Channel(), count: 6)
    static func sample(_ now: Date, _ empty: Bool, _ alarm: Bool) -> [Channel] {
        if empty { return blank }
        return [Channel(name:"Laundry",input:"45",end:now+1280),
                Channel(name:"Build",input:"12",end:now+184),
                Channel(name:"Call",input:"30",paused:840),
                Channel(name:"Tea",input:"4",end:alarm ? now-1 : now+216),
                Channel(name:"Stretch",input:"05:00"),Channel()]
    }
}

@MainActor final class Rack: ObservableObject {
    static let shared = Rack()
    @Published var rows = Channel.blank
    @Published var ready = false
    @Published var failed = false
    @Published var alertErrors = Set<Int>()
    private var loading = false
    private var pending: Task<Void,Never>?
    private let key = "rack.v1"

    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) {
                let saved = try JSONDecoder().decode([Channel].self,from:Data(raw.utf8))
                guard saved.count == 6 else { failed = true; return }
                rows = saved
            }
            failed = false
            ready = true
        } catch { failed = true }
    }
    func change(_ i: Int, _ edit: (inout Channel)->Void) {
        guard ready else { return }
        let old = rows[i]
        var row = old
        edit(&row)
        guard row != old else { return }
        rows[i] = row
        let previous = pending
        let snapshot = rows
        pending = Task {
            await previous?.value
            if old.end != row.end {
                let id = "rack-\(i)"
                do {
                    if let end = row.end {
                        try await DM.scheduleNotification(id:id,title:row.title(i),body:"Timer finished",at:end)
                    } else if old.running(.now) {
                        try await DM.cancelNotification(id:id)
                    }
                    alertErrors.remove(i)
                } catch { alertErrors.insert(i) }
            }
            do {
                let data = try JSONEncoder().encode(snapshot)
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                failed = false
            } catch { failed = true }
        }
    }
}
