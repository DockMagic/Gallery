import Foundation
import DockMagicKit
import Combine

struct Letter: Codable, Equatable {
    static let choices = [5, 15, 25, 45, 60]
    var note = ""
    var minutes = 25
    var end: Date?
    var opened = false
    var last: Date?
    var days = 0
    enum Answer: String, CaseIterable, Codable { case yes = "Yes", partly = "Partly", no = "No" }
    var answer: Answer?
    var clean: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }
    var valid: Bool { !clean.isEmpty && note.count <= 240 && note.utf8.count <= 16000 }
    func seconds(_ now: Date) -> Int {
        guard let end else { return 0 }
        return Int(min(3600, max(0, end.timeIntervalSince(now).rounded(.up))))
    }
    static func clock(_ seconds: Int) -> String {
        String(format: "%d:%02d",seconds / 60, seconds % 60)
    }
    mutating func seal(_ now: Date) {
        guard end == nil, valid, Self.choices.contains(minutes) else { return }
        note = clean
        answer = nil
        end = now.addingTimeInterval(Double(minutes * 60))
    }
    mutating func open(_ now: Date) {
        if let end, now >= end { opened = true }
    }
    func gap(_ now: Date, _ calendar: Calendar) -> Int {
        guard let last else { return 2 }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: last),
                                        to: calendar.startOfDay(for: now)).day ?? 2
    }
    func streak(_ now: Date, _ calendar: Calendar = .current) -> Int {
        gap(now, calendar) > 1 ? 0 : days
    }
    mutating func record(_ result: Answer, _ now: Date, _ calendar: Calendar = .current) {
        guard opened, end != nil else { return }
        days = streak(now, calendar) + (gap(now, calendar) > 0 ? 1 : 0)
        last = now
        answer = result
        note = ""
        end = nil
        opened = false
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ raw: String?) throws -> Letter {
        guard let raw else { return Letter() }
        guard let value = try JSONDecoder().decode(Self?.self, from: Data(raw.utf8)) else { return Letter() }
        guard choices.contains(value.minutes), (0...10000000).contains(value.days),
              !value.opened || value.end != nil, value.end == nil || value.valid
        else { throw CocoaError(.coderReadCorrupt) }
        return value
    }
    static func sample(_ example: String?, empty: Bool) -> Letter {
        if empty { return Letter() }
        var value = Letter(note: "Finish the first draft of the garden plan.", last: .now, days: 4)
        if example != "Writing" {
            value.seal(.now)
            value.end = Date.now.addingTimeInterval(example == nil ? 1084 : -1)
            value.opened = example == "Reflection"
        }
        return value
    }
}

@MainActor final class Desk: ObservableObject {
    static let shared = Desk()
    @Published var letter = Letter()
    @Published var ready = false
    @Published var failed = false
    private var saving = false
    private let key = "focus-envelope.v1"
    init() { Task { await load() } }
    func load() async {
        failed = false
        do {
            letter = try Letter.read(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }
    func change(_ edit: (inout Letter) -> Void) {
        guard ready else { return }
        var next = letter
        edit(&next)
        guard next != letter else { return }
        letter = next
        save()
    }
    func save() {
        guard ready, !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while true {
                let snapshot = letter
                do {
                    try await DM.storageSet(key, snapshot.encoded())
                    failed = false
                } catch { failed = true }
                if snapshot == letter { break }
            }
        }
    }
}
