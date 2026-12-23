import Foundation
import SwiftUI
import DockMagicKit
import AVFoundation

enum Finish: String, CaseIterable { case mirror = "Mirror", satin = "Satin", bronze = "Bronze" }

struct Settings: Equatable {
    var length = 30.0
    var loss = 20.0
    var finish = Finish.mirror
    var sound = false

    var saved: String? {
        let fields: [String:Any] = ["length":length,"loss":loss,"finish":finish.rawValue,"sound":sound]
        guard let data = try? JSONSerialization.data(withJSONObject:fields) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String?) -> Self {
        guard let raw, let f = try? JSONSerialization.jsonObject(with:Data(raw.utf8)) as? [String:Any] else { return Self() }
        var s = Self()
        if let l = f["length"] as? Double, l.isFinite { s.length = min(40,max(20,l)) }
        if let d = f["loss"] as? Double, d.isFinite { s.loss = min(60,max(10,d)) }
        s.finish = Finish(rawValue:f["finish"] as? String ?? "") ?? .mirror
        if let flag = f["sound"] as? NSNumber, CFGetTypeID(flag) == CFBooleanGetTypeID() { s.sound = flag.boolValue }
        return s
    }
}

struct Pose {
    var count = 1
    var angle = 0.0
    var impacts = 0
    var done = false
    func moves(_ i:Int) -> Bool { angle < 0 ? i < count : i >= 5-count }
}

struct Swing {
    let initial: Pose
    let settings: Settings
    let start: Double
    // Quarter period with the leading finite-amplitude correction.
    func quarter(_ a:Double) -> Double {
        .pi/2 * sqrt(settings.length/981) * (1+a*a/16)
    }
    func pose(_ now:Double) -> Pose {
        var t = max(0,now-start)
        var a = initial.angle
        var hits = 0
        guard a.isFinite, abs(a) <= 1, now.isFinite else { return Pose(done:true) }
        while abs(a) >= 0.009 && hits < 128 {
            let q = quarter(a)
            let duration = hits == 0 ? q : 2*q
            if t < duration {
                let phase = t/q * .pi/2
                return Pose(count:initial.count, angle:a * (hits == 0 ? cos(phase) : sin(phase)), impacts:hits)
            }
            t -= duration
            // Potential energy at the apex is proportional to sin²(angle / 2).
            a = -2*asin(sin(a/2)*sqrt(1-settings.loss/100))
            hits += 1
        }
        return Pose(impacts:hits,done:true)
    }
}

struct Rig {
    let size: CGSize
    let length: Double
    var d: Double { min(size.width/8.8,size.height/3.95) }
    var wire: Double { (size.height-2.04*d)*(0.4+0.015*length) }
    var top: Double { (size.height-wire-0.94*d)/2 }
    var reach: Double { min(size.width/2-3.05*d,wire*0.78) }
    func x(_ i:Int)->Double { size.width/2+Double(i-2)*d }
    func pull(_ origin:Double,_ dx:Double)->Pose {
        guard d>0,wire>0,origin.isFinite,dx.isFinite else { return Pose() }
        let offset = (origin-size.width/2)/d
        let side = abs(offset)<0.5 ? (dx<0 ? -1.0 : 1) : (offset<0 ? -1.0 : 1)
        let n = abs(offset)<0.5 ? 3 : abs(offset)<1.5 ? 2 : 1
        return Pose(count:n,angle:side*asin(min(reach,max(0,side*dx))/wire))
    }
}

@MainActor final class CradleModel: ObservableObject {
    static let shared = CradleModel()
    @Published var prefs = Settings()
    @Published var held = Pose()
    @Published var swing: Swing?
    @Published var issue = ""
    @Published var ready = false
    private var loading = false
    private var saving = false
    private var lastHit = 0
    private var player: AVAudioPlayer?
    private let key = "steel-cradle.preferences"
    func load() async {
        guard !loading,!ready else { return }
        loading = true
        defer { loading = false }
        do {
            let raw = try await DM.storageGet(key)
            prefs = Settings.read(raw)
            ready = true
            issue = ""
        } catch { issue = "Couldn’t read settings." }
    }
    func save() {
        guard !saving,ready else { return }
        saving = true
        Task {
            defer { saving = false }
            repeat {
                let snapshot = prefs
                do {
                    guard let value = snapshot.saved else { throw CocoaError(.coderInvalidValue) }
                    try await DM.storageSet(key,value)
                    issue = ""
                } catch { issue = "Settings haven’t saved."; return }
                if prefs == snapshot { return }
            } while true
        }
    }
    func stop() { held = Pose(); swing = nil }
    func drag(_ rig:Rig,_ origin:Double,_ dx:Double,_ ended:Bool,_ reduce:Bool) {
        swing = nil
        held = rig.pull(origin,dx)
        if ended {
            let initial = held
            held = Pose()
            guard abs(initial.angle)>0.02 else { return }
            if reduce { click(0.45); return }
            lastHit = 0
            swing = Swing(initial:initial,settings:prefs,start:ProcessInfo.processInfo.systemUptime)
        }
    }
    func tick(_ s:Swing,_ p:Pose) {
        guard swing?.start == s.start else { return }
        if p.done { stop(); return }
        if p.impacts > lastHit {
            lastHit = p.impacts
            click(Float(abs(s.initial.angle)*pow(1-s.settings.loss/100,Double(lastHit)/2)))
        }
    }
    func click(_ volume:Float) {
        guard prefs.sound else { return }
        if player == nil, let url = DMResources.url("tick.wav") { player = try? AVAudioPlayer(contentsOf:url) }
        player?.volume = min(1,volume)
        player?.currentTime = 0
        if player?.play() != true { issue = "Click unavailable."; player = nil }
    }
}
