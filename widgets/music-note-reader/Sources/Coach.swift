import DockMagicKit
import SwiftUI

@MainActor
final class Coach: ObservableObject {
    static let shared = Coach()
    @Published var lesson = Lesson(note: .daily(Date()))
    @Published var running = false
    @Published var loaded = false
    @Published var warning: String?
    @Published var response = ""
    @Published var wrong: Int?
    @Published var release: Release?
    var started = Date()
    var reviewing = false
    private var saving: Task<Void,Never>?
    private var clear: Task<Void,Never>?
    private var loading = false
    private let storage = "note-reader-lesson-v1"
    struct Release: Identifiable {
        let id = UUID()
        let pitch: Pitch
        let fraction: Double?
    }
    var active: Bool { !reviewing && (!lesson.timed || running) }

    func open() async {
        resetFeedback()
        reviewing = false
        started = .now
        guard !loaded, !loading else { return }
        loading = true
        defer { loading = false }
        warning = nil
        do {
            if let text = try await DM.storageGet(storage) {
                if let saved = Lesson.restore(text) { lesson = saved }
                else { warning = "Saved scores unreadable"; return }
            }
            loaded = true
            started = .now
        } catch { warning = "Couldn’t load scores" }
    }
    func restartScores() {
        guard warning == "Saved scores unreadable" else { return }
        lesson = Lesson(note: .daily(Date()))
        loaded = true
        warning = nil
        started = .now
        save()
    }
    func save() {
        guard loaded, let text = lesson.encoded else { return }
        let previous = saving
        saving = Task {
            _ = await previous?.value
            do {
                try await DM.storageSet(storage,text)
                if warning == "Scores not saved" { warning = nil }
            } catch { warning = "Scores not saved" }
        }
    }
    func resetFeedback() {
        clear?.cancel()
        response = ""
        release = nil
        wrong = nil
    }
    func tick(_ date: Date = .now) {
        guard loaded, active else { return }
        let slot = lesson.round?.slot
        let skipped = lesson.round?.choice == nil
        let last = lesson.current
        let dt = date.timeIntervalSince(started)
        guard dt > 0 else { return }
        started = date
        lesson.advance(dt)
        if lesson.timed {
            if slot != lesson.round?.slot {
                wrong = nil
                response = skipped ? "Missed " + last.name : ""
                if lesson.round?.done == true { resetFeedback() }
            }
            if lesson.round?.done == true { running = false }
            save()
        }
    }
    func pause() {
        tick()
        running = false
        resetFeedback()
        save()
    }
    func mode(_ timed: Bool) {
        guard timed != lesson.timed else { return }
        pause()
        lesson.timed = timed
        started = .now
        save()
    }
    func select(_ clef: Clef) {
        guard !running, clef != lesson.note.clef else { return }
        resetFeedback()
        lesson.changeClef(clef)
        started = .now
        save()
    }
    func toggle() {
        if running { pause(); return }
        resetFeedback()
        if lesson.round == nil || lesson.round?.done == true {
            lesson.start()
        }
        running = true
        started = .now
        save()
    }
    func play(_ midi: Int) {
        if !Piano.shared.play(midi) { warning = "Audio unavailable" }
        else if warning == "Audio unavailable" { warning = nil }
    }
    func press(_ semitone: Int, reduced: Bool) {
        guard loaded, active else { return }
        tick()
        let pitch = lesson.current
        guard active, !lesson.timed || lesson.round?.choice == nil else { return }
        play(pitch.keyboardMidi(semitone))
        guard let key = Pitch.semitones.firstIndex(of: semitone) else {
            response = "Use the white keys"
            return
        }
        resetFeedback()
        let hit = pitch.index == key
        response = hit ? "Correct · " + pitch.name : "It’s " + pitch.name + (lesson.timed ? "" : " · try again")
        if !hit { wrong = key }
        if hit && !reduced {
            release = Release(pitch:pitch,fraction:lesson.timed ? lesson.round?.fraction : nil)
        }
        lesson.answer(key)
        save()
        clear = Task {
            try? await Task.sleep(for:.milliseconds(860))
            guard !Task.isCancelled else { return }
            release = nil
            if hit && !lesson.timed { response = "" }
        }
    }

    static func example(_ c: PopupContext) -> Coach {
        let m = Coach()
        m.lesson.note = Pitch(clef:.treble,step:3)
        m.loaded = c.previewState != .loading
        if c.previewState == .empty || !m.loaded || c.previewExample == "First progress" { return m }
        for step in Pitch.steps {
            let p = Pitch(clef:.treble,step:step)
            m.lesson.log(p, Double((step+3)*7 % 17+5)/10,step % 4 != 0)
        }
        switch c.previewExample {
        case "Timed","Finished":
            m.lesson.timed = true
            m.lesson.changeClef(.bass)
            m.lesson.note = Pitch(clef:.bass,step:5)
            m.lesson.round = Round(queue:[5,7,1,4,2,-2,8,10,3,6].map { Pitch(clef:.bass,step:$0) })
            m.running = c.previewExample == "Timed"
            if m.running { m.lesson.advance(1.2) }
            else { m.lesson.round = Round(queue:m.lesson.round!.queue,elapsed:30,slot:10,score:8) }
        case "Retry":
            m.lesson.note.step = -2
            m.wrong = 3
            m.lesson.missed = true
            m.response = "It’s C4 · try again"
        case "Correct":
            m.response = "Correct · A4"
            m.release = Release(pitch:m.lesson.note,fraction:nil)
            m.lesson.note.step = 7
        default: break
        }
        return m
    }
}
