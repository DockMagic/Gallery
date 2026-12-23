import Foundation
import DockMagicKit
import SwiftUI
import AVFoundation

struct Circuit: Codable, Equatable {
    var rating = ""
    var feeds = ""
    var tested: Date?
    var filled: Bool { !(rating + feeds).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var status: String {
        guard let tested else { return filled ? "Guess" : "Unlabelled" }
        return "Verified " + tested.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year())
    }
}
struct Panel: Codable {
    var version: Int? = 1
    var rows = 2
    var columns = 8
    var entries = [String:Circuit]()
    var last: String?
    static let warning = "Test that the circuit is dead before working on it."
    func key(_ i: Int) -> String { "\(i / columns + 1)-\(i % columns + 1)" }
    var indices: Range<Int> { 0..<(rows * columns) }
    var selection: Int? { indices.first { key($0) == last } }
    subscript(i: Int) -> Circuit {
        get { entries[key(i)] ?? Circuit() }
        set { entries[key(i)] = newValue == Circuit() ? nil : newValue }
    }
    mutating func resize(_ r: Int, _ c: Int) {
        guard (1...12).contains(r), (1...24).contains(c) else { return }
        rows = r
        columns = c
        if selection == nil { last = nil }
    }
    var hidden: Int { Set(entries.keys).subtracting(indices.map(key)).count }
    func matches(_ query: String) -> [Int] {
        let words = query.split(whereSeparator: { $0.isWhitespace })
        guard !words.isEmpty else { return [] }
        return indices.filter { i in
            let line = self[i].feeds + " " + self[i].rating
            return words.allSatisfy { line.localizedStandardContains(String($0)) }
        }
    }
    var across: Int { (columns + 7) / 8 }
    var pages: Int { across * ((rows + 1) / 2) }
    func page(for i: Int) -> Int { (i / columns / 2) * across + (i % columns / 8) }
    func window(_ page: Int) -> (rows: Range<Int>, columns: Range<Int>) {
        let n = min(max(0,page), pages - 1)
        let r = n / across * 2
        let c = n % across * 8
        return (r..<min(rows,r+2), c..<min(columns,c+8))
    }
    var list: String {
        var lines = ["Breaker Map", Self.warning]
        var blanks = [String]()
        var start: Int?
        func finishRange(_ end: Int) {
            if let first = start {
                blanks.append(first == end ? "#\(first)" : "#\(first)–\(end)")
            }
            start = nil
        }
        for i in indices {
            let item = self[i]
            guard item.filled else {
                if start == nil { start = i+1 }
                continue
            }
            finishRange(i)
            lines.append("Row \(i / columns + 1), switch \(i % columns + 1)  •  #\(i+1)  \(item.rating)  \(item.feeds)  —  \(item.status)")
        }
        finishRange(indices.count)
        if !blanks.isEmpty { lines.append("Unlabelled: " + blanks.joined(separator: ", ")) }
        return lines.joined(separator: "\n")
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 480000 else { throw Failure.invalid }
        return String(decoding: data, as: UTF8.self)
    }
    enum Failure: Error { case invalid }
    static func read(_ text: String) throws -> Panel {
        var p = try JSONDecoder().decode(Panel.self, from: Data(text.utf8))
        guard (1...12).contains(p.rows), (1...24).contains(p.columns),
              (p.version ?? 0) <= 1 else { throw Failure.invalid }
        p.version = 1
        if p.selection == nil { p.last = nil }
        return p
    }
    static func sample(_ large: Bool) -> Panel {
        var p = Panel()
        for (i,label) in ["Hall light","Kitchen sockets","Oven","Laundry","Bedroom lights","Kitchen lights","Garage","Study sockets","Shower","Garden lights","Fridge"].enumerated() {
            p[i] = Circuit(rating: label.contains("light") ? "B6" : "B32", feeds: label,
                           tested: i % 3 == 0 ? Date(timeIntervalSince1970: 1775000000) : nil)
        }
        p.last = p.key(5)
        if large {
            p.resize(12,24)
            p[287] = p[0]
            p.last = p.key(287)
        }
        return p
    }
}

@MainActor final class MapStore: ObservableObject {
    static let shared = MapStore()
    @Published var panel = Panel()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var saving = false
    private var revision = 0
    private var player: AVAudioPlayer?
    private let key = "breaker-map"
    init() { Task { await load() } }
    func load() async {
        failed = false
        do {
            if let value = try await DM.storageGet(key) { panel = try Panel.read(value) }
            ready = true
        } catch { failed = true }
    }
    func commit(_ p: Panel) {
        panel = p
        revision += 1
        guard !saving else { return }
        saving = true
        Task {
            repeat {
                let current = revision
                do {
                    try await DM.storageSet(key, panel.encoded())
                    unsaved = false
                } catch { unsaved = true }
                if current == revision { break }
            } while true
            saving = false
        }
    }
    func snap() {
        if player == nil, let url = DMResources.url("snap.wav") {
            player = try? AVAudioPlayer(contentsOf: url)
        }
        player?.currentTime = 0
        player?.play()
    }
}
