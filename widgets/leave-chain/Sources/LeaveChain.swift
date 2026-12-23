import Foundation
import SwiftUI
import Combine
import DockMagicKit

// MARK: - Rules

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var goodName: Bool { !clean.isEmpty && utf8.count <= 200 && !contains(where: \.isNewline) }
    func whole(_ range: ClosedRange<Int>) -> Int? {
        let raw = clean
        guard !raw.isEmpty, raw.allSatisfy(\.isNumber), let n = Int(raw), range.contains(n) else { return nil }
        return n
    }
}

enum Clock {
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }
    static func minute(_ date: Date) -> Date {
        cal.dateInterval(of: .minute, for: date)?.start ?? date
    }
    static func time(_ date: Date) -> String {
        let c = cal.dateComponents([.hour,.minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    static func label(_ date: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = cal
        f.dateFormat = format
        return f.string(from: date)
    }
    static func day(_ date: Date, _ now: Date) -> String {
        let c = cal
        let d = c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: date)).day
        switch d {
        case 0: return "Today"
        case -1: return "Yesterday"
        case 1: return "Tomorrow"
        default: return label(date, c.isDate(date, equalTo: now, toGranularity: .year) ? "MMM d" : "MMM d yyyy")
        }
    }
    static func minutes(_ a: Date, since b: Date) -> Int {
        let span = minute(a).timeIntervalSince(minute(b)) / 60
        return span.isFinite ? Int(min(999999999, max(-999999999, span))) : 0
    }
    static func span(_ m: Int) -> String {
        if m < 60 { return "\(max(0,m)) min" }
        if m >= 1440 {
            let days = m / 1440
            return days == 1 ? "1 day" : "\(days) days"
        }
        return "\(m/60) hr" + (m%60 == 0 ? "" : " \(m%60) min")
    }
    static func countdown(_ m: Int) -> String {
        if m == 0 { return "Leave now" }
        if m < 0 { return span(-max(-999999999, m)) + " late" }
        if m >= 1440 {
            let hours = m % 1440 / 60
            return "In " + span(m) + (hours == 0 ? "" : " \(hours) hr")
        }
        return "In " + span(m)
    }
    static func pace(_ m: Int) -> String {
        m == 0 ? "On time" : m > 0 ? "\(span(m)) ahead" : "\(span(-max(-999999999,m))) behind"
    }
    static func valid(_ date: Date) -> Bool {
        (-2208988800 ... 7258118400).contains(date.timeIntervalSince1970)
    }
}

struct Leg: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var minutes: Int
    var buffer: Int
    var color: Int
    var reached: Date?
    var valid: Bool {
        name.goodName && (1...1440).contains(minutes) && (0...500).contains(buffer)
            && (0...5).contains(color) && (reached.map(Clock.valid) ?? true)
    }
    var hundredths: Int { valid ? minutes * (100 + buffer) : 0 }
}

struct Chain: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var arrival: Date
    var legs = [Leg]()
    var pending: [Leg] { legs.filter { $0.reached == nil } }
    var finished: Bool { !legs.isEmpty && pending.isEmpty }
    var total: Int { (legs.reduce(0) { $0 + $1.hundredths } + 99) / 100 }
    var leave: Date { Clock.minute(arrival).addingTimeInterval(-60 * Double(total)) }
    func isOver(at now: Date) -> Bool {
        !legs.isEmpty && (finished || now.timeIntervalSince(arrival) >= 3600)
    }
    mutating func restart(at date: Date) {
        arrival = date
        for i in legs.indices { legs[i].reached = nil }
    }
    // Choose by arrival day, allowing for an overnight leg or a skipped local hour.
    func nextArrivals(after now: Date) -> [Date] {
        let cal = Clock.cal
        let earliest = now.addingTimeInterval(Double(total) * 60)
        let time = cal.dateComponents([.hour,.minute], from: arrival)
        var choices = [Date]()
        for offset in 0...3 {
            guard let day = cal.date(byAdding:.day,value:offset,to:cal.startOfDay(for:earliest)),
                  let date = cal.date(bySettingHour:time.hour ?? 0,minute:time.minute ?? 0,
                                      second:0,of:day,matchingPolicy:.strict),
                  cal.isDate(date,inSameDayAs:day), Clock.valid(date), date > earliest else { continue }
            choices.append(date)
            if choices.count == 2 || !cal.isDate(date,inSameDayAs:now) { break }
        }
        return choices
    }
    func due(_ leg: Leg) -> Date {
        guard let i = legs.firstIndex(where: { $0.id == leg.id }) else { return arrival }
        let rest = legs.dropFirst(i + 1).reduce(0) { $0 + $1.hundredths }
        return Clock.minute(arrival).addingTimeInterval(-60 * Double((rest + 99) / 100))
    }
    var latest: Date? { legs.compactMap(\.reached).max() }
    var comparison: String? {
        guard let last = latest, let leg = legs.last(where: { $0.reached == last }) else { return nil }
        return Clock.pace(Clock.minutes(due(leg), since: last))
    }
    var valid: Bool {
        name.goodName && Clock.valid(arrival) && legs.allSatisfy(\.valid)
            && Set(legs.map(\.id)).count == legs.count
    }
    mutating func move(_ id: UUID, to i: Int) {
        guard let from = legs.firstIndex(where: { $0.id == id }), legs.indices.contains(i) else { return }
        let leg = legs.remove(at: from)
        legs.insert(leg, at: i)
    }
}

struct Draft: Codable, Equatable {
    enum Kind: String, Codable { case chain, leg }
    var kind: Kind
    var editing: UUID?
    var name = ""
    var arrival = Clock.minute(Date().addingTimeInterval(3600))
    var minutes = ""
    var percent = "0"
    var error: String? {
        if !name.goodName { return "Enter a name of up to 200 bytes on one line." }
        if kind == .leg {
            if minutes.whole(1...1440) == nil { return "Enter 1 to 1,440 whole minutes." }
            if percent.whole(0...500) == nil { return "Use a whole buffer percentage from 0 to 500." }
        }
        return nil
    }
}

struct Book: Codable, Equatable {
    var version: Int? = 2
    var chains = [Chain]()
    var selected: UUID?
    var reminders: Bool? = true
    var draft: Draft?
    var active: Chain? {
        get { chains.first { $0.id == selected } }
        set {
            if let newValue, let i = chains.firstIndex(where: { $0.id == newValue.id }) {
                chains[i] = newValue
            }
        }
    }
    var alarms: [Alarm] {
        guard reminders != false else { return [] }
        return chains.compactMap { trip in
            guard !trip.legs.isEmpty, trip.latest == nil else { return nil }
            return Alarm(chain:trip.id,date:trip.leave,name:trip.name)
        }
    }
    mutating func repeatActive(at date: Date, now: Date) {
        guard var trip = active, trip.isOver(at:now), trip.nextArrivals(after:now).contains(date) else { return }
        trip.restart(at:date)
        active = trip
    }
    mutating func commit() {
        guard let d = draft, d.error == nil else { return }
        switch d.kind {
        case .chain:
            if let id = d.editing {
                guard var trip = active, trip.id == id else { return }
                trip.name = d.name.clean
                if trip.arrival != d.arrival {
                    trip.restart(at:d.arrival)
                }
                active = trip
            } else {
                let trip = Chain(name: d.name.clean, arrival: d.arrival)
                chains.append(trip)
                selected = trip.id
            }
        case .leg:
            guard var trip = active, let m = d.minutes.whole(1...1440), let p = d.percent.whole(0...500) else { return }
            if let id = d.editing {
                guard let i = trip.legs.firstIndex(where: { $0.id == id }) else { return }
                trip.legs[i].name = d.name.clean
                trip.legs[i].minutes = m
                trip.legs[i].buffer = p
            } else {
                let color = ((trip.legs.last?.color ?? -1) + 1) % 6
                trip.legs.append(Leg(name: d.name.clean, minutes: m, buffer: p, color: color))
            }
            active = trip
        }
        draft = nil
    }
    var valid: Bool {
        (1...2).contains(version ?? 1) && chains.allSatisfy(\.valid)
            && Set(chains.map(\.id)).count == chains.count
            && (chains.isEmpty ? selected == nil : active != nil)
            && (draft.map { Clock.valid($0.arrival) } ?? true)
    }
    enum Issue: Error { case damaged, full }
    func saved() throws -> String {
        guard valid else { throw Issue.damaged }
        let data = try JSONEncoder().encode(self)
        guard data.count < 490000 else { throw Issue.full }
        return String(decoding: data, as: UTF8.self)
    }
    static func read(_ raw: String?) throws -> Book {
        guard let raw else { return Book() }
        var book = try JSONDecoder().decode(Book.self, from: Data(raw.utf8))
        if book.version == nil || book.version == 1 {
            book.selected = book.selected ?? book.chains.first?.id
            book.reminders = book.reminders ?? true
            book.version = 2
        }
        guard book.valid else { throw Issue.damaged }
        return book
    }
}

