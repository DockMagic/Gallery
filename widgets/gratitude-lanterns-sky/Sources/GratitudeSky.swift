import SwiftUI
import DockMagicKit

struct GratitudeSky: DockWidget {
    let id = "gratitude-sky"
    let name = "Gratitude Sky"
    let symbol = "moon.stars"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Full month"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 480, height: 490)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { SkyTile(c: c) }
    func popup(_ c: PopupContext) -> some View { SkyPopup(c: c) }
}

struct SkyDay: Equatable {
    let month: Int
    let day: Int
    init(_ date: Date, zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let parts = cal.dateComponents([.year,.month,.day], from: date)
        month = parts.year! * 12 + parts.month! - 1
        day = parts.day!
    }
    static func title(_ m: Int) -> String {
        let names = Calendar(identifier: .gregorian).englishMonths
        return "\(names[m % 12]) \(m / 12)"
    }
}
extension Calendar {
    var englishMonths: [String] {
        var cal = self
        cal.locale = Locale(identifier: "en_US")
        return cal.monthSymbols
    }
}

struct SkyBook: Codable {
    static func slot(_ day: Int) -> Int { (day*13+4)%32 }
    var pages: [Int:[Int:String]] = [:]
    var draft = ""
    var clean: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    mutating func release(_ today: SkyDay) -> Bool {
        guard !clean.isEmpty, pages[today.month]?[today.day] == nil else { return false }
        pages[today.month, default: [:]][today.day] = clean
        draft = ""
        return true
    }
    func encoded() -> String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func decode(_ str: String?) -> SkyBook? {
        guard let str else { return SkyBook() }
        return try? JSONDecoder().decode(Self.self, from: Data(str.utf8))
    }
    static func sample(_ full: Bool, _ empty: Bool) -> SkyBook {
        var book = SkyBook()
        if !empty {
            for i in full ? Array(1...31) : [1,2,4,5,8,10,11,14,16,18,20,21] {
                book.pages[2026*12+11, default: [:]][i] = "The smell of rain through an open window."
            }
        }
        return book
    }
}

@MainActor final class SkyStore: ObservableObject {
    static let shared = SkyStore()
    let key = "gratitude.sky"
    @Published var book: SkyBook
    @Published var error = false
    @Published var loading = true
    var writer: Task<Void,Never>?
    init() {
        book = SkyBook()
        Task {
            defer { loading = false }
            do {
                guard let saved = SkyBook.decode(try await DM.storageGet(key)) else { error = true; return }
                book = saved
            } catch { self.error = true }
        }
    }
    func save(_ next: SkyBook) -> Bool {
        guard !error, let str = next.encoded(), str.utf8.count < 512000 else {
            error = true
            return false
        }
        let prior = writer
        writer = Task {
            await prior?.value
            do { try await DM.storageSet(key, str) } catch { self.error = true }
        }
        book = next
        return true
    }
}

func skyToday(_ date: Date, _ preview: Bool, _ full: Bool) -> SkyDay {
    preview ? SkyDay(Date(timeIntervalSince1970: full ? 1798718400 : 1798027200), zone: .gmt) : SkyDay(date)
}

extension Color {
    init(sky n: Int) {
        self.init(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
    }
}

struct Dusk: View {
    let small: Bool
    var quiet = false
    var body: some View {
        LinearGradient(colors: [0x251538,0x5c3266,0xa54e78,0xf58474,0xffbe83].map(Color.init(sky:)), startPoint: .top, endPoint: .bottom)
            .overlay {
                Canvas { g,s in
                    let w = s.width, h = s.height
                    func rand(_ i: Int) -> CGFloat {
                        let v = sin(Double(i)*76.29)*4387
                        return v - floor(v)
                    }
                    if !small {
                        for i in 1...125 {
                            let x = rand(i)*w, y = 65+rand(i+431)*(h-125)
                            if quiet && y > 100 && y < 190 { continue }
                            let d = 0.5+rand(i+311)*1.3
                            g.fill(Path(ellipseIn: CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.45)))
                        }
                        for i in 1...80 {
                            let x = rand(i)*w, y = h*(0.61+0.28*rand(i+151))
                            let a = 30+110*rand(i+311)
                            var p = Path()
                            p.move(to: CGPoint(x:x-a,y:y))
                            p.addQuadCurve(to:CGPoint(x:x+a,y:y-6),control:CGPoint(x:x,y:y-2-14*rand(i)))
                            g.fill(p,with:.color(Color(sky:0xffdd9a).opacity(0.08)))
                        }
                        var moon = Path()
                        moon.move(to:CGPoint(x:46,y:20))
                        moon.addCurve(to:CGPoint(x:62,y:40),control1:CGPoint(x:23,y:31),control2:CGPoint(x:46,y:57))
                        moon.addCurve(to:CGPoint(x:46,y:20),control1:CGPoint(x:49,y:44),control2:CGPoint(x:41,y:32))
                        g.fill(moon,with:.color(Color(sky:0xffedbc)))
                    }
                    for (j,n) in [0xb35b72,0x733862,0x422345,0x26162f].enumerated() {
                        var p = Path()
                        p.move(to:CGPoint(x:0,y:h))
                        let steps = small ? 42 : 480
                        for i in 0...steps {
                            let t = CGFloat(i)/CGFloat(steps)
                            let phase = CGFloat(j)*3.4
                            let wave = sin(t*10+phase)*0.035 + cos(t*23+phase)*0.012 + sin(t*57)*0.005
                            let y = 0.88 + CGFloat(j)*0.042 - abs(t-0.5)*0.2 + wave - rand(i+j)*0.012
                            p.addLine(to:CGPoint(x:t*w,y:y*h))
                        }
                        p.addLine(to:CGPoint(x:w,y:h))
                        g.fill(p,with:.color(Color(sky:n)))
                    }
                }
            }.clipped()
    }
}

