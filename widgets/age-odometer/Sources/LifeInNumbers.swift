import DockMagicKit
import SwiftUI
import Combine

struct LifeInNumbers: DockWidget {
    let id = "life-in-numbers"
    let name = "Life In Numbers"
    let symbol = "calendar"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 432, height: 468)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Orbits"] }
    func tile(_ c: TileContext) -> some View { LifeTile(c: c) }
    func popup(_ c: PopupContext) -> some View { LifePopup(c: c) }
}

struct Lifetime {
    let seconds: Int
    let moons: Int
    let milestone: Date
    let target: Int
    var days: Int { seconds / 86400 }
    var trips: Double { Double(seconds) / (365.25636 * 86400) }
    var km: Int { Int(trips * 940_000_000) }
    var beats: Int { seconds * 72 / 60 }
    var breaths: Int { seconds * 16 / 60 }
    init(_ birth: Date, _ now: Date) {
        seconds = max(0, Int(now.timeIntervalSince(birth)))
        // Mean lunar cycle anchored at the full moon of 21 January 2000.
        func cycle(_ date: Date) -> Int {
            Int(floor((date.timeIntervalSince1970 - 948434400) / (29.53059 * 86400)))
        }
        moons = max(0, cycle(now) - cycle(birth))
        let d = seconds / 86400
        let step = d < 10 ? 1 : d < 100 ? 10 : d < 1000 ? 100 : 1000
        target = (d / step + 1) * step
        milestone = birth.addingTimeInterval(Double(target) * 86400)
    }
}

private let amber = Color(red: 1, green: 0.73, blue: 0.22)
private let panel = Color(white: 0.063)
private let sampleNow = Date(timeIntervalSince1970: 1798000000)
private let sampleBirth = sampleNow.addingTimeInterval(-1064932785)
private let earliest = Date(timeIntervalSince1970: -5364662400)

struct Record: Codable {
    var birth: Date?
    var draft: Date?
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func parse(_ string: String, now: Date) throws -> Record {
        let result = try JSONDecoder().decode(Self.self, from: Data(string.utf8))
        for date in [result.birth, result.draft].compactMap({ $0 }) {
            guard date >= earliest && date <= now else { throw CocoaError(.coderInvalidValue) }
        }
        return result
    }
}

@MainActor
final class LifeStore: ObservableObject {
    static let shared = LifeStore()
    @Published var record = Record()
    @Published var ready = false
    @Published var error = false
    private var loading = false
    private var write: Task<Void, Never>?
    func load() async {
        guard !loading && !ready else { return }
        loading = true
        error = false
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("life") {
                record = try Record.parse(raw, now: Date())
            }
            ready = true
        } catch { self.error = true }
    }
    func update(_ value: Record) {
        record = value
        let previous = write
        write = Task {
            await previous?.value
            do {
                try await DM.storageSet("life", try value.encoded())
                self.error = false
            } catch { self.error = true }
        }
    }
}

// Index from the units end so carries leave stationary digits mounted.
struct Flaps: View {
    let string: String
    let size: CGFloat
    var ink = Color.white
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let letters = Array(string.reversed())
        HStack(spacing: size > 20 ? 2 : 1) {
            ForEach(letters.indices.reversed(), id: \.self) { i in
                let letter = String(letters[i])
                ZStack {
                    Text(letter)
                        .font(.system(size: size, weight: .bold, design: .monospaced))
                        .foregroundStyle(ink)
                        .frame(width: size * 0.72, height: size * 1.22)
                        .background(LinearGradient(colors: [Color(white: 0.21), Color(white: 0.105), Color(white: 0.075)], startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: size * 0.09))
                        .id(letter)
                        .transition(.asymmetric(insertion: .modifier(active: Fold(angle: -90), identity: Fold(angle: 0)), removal: .modifier(active: Fold(angle: 90), identity: Fold(angle: 0))))
                }
                .animation(reduced ? nil : .easeInOut(duration: 0.29).delay(Double(i) * 0.018), value: letter)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(string)
    }
}

struct Fold: AnimatableModifier {
    var angle: Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        let tilt = angle > 0 ? min(90, angle * 2) : min(0, angle * 2 + 90)
        content.rotation3DEffect(.degrees(tilt), axis: (1,0,0), perspective: 0.25)
            .opacity(abs(tilt) >= 90 ? 0 : 1)
    }
}

