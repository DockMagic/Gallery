import SwiftUI
import DockMagicKit
import Combine

struct LifeOdometer: DockWidget {
    let id = "life-odometer"
    let name = "Life Odometer"
    let symbol = "gauge.with.dots.needle.50percent"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty, .failed] }
    var previewExamples: [String] { ["Mid-roll"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 360, height: 390)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { MeterTile(c: c) }
    func popup(_ c: PopupContext) -> some View { MeterPopup(c: c) }
}

struct LifeTime {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .autoupdatingCurrent
        return cal
    }
    static func parse(_ input: String, now: Date, cal: Calendar = calendar) -> Date? {
        let parts = input.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4,2,2],
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let y = Int(parts[0]), y >= 1800, let m = Int(parts[1]), let d = Int(parts[2]),
              let date = cal.date(from: DateComponents(year:y,month:m,day:d)),
              cal.component(.day, from: date) == d, (1...12).contains(m), date <= now else { return nil }
        return cal.startOfDay(for:date)
    }
    let days, seconds: Int
    var weeks: Int { days / 7 }
    var hours: Int { seconds / 3600 }
    var target: Int { (days / 1000 + 1) * 1000 }
    var remaining: Int { target - days }
    static func dayCount(_ birth: Date, _ now: Date, cal: Calendar = calendar) -> Int {
        max(0, cal.dateComponents([.day], from: cal.startOfDay(for:birth), to: cal.startOfDay(for:now)).day ?? 0)
    }
    let milestone: Date?
    init(_ birth: Date, _ now: Date, cal: Calendar = calendar) {
        days = Self.dayCount(birth, now, cal: cal)
        seconds = max(0, Int(now.timeIntervalSince(birth)))
        milestone = cal.date(byAdding:.day, value:(days / 1000 + 1) * 1000, to:birth)
    }
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = calendar
        f.dateFormat = "MMMM d, yyyy"
        return f
    }()
    static func dateLabel(_ date: Date) -> String {
        formatter.string(from:date)
    }
    static var sampleNow: Date { calendar.date(from: DateComponents(year:2026,month:6,day:12,hour:14,minute:32,second:48))! }
}

struct Record: Codable, Equatable {
    var birthday = ""
    var draft: String?
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func decode(_ raw: String?) throws -> Record {
        guard let raw else { return Record() }
        return try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
    }
}

final class MeterModel: ObservableObject {
    static let shared = MeterModel()
    @Published var record = Record()
    @Published var ready = false
    @Published var failed = false
    private var loading = false
    private var write: Task<Void,Never>?
    private var revision = 0
    private let key = "life-odometer.v1"
    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            record = try Record.decode(try await DM.storageGet(key))
            ready = true
            failed = false
        } catch { failed = true }
    }
    @MainActor func save(_ value: Record) {
        record = value
        revision += 1
        let previous = write
        write = Task { [revision] in
            await previous?.value
            guard self.revision == revision else { return }
            do {
                try await DM.storageSet(key, value.encoded())
                failed = false
            } catch { failed = true }
        }
    }
}

private let amber = Color(red:1,green:0.49,blue:0.15)
private let steel = LinearGradient(colors:[.gray,.white,Color(white:0.48),Color(white:0.22),.gray,.white,.gray],startPoint:.top,endPoint:.bottom)
private let panel = LinearGradient(colors:[Color(white:0.17),Color(white:0.055)],startPoint:.top,endPoint:.bottom)

