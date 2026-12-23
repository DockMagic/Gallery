import DockMagicKit
import SwiftUI
import Combine

struct YearPixels: DockWidget {
    let id = "year-pixels"
    let name = "Year Pixels"
    let symbol = "square.grid.3x3.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 608, height: 510)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { PixelTile(c: c) }
    func popup(_ c: PopupContext) -> some View { PixelSheet(c: c) }
}

let blue = Color(red: 0.08, green: 0.21, blue: 0.65)
let red = Color(red: 0.91, green: 0.19, blue: 0.18)
let paper = Color(red: 1, green: 0.974, blue: 0.896)
let signs = ["★","♥","◆","✿"]
let months = "January February March April May June July August September October November December".components(separatedBy: " ")

struct PixelYear {
    let year: Int
    let done: Int
    let starts: [Int]
    var total: Int { starts[12] }
    var percent: Int { done * 100 / total }
    init(_ date: Date, zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        year = cal.component(.year, from: date)
        done = cal.ordinality(of: .day, in: .year, for: date)! - 1
        let leap = cal.range(of: .day, in: .year, for: date)!.count == 366
        var offsets = [0]
        for length in [31,leap ? 29 : 28,31,30,31,30,31,31,30,31,30,31] {
            offsets.append(offsets.last! + length)
        }
        starts = offsets
    }
    static let sample = PixelYear(Date(timeIntervalSince1970: 1789646400), zone: .gmt)
    func month(_ i: Int) -> Int { starts.lastIndex(where: { $0 <= i })! }
    func label(_ i: Int) -> String {
        let m = month(i)
        return "\(months[m]) \(i - starts[m] + 1), \(year)"
    }
    func center(_ i: Int) -> CGPoint {
        let m = month(i)
        return CGPoint(x: CGFloat(i - starts[m]) * 17 + 8.5, y: CGFloat(m) * 21 + 10.5)
    }
    func hit(_ p: CGPoint) -> Int? {
        guard p.x >= 0, p.x < 527, p.y >= 0, p.y < 252 else { return nil }
        let m = Int(p.y / 21)
        let i = starts[m] + Int(p.x / 17)
        return i < starts[m+1] ? i : nil
    }
}

struct Mark: Codable, Equatable {
    var sign = "★"
    var note = ""
    static func read(_ string: String?) -> [Int:Mark] {
        guard let string, let marks = try? JSONDecoder().decode([Int:Mark].self, from: Data(string.utf8)) else { return [:] }
        return marks.filter { (0..<366).contains($0.key) && signs.contains($0.value.sign) }
    }
    static func encode(_ marks: [Int:Mark]) throws -> String {
        String(decoding: try JSONEncoder().encode(marks), as: UTF8.self)
    }
}

struct DayClock<Content: View>: View {
    let preview: Bool
    @ViewBuilder var content: (PixelYear, Int?) -> Content
    @State private var stamp: Int?
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let y = preview ? PixelYear.sample : PixelYear(tick.date)
            content(y, stamp)
                .onChange(of: y.label(y.done)) { _, _ in
                    if !reduced && y.done > 0 { stamp = y.done - 1 }
                }
                .task(id: stamp) {
                    if stamp != nil {
                        try? await Task.sleep(for: .milliseconds(550))
                        if !Task.isCancelled { stamp = nil }
                    }
                }
        }
    }
}

struct Stamp: View {
    let side: CGFloat
    @State private var landed = false
    var body: some View {
        Rectangle().fill(blue).frame(width: side, height: side)
            .rotationEffect(.degrees(landed ? 0 : -14))
            .scaleEffect(landed ? 1 : 2).opacity(landed ? 1 : 0.2)
            .onAppear { withAnimation(.spring(duration: 0.4, bounce: 0.32)) { landed = true } }
    }
}

func pulse(_ t: Double, _ side: CGFloat) -> some View {
    let phase = (1 + sin(t * 1.45)) / 2
    return Rectangle().fill(red).frame(width: side, height: side)
        .opacity(0.7 + phase * 0.3).scaleEffect(0.86 + phase * 0.25)
}