struct SkyTile: View {
    // Farthest-candidate scatter, ordered so each new light keeps the earlier ones in place.
    static let lights: [CGPoint] = [
        CGPoint(x:0.7400,y:0.4100),
        CGPoint(x:0.5682,y:0.7439),
        CGPoint(x:0.9244,y:0.7355),
        CGPoint(x:0.5671,y:0.1626),
        CGPoint(x:0.9172,y:0.1353),
        CGPoint(x:0.5554,y:0.4576),
        CGPoint(x:0.7423,y:0.6918),
        CGPoint(x:0.9171,y:0.4618),
        CGPoint(x:0.7382,y:0.1789),
        CGPoint(x:0.6627,y:0.5611),
        CGPoint(x:0.8503,y:0.3152),
        CGPoint(x:0.6285,y:0.3159),
        CGPoint(x:0.8089,y:0.5401),
        CGPoint(x:0.5363,y:0.3132),
        CGPoint(x:0.8344,y:0.6969),
        CGPoint(x:0.8259,y:0.1756),
        CGPoint(x:0.8875,y:0.5918),
        CGPoint(x:0.5622,y:0.5872),
        CGPoint(x:0.7641,y:0.2915),
        CGPoint(x:0.6436,y:0.7285),
        CGPoint(x:0.9269,y:0.3142),
        CGPoint(x:0.6631,y:0.2107),
        CGPoint(x:0.8140,y:0.4258),
        CGPoint(x:0.6559,y:0.4492),
        CGPoint(x:0.7272,y:0.5193),
        CGPoint(x:0.6107,y:0.5128),
        CGPoint(x:0.6921,y:0.3005),
        CGPoint(x:0.8731,y:0.2249),
        CGPoint(x:0.6358,y:0.6400),
        CGPoint(x:0.6200,y:0.1554),
        CGPoint(x:0.8679,y:0.3978),
    ]
    static let glow = Gradient(stops: [
        .init(color:Color(sky:0xffffee),location:0),
        .init(color:Color(sky:0xfff8ac),location:0.18),
        .init(color:Color(sky:0xffb338),location:0.30),
        .init(color:Color(sky:0xff7a26).opacity(0.56),location:0.46),
        .init(color:Color(sky:0xff8326).opacity(0),location:1)
    ])

