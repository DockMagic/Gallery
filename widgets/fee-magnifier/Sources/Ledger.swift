import DockMagicKit
import SwiftUI
import Combine

enum BookError: Error { case invalid, locked, tooLarge }
struct Record: Equatable, Codable, Identifiable {
    var id = UUID()
    var sheet: Sheet
}
struct Book: Codable, Equatable {
    var version: Int? = 2
    var draft = Sheet()
    var saved = [Record]()
    var edit: Record?
    var latest: Reference?
    var current: Sheet {
        get { edit?.sheet ?? draft }
        set {
            if edit != nil { edit?.sheet = newValue }
            else { draft = newValue }
        }
    }
    mutating func save(_ reference: Reference, today: String) -> Bool {
        var s = current
        s.day = s.day ?? today
        guard s.complete, reference.valid, reference.pair == s.pair, let date = s.day,
              Days.date(date) != nil, reference.day <= date, date <= today else { return false }
        s.pin = reference
        if let edit {
            guard let i = saved.firstIndex(where: { $0.id == edit.id }) else { return false }
            saved[i].sheet = s
            self.edit = nil
        } else {
            saved.insert(Record(sheet: s), at: 0)
            draft = Sheet()
            draft.pair = s.pair
            draft.deducted = s.deducted
        }
        return true
    }
    mutating func remove(_ id: UUID) {
        saved.removeAll { $0.id == id }
        if edit?.id == id { edit = nil }
    }
}

// A failed read closes the write gate, even if the JSON was only partly readable.
struct BookStore {
    private(set) var ready = false
    mutating func read(_ raw: String?) throws -> Book {
        ready = false
        var book = Book()
        if let raw {
            book = try JSONDecoder().decode(Book.self, from: Data(raw.utf8))
            let ids = Set(book.saved.map(\.id))
            guard (book.version ?? 0) <= 2, book.latest?.valid != false,
                  ids.count == book.saved.count, book.edit.map({ ids.contains($0.id) }) ?? true,
                  book.saved.allSatisfy({ $0.sheet.day != nil }) else { throw BookError.invalid }
            if (book.version ?? 0) < 2 {
                book.draft.preserveLegacyRates()
                for i in book.saved.indices { book.saved[i].sheet.preserveLegacyRates() }
                book.edit?.sheet.preserveLegacyRates()
                book.version = 2
            }
        }
        ready = true
        return book
    }
    func write(_ book: Book) throws -> String {
        guard ready else { throw BookError.locked }
        let data = try JSONEncoder().encode(book)
        guard data.count <= 490000 else { throw BookError.tooLarge }
        return String(decoding: data, as: UTF8.self)
    }
}

enum Phase: Equatable {
    case empty, loading, ready, offline, denied, failed, locked
    var label: String {
        switch self {
        case .empty: return "Choose currencies"
        case .loading: return "Checking rate"
        case .ready: return "Daily ECB rate"
        case .offline: return "Offline"
        case .denied: return "Access needed"
        case .failed: return "Rate unavailable"
        case .locked: return "Read failed"
        }
    }
}

