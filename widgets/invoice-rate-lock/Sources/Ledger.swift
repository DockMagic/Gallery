import SwiftUI
import DockMagicKit
import Combine

struct IssueArrival {
    let ids:Set<UUID>
    let time = ContinuousClock.now
}

@MainActor
final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published private(set) var book = Book()
    @Published var reading = true
    @Published var readError = false
    @Published var saveError = ""
    @Published var busy = false
    @Published var failure = ""
    @Published var today = Day.today
    @Published var event = 0
    @Published var stamped:UUID?
    private(set) var arrival:IssueArrival?
    private let key = "rate-lock-book"
    private var archive = Archive()
    private var loading = false
    private var writing = false
    private var dirty = false
    private var again = false
    private var bag = Set<AnyCancellable>()
    private let preview:Bool
    init(preview:Bool = false, state:PreviewState? = nil, example:String? = nil) {
        self.preview = preview
        if preview {
            reading = state == .loading
            readError = state == .failed
            if reading || readError || state == .empty { return }
            book = Self.example(example)
            if example == "Offline" { failure = "Offline · showing saved rates" }
        } else {
            NotificationCenter.default.publisher(for:.NSCalendarDayChanged)
                .merge(with:NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange))
                .receive(on:RunLoop.main).sink { [weak self] _ in
                    self?.today = Day.today
                }.store(in:&bag)
            DM.refreshes.filter{$0 == "rate-lock"}.receive(on:RunLoop.main).sink { [weak self] _ in
                Task { await self?.refresh() }
            }.store(in:&bag)
        }
    }
    func load() async {
        guard !preview, !archive.ready, !loading else { return }
        loading = true
        reading = true
        readError = false
        do {
            let text = try await DM.storageGet(key)
            book = try archive.open(text)
        } catch { readError = true }
        reading = false
        loading = false
    }
    func save() {
        guard archive.ready, !preview else { return }
        dirty = true
        if writing { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    let text = try archive.save(book)
                    try await DM.storageSet(key,text)
                    saveError = ""
                } catch BookError.full {
                    saveError = "Storage full. Changes unsaved. Remove an old draft."
                } catch { saveError = "Changes unsaved. Retry saving." }
            }
            writing = false
        }
    }
    func edit(_ draft:Entry?) {
        guard archive.ready else { return }
        book.draft = draft
        save()
    }
    func choose(_ row:Invoice) {
        guard archive.ready else { return }
        book.selected = row.id
        if row.open { book.focus = row.home }
        stamped = nil
        event += 1
        save()
    }
    func commit() {
        guard archive.ready, let draft = book.draft else { return }
        let old = book.rows.first{$0.id == draft.id}
        guard let row = draft.invoice(previous:old) else { return }
        book.put(row)
        stamped = !row.open && old?.paid == nil ? row.id : nil
        event += 1
        save()
        if row.needsRates || row.checked == nil { Task { await refresh(afterEdit:true) } }
    }
    func delete(_ id:UUID) {
        guard archive.ready else { return }
        book.delete(id)
        stamped = nil
        event += 1
        save()
        if book.rows.isEmpty || !book.pending { failure = "" }
    }
    func refresh(afterEdit:Bool = false) async {
        guard !preview else { return }
        await load()
        guard archive.ready else { return }
        if busy { again = again || afterEdit; return }
        today = Day.today
        let date = today
        let targets = book.rows.filter{$0.needsRates || $0.checked == nil}
        guard !targets.isEmpty else { failure = ""; return }
        busy = true
        var problem = ""
        var updated = book.rows
        let groups = Dictionary(grouping:targets,by:{$0.foreign + $0.home})
        for rows in groups.values {
            guard let head = rows.first, let start = rows.map(\.issued).min(),
                  let end = rows.map({$0.paid ?? date}).max(), start <= end else { continue }
            do {
                let response = try await DM.http(FXSeries.url(head.foreign,head.home,max(Day.first,Day.add(start,-7)),end))
                guard response.status == 200, !response.truncated else { throw BookError.unavailable }
                let points = try FXSeries.read(response.body,from:head.foreign,to:head.home,start:start,end:end)
                for i in updated.indices where updated[i].foreign == head.foreign && updated[i].home == head.home && (updated[i].needsRates || updated[i].checked == nil) {
                    do { try updated[i].apply(points,today:date) }
                    catch { problem = "Rate unavailable · check issue date" }
                }
            } catch DMError.offline { problem = "Offline · check your connection"; break }
            catch DMError.permissionDenied { problem = "Allow network access for rates"; break }
            catch { problem = "Rates unavailable · check dates or retry" }
        }
        // Merge only unchanged invoices. A late response cannot restore a deleted draft.
        var next = book
        let firstRates = next.mergeRates(requested:targets,results:updated)
        if next != book {
            if !firstRates.isEmpty { arrival = IssueArrival(ids:firstRates) }
            book = next
            save()
        }
        failure = book.rows.isEmpty ? "" : problem
        busy = false
        if again { again = false; await refresh() }
        else if !failure.isEmpty { DM.retryRefresh("rate-lock") }
    }
    static func example(_ example:String?) -> Book {
        let now = Day.today
        let end = Day.add(now,example == "Offline" ? -3 : example == "Before publication" ? -1 : 0)
        let sample = [9270,9290,9260,9278,9315,9301,9310,9292,9320,9340,9332,9365]
        func make(_ n:Decimal,_ code:String,_ values:[Int],_ paid:Bool = false) -> Invoice {
            let points = values.enumerated().map{Rate(day:Day.add(end,$0.offset-values.count+1),value:Decimal($0.element)/10000)}
            return Invoice(amount:n,foreign:code,home:"EUR",issued:points.first?.day ?? end,paid:paid ? end:nil,received:paid ? 1812:nil,rates:points,checked:example == "Offline" ? end:now)
        }
        let a = make(2400,"USD",sample)
        let b = make(1250,"GBP",[11740,11700,11730,11690,11710,11700])
        let c = make(3600,"USD",Array(sample.suffix(6)))
        let d = make(2000,"USD",sample,true)
        var book = Book(rows:[a,b,c,d],selected:example == "Paid" ? d.id : a.id)
        if example == "Pending rate" {
            book.rows[0].rates = []
            book.rows[0].checked = nil
        }
        if example == "Payment" { book.draft = Entry(a); book.draft?.paid = now }
        if example == "Large loss" {
            book.rows = [make(Money.limit,"USD",Array(sample.reversed()))]
            book.selected = book.rows.first?.id
        }
        if example == "New invoice" || example == "Calendar" { book.draft = Entry() }
        return book
    }
}
