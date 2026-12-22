import SwiftUI
import DockMagicKit
import Combine
import AVFoundation

struct Recipe: Codable, Equatable {
    var name: String
    var seconds: Int
    static let defaults = [Recipe(name:"Soft",seconds:360), Recipe(name:"Medium",seconds:480),
                           Recipe(name:"Hard",seconds:660), Recipe(name:"Tea",seconds:180), Recipe(name:"Pasta",seconds:600)]
    static func time(_ seconds: Int) -> String {
        String(format:"%d:%02d", seconds / 60, seconds % 60)
    }
    static func wind(_ seconds: Int, delta: Double) -> Int {
        let angle = atan2(sin(delta),cos(delta))
        return min(3600,max(5,seconds + Int((angle * 360 / Double.pi).rounded()) * 5))
    }
}

struct Kitchen: Codable, Equatable {
    var selected = Recipe.defaults[0]
    var last = Recipe.defaults[0]
    var custom: [Recipe] = []
    var draft = ""
    var end: Date?
    var paused: Double?
    var done = false
    var running: Bool { end != nil }
    var editable: Bool { !running && paused == nil && !done }
    func remaining(_ now: Date) -> Int {
        if done { return 0 }
        let left = end?.timeIntervalSince(now) ?? paused ?? Double(selected.seconds)
        return Int(ceil(max(0,min(Double(selected.seconds),left))))
    }
    mutating func toggle(_ now: Date, quick: Bool = false) {
        if done { reset(); return }
        if let deadline = end {
            end = nil
            paused = max(0,deadline.timeIntervalSince(now))
            if paused == 0 { reset() }
        } else {
            if quick && paused == nil { selected = last }
            last = selected
            end = now.addingTimeInterval(paused ?? Double(selected.seconds))
            paused = nil
        }
    }
    mutating func reset() { end = nil; paused = nil; done = false }
    mutating func adjust(_ seconds: Int) {
        guard editable else { return }
        selected = Recipe(name:"Custom",seconds:min(3600,max(5,seconds)))
    }
    var clean: String { draft.trimmingCharacters(in:.whitespacesAndNewlines) }
    var duplicate: Bool { (Recipe.defaults + custom).contains { $0.name.lowercased() == clean.lowercased() } }
    mutating func saveRecipe() {
        guard editable, !clean.isEmpty, !duplicate else { return }
        selected.name = clean
        custom.insert(selected, at:0)
        draft = ""
    }
    static func preview(_ example: String?) -> Kitchen {
        var k = Kitchen()
        k.selected = Recipe.defaults[1]
        k.last = k.selected
        if example == "Ready" { k.done = true }
        else if example == "Cooking" { k.end = Date().addingTimeInterval(222) }
        else if example == "Paused" { k.paused = 352 }
        else if example == "Named" { k.draft = "Sourdough"; k.custom = [Recipe(name:"Oats",seconds:270)] }
        return k
    }
}

@MainActor final class EggClock: ObservableObject {
    static let shared = EggClock()
    @Published var state = Kitchen() { didSet { changed(oldValue) } }
    @Published var ringing = false
    @Published var alertsOff = false
    @Published var storageError = false
    @Published var loaded = false
    private var loading = false
    private var bag = Set<AnyCancellable>()
    private var alarm: Task<Void,Never>?
    private var writes: Task<Void,Never>?
    private var notifications: Task<Void,Never>?
    private var player: AVAudioPlayer?
    private let key = "egg-timer"
    init() {
        DM.tileActions.receive(on:RunLoop.main).sink { [weak self] event in
            guard let self, event.widget == key, loaded else { return }
            state.toggle(.now,quick:true)
        }.store(in:&bag)
        DM.removals.receive(on:RunLoop.main).sink { [weak self] id in
            guard let self, id == key else { return }
            state.reset()
            player?.stop()
        }.store(in:&bag)
    }
    func load() async {
        guard !loading else { return }
        loading = true
        do {
            if let saved = try await DM.storageGet(key) {
                state = try JSONDecoder().decode(Kitchen.self,from:Data(saved.utf8))
            }
        } catch { storageError = true }
        if let url = DMResources.url("Bell.wav") { player = try? AVAudioPlayer(contentsOf:url) }
        loaded = true
        arm()
    }
    func changed(_ old: Kitchen) {
        guard loaded else { return }
        let snapshot = state
        writes = Task { [previous = writes] in
            await previous?.value
            do {
                let data = try JSONEncoder().encode(snapshot)
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                storageError = false
            } catch { storageError = true }
        }
        if old.end != state.end || old.done != state.done {
            if !state.done { arm() }
            if !state.done {
                notifications = Task { [previous = notifications] in
                    await previous?.value
                    do {
                        if let date = snapshot.end {
                            try await DM.scheduleNotification(id:key,title:"Egg Timer",body:"\(snapshot.selected.name) is ready!",at:date)
                            alertsOff = false
                        } else { try await DM.cancelNotification(id:key) }
                    } catch { alertsOff = true }
                }
            }
        }
    }
    private func arm() {
        alarm?.cancel()
        player?.stop()
        ringing = false
        guard let date = state.end else { return }
        let delay = date.timeIntervalSinceNow
        alarm = Task {
            if delay > 0 { try? await Task.sleep(for:.seconds(delay)) }
            guard !Task.isCancelled, state.end == date else { return }
            var finished = state
            finished.end = nil
            finished.done = true
            state = finished
            if delay > 0 && date.timeIntervalSinceNow > -10 {
                player?.currentTime = 0
                player?.play()
                ringing = true
                try? await Task.sleep(for:.seconds(4))
                if !Task.isCancelled { ringing = false }
            }
        }
    }
}