private struct Drums: View {
    let digits: String
    var popup: PopupContext? = nil
    var rollStart: Date? = nil
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        GeometryReader { geo in
            let gap = max(0.8,min(4,geo.size.width / CGFloat(max(1,digits.count)) * 0.10))
            let rim = min(4,geo.size.height * 0.068)
            let count = CGFloat(max(1, digits.count))
            let w = max(0, (geo.size.width - 4*rim - gap * (count-1))/count)
            let h = max(0, geo.size.height - 4*rim)
            HStack(spacing:gap) {
                ForEach(Array(digits.enumerated()),id:\.offset) { index, char in
                    let last = index == digits.count-1
                    Group {
                        if last, let popup, !popup.isPreview, !reduced, let rollStart {
                            DMAnimation(popup, fps:24) { _ in
                                Drum(char:char, phase:Wheel.phase(at:Date(), from:rollStart))
                            }
                        } else {
                            Drum(char:char, phase:last && popup?.isPreview == true && popup?.previewExample == "Mid-roll" ? 0.4 : 0)
                        }
                    }
                    .frame(width:w,height:h)
                    .background(last ? Color(red:0.87,green:0.31,blue:0.025) : Color(white:0.115))
                    .overlay(LinearGradient(stops:[
                        .init(color:.black.opacity(0.81),location:0),
                        .init(color:.black.opacity(0.52),location:0.13),
                        .init(color:.white.opacity(0.15),location:0.32),
                        .init(color:.clear,location:0.47),
                        .init(color:.black.opacity(0.08),location:0.67),
                        .init(color:.black.opacity(0.55),location:0.87),
                        .init(color:.black.opacity(0.86),location:1)
                    ],startPoint:.top,endPoint:.bottom))
                    .clipShape(RoundedRectangle(cornerRadius:min(2,w*0.09)))
                }
            }
            .background { Rectangle().fill(steel).opacity(0.58).frame(height:h*0.20) }
            .accessibilityElement(children:.ignore).accessibilityLabel(digits)
            .padding(rim).background(.black).padding(rim)
            .background(steel,in:RoundedRectangle(cornerRadius:rim*2))
        }
    }
}

private struct MeterTile: View {
    let c: TileContext
    @ObservedObject var model = MeterModel.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = c.isPreview ? LifeTime.sampleNow : tick.date
            let raw = c.isPreview ? (c.previewState == .empty || c.previewState == .failed ? "" : "1999-10-01") : model.record.birthday
            let error = c.isPreview ? c.previewState == .failed : model.failed
            let days = LifeTime.parse(raw,now:now).map { LifeTime.dayCount($0,now) }
            let width = max(0, c.size.width - 4)
            let label = c.size.height >= 44 && width >= 52
            let height = max(0, min(c.size.height-8-(label ? 14 : 0),width*0.48))
            VStack(spacing:2) {
                Drums(digits:days.map { String(format:c.tier == .glyph ? "%04d" : "%05d",$0) } ?? (error ? "--!--" : "--+--"))
                    .frame(width:max(0,width-4),height:height)
                if label {
                    Text(error ? "RETRY" : days == nil ? "SET UP" : "DAYS")
                        .font(.system(size:min(12,width*0.19),weight:.bold)).tracking(1)
                        .foregroundStyle(c.isPopupOpen ? amber : .white)
                }
            }
            .frame(width:width,height:min(max(0,c.size.height-4),height+(label ? 20 : 4)))
            .background(panel,in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).stroke(c.isPopupOpen ? amber : .white.opacity(c.isHovered ? 0.9 : 0.24),lineWidth:c.isPopupOpen ? 2 : 1))
            .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.09 : 0)
            .scaleEffect(c.isPressed ? 0.94 : 1)
            .frame(width:c.size.width,height:c.size.height)
            .tileValue(days.map { "\($0) days" } ?? (error ? "Retry" : "Set birthday"))
        }.task { if !c.isPreview { await model.load() } }
    }
}