struct Alarm: Equatable, Identifiable {
    let chain: UUID
    var id: String { "leave-" + chain.uuidString }
    var date: Date
    var name: String
}

struct AlarmPlan {
    static let horizon: TimeInterval = 30 * 86400
    let wanted: [Alarm]
    let waiting: Int
    let revisit: Date?

    init(_ alarms: [Alarm], now: Date) {
        let future = alarms.filter { $0.date > now }.sorted {
            $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date
        }
        wanted = Array(future.prefix(40).prefix { $0.date.timeIntervalSince(now) <= Self.horizon })
        waiting = future.count - wanted.count
        if let next = future.dropFirst(wanted.count).first {
            let entersWindow = next.date.addingTimeInterval(-Self.horizon)
            revisit = wanted.count == 40 ? max(wanted.first?.date ?? now, entersWindow) : entersWindow
        } else {
            revisit = nil
        }
    }
    var ids: Set<String> { Set(wanted.map(\.id)) }
    func cancellations(known: Set<String>) -> [String] {
        known.subtracting(ids).sorted()
    }
    func additions(scheduled: [String:Alarm]) -> [Alarm] {
        wanted.filter { scheduled[$0.id] != $0 }
    }
}

struct Archive {
    private(set) var ready = false
    mutating func open(_ raw: String?) throws -> Book {
        ready = false
        let book = try Book.read(raw)
        ready = true
        return book
    }
    func encode(_ book: Book) throws -> String {
        guard ready else { throw Book.Issue.damaged }
        return try book.saved()
    }
}

// MARK: - Store

enum Phase { case loading, failed, ready }

final class Store: ObservableObject {
    static let shared = Store()
    @Published private(set) var phase = Phase.loading
    @Published private(set) var book = Book()
    @Published var saveIssue = ""
    @Published var warning = ""
    private var archive = Archive()
    private var writing = false
    private var pending: String?
    private var waking = false
    private var alarmTask: Task<Void,Never>?
    private var bag = Set<AnyCancellable>()
    private let key = "leave-chain"
    private var scheduled: [String:Alarm] = [:]
    // Remember IDs through deletion and interrupted updates. The old single alert
    // is retired on the first reconciliation after upgrading.
    private let alarmKey = "leave-chain-notification-ids"
    private var knownIDs: Set<String>?
    private var removed = false

    private init() {
        Task { await load() }
        DM.removals.filter { $0 == "leave-chain" }.receive(on: RunLoop.main)
            .sink { _ in
                Task { @MainActor in
                    let model = Store.shared
                    model.removed = true
                    model.schedule()
                }
            }.store(in: &bag)
    }
    @MainActor func load() async {
        guard !waking, !archive.ready else { return }
        waking = true
        phase = .loading
        defer { waking = false }
        do {
            let raw = try await DM.storageGet(key)
            book = try archive.open(raw)
            phase = .ready
            schedule()
        } catch { phase = .failed }
    }
    @MainActor func update(_ edit: (inout Book) -> Void) {
        guard archive.ready else { return }
        var next = book
        edit(&next)
        guard next != book else { return }
        do {
            pending = try archive.encode(next)
            let reschedule = next.reminders != book.reminders ||
                (next.chains != book.chains && next.alarms != book.alarms)
            book = next
            saveIssue = ""
            flush()
            if reschedule { schedule() }
        } catch {
            saveIssue = "Change skipped. Shorten the entry or remove an old chain."
        }
    }
    @MainActor func flush() {
        guard !writing, archive.ready else { return }
        writing = true
        Task {
            defer { writing = false }
            while let raw = pending {
                pending = nil
                do {
                    try await DM.storageSet(key,raw)
                } catch {
                    if pending == nil { pending = raw }
                    saveIssue = "Changes unsaved. Tap to retry."
                    break
                }
            }
        }
    }
    @MainActor func schedule() {
        guard archive.ready else { return }
        let old = alarmTask
        old?.cancel()
        alarmTask = Task {
            await old?.value
            guard !Task.isCancelled else { return }
            do {
                if knownIDs == nil {
                    let raw = try await DM.storageGet(alarmKey)
                    knownIDs = Set((raw ?? "leave-chain-alert").split(separator:",").map(String.init))
                }
                try await reconcile()
            } catch {
                guard !Task.isCancelled else { return }
                warning = "Couldn’t update alerts"
            }
        }
    }
    @MainActor private func reconcile() async throws {
        while !Task.isCancelled {
            let plan = AlarmPlan(removed ? [] : book.alarms, now:Date())
            guard var known = knownIDs else { return }
            var failed = false
            var limited = false
            for id in plan.cancellations(known:known) {
                try Task.checkCancellation()
                do {
                    try await DM.cancelNotification(id:id)
                    known.remove(id)
                    scheduled[id] = nil
                } catch DMError.tooMany { limited = true }
                catch { failed = true }
            }
            try Task.checkCancellation()
            known.formUnion(plan.ids)
            if known != knownIDs {
                try await DM.storageSet(alarmKey,known.sorted().joined(separator:","))
                knownIDs = known
            }
            for alarm in plan.additions(scheduled:scheduled) {
                try Task.checkCancellation()
                guard alarm.date > Date() else { continue }
                do {
                    try await DM.scheduleNotification(id:alarm.id,title:"Leave Chain",
                        body:"Time to leave for \(alarm.name).",at:alarm.date)
                    scheduled[alarm.id] = alarm
                } catch {
                    // Never leave an obsolete departure armed after an edit fails.
                    if scheduled[alarm.id] != nil {
                        try? await DM.cancelNotification(id:alarm.id)
                        scheduled[alarm.id] = nil
                    }
                    if case DMError.tooMany = error { limited = true; break }
                    failed = true
                }
            }
            try Task.checkCancellation()
            if failed { warning = "Some alerts couldn’t update • Check access" }
            else if limited { warning = "Alert limit reached • Retrying in a minute" }
            else if plan.waiting > 0 { warning = "\(plan.waiting) waiting for a free slot or the 30-day window" }
            else { warning = "" }
            // Wake only for an outstanding reminder or a rate-limit retry.
            guard let next = limited ? Date().addingTimeInterval(61) : plan.revisit else { return }
            try await Task.sleep(for:.seconds(max(1,next.timeIntervalSinceNow)))
        }
    }
}

