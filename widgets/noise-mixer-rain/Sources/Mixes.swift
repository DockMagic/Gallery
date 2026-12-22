import AVFoundation
import Combine
import DockMagicKit
import Foundation

struct Favorite: Codable, Equatable {
    var name: String
    var levels: [Int]
}

struct MixSettings: Codable, Equatable {
    var levels = [65, 38, 22, 10, 18]
    var favorites = [Favorite]()
    var draft = ""
    var end: Date?
    var gains: SIMD8<Float> {
        var g = SIMD8<Float>.zero
        for i in 0..<5 { g[i] = Float(levels[i]) / 100 }
        return g
    }
    static func clean(_ raw: String) -> String {
        String(raw.prefix(32)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    func find(_ name: String) -> Int? {
        favorites.firstIndex { $0.name.caseInsensitiveCompare(Self.clean(name)) == .orderedSame }
    }
    var matching: String? { favorites.first { $0.levels == levels }?.name }
    mutating func save() {
        let name = Self.clean(draft)
        guard !name.isEmpty else { return }
        if let index = find(name) { favorites.remove(at: index) }
        favorites.insert(.init(name: name, levels: levels), at: 0)
        draft = ""
    }
    static func fade(until end: Date?, now: Date) -> Float {
        guard let end else { return 1 }
        return Float(min(1, max(0, end.timeIntervalSince(now) / 5)))
    }
    static func remaining(until end: Date, now: Date) -> String {
        let seconds = Int(min(86400, max(0, ceil(end.timeIntervalSince(now)))))
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds/3600, seconds/60%60, seconds%60)
        }
        return String(format: "%d:%02d", seconds/60, seconds%60)
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func decode(_ string: String?, now: Date) throws -> Self {
        guard let string else { return Self() }
        var mix = try JSONDecoder().decode(Self.self, from: Data(string.utf8))
        func valid(_ levels: [Int]) -> Bool {
            levels.count == 5 && levels.allSatisfy { (0...100).contains($0) }
        }
        guard valid(mix.levels), mix.favorites.allSatisfy({
            valid($0.levels) && !clean($0.name).isEmpty
        }) else { throw CocoaError(.coderReadCorrupt) }
        if let end = mix.end, end <= now || end.timeIntervalSince(now) > 86400 { mix.end = nil }
        return mix
    }
}

@MainActor final class Mixer: ObservableObject {
    static let shared = Mixer()
    @Published private(set) var settings = MixSettings()
    @Published private(set) var playing = false
    @Published private(set) var ready = false
    @Published var message: String?
    private var subscriptions = Set<AnyCancellable>()
    private var configuration: AnyCancellable?
    private var audio: MixerAudio?
    var meters: MeterReading { audio?.meters ?? .init() }
    private var alarm: Task<Void, Never>?
    private var writing = false
    private var dirty = false
    private var loading = false
    private let key = "cafe-mixer.settings.v1"
    private init() {
        DM.tileActions.filter { $0.widget == "cafe-mixer" && $0.action == "transport" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.toggle() }.store(in: &subscriptions)
        DM.removals.filter { $0 == "cafe-mixer" }
            .receive(on: RunLoop.main).sink { [weak self] _ in
                self?.pause()
                self?.sleep(nil)
            }.store(in: &subscriptions)
    }
    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            settings = try MixSettings.decode(try await DM.storageGet(key), now: Date())
            ready = true
            message = nil
            scheduleEnd()
        } catch {
            message = "Couldn’t read saved mixes. Retry"
        }
    }
    func edit(_ change: (inout MixSettings) -> Void) {
        guard ready else { return }
        var next = settings
        change(&next)
        guard next != settings else { return }
        settings = next
        audio?.update(next)
        persist()
    }
    func persist() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                try? await Task.sleep(for: .milliseconds(120))
                dirty = false
                do {
                    let value = try settings.encoded()
                    guard value.utf8.count < 512000 else { throw CocoaError(.fileWriteOutOfSpace) }
                    try await DM.storageSet(key, value)
                } catch {
                    message = "Changes unsaved. Retry"
                }
            }
        }
    }
    func toggle() {
        guard ready else { return }
        if playing { pause(); return }
        if let end = settings.end, end <= Date() { sleep(nil) }
        if audio == nil {
            let unit = MixerAudio()
            audio = unit
            configuration = NotificationCenter.default.publisher(for: .AVAudioEngineConfigurationChange, object: unit.engine)
                .receive(on: RunLoop.main).sink { [weak self] _ in
                    guard let self, self.playing else { return }
                    self.pause()
                    self.configuration = nil
                    self.audio = nil
                    self.message = "Output changed. Press play to resume."
                }
        }
        guard let audio else { return }
        do {
            audio.update(settings)
            try audio.start()
            playing = true
            if message?.contains("Retry") != true { message = nil }
        } catch {
            audio.stop()
            configuration = nil
            self.audio = nil
            message = "No audio output. Press play to retry."
        }
    }
    private func pause() {
        if playing { audio?.stop() }
        playing = false
    }
    func sleep(_ minutes: Int?) {
        edit { $0.end = minutes.map { Date().addingTimeInterval(Double($0) * 60) } }
        scheduleEnd()
    }
    private func scheduleEnd() {
        alarm?.cancel()
        guard let end = settings.end else { return }
        alarm = Task {
            while end > Date() {
                do { try await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)), clock: .continuous) }
                catch { return }
            }
            guard !Task.isCancelled, settings.end == end else { return }
            pause()
            edit { $0.end = nil }
        }
    }
}