    let c: TileContext
    @ObservedObject var store = SkyStore.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let full = c.previewExample == "Full month"
            let day = skyToday(tick.date,c.isPreview,full)
            let book = c.isPreview ? SkyBook.sample(full,c.previewState == .empty || c.previewState == .loading) : store.book
            let page = book.pages[day.month] ?? [:]
            let loading = c.isPreview ? c.previewState == .loading : store.loading || store.error
            let due = !loading && page[day.day] == nil
            let w = c.size.width, h = c.size.height
            let r = min(w,h)*0.21
            ZStack {
                Dusk(small:true)
                Canvas { g,s in
                    let scale = min(s.height,s.width*0.64)
                    let density = min(1, sqrt(10 / Double(max(1,page.count))))
                    for (i,point) in Self.lights.prefix(page.count).enumerated() {
                        let center = CGPoint(x:point.x*s.width,y:point.y*s.height)
                        let variation = 0.88 + 0.14 * sin(Double(i)*4.3+1)
                        let radius = max(1.95,scale*0.122*density*variation)
                        let bounds = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
                        g.fill(Path(ellipseIn:bounds),with:.radialGradient(Self.glow,center:center,startRadius:0,endRadius:radius))
                    }
                }
                if page.isEmpty {
                    Image(systemName:"moon.fill").font(.system(size:max(10,h*0.33))).foregroundStyle(Color(sky:0xffe6b1)).position(x:w*0.68,y:h*0.46)
                }
                if loading { Image(systemName:"sparkles").font(.system(size:max(11,h*0.4))).foregroundStyle(.white).position(x:w*0.28,y:h*0.42) } else {
                Text("\(page.count)").font(.system(size:max(11,min(h*0.43,w*0.29)),weight:.semibold,design:.rounded))
                    .foregroundStyle(.white).fixedSize().position(x:max(w*0.25,10.5),y:h*0.49)
                }
                if due {
                    let diameter = max(4,min(w*0.09,h*0.115))
                    Circle().strokeBorder(.white,lineWidth:max(1,diameter*0.21))
                        .frame(width:diameter,height:diameter)
                        .position(x:max(w*0.42,16),y:max(h*0.18,3.6))
                }
            }
            .frame(width:w,height:h)
            .clipShape(RoundedRectangle(cornerRadius:r))
            .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(.white.opacity(c.isPopupOpen ? 0.9 : c.isHovered ? 0.55 : 0.14),lineWidth:c.isPopupOpen ? 2 : 1))
            .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.07 : 0)
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .tileValue("\(page.count) lanterns this month" + (due ? ", write today" : ""))
        }
    }
}

struct PaperLight: View {
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[.yellow.opacity(0.68),.orange.opacity(0.32),.orange.opacity(0)],center:.center,startRadius:1,endRadius:27))
                .frame(width:54,height:54)
            Canvas { g,_ in
                var p = Path()
                p.move(to:CGPoint(x:4,y:26))
                p.addLine(to:CGPoint(x:0,y:6))
                p.addCurve(to:CGPoint(x:22,y:6),control1:CGPoint(x:0,y:-1),control2:CGPoint(x:22,y:-1))
                p.addLine(to:CGPoint(x:18,y:26))
                p.closeSubpath()
                g.fill(p,with:.linearGradient(Gradient(colors:[Color(sky:0xff6834),Color(sky:0xffac32),Color(sky:0xfffead)]),startPoint:.zero,endPoint:CGPoint(x:0,y:24)))
                g.stroke(p,with:.color(.yellow.opacity(0.7)),lineWidth:0.7)
                for x in [5,17] {
                    var seam = Path()
                    seam.move(to:CGPoint(x:x,y:2))
                    seam.addLine(to:CGPoint(x:x == 5 ? 7 : 15,y:26))
                    g.stroke(seam,with:.color(.brown.opacity(0.28)),lineWidth:0.8)
                }
                g.fill(Path(ellipseIn:CGRect(x:4,y:24,width:14,height:4)),with:.color(Color(sky:0xbf4626)))
                g.fill(Path(ellipseIn:CGRect(x:8,y:21,width:6,height:6)),with:.color(.white))
            }.frame(width:22,height:30)
        }.frame(width:42,height:42)
    }
}