struct LifeTile: View {
    let c: TileContext
    @ObservedObject private var store = LifeStore.shared
    var body: some View {
        let ready = c.isPreview ? c.previewState != .loading : store.ready
        let birth = c.isPreview ? (c.previewState == .empty ? nil : sampleBirth) : store.record.birth
        let w = c.size.width
        let h = c.size.height
        let shape = RoundedRectangle(cornerRadius: min(w,h) * 0.17)
        ZStack {
            shape.fill(c.isHovered ? Color(white: 0.16) : Color(white: 0.032))
            if ready, let birth {
                TimelineView(.periodic(from: .now, by: 10)) { tick in
                    let now = c.isPreview ? sampleNow : tick.date
                    let orbit = c.isPreview ? c.previewExample == "Orbits" : Int(now.timeIntervalSince1970 / 10) % 2 == 1
                    let life = Lifetime(birth, now)
                    let value = orbit ? String(Int(life.trips)) : String(life.days)
                    let label = orbit ? (value == "1" ? "Orbit" : "Orbits") : (value == "1" ? "Day" : "Days")
                    let small = c.tier == .glyph
                    let labelSize = max(10,min(14,h * 0.205))
                    let font = min(max(13,(w - 8) / CGFloat(value.count) / 0.82), max(12,(h - (small ? 8 : labelSize * 1.2 + 8)) / 1.22), h * 0.55)
                    let width = CGFloat(value.count) * (font * 0.72 + (font > 20 ? 2 : 1))
                    VStack(spacing: 1) {
                        HStack(spacing: 2) {
                            if small && orbit { Image(systemName: "sun.max.fill").font(.system(size: 10)).foregroundStyle(amber) }
                            let available = w - 8 - (small && orbit ? 13 : 0)
                            Flaps(string: value, size: font)
                                .scaleEffect(x: min(1,available / width), y: 1)
                                .frame(width: min(available,width))
                        }
                        if !small {
                            HStack(spacing: 3) {
                                if w > 64 { Image(systemName: orbit ? "sun.max.fill" : "calendar") }
                                Text(orbit ? "≈" + label : label)
                            }.font(.system(size: labelSize, weight: .bold)).foregroundStyle(amber)
                        }
                    }.tileValue(value + " " + label)
                }
            } else {
                VStack(spacing: 2) {
                    Image(systemName: ready ? "calendar.badge.plus" : store.error ? "calendar.badge.exclamationmark" : "clock.arrow.circlepath")
                        .font(.system(size: c.tier == .glyph ? h * 0.52 : min(h * 0.40, h - 22), weight: .semibold)).foregroundStyle(amber)
                    if c.tier != .glyph {
                        Text(ready ? (w >= 102 ? "Set birthday" : "Set date") : store.error ? "Retry" : "Loading")
                            .font(.system(size: max(10,min(14,h * 0.2)), weight: .bold)).fontWidth(.condensed)
                    }
                }
            }
        }.foregroundStyle(.white)
        .overlay(shape.strokeBorder(c.isPopupOpen || c.isPressed ? amber : .white.opacity(c.isHovered ? 0.65 : 0.2), lineWidth: c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .task { if !c.isPreview { await store.load() } }
    }
}

struct LifePopup: View {
    let c: PopupContext
    @ObservedObject private var store = LifeStore.shared
    @State private var editing = false
    @State private var initial = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    var body: some View {
        let birth = c.isPreview ? (c.previewState == .empty ? nil : sampleBirth) : store.record.birth
        let ready = c.isPreview ? c.previewState != .loading : store.ready
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "airplane.departure").foregroundStyle(amber)
                Text("Life In Numbers").font(.system(size: 19, weight: .bold))
                Spacer()
                if ready && birth != nil {
                    Button(editing ? "Cancel" : "Edit birth time") {
                        if editing { store.update(Record(birth: birth)) }
                        editing.toggle()
                    }.buttonStyle(.plain).foregroundStyle(amber)
                }
            }
            if store.error {
                Spacer()
                Label("Couldn’t access your saved time", systemImage: "calendar.badge.exclamationmark")
                Button("Retry") {
                    if ready { store.update(store.record) } else { Task { await store.load() } }
                }
                Spacer()
            } else if !ready {
                Spacer()
                Flaps(string: "LOADING", size: 34)
                Text("Reading your saved time").foregroundStyle(.secondary)
                Spacer()
            } else if editing || birth == nil {
                let date = store.record.draft ?? birth ?? initial
                Spacer()
                Flaps(string: "LIFE", size: 54)
                Text("When were you born?").font(.title2.bold())
                Text("Enter your birth date and time in the current time zone.").foregroundStyle(.secondary)
                DatePicker("Birth date and time", selection: Binding(get: { date }, set: {
                    store.update(Record(birth: birth, draft: $0))
                }), in: earliest...Date(), displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden().datePickerStyle(.field).controlSize(.large)
                Button {
                    let minute = Calendar.current.dateInterval(of: .minute, for: date)?.start ?? date
                    store.update(Record(birth: minute))
                    editing = false
                } label: {
                    Text("Show my numbers").bold().foregroundStyle(.black)
                        .padding(.horizontal,24).padding(.vertical,10).background(amber, in: RoundedRectangle(cornerRadius: 7))
                }.buttonStyle(.plain).keyboardShortcut(.defaultAction).padding(.top,8)
                Spacer()
                Label("Saved only on this Mac", systemImage: "lock.fill").foregroundStyle(.secondary)
            } else if let birth {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    board(Lifetime(birth, c.isPreview ? sampleNow : tick.date))
                }
            }
        }.font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
        .padding(18).frame(maxWidth: .infinity,maxHeight: .infinity).background(panel)
        .environment(\.locale, Locale(identifier: "en_US"))
        .task { if !c.isPreview { await store.load() } }
    }

    func board(_ life: Lifetime) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("SECONDS ALIVE").tracking(1.6)
                Spacer()
                Image(systemName: "circle.fill").font(.system(size: 10))
                Text("LIVE")
            }.foregroundStyle(amber).font(.system(size: 11,weight: .bold))
            Flaps(string: String(life.seconds), size: 42)
                .padding(.vertical,8).frame(maxWidth: .infinity).background(.black, in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Text("\(life.days) days alive")
                Spacer()
                Text("≈ \(String(format: "%.2f",life.trips)) trips around the sun")
            }
            Spacer(minLength: 0)
            HStack {
                Text("ESTIMATES").tracking(1.5)
                Spacer()
                Text("SINCE BIRTH").tracking(1)
            }.font(.system(size: 11,weight: .bold)).foregroundStyle(amber)
            row("heart.fill","Heartbeats","72 per minute",life.beats)
            row("lungs.fill","Breaths","16 per minute",life.breaths)
            row("sun.max.fill","Orbit distance","km",life.km)
            row("moon.fill","Full moons","",life.moons)
            Spacer(minLength: 0)
            VStack(spacing: 9) {
                HStack {
                    Image(systemName: "flag.checkered")
                    Text("Next milestone")
                    Spacer()
                    Text("\(life.target) days").bold()
                }.foregroundStyle(amber)
                ProgressView(value: Double(life.seconds) / Double(life.target * 86400)).tint(amber)
                HStack {
                    Text(life.milestone, format: .dateTime.month(.wide).day().year().hour().minute())
                    Spacer()
                    let remaining = life.target * 86400 - life.seconds
                    Text(remaining < 3600 ? "Under an hour" : "\(remaining / 86400)d \(remaining / 3600 % 24)h left")
                }.font(.system(size: 12))
            }.padding(12).background(amber.opacity(0.08),in: RoundedRectangle(cornerRadius: 9))
        }
    }

    func row(_ icon: String,_ label: String,_ note: String,_ number: Int) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon).frame(width: 18).foregroundStyle(amber)
            Text(label)
            Text(note).font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Flaps(string: String(number), size: 18)
        }
    }
}