struct PixelTile: View {
    let c: TileContext
    var body: some View {
        DayClock(preview: c.isPreview) { y, stamp in
            let w = c.size.width, h = c.size.height
            let small = c.tier == .glyph && w < h * 1.65
            let horizontal = !small && w > h * 1.53
            let pitch = min((horizontal ? w * 0.43 : w * 0.84) / 23, h * (horizontal ? 0.78 : 0.51) / 16)
            let layout = horizontal ? AnyLayout(HStackLayout(spacing: w * 0.04)) : AnyLayout(VStackLayout(spacing: h * 0.04))
            layout {
                Text("\(y.percent)%")
                    .font(.system(size: min(w * (horizontal ? 0.175 : 0.44), h * (small || horizontal ? 0.49 : 0.295)), weight: .black, design: .rounded))
                    .tracking(-0.6).minimumScaleFactor(0.7)
                    .foregroundStyle(blue).shadow(color: red.opacity(0.66), radius: 0, x: 0.7, y: 0.55)
                if !small {
                    ZStack(alignment: .topLeading) {
                        Canvas { ctx, _ in
                            for i in 0..<y.total where i != y.done && i != stamp {
                                let rect = CGRect(x: CGFloat(i%23)*pitch, y: CGFloat(i/23)*pitch, width: pitch*0.78, height: pitch*0.78)
                                ctx.fill(Path(rect), with: .color(i < y.done ? blue : blue.opacity(0.21)))
                            }
                        }
                        DMAnimation(c, fps: 8) { t in pulse(t, pitch*1.45) }
                            .frame(width: pitch, height: pitch)
                            .offset(x: CGFloat(y.done%23)*pitch, y: CGFloat(y.done/23)*pitch)
                        if let i = stamp {
                            Stamp(side: pitch*0.78).offset(x: CGFloat(i%23)*pitch, y: CGFloat(i/23)*pitch)
                        }
                    }.frame(width: pitch*23, height: pitch*16)
                }
            }
            .frame(width: w, height: h)
            .background(c.isPressed ? red.opacity(0.35).background(paper) : paper.background(paper))
            .overlay(RoundedRectangle(cornerRadius: h*0.16).strokeBorder(c.isPopupOpen ? blue : c.isHovered ? red : .clear, lineWidth: 2))
            .clipShape(RoundedRectangle(cornerRadius: h*0.16))
            .scaleEffect(c.isPressed ? 0.92 : 0.97)
            .tileValue("\(y.percent)% of \(y.year) complete")
        }
    }
}

struct PixelSheet: View {
    let c: PopupContext
    var body: some View {
        DayClock(preview: c.isPreview) { y, stamp in
            SheetPage(c: c, y: y, stamp: stamp).id(y.year)
        }
    }
}

@MainActor
final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var entries: [Int:Mark] = [:]
    @Published var error = false
    @Published var loaded = ""
    private var pending: Task<Void,Never>?
    func load(_ key: String) async {
        guard key != loaded else { return }
        do {
            await pending?.value
            let raw = try await DM.storageGet(key)
            entries = Mark.read(raw)
            loaded = key
            error = false
        } catch { self.error = true }
    }
    func save(_ key: String, _ marks: [Int:Mark]) {
        entries = marks
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                let encoded = try Mark.encode(marks)
                try await DM.storageSet(key, encoded)
                error = false
            } catch { self.error = true }
        }
    }
}