struct Face {
    var phase: Phase
    var book: Book
    var now: Date
    var trip: Chain? { book.active }
    var delta: Int { trip.map { Clock.minutes($0.leave, since: now) } ?? 0 }
    var over: Bool { trip?.isOver(at:now) == true }
    var urgent: Bool { !over && delta <= 5 && trip?.latest == nil && trip?.legs.isEmpty == false }
    func departureDay(short: Bool) -> String? {
        guard let trip, !over, !trip.legs.isEmpty else { return nil }
        let departure = trip.leave
        let cal = Clock.cal
        guard !cal.isDate(departure,inSameDayAs:now) else { return nil }
        let days = cal.dateComponents([.day],from:cal.startOfDay(for:now),to:cal.startOfDay(for:departure)).day ?? 0
        if abs(days) >= 7 { return Clock.label(departure,"MMM d") }
        if short { return Clock.label(departure,"EEE") }
        let day = Clock.day(departure,now)
        if day == "Tomorrow" || day == "Yesterday" { return day }
        return Clock.label(departure,"EEE")
    }
    var status: String {
        guard let t = trip, !t.legs.isEmpty else { return "" }
        if over { return "Set next time" }
        return t.comparison ?? Clock.countdown(delta)
    }
    static func sample(_ state: PreviewState?, _ example: String?) -> Face {
        if state == .loading || state == .failed || state == .empty {
            return Face(phase: state == .loading ? .loading : state == .failed ? .failed : .ready, book: Book(), now: Date())
        }
        let date = Clock.cal.date(from: DateComponents(year: 2027, month: 4, day: 29, hour: 9)) ?? Date()
        var t = Chain(name: "Office", arrival: date, legs: [
            Leg(name: "Shoes and keys", minutes: 5, buffer: 10, color: 0),
            Leg(name: "Walk to station", minutes: 7, buffer: 20, color: 1),
            Leg(name: "Train", minutes: 24, buffer: 10, color: 2),
            Leg(name: "Walk to office", minutes: 6, buffer: 25, color: 3)
        ])
        var now = t.leave.addingTimeInterval(-1080)
        if example == nil { now = t.leave.addingTimeInterval(-21*86400) }
        if example == "47 hours" { now = t.leave.addingTimeInterval(-47*3600) }
        if example == "Previous trip" { now = date.addingTimeInterval(22*3600) }
        if example == "Late" { now = t.leave.addingTimeInterval(120) }
        if example == "Finished" {
            now = date.addingTimeInterval(60)
            for i in t.legs.indices { t.legs[i].reached = t.due(t.legs[i]) }
        }
        if example == "Long trip" {
            for i in 0..<11 {
                t.legs.append(Leg(name:"Connection \(i+1)",minutes:i+1,buffer:15,color:(4+i)%6))
            }
            now = t.leave.addingTimeInterval(-7500)
        }
        var b = Book(chains: [t], selected: t.id)
        if example == nil {
            b.chains.append(Chain(name:"Airport", arrival:date.addingTimeInterval(14400),legs:[
                Leg(name:"Train",minutes:35,buffer:20,color:2)
            ]))
        }
        if example == "Editing" { b.draft = Draft(kind:.leg,name:"Walk from car park",minutes:"10",percent:"15") }
        if example == "Picker" { b.draft = Draft(kind: .chain, editing: t.id, name: t.name, arrival: date) }
        return Face(phase: .ready, book: b, now: now)
    }
}

// Wake once at the next minute boundary only while a time is on display.
struct MinuteClock: ViewModifier {
    @Binding var now: Date
    let running: Bool
    func body(content: Content) -> some View {
        content.task(id: running) {
            guard running else { return }
            while !Task.isCancelled {
                now = Date()
                let seconds = 60.04 - now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                do { try await Task.sleep(for: .seconds(seconds)) } catch { break }
            }
        }
    }
}

// MARK: - Paper

extension Color {
    init(rgb v: Int) {
        self.init(red: Double((v>>16)&255)/255, green: Double((v>>8)&255)/255, blue: Double(v&255)/255)
    }
    static let ink = Color(rgb: 0x39231e)
    static let sheet = Color(rgb: 0xfff1cf)
    static let rust = Color(rgb: 0xa33221)
    static let pine = Color(rgb: 0x145552)
}
let papers = [0xff6250,0x39cabe,0xffbe35,0x9c94ff,0xabe264,0xf08bb6]

struct Desk: View {
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let bounds = Path(CGRect(origin:.zero,size:s))
            g.fill(bounds, with:.linearGradient(Gradient(colors:[Color(rgb:0x995331),Color(rgb:0x71371f),Color(rgb:0x492318)]),startPoint:.zero,endPoint:CGPoint(x:w*0.35,y:h)))
            for i in 0..<Int(h/2+5) {
                let t = CGFloat(i)
                var p = Path()
                for j in 0...32 {
                    let x = CGFloat(j)*w/32
                    let baseline: CGFloat = t*2 - 4 + sin(t*37)*1.3
                    let y: CGFloat = baseline + sin(x/46+t*0.16)*2 + cos(x/21+t*0.07)
                    let point = CGPoint(x:x,y:y)
                    if j == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                g.stroke(p,with:.color((i%3 == 0 ? Color.sheet : .black).opacity(0.035+0.035*abs(sin(Double(i)*71.0)))),lineWidth:i%5 == 0 ? 1.7 : 0.7)
            }
            g.fill(bounds,with:.radialGradient(Gradient(colors:[.clear,.black.opacity(0.26)]), center:CGPoint(x:w*0.48,y:h*0.42),startRadius:w*0.22,endRadius:max(w,h)*0.85))
        }.allowsHitTesting(false)
    }
}

// The two walls of a loop are painted in separate passes across the entire chain.
// Each wall is a curved ribbon with its own lit cut edge and darker underside.
struct Ribbon: View, Animatable {
    var front: Bool
    var hue: Int
    var width: CGFloat
    var height: CGFloat
    var tilt: Double
    var rip: CGFloat = 0
    var large: Bool
    var animatableData: AnimatablePair<CGFloat,AnimatablePair<CGFloat, AnimatablePair<Double,CGFloat>>> {
        get { .init(width,.init(height,.init(tilt,rip))) }
        set { width = newValue.first; height = newValue.second.first; tilt = newValue.second.second.first; rip = newValue.second.second.second }
    }
    var body: some View {
        Canvas { ctx,size in draw(&ctx,size) }
    }
    func draw(_ context: inout GraphicsContext, _ size: CGSize) {
            var ctx = context
            let w = width, h = height
            let a = w/2, b = h * 0.32, thickness = h*0.36
            let color = Color(rgb: papers.indices.contains(hue) ? papers[hue] : papers[0])
            let dir: CGFloat = front ? 1 : -1
            func arc(_ p: inout Path,_ y: CGFloat,_ sign: CGFloat) {
                p.addCurve(to:CGPoint(x:0,y:y+dir*b),control1:CGPoint(x:-sign*a,y:y+dir*b*0.58),control2:CGPoint(x:-sign*a*0.6,y:y+dir*b))
                p.addCurve(to:CGPoint(x:sign*a,y:y),control1:CGPoint(x:sign*a*0.6,y:y+dir*b),control2:CGPoint(x:sign*a,y:y+dir*b*0.58))
            }
            var ribbon = Path()
            ribbon.move(to:CGPoint(x:-a,y:-thickness/2))
            arc(&ribbon,-thickness/2,1)
            let lip = ribbon
            ribbon.addLine(to:CGPoint(x:a,y:thickness/2))
            arc(&ribbon,thickness/2,-1)
            ribbon.closeSubpath()
            ctx.translateBy(x:size.width/2,y:size.height/2)
            let f: CGFloat = max(0,min(1,(rip-0.4)/0.6))
            let parts: [CGFloat] = rip > 0 ? [-1,1] : [0]
            for half in parts {
                var g = ctx
                let drop: CGFloat = large ? 60 : max(8,h*0.75)
                g.translateBy(x:half*w*0.32*f,y:drop*f*f)
                g.rotate(by:.degrees(tilt+Double(35*half*f)))
                if half != 0 {
                    var mask = Path()
                    mask.move(to:CGPoint(x:half*w,y:-h))
                    let cut = min(1,rip/0.4)
                    for k in 0...32 {
                        let y = h*(CGFloat(k)/16-1)
                        let crack = max(0,min(1,(cut - CGFloat(k-7)/18)*8))
                        let tooth: CGFloat = k%2 == 0 ? -0.023 : 0.024
                        let noise: CGFloat = 0.016*sin(CGFloat(k)*5)
                        let x: CGFloat = w*(tooth + noise + half*0.055*crack)
                        mask.addLine(to:CGPoint(x:x,y:y))
                    }
                    mask.addLine(to:CGPoint(x:half*w,y:h))
                    mask.closeSubpath()
                    g.clip(to:mask)
                    g.opacity = min(1,Double(1-rip)*7)
                }
                let rim = max(0.65,h*0.033)
                var edge = g
                edge.translateBy(x:0,y:rim)
                edge.fill(ribbon,with:.color(color))
                edge.fill(ribbon,with:.color(.black.opacity(0.5)))
                g.fill(ribbon,with:.color(color))
                let tones: [Color] = front
                    ? [.black.opacity(0.55),.black.opacity(0.09),.white.opacity(0.32),.clear,.black.opacity(0.14),.black.opacity(0.55)]
                    : [.black.opacity(0.18),.black.opacity(0.52),.black.opacity(0.25),.black.opacity(0.14),.black.opacity(0.56)]
                g.fill(ribbon,with:.linearGradient(Gradient(colors:tones),startPoint:CGPoint(x:-a,y:0),endPoint:CGPoint(x:a,y:0)))
                g.stroke(lip,with:.color(Color.sheet.opacity(0.76)),lineWidth:rim*0.68)
                if large {
                    g.clip(to:ribbon)
                    if front {
                        var seam = Path()
                        seam.move(to:CGPoint(x:0.48*a,y:0))
                        seam.addLine(to:CGPoint(x:0.43*a,y:h))
                        g.stroke(seam,with:.color(.black.opacity(0.21)),lineWidth:1.5)
                        g.translateBy(x:1.2,y:0)
                        g.stroke(seam,with:.color(.white.opacity(0.44)),lineWidth:1)
                    }
                    for k in 0..<190 {
                        let x: CGFloat = sin(CGFloat(k)*47)*a
                        let y: CGFloat = cos(CGFloat(k)*13)*h/2
                        let dot = CGRect(x:x,y:y,width:1.4,height:0.65)
                        g.fill(Path(ellipseIn:dot),with:.color((k%2 == 0 ? Color.white : .black).opacity(0.13)))
                    }
                }
            }
    }
}