@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    static let key = "fee-magnifier.book"
    @Published private(set) var book = Book()
    @Published var live = Phase.loading
    @Published var past = Phase.empty
    @Published var readError = false
    @Published var savingFailed = false
    @Published var message = ""
    @Published var today = Days.key(Date())
    private var store = BookStore()
    private var pending: String?
    private var writing = false
    private var reading = false
    private var bag = Set<AnyCancellable>()
    private var active = [Bool: UUID]()
    var sheet: Sheet { book.current }
    var phase: Phase {
        if readError { return .locked }
        guard store.ready else { return .loading }
        if !sheet.pair.valid { return .empty }
        if sheet.pin != nil { return .ready }
        return usesDaily ? live : past
    }
    var usesDaily: Bool { sheet.day == nil && sheet.pair == book.draft.pair }
    var quote: Reference? {
        if let pin = sheet.pin { return pin }
        if usesDaily, book.latest?.pair == sheet.pair { return book.latest }
        return nil
    }
    var loaded: Bool { store.ready }
    private init() {
        DM.refreshes.filter { $0 == "fee-magnifier" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor in self?.refresh() } }.store(in: &bag)
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor in self?.today = Days.key(Date()) } }.store(in: &bag)
        Task { await load() }
    }
    func load() async {
        guard !store.ready, !reading else { return }
        reading = true
        readError = false
        live = .loading
        defer { reading = false }
        do {
            let raw = try await DM.storageGet(Self.key)
            book = try store.read(raw)
            refresh()
        } catch { live = .locked; readError = true }
    }
    @discardableResult func commit(_ next: Book) -> Bool {
        guard store.ready else { return false }
        let old = book
        do {
            pending = try store.write(next)
            book = next
            message = ""
            flush()
            let newPair = old.draft.pair != next.draft.pair
            if newPair { fetch(daily: true) }
            if old.current.lookup != next.current.lookup || old.edit?.id != next.edit?.id ||
                (old.current.pin != nil && next.current.pin == nil) { fetch(daily: false) }
            return true
        } catch { message = "Storage full or input too long. Shorten it or remove a saved entry."; return false }
    }
    func flush() {
        guard store.ready, !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let raw = pending {
                pending = nil
                do {
                    try await DM.storageSet(Self.key, raw)
                    savingFailed = false
                } catch {
                    if pending == nil { pending = raw }
                    savingFailed = true
                    return
                }
            }
        }
    }
    func change(_ action: (inout Sheet) -> Void) {
        var b = book
        let before = b.current.lookup
        action(&b.current)
        if b.current.lookup != before { b.current.pin = nil }
        if !b.draft.pair.valid { b.latest = nil }
        if b != book { commit(b) }
    }
    func refresh() {
        guard store.ready else { return }
        today = Days.key(Date())
        if active[true] == nil { fetch(daily: true) }
        if active[false] == nil { fetch(daily: false) }
    }
    func fetch(daily: Bool) {
        active[daily] = nil
        if !daily && (usesDaily || sheet.pin != nil) { past = .empty; return }
        let lookup = daily ? Lookup(pair: book.draft.pair, day: nil) : sheet.lookup
        guard lookup.pair.valid else {
            if daily { live = .empty } else { past = .empty }
            return
        }
        let token = UUID()
        active[daily] = token
        if daily { live = .loading } else { past = .loading }
        Task {
            var state = Phase.failed
            var found: Reference?
            do {
                if let url = lookup.url {
                    let response = try await DM.http(url)
                    if response.status == 200, !response.truncated { found = lookup.read(response.text) }
                }
            } catch DMError.offline { state = .offline }
              catch DMError.permissionDenied { state = .denied }
              catch { state = .failed }
            guard active[daily] == token else { return }
            active[daily] = nil
            if let found {
                var updated = book
                if daily { updated.latest = found }
                else { updated.current.pin = found }
                let note = message
                if updated == book || commit(updated) { state = .ready; message = note }
            } else if state != .denied && daily { DM.retryRefresh("fee-magnifier") }
            if daily { live = state } else { past = state }
        }
    }
    func save() {
        today = Days.key(Date())
        var b = book
        let editing = b.edit != nil
        guard let quote, b.save(quote, today: today) else { message = "Check the date, amount and offers."; return }
        if commit(b) { message = editing ? "Changes saved" : "Comparison saved" }
    }
}

struct Display {
    var sheet: Sheet
    var phase: Phase
    var rate: Reference?
    var history: [Record] = []
    var editing = false

    var tileReference: Reference? {
        guard let rate, rate.pair == sheet.pair, rate.valid else { return nil }
        return rate
    }
    var cacheNote: String? {
        guard phase != .ready, let ref = tileReference else { return nil }
        let status = phase == .offline ? "Offline" : "Cached"
        return status + " · " + Days.display(ref.day, short: true)
    }

    static func preview(_ state: PreviewState?, _ example: String?) -> Display {
        if state == .empty { return Display(sheet: Sheet(), phase: .empty) }
        let small = example == "Small rate" || example == "Check direction"
        var s = Sheet()
        s.amount = small ? "25000000" : "500"
        s.pair = small ? Pair(from: "IDR", to: "GBP") : Pair(from: "GBP", to: "INR")
        s.offers = small ? [Offer(name: "Counter", rate: "0.000041"), Offer(), Offer()] :
            [Offer(name: "Bank transfer", rate: "114.25", fee: "0"),
             Offer(name: "Online quote", rate: "117.50", fee: "2.50"),
             Offer(name: "Cash pickup", rate: "116.80", fee: "4")]
        let ref = Reference(pair: s.pair, day: "2026-12-23", rate: small ? Decimal(42526)/1000000000 : Decimal(11849)/100)
        if example == "Large amount" {
            s.amount = "999999999999999.99"
            s.offers[0].rate = "9999999.9999999999"
            s.offers[1].fee = "999999999999999.99"
        }
        if example == "Check direction" {
            s.offers[0].rate = "24,000"
            s.offers[1] = Offer(name:"Online",rate:"0.000041")
            s.offers[2] = Offer(name:"Counter quote",rate:"0.00003",fee:"1000")
        }
        var archive = Book()
        archive.draft = s
        _ = archive.save(ref, today: "2026-12-24")
        let phase: Phase = state == .loading || example == "Refreshing" ? .loading :
            state == .failed || example == "Cached" ? .failed : example == "Offline" ? .offline : .ready
        return Display(sheet: s, phase: phase, rate: state == .loading || state == .failed ? nil : ref, history: archive.saved)
    }
}