struct SheetPage: View {
    let c: PopupContext
    let y: PixelYear
    let stamp: Int?
    @State private var selected: Int?
    @State private var hover: Int?
    @ObservedObject private var journal = Journal.shared
    var marks: [Int:Mark] {
        if !c.isPreview { return journal.loaded == key ? journal.entries : [:] }
        if c.previewState == .empty { return [:] }
        return [19:Mark(sign:"◆"),76:Mark(sign:"✿"),151:Mark(sign:"♥"),y.done:Mark(note:"First day of the print fair"),321:Mark(sign:"★")]
    }
    var key: String { "pixels-\(y.year)" }
    var day: Int { selected ?? y.done }
    func set(_ mark: Mark?) {
        guard !c.isPreview, journal.loaded == key else { return }
        var updated = marks
        updated[day] = mark
        journal.save(key, updated)
    }
    var grid: some View {
        let marks = self.marks
        return ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                for i in 0..<y.total {
                    let p = y.center(i)
                    let box = CGRect(x:p.x-6.5,y:p.y-6.5,width:13,height:13)
                    if let mark = marks[i] {
                        ctx.draw(Text(mark.sign).font(.system(size: 15, weight: .heavy)).foregroundColor(red), at:p)
                    } else if i != y.done && i != stamp {
                        if i < y.done {
                            ctx.fill(Path(box.offsetBy(dx: 1, dy: 0.8)), with:.color(red.opacity(0.56)))
                            ctx.fill(Path(box), with:.color(blue.opacity(0.84 + Double((i*37)%13)/100)))
                        } else {
                            ctx.fill(Path(box), with:.color(blue.opacity(0.13)))
                        }
                    }
                    if i == day || i == hover || i == y.done {
                        ctx.stroke(Path(box.insetBy(dx:-1.5,dy:-1.5)), with:.color(i == y.done ? red : blue), lineWidth: i == hover ? 2 : 1)
                    }
                }
            }
            DMAnimation(c, fps: 8) { t in
                if marks[y.done] == nil { pulse(t, 12) }
                else { Rectangle().stroke(red, lineWidth: 1.5).scaleEffect(1 + sin(t*1.45)*0.1) }
            }.frame(width:16,height:16).position(y.center(y.done))
            if let stamp, marks[stamp] == nil { Stamp(side: 13).position(y.center(stamp)) }
        }
        .frame(width:527,height:252).contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let p): hover = y.hit(p)
            case .ended: hover = nil
            }
        }
        .onTapGesture { p in if let i = y.hit(p) { selected = i } }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Text(String(y.year)).font(.system(size: 48, weight:.black, design:.rounded))
                    .tracking(-2).shadow(color:red.opacity(0.78),radius:0,x:1.7,y:1.2)
                VStack(alignment:.leading,spacing: 4) {
                    Text("YEAR PIXELS").tracking(2).bold()
                    Text("\(y.done) of \(y.total) days passed")
                }
                Spacer()
                Text("\(y.percent)%").font(.system(size:42,weight:.black,design:.rounded)).foregroundStyle(red)
            }.frame(height:60)
            Rectangle().frame(height:2)
            HStack(spacing: 0) {
                Spacer()
                ForEach(1...31,id:\.self) { n in
                    Text(String(n)).font(.system(size:10,weight:.bold,design:.monospaced)).frame(width:17)
                }
            }.frame(height:26)
            HStack(spacing:0) {
                VStack(alignment:.leading,spacing:0) {
                    ForEach(0..<12,id:\.self) { m in
                        Text(months[m].prefix(3).uppercased()).bold().foregroundStyle(m == y.month(y.done) ? red : blue).frame(height:21)
                    }
                }
                Spacer()
                grid
            }
            HStack {
                Text(journal.error && !c.isPreview ? "Storage unavailable · Retry" : hover.map { y.label($0) } ?? "Hover for a date · Click to mark")
                    .bold()
                    .onTapGesture {
                        if journal.error && !c.isPreview {
                            if journal.loaded == key { journal.save(key, marks) }
                            else { Task { await journal.load(key) } }
                        }
                    }
                Spacer()
                Button { selected = nil } label: {
                    Text("■ TODAY  " + y.label(y.done)).foregroundStyle(red).bold()
                }
            }.frame(height:36)
            Rectangle().frame(height:1)
            HStack(spacing:6) {
                Text(y.label(day)).font(.system(size:17,weight:.bold))
                Spacer()
                ForEach(signs,id:\.self) { s in
                    Button { set(Mark(sign:s,note:marks[day]?.note ?? "")) } label: {
                        Text(s).font(.system(size:19)).frame(width:32,height:28)
                            .foregroundStyle(marks[day]?.sign == s ? paper : red)
                            .background(marks[day]?.sign == s ? red : red.opacity(0.09))
                    }
                }
                Button("Clear") { set(nil) }.disabled(marks[day] == nil).padding(.leading,6)
            }.frame(height:46)
            HStack {
                TextField("",text:Binding(get:{ marks[day]?.note ?? "" },set:{ value in
                    if !value.isEmpty || marks[day] != nil {
                        set(Mark(sign:marks[day]?.sign ?? "★",note:String(value.prefix(100))))
                    }
                }),prompt:Text("Add a note…").foregroundColor(blue.opacity(0.65)))
                .textFieldStyle(.plain).id(day)
                Text("\(marks[day]?.note.count ?? 0)/100").font(.caption)
            }.padding(.horizontal,10).frame(height:36).background(blue.opacity(0.07))
        }
        .padding(.horizontal,20)
        .frame(width:608,height:510)
        .font(.system(size:13,weight:.medium,design:.monospaced))
        .buttonStyle(.plain).foregroundStyle(blue).tint(red)
        .background(paper).environment(\.colorScheme,.light)
        .disabled(!c.isPreview && journal.loaded != key && !journal.error)
        .task { if !c.isPreview { await journal.load(key) } }
    }
}
