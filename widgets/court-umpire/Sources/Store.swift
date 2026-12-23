import Foundation
import Combine
import DockMagicKit

struct Ledger {
    private(set) var ready = false
    private(set) var book = Book()
    mutating func load(_ value: String?) throws {
        ready = false
        book = try Book.read(value)
        ready = true
    }
    mutating func save(_ proposed: Book) throws -> String {
        guard ready else { throw BookError.unread }
        let encoded = try proposed.encoded()
        book = proposed
        return encoded
    }
}

final class CourtStore: ObservableObject {
    static let shared = CourtStore()
    private let key = "court-book"
    @Published private(set) var ledger = Ledger()
    @Published private(set) var failed = false
    @Published private(set) var unsaved = false
    @Published var full = false
    private var pending: String?
    private var writing = false
    private var loading = false
    private var bag = Set<AnyCancellable>()
    var book: Book { ledger.book }

    private init() {
        DM.tileActions.filter { $0.widget == "court-umpire" }
            .receive(on: RunLoop.main).sink { [weak self] action in
                guard let self, let side = Side(rawValue: action.action) else { return }
                self.update { $0.point(side) }
            }.store(in: &bag)
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        Task { await load() }
    }
    @MainActor func load() async {
        guard !ledger.ready, !loading else { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            let value = try await DM.storageGet(key)
            try ledger.load(value)
        } catch { failed = true }
    }

    @discardableResult
    func update(_ change: (inout Book) -> Void) -> Bool {
        guard ledger.ready else { return false }
        var next = ledger.book
        change(&next)
        if next == ledger.book { return true }
        do {
            pending = try ledger.save(next)
            full = false
            flush()
            return true
        } catch { full = true; return false }
    }

    // Only one write at a time. Keystrokes arriving during a save replace the queued snapshot.
    func flush() {
        guard ledger.ready, !writing, pending != nil else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while let value = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, value)
                    unsaved = false
                } catch {
                    if pending == nil { pending = value }
                    unsaved = true
                    break
                }
            }
        }
    }
}

enum CourtFace {
    case loading, failed, board(Book)

    static func face(_ model: CourtStore, preview: Bool, state: PreviewState?, example: String?) -> CourtFace {
        if !preview {
            if model.failed { return .failed }
            return model.ledger.ready ? .board(model.book) : .loading
        }
        switch state {
        case .empty: return .board(Book())
        case .loading: return .loading
        case .failed: return .failed
        default: return .board(exampleBook(example))
        }
    }

    static func exampleBook(_ example: String?) -> Book {
        var book = Book()
        if example == "No results" { return book }
        let sides = Setup(a: "Pines", b: "Oaks")
        var m = Match(sides)
        func games(_ a: Int, _ b: Int) {
            for i in 0..<max(a,b) {
                if i < a { for _ in 0..<4 { m.point(.left) } }
                if i < b { for _ in 0..<4 { m.point(.right) } }
            }
        }
        games(6, 4)
        games(6, 3)
        book.history = [m]
        if example == "Final" { book.finished = m.id; return book }
        m = Match(Setup(a: "Fern", b: "Clay", golden: example == "Golden point"))
        games(4, 6)
        if example == "Tiebreak" {
            games(6, 6)
            for _ in 0..<8 { m.point(.left); m.point(.right) }
            m.point(.right)
        } else {
            games(3, 2)
            m.point(.left); m.point(.right); m.point(.left); m.point(.right); m.point(.left)
            if example == "Golden point" || example == "Advantage" { m.point(.right) }
            if example == "Advantage" { m.point(.left) }
        }
        book.live = m
        return book
    }
}
