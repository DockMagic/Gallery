import DockMagicKit
import SwiftUI

struct Sketchbook: Equatable, Codable {
    var mix = Mix.start
    var favourites = [Mix]()
    var width = 1920
    var height = 1080
    static let capacity = 100
    mutating func toggle() {
        if let index = favourites.firstIndex(of: mix) {
            favourites.remove(at: index)
        } else if favourites.count < Self.capacity {
            favourites.insert(mix, at: 0)
        }
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ s: String?) throws -> Self {
        guard let s else { return Self() }
        let book = try JSONDecoder().decode(Self.self, from: Data(s.utf8))
        guard book.mix.valid, book.favourites.count <= capacity, book.favourites.allSatisfy(\.valid),
              Mix.dimension.contains(book.width), Mix.dimension.contains(book.height) else {
            throw CocoaError(.coderReadCorrupt)
        }
        return book
    }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    enum State { case loading, ready, failed }
    @Published var state = State.loading
    @Published var book = Sketchbook()
    @Published var saveFailed = false
    @Published var message = ""
    @Published var exporting = false
    @Published var history = [Mix]()
    private var writing = false
    private var dirty = false
    private var reading = false
    private let key = "pour-v1"
    private var notification: Task<Void,Never>?

    func load() async {
        guard state != .ready, !reading else { return }
        reading = true
        state = .loading
        do {
            book = try Sketchbook.read(try await DM.storageGet(key))
            state = .ready
        } catch { state = .failed }
        reading = false
    }

    // Serialise writes, coalescing edits during storage calls.
    func save() {
        guard state == .ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, book.encoded())
                    saveFailed = false
                } catch { saveFailed = true }
            }
            writing = false
        }
    }
    func replace(_ mix: Mix, previous: Mix? = nil) {
        let old = previous ?? book.mix
        guard old != mix else { return }
        if history.count >= 40 { history.removeFirst() }
        history.append(old)
        book.mix = mix
        save()
    }
    func undo() {
        guard let old = history.popLast() else { return }
        book.mix = old
        save()
    }
    func announce(_ text: String) {
        notification?.cancel()
        message = text
        notification = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { message = "" }
        }
    }
    func copy(swift: Bool) {
        let mix = book.mix
        Task {
            do {
                try await DM.copy(swift ? mix.swift : mix.css)
                announce(swift ? "SwiftUI copied" : "CSS copied")
            } catch { announce("Copy failed. Try again.") }
        }
    }
    func export(width: Int, height: Int) {
        guard !exporting else { return }
        book.width = width
        book.height = height
        save()
        let mix = book.mix
        exporting = true
        Task {
            defer { exporting = false }
            let png = await Task.detached(priority: .userInitiated) { mix.png(width, height) }.value
            guard let png else { announce("Couldn’t render PNG"); return }
            do {
                try await DM.saveFile(name: "Gradient Pour \(width)x\(height).png", data: png)
                announce("PNG saved")
            } catch DMError.cancelled {
            } catch DMError.permissionDenied { announce("Allow file saving first") }
            catch { announce("Save failed. Try a smaller size.") }
        }
    }
}
