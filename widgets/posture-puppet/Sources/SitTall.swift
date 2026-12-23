import DockMagicKit
import SwiftUI
import Combine

struct SitTall: DockWidget {
    let id = "sit-tall", name = "Sit Tall", symbol = "figure.seated.side"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 440,height: 400)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Due","Stretch","Quarter","Half","Shoulder rolls","Neck nods"] }
    func tile(_ c: TileContext) -> some View { PostureTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Sheet(c:c) }
}

func previewFraction(_ example:String?) -> Double {
    switch example {
    case "Due": return 1
    case "Quarter": return 0.25
    case "Half": return 0.5
    default: return 0
    }
}

struct Record: Codable, Equatable {
    var start = Date()
    var minutes = 30
    var alerts = true
    var week = Date()
    var total = 0
    var end: Date { start.addingTimeInterval(Double(minutes)*60) }
    func fraction(_ now: Date) -> Double {
        min(1,max(0,now.timeIntervalSince(start)/(Double(minutes)*60)))
    }
    func count(_ now: Date, _ calendar: Calendar = .current) -> Int {
        calendar.isDate(week,equalTo:now,toGranularity:.weekOfYear) ? total : 0
    }
    mutating func restart(at now:Date, onlyIfDue:Bool) -> Double? {
        guard !onlyIfDue || now >= end else { return nil }
        let bend = fraction(now)
        start = now
        return bend
    }
    mutating func adjustInterval(_ delta:Int) {
        minutes = min(120,max(5,minutes+delta))
    }
    mutating func finish(_ now: Date) {
        total = count(now)+1
        week = now
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ raw:String, now:Date) -> Record {
        guard var r = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              (5...120).contains(r.minutes), (0...100000).contains(r.total) else { return Record(start:now) }
        r.start = min(now,r.start)
        return r
    }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    @Published var r = Record()
    @Published var ready = false
    @Published var denied = false
    @Published var saveError = false
    @Published var lift: Date?
    var initialBend = 0.0
    var loading:Task<Void,Never>?
    var saving:Task<Void,Never>?
    func load() async {
        if let loading { await loading.value; return }
        loading = Task {
            do {
                r = Record.read(try await DM.storageGet("studio") ?? "",now:.now)
                ready = true
                save()
            } catch { saveError = true; loading = nil }
        }
        await loading?.value
    }
    func save(schedule:Bool = true) {
        let previous = saving, value = r
        saving = Task {
            await previous?.value
            do {
                let json = try value.encoded()
                try await DM.storageSet("studio", json)
                saveError = false
            }
            catch { saveError = true }
            guard schedule else { return }
            try? await Task.sleep(for:.milliseconds(350))
            guard value.end == r.end && value.alerts == r.alerts else { return }
            do {
                try await DM.cancelNotification(id:"posture")
                if value.alerts && value.end > Date() {
                    try await DM.scheduleNotification(id:"posture",title:"Sit Tall",body:"Time to sit tall. Tap the mannequin for a stretch.",at:value.end)
                }
                denied = false
            } catch { denied = true }
        }
    }
    func reset(at now:Date = .now, onlyIfDue:Bool = false) {
        guard ready, let bend = r.restart(at:now, onlyIfDue:onlyIfDue) else { return }
        initialBend = bend
        let animationStart = Date()
        lift = animationStart
        Task {
            try? await Task.sleep(for:.seconds(2.4))
            if lift == animationStart { lift = nil }
        }
        save()
    }
}

let ink = Color(red:0.235,green:0.14,blue:0.10)
let paper = Color(red:1,green:0.959,blue:0.869)
let rust = Color(red:0.63,green:0.24,blue:0.105)
let moves = ["Overhead reach","Shoulder rolls","Neck nods","Chest opener","Leg extensions"]
let cues = ["Reach up, then lower your arms.","Circle your shoulders slowly.","Dip your chin, then lift it gently.","Sweep your arms back, then relax.","Straighten one knee at a time."]

struct PostureTile: View {
    let c:TileContext
    @ObservedObject var m = Studio.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:2)) { t in
            let f = c.isPreview ? (previewFraction(c.previewExample)) : m.r.fraction(t.date)
            let shape = RoundedRectangle(cornerRadius:min(c.size.width,c.size.height)*0.21)
            ZStack {
                shape.fill(f >= 1 ? Color(red:1,green:0.73,blue:0.45) : c.isHovered ? .white : paper)
                if !c.isPreview, let lift = m.lift {
                    DMAnimation(c,fps:20) { _ in
                        Sketch(f:m.initialBend,lift:Date().timeIntervalSince(lift))
                    }
                } else { Sketch(f:f) }
                shape.strokeBorder(c.isPopupOpen ? rust : ink.opacity(c.isHovered ? 0.65 : 0.2),lineWidth:c.isPopupOpen ? 2 : 1)
            }
            .clipShape(shape).scaleEffect(c.isPressed ? 0.9 : 0.95)
            .tileValue(f >= 1 ? "Time to sit tall" : "Posture timer")
        }
        .task { if !c.isPreview { await m.load() } }
    }
}