struct Tear: AnimatableModifier {
    var amount: CGFloat
    func body(content: Content) -> some View { content.environment(\.tearAmount,amount) }
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
}
private struct TearKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }
extension EnvironmentValues {
    var tearAmount: CGFloat {
        get { self[TearKey.self] }
        set { self[TearKey.self] = newValue }
    }
}
struct Wall: View {
    var front: Bool
    var hue: Int
    var w: CGFloat
    var h: CGFloat
    var angle: Double
    var large: Bool
    @Environment(\.tearAmount) var rip
    var body: some View {
        Ribbon(front:front,hue:hue,width:w,height:h,tilt:angle,rip:rip,large:large)
            .frame(width:w*2.5,height:h*3+(large ? 120 : 20))
    }
}

struct LoopLayout: Identifiable {
    var id: UUID
    var x: CGFloat
    var w: CGFloat
    var h: CGFloat
    var color: Int
    var angle: Double
}

struct Garland: View {
    var legs: [Leg]
    var large = false
    var lifted = false
    var signal = false
    var dragID: UUID?
    var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var swing = false

    func layout(_ size: CGSize, _ count: Int) -> [LoopLayout] {
        let shown = legs.prefix(count)
        let lengths: [CGFloat] = shown.map { leg in
            let ratio: CGFloat = CGFloat(leg.hundredths)/2400
            return 0.64 + min(1.1, ratio.squareRoot()*0.75)
        }
        let sum = lengths.reduce(0,+)
        let ends: CGFloat = (lengths.first ?? 0) + (lengths.last ?? 0)
        let scale: CGFloat = max(0.1, 0.68*sum + 0.16*ends)
        let unit: CGFloat = min(size.width*0.94 / scale,size.height*1.28)
        let widths = lengths.map { min(unit*$0,size.height*1.64) }
        let endSpace: CGFloat = (widths.first ?? 0)+(widths.last ?? 0)
        let total: CGFloat = widths.reduce(0,+)*0.68 + 0.16*endSpace
        var x = (size.width-total)/2+(widths.first ?? 0)*0.16
        var result = [LoopLayout]()
        for (i,leg) in shown.enumerated() {
            let w = widths[i]
            let h = min(w*(i%2 == 0 ? 0.76 : 0.55),size.height*0.72)
            let sign: Double = i%2 == 0 ? 1 : -1
            let angle = sign * (swing ? -24 : lifted ? 28 : 13)
            let shift = leg.id == dragID && !reduce ? min(1,max(-1,drag/64))*w*0.68 : 0
            result.append(.init(id:leg.id,x:x+w*0.34+shift,w:w,h:h,color:leg.color,angle:angle))
            x += w*0.68
        }
        return result
    }
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let limit = max(4,Int(size.width/(large ? 40 : size.width < 32 ? 5 : 7)))
            let extra = legs.count > limit ? max(1,legs.count - max(1,limit-(large ? 1 : 2))) : 0
            let label: CGFloat = extra > 0 ? min(size.width*0.68,CGFloat(String(extra).count)*6+8) : 0
            let slots = layout(CGSize(width:max(1,size.width-label),height:size.height),legs.count-extra)
            let travel: CGFloat = large ? 44.0 : min(20,size.width*0.35)
            ZStack(alignment:.topLeading) {
                ForEach(slots) { s in
                    Ellipse().fill(.black.opacity(0.48)).blur(radius:max(0.6,s.h*0.10))
                        .frame(width:s.w*0.88,height:s.h*0.26)
                        .position(x:s.x,y:size.height/2+s.h*0.35)
                }
                ForEach([false,true],id:\.self) { front in
                    ForEach(front ? slots : Array(slots.reversed())) { s in
                        Wall(front:front,hue:s.color,w:s.w,h:s.h,angle:s.angle,large:large)
                            .position(x:s.x,y:size.height/2)
                            .transition(reduce ? .identity : .asymmetric(
                                insertion:.offset(x:travel,y:-travel*0.42).animation(.interpolatingSpring(mass:1,stiffness:145,damping:12,initialVelocity:0)),
                                removal:.modifier(active:Tear(amount:1),identity:Tear(amount:0)).animation(.linear(duration:0.5))))
                    }
                }
                if extra > 0 {
                    Text("+\(extra)").font(.system(size:large ? 13 : 10,weight:.bold).width(.compressed)).fixedSize().foregroundStyle(Color.sheet)
                        .position(x:size.width-label/2,y:size.height/2)
                        .accessibilityLabel("\(extra) more legs")
                }
            }
            .frame(width:size.width,height:size.height)
            .animation(reduce ? nil : .easeInOut(duration:0.26),value:legs.map(\.id))
            .animation(reduce ? nil : .easeInOut(duration:0.21),value:lifted)
            .animation(reduce ? nil : .easeInOut(duration:0.24),value:swing)
            .onChange(of:signal) { _,new in
                if new && !reduce {
                    swing = true
                    Task { try? await Task.sleep(for:.milliseconds(250)); swing = false }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// Unjoined ends on the empty desk.
struct Supplies: View {
    var lifted = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { geo in
            let u = min(geo.size.width/2.2,geo.size.height*1.1)
            ZStack {
                ForEach(0..<3,id:\.self) { i in
                    let color = Color(rgb:papers[i])
                    Rectangle().fill(LinearGradient(colors:[color,color.opacity(0.88),color],startPoint:.leading,endPoint:.trailing))
                        .overlay(alignment:.top){ Rectangle().fill(.white.opacity(0.5)).frame(height:0.8) }
                        .frame(width:u*1.38,height:u*0.19)
                        .shadow(color:.black.opacity(0.46),radius:u*0.03,y:u*0.04)
                        .rotationEffect(.degrees(Double(i-1)*(lifted ? 24 : 13)))
                        .offset(x:u*0.19,y:CGFloat(i-1)*u*0.12)
                }
                ForEach([false,true],id:\.self) { front in
                    Ribbon(front:front,hue:0,width:u*0.84,height:u*0.55,tilt:lifted ? 20 : -19,large:u>70)
                        .offset(x:-u*0.47)
                }
            }.frame(width:geo.size.width,height:geo.size.height)
                .animation(reduce ? nil : .easeInOut(duration:0.24),value:lifted)
        }
    }
}

// MARK: - Editor

struct TabStyle: ButtonStyle {
    var color: Color = .sheet
    var text: Color = .ink
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size:13,weight:.bold,design:.rounded))
            .foregroundStyle(text)
            .padding(.horizontal,11).frame(minHeight:30)
            .background {
                RoundedRectangle(cornerRadius:7).fill(color)
                    .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(.white.opacity(0.28)))
                    .shadow(color:.black.opacity(0.25),radius:c.isPressed ? 0 : 1,y:c.isPressed ? 0 : 2)
            }.opacity(c.isPressed ? 0.78 : 1)
    }
}

