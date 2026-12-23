import DockMagicKit
import SwiftUI
import Combine

struct Delivery: Identifiable {
    let id = UUID()
    let status: Status
    let stamp: Stamp?
    var incoming: Bool { status != .waiting }
}

@MainActor final class PostOffice: ObservableObject {
    static let shared = PostOffice()
    @Published var book = Book()
    @Published var today = Day()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved: String?
    @Published var flight: Delivery?
    private var loading = false
    private var writing = false
    private var dirty = false
    private let key = "submissions.json"
    private var bag = Set<AnyCancellable>()
    init() {
        for note in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:note).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.today = Day() }.store(in:&bag)
        }
    }
    func load() async {
        today = Day()
        guard !loading, !ready else { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            let bytes = try await DM.dataGet(key)
            book = try Book.read(bytes)
            ready = true
        } catch { failed = true }
    }
    func update(_ value: Book, delivery: Letter? = nil) {
        guard ready else { return }
        book = value
        if let delivery { flight = Delivery(status:delivery.status,stamp:value.design(delivery.stamp)) }
        save()
    }
    func save() {
        guard ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let data = try book.encoded()
                    try await DM.dataSet(key,data)
                    unsaved = nil
                } catch ArchiveError.full {
                    unsaved = "Storage full. Shorten the draft or remove an entry to save."
                } catch { unsaved = "Changes are only in memory. Retry before closing." }
            }
        }
    }
}

enum Face { case loading, failed, unsaved, ready }
struct MailViewData {
    static let sampleBook = Book.example(Day(2026,5,16))
    let book: Book
    let today: Day
    let face: Face
    let delivery: Delivery?
    @MainActor init(_ model: PostOffice, preview: Bool, state: PreviewState?, example: String?) {
        if preview {
            today = Day(2026,5,16)
            face = state == .failed ? .failed : state == .loading ? .loading : .ready
            var b = state == .empty || state == .failed || state == .loading ? Book() : Self.sampleBook
            if example == "Quiet" { b.letters = Array(b.waiting.dropFirst()) }
            if example == "Draw" { b.draft = Draft(kind:.stamps) }
            if example == "Busy", let base = b.letters.first {
                for n in 1...12 {
                    b.letters.append(Letter(piece:base.piece,market:base.market,sent:today.plus(-40-n)))
                }
            }
            if (example == "Edit" || example == "Calendar"), let l = b.letters.first { b.draft = Draft(kind:.log,id:l.id,letter:l) }
            book = b
            delivery = nil
        } else {
            today = model.today
            face = model.failed ? .failed : !model.ready ? .loading : model.unsaved != nil ? .unsaved : .ready
            book = model.book
            delivery = model.flight
        }
    }
}