private struct MeterPopup: View {
    let c: PopupContext
    @ObservedObject var model = MeterModel.shared
    @State private var editing = false
    var body: some View {
        let record = c.isPreview ? Record(birthday:c.previewState == .empty || c.previewState == .failed ? "" : "1999-10-01") : model.record
        let now = c.isPreview ? LifeTime.sampleNow : Date()
        let birth = LifeTime.parse(record.birthday,now:now)
        VStack(spacing:14) {
            HStack {
                Text("Life Odometer").font(.system(size:19,weight:.bold))
                Spacer()
                if birth != nil && !editing && record.draft == nil && !(c.isPreview ? c.previewState == .failed : model.failed) {
                    Button("Edit birthday") { editing = true }.buttonStyle(.plain).foregroundStyle(amber)
                }
            }
            if c.isPreview ? c.previewState == .failed : model.failed {
                Spacer()
                Image(systemName:"exclamationmark.triangle").font(.largeTitle).foregroundStyle(amber)
                Text(model.ready ? "Couldn’t save your birthday." : "Couldn’t read your birthday.")
                Button("Try again") {
                    if model.ready { model.save(model.record) }
                    else { Task { await model.load() } }
                }
                Spacer()
            } else if !c.isPreview && !model.ready {
                Spacer()
                ProgressView()
                Spacer()
            } else if let birth, !editing && record.draft == nil {
                dashboard(birth)
            } else {
                editor(record,now)
            }
        }
        .foregroundStyle(.white).padding(20)
        .frame(width:c.size.width,height:c.size.height)
        .background(panel).environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await model.load() } }
    }

    func editor(_ record: Record,_ now: Date) -> some View {
        let input = record.draft ?? record.birthday
        let valid = LifeTime.parse(input,now:now) != nil
        return VStack(spacing:15) {
            Drums(digits:"--+--").frame(height:74)
            Text("When were you born?").font(.title3.bold())
            Text("Days start at midnight in your local time.").foregroundStyle(.secondary)
            TextField("YYYY-MM-DD",text:Binding(get:{input},set:{ model.save(Record(birthday:record.birthday,draft:String($0.prefix(32)))) }))
                .textFieldStyle(.roundedBorder).font(.system(size:18,design:.monospaced)).multilineTextAlignment(.center)
            Text(input.isEmpty || valid ? "Year-month-day  •  1800 to today" : "Enter a valid date up to today (YYYY-MM-DD).")
                .font(.caption).foregroundStyle(valid || input.isEmpty ? .white.opacity(0.74) : amber)
            HStack {
                if !record.birthday.isEmpty {
                    Button("Cancel") { model.save(Record(birthday:record.birthday)); editing = false }
                }
                Button("Set birthday") {
                    model.save(Record(birthday:input)); editing = false
                }.disabled(!valid).keyboardShortcut(.defaultAction).tint(amber)
            }
            Text("Saved only on this Mac").font(.caption).foregroundStyle(.secondary)
        }.frame(maxHeight:.infinity)
    }

    func dashboard(_ birth: Date) -> some View {
        let start = Date(timeIntervalSinceReferenceDate:floor(Date().timeIntervalSinceReferenceDate))
        return TimelineView(.periodic(from:start,by:1)) { tick in
            let now = c.isPreview ? LifeTime.sampleNow : tick.date
            let second = Date(timeIntervalSinceReferenceDate:floor(now.timeIntervalSinceReferenceDate))
            let age = LifeTime(birth,now)
            VStack(spacing:13) {
                Drums(digits:String(format:"%05d",age.days),popup:c,rollStart:Wheel.dayRoll(at:now)).frame(height:76)
                HStack {
                    Text("DAYS ALIVE").tracking(1.6).font(.system(size:11,weight:.bold))
                    Spacer()
                    Text("Since \(LifeTime.dateLabel(birth))").font(.caption).foregroundStyle(.white.opacity(0.76))
                }
                Divider()
                HStack {
                    Text("Weeks")
                    Text(age.weeks.formatted(.number.locale(Locale(identifier:"en_US")))).bold()
                    Spacer()
                    Text("Hours")
                    Text(age.hours.formatted(.number.locale(Locale(identifier:"en_US")))).bold()
                }.monospacedDigit().font(.system(size:15))
                HStack {
                    Text("Seconds").font(.system(size:15))
                    Spacer()
                    Drums(digits:String(format:"%010lld",Int64(age.seconds)),popup:c,rollStart:second).frame(width:224,height:37)
                }
                Spacer(minLength:0)
                VStack(spacing:9) {
                    HStack {
                        Text("Day \(age.target.formatted(.number.locale(Locale(identifier:"en_US"))))").font(.headline).foregroundStyle(amber)
                        Spacer()
                        Text(age.milestone.map(LifeTime.dateLabel) ?? "Date unavailable")
                    }
                    GeometryReader { geo in
                        HStack(spacing:2) {
                            ForEach(0..<40,id:\.self) { i in
                                Rectangle().fill(i*25 < age.days%1000 ? amber : .white.opacity(0.16))
                                    .frame(height:i%5 == 0 ? 13 : 8)
                            }
                        }.frame(width:geo.size.width,height:13,alignment:.bottom)
                    }.frame(height:13)
                    HStack {
                        Text("Next milestone")
                        Spacer()
                        Text(age.remaining == 1 ? "1 day to go" : "\(age.remaining.formatted(.number.locale(Locale(identifier:"en_US")))) days to go")
                    }.font(.caption).foregroundStyle(.white.opacity(0.8))
                }.padding(13).background(.black.opacity(0.45),in:RoundedRectangle(cornerRadius:10))
            }
        }
    }
}