struct SkyPopup: View {
    let c: PopupContext
    @ObservedObject var store = SkyStore.shared
    @State var past: Int?
    @State var selection: Int?
    @State var rising: Int?
    @Environment(\.accessibilityReduceMotion) var reduce
    let gold = Color(sky:0xffd396)
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let full = c.previewExample == "Full month"
            let today = skyToday(tick.date,c.isPreview,full)
            let book = c.isPreview ? SkyBook.sample(full,c.previewState == .empty || c.previewState == .loading) : store.book
            let month = past ?? today.month
            let page = book.pages[month] ?? [:]
            let chosen = selection ?? (month == today.month ? today.day : page.keys.max() ?? 1)
            let previous = book.pages.keys.filter{$0 < month}.max()
            let next = book.pages.keys.filter{$0 > month && $0 < today.month}.min() ?? today.month
            VStack(spacing:0) {
                ZStack(alignment:.top) {
                    Dusk(small:false,quiet:page.isEmpty)
                    HStack(spacing:12) {
                        Button { past = previous; selection = nil } label: {
                            Image(systemName:"chevron.left").frame(width:30,height:30)
                        }.disabled(previous == nil).accessibilityLabel("Previous sky")
                        Text(SkyDay.title(month)).font(.system(size:16,weight:.medium)).frame(width:145)
                        Button { past = next == today.month ? nil : next; selection = nil } label: {
                            Image(systemName:"chevron.right").frame(width:30,height:30)
                        }.disabled(month == today.month).accessibilityLabel("Next sky")
                    }.padding(.top,18)
                    if page.isEmpty {
                        VStack(spacing:8) {
                            Text((c.isPreview ? c.previewState == .loading : store.loading) ? "Gathering your lanterns" : "Gratitude Sky")
                                .font(.system(size:30,design:.serif))
                            if c.isPreview ? c.previewState != .loading : !store.loading && !store.error {
                                Text("Write below to light your first lantern.").font(.system(size:14))
                            }
                        }.padding(.top,113)
                    } else {
                        DMAnimation(c, fps: 8) { t in
                            ZStack {
                                ForEach(page.keys.sorted(),id:\.self) { d in
                                    let slot = SkyBook.slot(d)
                                    let x = 50.0 + Double(slot%8)*54 + sin(Double(d)*13)*6
                                    let y = 87.0 + Double(slot/8)*49 + cos(Double(d)*5)*5
                                    let phase = t*0.84+Double(d)*2.1
                                    Button { selection = d } label: {
                                        PaperLight()
                                            .scaleEffect(0.9+0.15*sin(Double(d)))
                                            .rotationEffect(.degrees(sin(phase)*5))
                                            .overlay(Circle().stroke(.white.opacity(chosen == d ? 0.85 : 0),lineWidth:1.2))
                                            .contentShape(Rectangle())
                                    }
                                    .accessibilityLabel("Read day \(d)")
                                    .position(x:x+sin(phase)*2,y:y+cos(phase)*2)
                                    .offset(x:rising == d ? 240-x : 0,y:rising == d ? 292-y : 0)
                                    .animation(.easeOut(duration:2.8),value:rising)
                                }
                            }.frame(width:480,height:318)
                        }
                    }
                }.frame(height:318).clipped()
                VStack(alignment:.leading,spacing:11) {
                    if c.isPreview ? c.previewState == .loading : store.loading {
                        Text("Opening your journal").font(.headline)
                    } else if !c.isPreview && store.error {
                        Text("Journal unavailable").font(.headline)
                        Text("Check local storage before writing again.")
                    } else if let note = page[chosen] {
                        HStack {
                            Text("\(Calendar(identifier:.gregorian).englishMonths[month%12]) \(chosen), \(month/12)").foregroundStyle(gold)
                            Spacer()
                            if month != today.month || chosen != today.day {
                                Button("Back to today") { selection = nil; past = nil }.foregroundStyle(gold)
                            }
                        }
                        ScrollView {
                            Text(note).font(.system(size:19,design:.serif)).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                        }
                        Text("Click a lantern to read its note.").foregroundStyle(.white.opacity(0.75))
                    } else {
                        Text("What are you grateful for today?").font(.system(size:20,design:.serif))
                        TextField("A moment worth remembering",text:Binding(get:{book.draft},set:{ value in
                            var updated = store.book
                            updated.draft = String(value.prefix(240))
                            _ = store.save(updated)
                        }),axis:.vertical)
                        .lineLimit(2...2).textFieldStyle(.plain).font(.system(size:15))
                        .padding(10).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:10))
                        HStack {
                            Text(page.isEmpty ? "One lantern each day" : "Click a lantern to read its note.").foregroundStyle(.white.opacity(0.8))
                            Spacer()
                            Text("\(book.draft.count)/240").font(.system(size:11)).foregroundStyle(.white.opacity(0.7))
                            Button {
                                var updated = store.book
                                let now = SkyDay(Date())
                                guard now == today, updated.release(now), store.save(updated) else { return }
                                selection = nil
                                if !reduce { rising = now.day }
                            } label: {
                                Label("Release",systemImage:"arrow.up").font(.system(size:14,weight:.semibold))
                                    .padding(.horizontal,18).frame(height:34).background(gold,in:Capsule()).foregroundStyle(Color(sky:0x321b38))
                            }.disabled(book.clean.isEmpty).keyboardShortcut(.return,modifiers:.command)
                        }
                    }
                }.padding(.horizontal,22).padding(.vertical,16).frame(width:480,height:172,alignment:.topLeading)
                    .background(Color(sky:0x26162f))
            }
            .onChange(of:today) { _,_ in past = nil; selection = nil; rising = nil }
            .task(id:rising) {
                if rising != nil {
                    try? await Task.sleep(for:.milliseconds(100))
                    if !Task.isCancelled { rising = nil }
                }
            }
            .buttonStyle(.plain).foregroundStyle(Color(sky:0xfff3df)).font(.system(size:13))
        }
    }
}
