import SwiftUI
import DockMagicKit
import Combine

private actor Darkroom {
    func open(_ data: Data, archive: Bool, settings: String?) throws -> (Study, Data?) {
        let photo = try archive ? Photo.restore(data) : Photo.decode(data)
        let prefs = Settings.read(settings, id: photo.id)
        return try (Study(photo, prefs), archive ? nil : photo.archive())
    }
    func render(_ last: Study, _ settings: Settings) throws -> Study {
        try Study(last.photo, settings, previous: last)
    }
    func png(_ study: Study) throws -> Data { try Photo.png(study.image) }
}

@MainActor
final class Studio: ObservableObject {
    static let shared = Studio()
    private let room = Darkroom()
    private let imageKey = "squint.photo"
    private let prefsKey = "squint.adjustments"
    @Published private(set) var study: Study?
    @Published private(set) var prefs = Settings()
    @Published var original = false
    @Published var point: CGPoint?
    @Published private(set) var busy: String?
    @Published private(set) var problem: String?
    @Published private(set) var retry = false
    private var loaded = false
    private var rendering = false
    private var writing = false
    private var pending: Settings?

    static let proof = Studio(values: 3)
    static let five = Studio(values: 5)
    static let color = Studio(values: 4, color: true)
    static let empty = Studio()
    static let failed = Studio(error: "That file couldn’t be read. Try a smaller photo or a different format.")
    static let loading = Studio(message: "Preparing photo")
    init(values: Int? = nil, color: Bool = false, message: String? = nil, error: String? = nil) {
        busy = message
        problem = error
        if let values, let p = StillLife.photo {
            prefs.select(values)
            prefs.squint(14)
            original = color
            study = try? Study(p,prefs)
            if values == 5 { point = CGPoint(x: 0.45, y: 0.4) }
        }
    }
    static func model(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> Studio {
        guard preview else { return shared }
        if state == .empty { return empty }
        if state == .failed { return failed }
        if state == .loading { return loading }
        if example == "Five values" { return five }
        if example == "Original" { return color }
        return proof
    }
    func start() {
        guard !loaded else { return }
        loaded = true
        busy = "Restoring study"
        retry = false
        problem = nil
        Task {
            defer { busy = nil }
            do {
                guard let data = try await DM.dataGet(imageKey) else { return }
                let saved = try await DM.storageGet(prefsKey)
                let (current,_) = try await room.open(data,archive:true,settings:saved)
                prefs = current.settings
                study = current
            } catch {
                retry = true
                problem = "Couldn’t restore the study. Retry or choose a replacement."
            }
        }
    }
    func reload() {
        loaded = false
        start()
    }
    func pick() {
        guard busy == nil else { return }
        busy = "Choosing photo"
        Task {
            defer { busy = nil }
            do {
                let file = try await DM.pickFile()
                busy = "Preparing photo"
                let (next, data) = try await room.open(file.data,archive:false,settings:nil)
                guard let data else { throw StudyError.encode }
                try await DM.dataSet(imageKey, data)
                problem = nil
                retry = false
                original = false
                point = nil
                prefs = next.settings
                study = next
                persist()
            } catch DMError.cancelled {
                return
            } catch DMError.permissionDenied {
                problem = "Allow access to the photo you choose, then try again."
            } catch is StudyError {
                problem = "That file couldn’t be read. Try a smaller photo or a different format."
            } catch {
                problem = "Couldn’t open or keep this photo. Try a smaller image."
            }
        }
    }
    func export() {
        guard let study, busy == nil, study.settings == prefs else { return }
        busy = "Saving PNG"
        problem = nil
        Task {
            defer { busy = nil }
            do {
                let data = try await room.png(study)
                try await DM.saveFile(name: "Value Squint.png", data: data)
            } catch DMError.cancelled {
                return
            } catch {
                problem = "Couldn’t save the PNG. Check file access and try again."
            }
        }
    }
    func adjust(_ change: (inout Settings) -> Void) {
        guard study != nil, busy == nil else { return }
        var next = prefs
        change(&next)
        if next.flipped == prefs.flipped { original = false }
        if next == prefs { return }
        prefs = next
        problem = nil
        persist()
        guard !rendering else { return }
        rendering = true
        Task {
            defer { rendering = false }
            while let last = study, last.settings != prefs {
                do {
                    let result = try await room.render(last,prefs)
                    if study?.photo.id == last.photo.id { study = result }
                } catch {
                    if study?.photo.id == last.photo.id {
                        prefs = last.settings
                        persist()
                        problem = "Couldn’t make that change. Try again."
                    }
                    return
                }
            }
        }
    }
    // Serialize writes and collapse drag events that arrive during a save.
    private func persist() {
        pending = prefs
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let next = pending {
                pending = nil
                do { try await DM.storageSet(prefsKey, next.encode()) }
                catch { problem = "Changes are visible but couldn’t be saved locally." }
            }
        }
    }
}