extension View {
    func ticket(_ color: Color = .sheet) -> some View {
        self.foregroundStyle(Color.ink).background {
            RoundedRectangle(cornerRadius:10).fill(LinearGradient(colors:[.white.opacity(0.14),.clear,.black.opacity(0.045)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .background(color,in:RoundedRectangle(cornerRadius:10))
                .shadow(color:.black.opacity(0.38),radius:3,y:3)
        }
    }
}

struct ArrivalPicker: View {
    @Binding var date: Date
    let now: Date
    @State private var page: Date?
    var cal: Calendar { Clock.cal }
    var start: Date { cal.dateInterval(of:.month,for:page ?? date)?.start ?? date }
    func stepMonth(_ n: Int) {
        if let new = cal.date(byAdding:.month,value:n,to:start), Clock.valid(new) { page = new }
    }
    func pick(_ day: Date) {
        let c = cal.dateComponents([.hour,.minute],from:date)
        if let new = cal.date(bySettingHour:c.hour ?? 0,minute:c.minute ?? 0,second:0,of:day),Clock.valid(new) {
            date = new
            page = nil
        }
    }
    func adjust(_ amount: Int) {
        let next = date.addingTimeInterval(Double(amount)*60)
        if Clock.valid(next) { date = next; page = nil }
    }
    func dial(_ part: Calendar.Component,_ label: String) -> some View {
        let n = cal.component(part,from:date)
        let isHour = part == .hour
        return HStack(spacing:0) {
            Button { adjust(isHour ? -60 : -1) } label: { Image(systemName:"minus").frame(width:30,height:36) }.accessibilityLabel("Previous \(label)")
            Menu {
                ForEach(0..<(isHour ? 24 : 60),id:\.self) { i in
                    Button(String(format:"%02d",i)) {
                        if let new = cal.date(bySettingHour:isHour ? i : cal.component(.hour,from:date),minute:isHour ? cal.component(.minute,from:date) : i,second:0,of:date), Clock.valid(new) {
                            date = new; page = nil
                        }
                    }
                }
            } label: {
                Text(String(format:"%02d",n)).font(.system(size:24,weight:.bold,design:.rounded)).monospacedDigit()
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:42).accessibilityLabel(label)
            Button { adjust(isHour ? 60 : 1) } label: { Image(systemName:"plus").frame(width:30,height:36) }.accessibilityLabel("Next \(label)")
        }.buttonStyle(.plain).background(Color.white.opacity(0.7),in:RoundedRectangle(cornerRadius:7))
    }
    var body: some View {
        let offset = (cal.component(.weekday,from:start)+5)%7
        let days = cal.range(of:.day,in:.month,for:start)?.count ?? 0
        VStack(spacing:6) {
            HStack {
                Button { stepMonth(-1) } label: { Image(systemName:"chevron.left") }.accessibilityLabel("Previous month")
                Spacer()
                Text(Clock.label(start,"MMMM yyyy")).font(.system(size:17,weight:.bold,design:.serif))
                Spacer()
                Button { stepMonth(1) } label: { Image(systemName:"chevron.right") }.accessibilityLabel("Next month")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:2) {
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self) { Text($0).font(.system(size:11,weight:.bold)) }
                ForEach(0..<42,id:\.self) { i in
                    if (offset..<(offset+days)).contains(i),let day = cal.date(byAdding:.day,value:i-offset,to:start) {
                        let picked = cal.isDate(date,inSameDayAs:day)
                        Button { pick(day) } label: {
                            Text("\(i-offset+1)").fontWeight(.semibold).frame(maxWidth:.infinity,minHeight:26)
                                .foregroundStyle(picked ? Color.white : Color.ink)
                                .background(picked ? Color.pine : cal.isDate(day,inSameDayAs:now) ? Color(rgb:0xffcc71) : .clear,in:Capsule())
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    } else { Color.clear.frame(height:26) }
                }
            }
            HStack {
                Button("Today") { pick(now) }
                Button("Tomorrow") { pick(cal.date(byAdding:.day,value:1,to:now) ?? now) }
                Spacer()
                Text(Clock.label(date,"EEE, MMM d yyyy")).bold()
            }
            HStack {
                Text("Arrive by").bold()
                Spacer()
                dial(.hour,"hour")
                Text(":").font(.title2.bold())
                dial(.minute,"minute")
            }
        }
    }
}

struct Editor: View {
    let draft: Draft
    let now: Date
    let restarting: Bool
    let change: (Draft?) -> Void
    let save: () -> Void
    @State var attempted = false
    func bind<T>(_ path: WritableKeyPath<Draft,T>) -> Binding<T> {
        Binding(get:{ draft[keyPath:path] },set:{ v in var d = draft; d[keyPath:path] = v; change(d) })
    }
    func field(_ name: String,_ path: WritableKeyPath<Draft,String>) -> some View {
        TextField(name,text:bind(path)).textFieldStyle(.plain)
            .font(.system(size:16,weight:.medium,design:.rounded)).padding(9)
            .background(.white.opacity(0.74),in:RoundedRectangle(cornerRadius:6))
            .overlay(alignment:.bottom){ Rectangle().fill(Color.ink.opacity(0.27)).frame(height:1) }
    }
    func submit() {
        if draft.error != nil { attempted = true } else { save() }
    }
    var body: some View {
        let trip = draft.kind == .chain
        VStack(alignment:.leading,spacing:12) {
            Text((draft.editing == nil ? "New " : "Edit ") + (trip ? "chain" : "leg")).font(.system(size:23,weight:.bold,design:.serif))
            field(trip ? "Chain name" : "Leg name",\.name)
            if trip {
                ArrivalPicker(date:bind(\.arrival),now:now)
                if restarting { Text("Changing arrival starts a new trip and clears check-ins.").foregroundStyle(Color.rust) }
                else if draft.arrival < now { Text("This arrival has already passed.").foregroundStyle(Color.rust) }
            } else {
                HStack {
                    VStack(alignment:.leading) { Text("Minutes").bold(); field("Duration",\.minutes) }
                    VStack(alignment:.leading) { Text("Buffer (%)").bold(); field("Percent",\.percent) }
                }
                if let m = draft.minutes.whole(1...1440),let p = draft.percent.whole(0...500) {
                    Text("With buffer, \(String(format:"%.2f",Double(m*(100+p))/100).replacingOccurrences(of: #"\.?0+$"#,with:"",options:.regularExpression)) min")
                }
            }
            if attempted, let error = draft.error { Text(error).foregroundStyle(Color.rust) }
            HStack {
                Button("Cancel") { change(nil) }
                Spacer()
                Button(trip ? "Save chain" : "Save leg") { submit() }
                    .buttonStyle(TabStyle(color:.pine,text:.white)).keyboardShortcut(.defaultAction)
            }
        }
        .buttonStyle(TabStyle(color:Color(rgb:0xedd6ad)))
        .padding(20).frame(width:406).ticket()
    }
}

// MARK: - Popup

enum Confirm {
    case chain, leg(UUID), restart
    var question: String {
        switch self {
        case .chain: return "Delete this chain and all its legs?"
        case .leg: return "Delete this leg from the chain?"
        case .restart: return "Clear all check-ins for this trip?"
        }
    }
}

struct ChainPopup: View {
    let c: PopupContext
    @ObservedObject private var store = Store.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var now = Date()
    @State private var confirm: Confirm?
    @State private var dragging: UUID?
    @State private var distance: CGFloat = 0
    @State private var resizing: UUID?
    @State private var minutes = 1
    var face: Face { c.isPreview ? .sample(c.previewState,c.previewExample) : Face(phase:store.phase,book:store.book,now:now) }
    var motion: Animation? { reduce ? nil : .easeOut(duration:0.2) }
    @MainActor func editTrip(_ change: (inout Chain)->Void) {
        store.update { book in
            if var t = book.active { change(&t); book.active = t }
        }
    }
    @MainActor func draft(_ d: Draft?) { store.update { $0.draft = d } }
    @MainActor func remove(_ item: Confirm) {
        switch item {
        case .chain:
            store.update { b in
                let id = b.selected
                b.chains.removeAll { $0.id == id }
                b.selected = b.chains.first?.id
            }
        case .leg(let id):
            editTrip { $0.legs.removeAll { $0.id == id } }
        case .restart:
            editTrip { t in for i in t.legs.indices { t.legs[i].reached = nil } }
        }
        confirm = nil
    }
    var body: some View {
        let f = face
        ZStack {
            Desk()
            VStack(spacing:10) {
                HStack {
                    Text("Leave Chain").font(.system(size:25,weight:.bold,design:.serif)).foregroundStyle(Color.sheet)
                    Spacer()
                    if f.phase == .ready {
                        let on = f.book.reminders != false
                        Button {
                            store.update { $0.reminders = !on }
                        } label: {
                            Label(on ? "All alerts on" : "All alerts off",systemImage:on ? "bell.fill" : "bell.slash.fill")
                        }.buttonStyle(TabStyle(color:Color.black.opacity(0.22),text:.sheet))
                        if f.trip != nil {
                            Button { draft(Draft(kind:.chain)) } label: { Label("New chain",systemImage:"plus") }
                        }
                    }
                }
                if let t = f.trip {
                    let trip = adjusted(t)
                    if f.book.chains.count > 1 { tabs(f.book) }
                    summary(trip,f)
                    if !store.warning.isEmpty && !c.isPreview {
                        Button(store.warning + " • Retry") { store.schedule() }.buttonStyle(.plain).foregroundStyle(Color.sheet)
                    }
                    scene(trip, height:f.book.chains.count > 1 ? 80 : 100)
                    controls(trip)
                    if trip.legs.isEmpty {
                        VStack(spacing:7) {
                            Text("Your first link").font(.system(size:22,weight:.bold,design:.serif))
                            Text("Add a leg with a duration and a buffer.\nYour leave time will appear above.").multilineTextAlignment(.center)
                        }.frame(maxWidth:.infinity,maxHeight:.infinity).ticket()
                    } else { list(trip) }
                } else { empty(f.phase) }
            }.padding(16)
            if let d = f.book.draft {
                Color.black.opacity(0.45)
                Editor(draft:d,now:f.now,restarting:f.trip?.latest != nil && d.editing != nil,change:{ draft($0) },save:{ store.update { $0.commit() } })
            } else if let q = confirm {
                Color.black.opacity(0.46)
                VStack(spacing:22) {
                    Text(q.question).font(.headline)
                    HStack {
                        Button("Cancel") { confirm = nil }
                        Spacer()
                        Button(q.question.hasPrefix("Clear") ? "Clear check-ins" : "Delete") { remove(q) }
                            .buttonStyle(TabStyle(color:.rust,text:.white))
                    }
                }.padding(22).frame(width:340).ticket()
            }
            if !c.isPreview && !store.saveIssue.isEmpty {
                VStack {
                    Button(store.saveIssue) { store.saveIssue = ""; store.flush() }.buttonStyle(TabStyle(color:.rust,text:.white))
                    Spacer()
                }.padding(6)
            }
        }
        .font(.system(size:13,weight:.medium,design:.rounded))
        .buttonStyle(TabStyle()).environment(\.colorScheme,.light)
        .frame(width:c.size.width,height:c.size.height)
        .modifier(MinuteClock(now:$now,running:!c.isPreview && (f.trip != nil || f.book.draft != nil)))
    }
    func adjusted(_ t: Chain) -> Chain {
        var trip = t
        if let i = trip.legs.firstIndex(where: { $0.id == resizing }) { trip.legs[i].minutes = minutes }
        return trip
    }
    func tabs(_ book: Book) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(book.chains) { t in
                        Button(t.name) { store.update { $0.selected = t.id } }
                            .buttonStyle(TabStyle(color:t.id == book.selected ? .sheet : .black.opacity(0.25), text:t.id == book.selected ? .ink : .sheet))
                            .lineLimit(1).id(t.id)
                    }
                }.padding(.bottom,3)
            }.frame(height:34).onAppear { proxy.scrollTo(book.selected) }
                .onChange(of:book.selected) { _,id in proxy.scrollTo(id) }
        }
    }
    func empty(_ phase: Phase) -> some View {
        VStack(spacing:20) {
            Spacer()
            Supplies().frame(height:156)
            VStack(spacing:12) {
                Text(phase == .loading ? "Opening your chains" : phase == .failed ? "Couldn’t open your chains" : "Where are you headed?")
                    .font(.system(size:24,weight:.bold,design:.serif))
                Text(phase == .loading ? "Reading saved trips from this Mac." : phase == .failed ? "Your saved data hasn’t been changed." : "Choose when to arrive, then add each step of the trip.\nInclude the little things, like finding your keys.")
                    .multilineTextAlignment(.center).lineSpacing(3)
                if phase != .loading {
                    Button(phase == .failed ? "Try again" : "Create a chain") {
                        if phase == .failed { Task { await store.load() } }
                        else { draft(Draft(kind:.chain)) }
                    }.buttonStyle(TabStyle(color:.pine,text:.white))
                }
            }.padding(26).frame(maxWidth:.infinity).ticket()
            Spacer()
        }
    }
    func summary(_ t: Chain,_ f: Face) -> some View {
        HStack(spacing:10) {
            Button {
                draft(Draft(kind:.chain,editing:t.id,name:t.name,arrival:t.arrival))
            } label: {
                VStack(alignment:.leading,spacing:5) {
                    HStack {
                        Text(t.name).font(.system(size:20,weight:.bold,design:.serif)).lineLimit(1)
                        Image(systemName:"pencil")
                    }
                    Label(f.over ? "Arrive at \(Clock.time(t.arrival))" : "Arrive \(Clock.day(t.arrival,f.now)) at \(Clock.time(t.arrival))",systemImage:"calendar")
                        .lineLimit(1).minimumScaleFactor(0.82)
                    if !t.legs.isEmpty {
                        Text("\(Clock.span(t.total)) with buffers").foregroundStyle(Color.rust)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Edit name and arrival")
            if !t.legs.isEmpty {
                Rectangle().fill(Color.ink.opacity(0.24)).frame(width:1,height:60)
                if f.over {
                    VStack(spacing:6) {
                        Text("Set next time").fontWeight(.bold)
                        HStack(spacing:6) {
                            ForEach(t.nextArrivals(after:f.now),id:\.self) { date in
                                Button(Clock.day(date,f.now)) {
                                    store.update { $0.repeatActive(at:date,now:Date()) }
                                }.buttonStyle(TabStyle(color:.pine,text:.white))
                            }
                        }
                    }.fixedSize()
                } else {
                    VStack(spacing:1) {
                        Text("Leave • \(Clock.day(t.leave,f.now))").fontWeight(.bold)
                        Text(Clock.time(t.leave)).font(.system(size:29,weight:.heavy,design:.rounded)).monospacedDigit()
                        Text(f.status).bold().foregroundStyle(f.urgent ? Color.rust : Color.pine)
                    }.frame(width:150)
                }
            }
            Button { confirm = .chain } label: {
                Image(systemName:"trash").frame(width:24,height:38)
            }.buttonStyle(.plain).accessibilityLabel("Delete chain")
        }.padding(.horizontal,13).frame(height:94).ticket()
    }
    func scene(_ t: Chain, height: CGFloat) -> some View {
        ZStack {
            Garland(legs:t.pending,large:true,dragID:dragging,drag:distance)
            if t.legs.isEmpty { Supplies() }
            if t.finished {
                HStack {
                    Image(systemName:"checkmark.seal.fill")
                    Text("Trip finished").font(.system(size:21,weight:.bold,design:.serif))
                }.foregroundStyle(Color.sheet)
            }
        }.frame(height:height).padding(.horizontal,5)
    }
    func controls(_ t: Chain) -> some View {
        HStack {
            Text(t.legs.count == 1 ? "1 leg" : "\(t.legs.count) legs").font(.headline)
            if t.latest != nil {
                Button("Clear check-ins") { confirm = .restart }.buttonStyle(TabStyle(color:.black.opacity(0.24),text:.sheet))
            } else if !t.legs.isEmpty {
                Text("Drag dots to reorder • Drag edge for minutes").font(.system(size:12))
            }
            Spacer()
            Button { draft(Draft(kind:.leg)) } label: { Label("Add leg",systemImage:"plus") }
                .buttonStyle(TabStyle(color:Color(rgb:0xffce69)))
        }.foregroundStyle(Color.sheet)
    }
    func list(_ t: Chain) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing:8) {
                    ForEach(t.legs) { leg in
                        row(leg,t)
                            .offset(y:rowOffset(leg,t))
                            .animation(leg.id == dragging ? nil : motion,value:Int((distance/64).rounded()))
                            .zIndex(dragging == leg.id ? 1 : 0)
                            .id(leg.id)
                    }
                }.padding(.vertical,2).padding(.horizontal,3)
            }.onChange(of:t.legs.count) { before,after in
                if after > before, let id = t.legs.last?.id { proxy.scrollTo(id,anchor:.bottom) }
            }
        }
    }
    func destination(_ t: Chain,_ start: Int) -> Int {
        min(t.legs.count-1,max(0,start+Int((distance/64).rounded())))
    }
    func rowOffset(_ leg: Leg,_ t: Chain) -> CGFloat {
        guard let from = t.legs.firstIndex(where: { $0.id == dragging }),
              let i = t.legs.firstIndex(where: { $0.id == leg.id }) else { return 0 }
        let to = destination(t,from)
        if i == from { return distance }
        if from < i && i <= to { return -64 }
        if from > i && i >= to { return 64 }
        return 0
    }
    func row(_ leg: Leg,_ t: Chain) -> some View {
        let done = leg.reached != nil
        let due = t.due(leg)
        let accent = Color(rgb:papers[leg.color])
        let base = store.book.active?.legs.first(where: { $0.id == leg.id })?.minutes ?? leg.minutes
        let change = resizing == leg.id ? CGFloat(minutes-base)*4 : 0
        let strip: CGFloat = 96 + min(24,max(-29,change))
        return HStack(spacing:9) {
            VStack(spacing:3) {
                ForEach(0..<3,id:\.self) { _ in
                    HStack(spacing:3) { Circle().frame(width:3,height:3); Circle().frame(width:3,height:3) }
                }
            }
                .frame(width:32,height:56).background(accent).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:2,coordinateSpace:.global).onChanged { value in
                    dragging = leg.id
                    distance = value.translation.height
                }.onEnded { _ in
                    if let i = t.legs.firstIndex(where: { $0.id == leg.id }) {
                        let target = destination(t,i)
                        withAnimation(motion) {
                            editTrip { $0.move(leg.id,to:target) }
                            dragging = nil; distance = 0
                        }
                    }
                }).help("Drag to reorder")
            Button { check(leg) } label: {
                Image(systemName:done ? "checkmark.circle.fill" : "circle").font(.system(size:23))
                    .foregroundStyle(Color.pine).frame(width:29,height:46)
            }.accessibilityLabel(done ? "Undo check-in" : "Finish \(leg.name)")
            Button {
                draft(Draft(kind:.leg,editing:leg.id,name:leg.name,minutes:String(leg.minutes),percent:String(leg.buffer)))
            } label: {
                VStack(alignment:.leading,spacing:3) {
                    Text(leg.name).font(.system(size:15,weight:.bold)).strikethrough(done).lineLimit(1)
                    Text(leg.reached.map { "\(Clock.time($0)) • \(Clock.pace(Clock.minutes(due,since:$0)))" } ?? "By \(Clock.time(due))  •  \(leg.buffer)% buffer")
                        .font(.system(size:12)).lineLimit(1)
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.help("Edit leg")
            HStack(spacing:0) {
                ZStack(alignment:.leading) {
                    Rectangle().fill(accent.opacity(0.29))
                    Rectangle().fill(accent).frame(width:min(strip,CGFloat(leg.minutes)*4))
                    Text("\(leg.minutes) min").fontWeight(.bold).frame(width:strip)
                }.frame(width:strip,height:30)
                Image(systemName:"arrow.left.and.right").frame(width:27,height:30).background(Color.ink).foregroundStyle(Color.sheet)
            }.clipShape(RoundedRectangle(cornerRadius:5)).contentShape(Rectangle())
                .frame(width:147,alignment:.leading)
                .gesture(DragGesture(minimumDistance:1,coordinateSpace:.global).onChanged { v in
                    resizing = leg.id
                    minutes = min(1440,max(1,base+Int((v.translation.width/4).rounded())))
                }.onEnded { _ in
                    editTrip { trip in
                        if let i = trip.legs.firstIndex(where: { $0.id == leg.id }) { trip.legs[i].minutes = minutes }
                    }
                    resizing = nil
                }).help("Drag left or right to adjust minutes")
            Button { confirm = .leg(leg.id) } label: {
                Image(systemName:"trash").frame(width:25,height:36)
            }.accessibilityLabel("Delete \(leg.name)")
        }.buttonStyle(.plain).padding(.trailing,8).frame(height:56)
            .background(done ? Color(rgb:0xe6d2ae) : .sheet).clipShape(RoundedRectangle(cornerRadius:8))
            .foregroundStyle(Color.ink)
            
    }
    @MainActor func check(_ leg: Leg) {
        editTrip { t in
            if let i = t.legs.firstIndex(where: { $0.id == leg.id }) {
                t.legs[i].reached = leg.reached == nil ? Date() : nil
            }
        }
    }
}

