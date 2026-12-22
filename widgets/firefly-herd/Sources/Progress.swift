import DockMagicKit
import SwiftUI
import Combine

final class ProgressBook: ObservableObject {
    static let shared = ProgressBook()
    static let key = "meadow.v1"
    enum Status { case loading, ready, unavailable, unsaved }
    @Published var status = Status.loading
    @Published var lights = 0
    let session = Round()
    private var pending: String?
    private var writing = false

    init() { Task { await load() } }

    @MainActor func load() async {
        status = .loading
        do {
            let game = try Meadow.restore(try await DM.storageGet(Self.key))
            session.game = game
            lights = game.cleared
            status = .ready
        } catch { status = .unavailable }
    }

    @MainActor func save() {
        guard status == .ready || status == .unsaved else { return }
        let game = session.game
        if lights != game.cleared { lights = game.cleared }
        do { pending = try game.encoded() }
        catch { status = .unsaved; return }
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while let next = pending {
                pending = nil
                do {
                    try await DM.storageSet(Self.key,next)
                    if status == .unsaved { status = .ready }
                } catch { status = .unsaved }
            }
            writing = false
        }
    }
}

final class Round: ObservableObject {
    @Published var game = Meadow()
    var pointer: V?
    var last: Double?
    var checkpoint = 0.0

    @MainActor func tick(_ now: Double) {
        defer { last = now }
        guard let last, !game.finished else { return }
        game.advance(now-last,pointer:pointer)
        if game.finished || (game.started && game.t-checkpoint >= 5) {
            checkpoint = game.t
            ProgressBook.shared.save()
        }
    }

    @MainActor func start(_ level:Int) {
        game.reset(level)
        last = nil
        pointer = nil
        checkpoint = 0
        ProgressBook.shared.save()
    }
}
