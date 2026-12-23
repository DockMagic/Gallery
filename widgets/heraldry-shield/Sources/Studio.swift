import DockMagicKit
import SwiftUI
import Combine

enum Reading { case loading, failed, ready }

struct Stroke {
    let id = UUID()
    let before: Arms?
    let after: Arms
    var paint: Tincture {
        if before?.field != after.field { return after.field }
        if before?.division != after.division || before?.second != after.second {
            return after.divided ? after.second : after.field
        }
        if before?.ordinary != after.ordinary || before?.band != after.band {
            return after.ordinary == .none ? after.field : after.band
        }
        return after.charge == .none ? (after.ordinary == .none ? after.field : after.band) : after.pigment
    }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    @Published private(set) var reading = Reading.loading
    @Published private(set) var book = BenchBook()
    @Published private(set) var stroke: Stroke?
    @Published private(set) var writeFailed = false
    @Published private(set) var full = false
    @Published private(set) var writing = false
    private var journal = BenchJournal()
    private let key = "blazon-bench-book"
    private var pending: String?
    private var active = false

    private init() { Task { await read() } }
    func read() async {
        guard reading != .ready, !active else { return }
        active = true
        defer { active = false }
        reading = .loading
        do {
            let text = try await DM.storageGet(key)
            book = try journal.restore(text)
            reading = .ready
        } catch { reading = .failed }
    }
    func change(_ edit: (inout BenchBook) -> Void) {
        guard reading == .ready else { return }
        var next = book
        edit(&next)
        guard next != book, next.current?.valid != false else { return }
        do {
            let snapshot = try journal.record(next)
            full = false
            if next.current != book.current {
                stroke = next.current.map { Stroke(before: book.current, after: $0) }
            }
            book = next
            pending = snapshot
            flush()
        } catch { full = true }
    }
    // Drain writes in order. A newer complete snapshot supersedes queued edits.
    func flush() {
        guard journal.writable, pending != nil, !writing else { return }
        writing = true
        writeFailed = false
        Task {
            defer { writing = false }
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(key, value) }
                catch {
                    if pending == nil { pending = value }
                    writeFailed = true
                    break
                }
            }
        }
    }
}

extension BenchBook {
    static func example(_ name: String?) -> Self {
        var book = Self()
        let examples = [
            Arms(field: .vert, charge: .tower, pigment: .argent),
            Arms(field: .argent, ordinary: .bend, band: .azure, charge: .crescent, pigment: .or, count: 3),
            Arms(field: .azure, division: .quarterly, second: .gules, ordinary: .chevron, band: .or, charge: .star, pigment: .sable, count: 3)
        ]
        for arms in examples {
            book.current = arms
            book.save(at: Date(timeIntervalSince1970: 1780401600), copy: true)
        }
        if name == "Tincture advice" {
            book.current = Arms(field: .azure, division: .pale, second: .vert, charge: .crescent, pigment: .gules)
        } else if name == "Quarterly fess" {
            book.current = Arms(field:.azure,division:.quarterly,second:.gules,ordinary:.fess,band:.or)
        } else if name == "Divided field" {
            book.current = Arms(field:.purpure,division:.fess,second:.argent)
        } else if name == "Tower" { book.current = examples.first }
        else if name == "Three crescents" { book.current = Arms(field:.purpure,division:.quarterly,second:.argent,ordinary:.bend,band:.azure,charge:.crescent,pigment:.argent,count:3) }
        return book
    }
}