// MARK: - LeaveChain

struct LeaveChain: DockWidget {
    let id = "leave-chain"
    let name = "Leave Chain"
    let symbol = "link"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:500,height:608)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Today","Late","Finished","Previous trip","47 hours","Picker","Editing","Long trip"] }
    func tile(_ c: TileContext) -> some View { ChainTile(c:c) }
    func popup(_ c: PopupContext) -> some View { ChainPopup(c:c) }
}

struct ChainTile: View {
    let c: TileContext
    @ObservedObject private var store = Store.shared
    @State private var now = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var runningID: UUID?
    var face: Face { c.isPreview ? .sample(c.previewState,c.previewExample) : Face(phase:store.phase,book:store.book,now:now) }
    var body: some View {
        let f = face
        let s = c.size
        let wide = s.width > s.height*1.85
        let active = c.isHovered || c.isPopupOpen
        let shape = RoundedRectangle(cornerRadius:min(14,s.height*0.19),style:.continuous)
        ZStack {
            Desk()
            if let t = f.trip, f.over && !holdingTear(t) {
                if wide {
                    HStack(spacing:2) {
                        picture(t,active,f).frame(width:s.width*0.36)
                        VStack(spacing:0) {
                            line(t.name,max(11,s.height*0.29))
                            condensed(s.width < 105 ? "Set time" : f.status,max(10,s.height*0.2))
                        }.frame(maxWidth:.infinity)
                    }.padding(.horizontal,4)
                } else if s.height < 39 {
                    VStack(spacing:0) {
                        HStack(spacing:1) {
                            Text(String(t.name.prefix(6))).font(.system(size:10,weight:.semibold).width(.compressed))
                                .tracking(-0.25).lineLimit(1).frame(width:20)
                            picture(t,active,f)
                        }
                        Text("Set time").font(.system(size:10,weight:.bold).width(.compressed))
                    }.padding(.horizontal,1)
                } else {
                    VStack(spacing:0) {
                        line(t.name,max(11,s.height*0.2))
                        picture(t,active,f)
                        condensed(f.status,max(10,s.height*0.17))
                    }.padding(3)
                }
            } else if let t = f.trip, !t.legs.isEmpty {
                let main = Clock.time(t.leave)
                let day = f.departureDay(short:s.width < 170)
                let flag = day ?? (f.delta < 0 && f.urgent ? "Late" : f.delta == 0 && f.urgent ? "Now" : "Leave")
                let short = s.height < 45
                let status = compactStatus(f,short || (!wide && s.width < 76))
                if wide {
                    let small = s.width < 130
                    HStack(spacing:2) {
                        VStack(spacing:0) {
                            line(t.name,max(10,s.height*0.19))
                            picture(t,active,f)
                        }.frame(width:s.width*(small ? 0.375 : day == nil ? 0.415 : 0.39))
                        VStack(spacing:0) {
                            if small, let day, day.contains(" ") {
                                smallClock(day,main,false,s.width*0.625-6)
                            } else if small {
                                HStack(alignment:.firstTextBaseline,spacing:1) {
                                    Text(day ?? (s.width >= 96 ? "Leave" : "Go")).font(.system(size:10,weight:.semibold).width(.compressed))
                                    condensed(main,max(13,s.height*0.40))
                                }
                            } else {
                                HStack(alignment:day == nil ? .firstTextBaseline : .center,spacing:5) {
                                    if let day {
                                        VStack(alignment:.leading,spacing:0) {
                                            condensed("Leave",max(10,s.height*0.14))
                                            condensed(day,max(10,s.height*0.14))
                                        }
                                    } else {
                                        condensed("Leave",max(10,s.height*0.18))
                                    }
                                    condensed(main,max(17,s.height*0.38))
                                }
                            }
                            condensed(status,max(10,s.height*0.21)).padding(.horizontal,f.urgent && !small ? 5 : 0)
                                .background(f.urgent ? Color.rust : .clear,in:Capsule())
                        }.frame(maxWidth:.infinity)
                    }.padding(.horizontal,4).padding(.vertical,short ? 2 : 4)
                } else if s.height < 39 {
                    let tiny = s.width < 44
                    VStack(spacing:0) {
                        HStack(spacing:1) {
                            Text(String(t.name.prefix(tiny ? 6 : 7)))
                                .font(.system(size:10,weight:.semibold).width(.compressed))
                                .tracking(-0.25).lineLimit(1)
                                .frame(width:tiny ? 20 : s.width*0.49)
                            picture(t,active,f)
                        }
                        smallClock(day ?? (f.urgent && f.delta < 0 ? "Late" : "Go"),main,tiny,s.width)
                            .background(f.urgent ? Color.rust : .clear,in:Capsule())
                    }.padding(.horizontal,tiny ? 1 : 2).padding(.vertical,tiny ? 0 : 1)
                } else {
                    VStack(spacing:0) {
                        if s.height >= 60 {
                            line(t.name,max(10,s.height*0.16))
                            picture(t,active,f)
                        } else {
                            HStack(spacing:1) {
                                condensed(t.name,10).frame(width:s.width*0.42)
                                picture(t,active,f)
                            }
                        }
                        HStack(alignment:.firstTextBaseline,spacing:2) {
                            condensed(flag,10)
                            condensed(main,max(13,s.height*0.27))
                        }
                        condensed(status,max(10,s.height*0.16)).padding(.horizontal,f.urgent ? 3 : 0)
                            .background(f.urgent ? Color.rust : .clear,in:Capsule())
                    }.padding(.horizontal,4).padding(.vertical,3)
                }
            } else {
                let title = f.phase == .loading ? "Loading" : f.phase == .failed ? "Read error" : f.trip?.name ?? "Leave Chain"
                let subtitle = f.phase == .failed ? "Retry" : f.phase == .loading ? "Please wait" : f.trip == nil ? "New chain" : "Add a leg"
                if wide {
                    HStack(spacing:2) {
                        Supplies(lifted:active).frame(width:s.width*0.4)
                        VStack(spacing:1) {
                            condensed(title,max(11,s.height*0.23))
                            if s.height >= 40 { condensed(subtitle,max(10,s.height*0.18)) }
                        }
                    }.padding(4)
                } else {
                    VStack(spacing:0) {
                        Supplies(lifted:active)
                        condensed(s.width < 52 ? (f.phase == .failed ? "Retry" : f.phase == .loading ? "Wait" : f.trip?.name ?? "Set up") : title,max(10,s.height*0.18))
                        if s.height >= 48 { condensed(subtitle,10) }
                    }.padding(s.width < 52 ? 1 : 4)
                }
            }
        }
        .frame(width:s.width,height:s.height)
        .foregroundStyle(Color.sheet).clipShape(shape)
        .overlay(shape.strokeBorder(c.isPressed ? .white : active ? .sheet : f.urgent ? Color(rgb:0xff8966) : .sheet.opacity(0.27),lineWidth:c.isPressed ? 3 : c.isPopupOpen ? 2.5 : active || f.urgent ? 1.5 : 0.8))
        .overlay(shape.fill(c.isPressed ? Color.black.opacity(0.25) : .clear))
        .tileValue(spokenValue(f))
        // Keep the running branch (including the same Garland) mounted with
        // zero pending legs until both halves of its final wall have fallen.
        .task(id:f.over ? nil : f.trip?.id) {
            if let t = f.trip, f.over && holdingTear(t) {
                do { try await Task.sleep(for:.milliseconds(520)) } catch { return }
            }
            if !Task.isCancelled { runningID = f.over ? nil : f.trip?.id }
        }
        .modifier(MinuteClock(now:$now,running:!c.isPreview && c.dockVisible && !f.over && f.trip?.legs.isEmpty == false))
    }
    func holdingTear(_ trip: Chain) -> Bool {
        !reduce && !c.isPreview && c.dockVisible && trip.finished && runningID == trip.id
    }
    func smallClock(_ label: String,_ time: String,_ tiny: Bool,_ width: CGFloat) -> some View {
        let dated = label.contains(" ")
        return HStack(spacing:1) {
            Text(label).font(.system(size:10,weight:.semibold).width(.compressed))
            Text(time).font(.system(size:tiny ? 11 : dated ? 12 : 14,weight:.bold).width(.compressed))
        }.tracking(dated ? -0.35 : 0).fixedSize()
            .scaleEffect(x:dated ? (tiny ? 0.74 : 0.94) : 1,y:1)
            .frame(width:width-(tiny ? 2 : 4))
    }
    func spokenValue(_ f: Face) -> String {
        guard let t = f.trip else { return "Leave Chain" }
        if t.legs.isEmpty { return "\(t.name), add a leg" }
        if f.over { return "\(t.name), \(f.status)" }
        return "\(t.name), leave \(Clock.day(t.leave,f.now)) at \(Clock.time(t.leave)), \(f.status)"
    }
    func compactStatus(_ f: Face,_ small: Bool) -> String {
        if !small { return f.status }
        if f.over { return f.status }
        if f.trip?.latest != nil { return f.status }
        if f.delta == 0 { return "Go now" }
        if f.delta >= 1440 {
            let days = f.delta / 1440
            let hours = f.delta % 1440 / 60
            return hours == 0 ? f.status : "In \(days)d \(hours)h"
        }
        if abs(f.delta) >= 60 && abs(f.delta) < 1440 {
            let m = abs(f.delta)
            let length = "\(m/60)h" + (m%60 == 0 ? "" : " \(m%60)m")
            return f.delta > 0 ? "In " + length : length + " late"
        }
        return f.status
    }
    func picture(_ t: Chain,_ active: Bool,_ f: Face) -> some View {
        ZStack {
            Garland(legs:t.pending,lifted:active,signal:f.delta == 0 && t.latest == nil)
            if t.finished && !holdingTear(t) { Supplies(lifted:active) }
        }
    }
    func condensed(_ text:String,_ font:CGFloat) -> some View {
        Text(text).font(.system(size:font,weight:.bold).width(text.count > 9 ? .compressed : .condensed))
            .lineLimit(1).minimumScaleFactor(min(1,10/font))
    }
    func line(_ text: String,_ font: CGFloat,_ numeric: Bool = false) -> some View {
        Text(text).font(.system(size:font,weight:numeric ? .heavy : .bold,design:.rounded))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(min(1,10/font))
    }
}
