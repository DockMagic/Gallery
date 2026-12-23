import DockMagicKit
import SwiftUI

struct BrassOrrery: DockWidget {
    let id = "brass-orrery"
    let name = "Brass Orrery"
    let symbol = "sun.max.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:690,height:562)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples: [String] { ["Angled","Birthday","Saved skies","First save","Loading"] }
    func tile(_ c: TileContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            Miniature(c:c,day:c.isPreview ? OrreryPopup.sample : SkyDate.today(tick.date))
        }
    }
    func popup(_ c: PopupContext) -> some View { OrreryPopup(c:c) }
}

@MainActor
final class Library: ObservableObject {
    static let shared = Library()
    static let key = "brass.skies.v1"
    @Published var book = SkyBook()
    @Published var ready = false
    @Published var busy = false
    @Published var error = false
    var draft = ""

    func load() async {
        guard !ready, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if let saved = SkyBook.read(try await DM.storageGet(Self.key)) {
                book = saved
                ready = true
                error = false
            } else { error = true }
        } catch { self.error = true }
    }
    func toggle(_ day: Int) {
        guard ready, !busy else { return }
        var next = book
        next.toggle(day)
        busy = true
        Task {
            defer { busy = false }
            do {
                let payload = try next.encoded()
                try await DM.storageSet(Self.key,payload)
                book = next
                error = false
            } catch { self.error = true }
        }
    }
}

struct Inlay: ButtonStyle {
    var lit = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:12,weight:.semibold))
            .foregroundStyle(lit ? ink(0x321908):ivory)
            .background {
                let rim = RoundedRectangle(cornerRadius:7)
                if lit {
                    rim.fill(LinearGradient(colors:[ink(0xffe7ad),ink(0xe3af5b)],startPoint:.top,endPoint:.bottom))
                } else {
                    rim.fill(ink(0x351d13))
                    rim.stroke(gold.opacity(0.42),lineWidth:0.85)
                }
            }
            .brightness(configuration.isPressed ? -0.16:0)
            .contentShape(Rectangle())
    }
}

struct OrreryPopup: View {
    enum Mode { case clock, birthday, saved }
    static let sample = SkyDate.day(2029,1,6)!
    let c: PopupContext
    @StateObject private var library: Library
    @State private var mode: Mode
    @State private var selected: Int
    @State private var tilt: Double
    @State private var day: Double
    @State private var following = true
    @State private var lastAngle: Double?
    @State private var input = ""
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(c: PopupContext) {
        self.c = c
        let example = c.previewExample
        _mode = State(initialValue:example == "Birthday" ? .birthday :
                        example == "Saved skies" || example == "First save" ? .saved:.clock)
        _tilt = State(initialValue:example == "Angled" ? 1:0)
        _selected = State(initialValue:example == "Angled" ? 5 : example == "Loading" ? 0:2)
        _day = State(initialValue:Double(c.isPreview ? Self.sample:SkyDate.today()))
        _library = StateObject(wrappedValue:Self.makeLibrary(c))
    }

    static func makeLibrary(_ c: PopupContext) -> Library {
        guard c.isPreview else { return .shared }
        let result = Library()
        result.ready = c.previewExample != "Loading"
        if c.previewExample == "Saved skies" {
            for n in [0,3650,6901] { result.book.toggle(n) }
        }
        return result
    }
    var date: Int { Int(day.rounded()) }
    var saved: Bool { library.book.days.contains(date) }
    var motion: Animation? { reduced ? nil:.interactiveSpring(response:0.16,dampingFraction:0.96,blendDuration:0.06) }
    func jump(_ target: Int, live: Bool = false) {
        following = live
        mode = .clock
        day = SkyDate.limit(Double(target))
    }
    func step(_ n: Int) {
        following = false
        withAnimation(motion) { day = SkyDate.limit(Double(date+n)) }
    }
    var body: some View {
        VStack(spacing:10) {
            header.frame(height:36)
            HStack(spacing:10) {
                ZStack {
                    Plate(tilt:tilt)
                    Assembly(day:day,tilt:tilt,selected:selected)
                }
                .frame(width:440,height:440)
                .contentShape(Rectangle())
                .onTapGesture { pt in
                    if let i = Dial(tilt:tilt).hit(pt,day) {
                        selected = i
                        mode = .clock
                    }
                }
                .accessibilityLabel("Solar system. Use the planet arrows to explore all eight planets.")
                Group {
                    switch mode {
                    case .clock: controls
                    case .birthday: birthday
                    case .saved: collection
                    }
                }
                .frame(width:174,height:414)
                .frame(width:200,height:440)
                .background(ink(0x1c100c),in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).stroke(gold.opacity(0.47),lineWidth:1))
            }
            HStack {
                Text("Tap a planet to inspect it")
                Spacer()
                Text("Positions are approximate · Sizes and spacing are illustrative")
            }
            .font(.system(size:12,weight:.medium))
            .foregroundStyle(ivory.opacity(0.86))
            .padding(.horizontal,7)
            .frame(height:26)
        }
        .padding(20)
        .foregroundStyle(ivory)
        .background(Walnut())
        .environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await library.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            if following && !c.isPreview { day = Double(SkyDate.today()) }
        }
    }

    var header: some View {
        HStack(spacing:10) {
            Image(systemName:"sun.max").font(.system(size:23)).foregroundStyle(gold)
            Text("Brass Orrery").font(.custom("Georgia",size:26))
            Spacer()
            HStack(spacing:3) {
                forView("Top","circle",0)
                forView("Angled","oval",1)
            }
            .padding(3).background(ink(0x1d100b),in:RoundedRectangle(cornerRadius:9))
            Button {
                mode = mode == .saved ? .clock:.saved
            } label: {
                Label("Saved skies",systemImage:"bookmark").frame(width:113,height:30)
            }.buttonStyle(Inlay(lit:mode == .saved))
        }.padding(.horizontal,4)
    }

    func forView(_ title: String,_ symbol: String,_ value: Double) -> some View {
        Button {
            withAnimation(reduced ? nil:.smooth(duration:0.54)) { tilt = value }
        } label: {
            Label(title,systemImage:symbol).frame(width:value == 0 ? 66:85,height:28)
        }.buttonStyle(Inlay(lit:tilt == value))
    }

    func arrow(_ title: String,_ right: Bool,_ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:right ? "chevron.right":"chevron.left")
                .font(.system(size:13,weight:.semibold))
                .foregroundStyle(gold)
                .frame(width:23,height:29)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).help(title)
    }

    var controls: some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                arrow("Previous day",false) { step(-1) }.disabled(date <= SkyDate.range.lowerBound)
                Text(SkyDate.label(date)).font(.custom("Georgia",size:20)).monospacedDigit().frame(maxWidth:.infinity)
                arrow("Next day",true) { step(1) }.disabled(date >= SkyDate.range.upperBound)
            }.frame(height:32)
            HStack(spacing:7) {
                Button { jump(SkyDate.today(),live:true) } label: {
                    Text("Today").frame(width:64,height:28)
                }
                Button {
                    input = library.draft
                    mode = .birthday
                } label: {
                    Label("Birthday",systemImage:"calendar").frame(width:103,height:28)
                }
            }.buttonStyle(Inlay()).padding(.top,7)
            Movement(day:day)
                .frame(width:198,height:144)
                .contentShape(Rectangle())
                .gesture(cranking)
                .help("Drag clockwise to go forward or counterclockwise to go back.")
                .accessibilityLabel("Time crank")
                .accessibilityAdjustableAction { direction in step(direction == .increment ? 30:-30) }
            Text("Drag crank · 1 year per turn")
                .font(.system(size:12,weight:.medium)).foregroundStyle(gold).frame(height:17)
            saveControl.padding(.top,13)
            Spacer(minLength:8)
            Rectangle().fill(gold.opacity(0.32)).frame(height:1)
            Spacer(minLength:8)
            inspection
        }
    }

    var cranking: some Gesture {
        DragGesture(minimumDistance:1)
            .onChanged { v in
                let p = Movement.hub
                guard p.distance(v.location) > 10 else { lastAngle = nil; return }
                let a = atan2(v.location.y-p.y,v.location.x-p.x)
                defer { lastAngle = a }
                guard let from = lastAngle else { return }
                following = false
                withAnimation(motion) { day = SkyDate.limit(day+Crank.delta(from:from,to:a)) }
            }
            .onEnded { _ in
                lastAngle = nil
                withAnimation(motion) { day = day.rounded() }
            }
    }

    @ViewBuilder var saveControl: some View {
        if library.ready {
            Button { library.toggle(date) } label: {
                Label(library.error ? "Save failed · Retry" : saved ? "Saved · Remove":"Save sky",
                      systemImage:saved ? "bookmark.fill":"bookmark")
                    .frame(width:174,height:32)
            }.buttonStyle(Inlay(lit:!saved)).disabled(library.busy)
        } else {
            recovery
        }
    }
    var recovery: some View {
        Button { Task { await library.load() } } label: {
            Text(library.error ? "Load failed · Retry":"Loading saved skies").frame(width:174,height:32)
        }.buttonStyle(Inlay()).disabled(library.busy)
    }

    var inspection: some View {
        VStack(spacing:9) {
            HStack(spacing:0) {
                arrow("Previous planet",false) { selected = (selected+7)%8 }
                Spacer(minLength:0)
                Canvas { g,s in
                    g.globe(selected,CGPoint(x:s.width/2,y:s.height/2),selected == 5 ? 11:15)
                }.frame(width:44,height:44)
                Text(Planet.all[selected].name).font(.custom("Georgia",size:18))
                Spacer(minLength:0)
                arrow("Next planet",true) { selected = (selected+1)%8 }
            }
            stat("From Sun", String(format:"%.2f AU",Planet.all[selected].at(day).distance))
                .help("One astronomical unit is about 150 million kilometres.")
            stat("Year length",Planet.all[selected].yearText)
        }.padding(.bottom,6)
    }
    func stat(_ name: String,_ value: String) -> some View {
        HStack(spacing:3) {
            Text(name).font(.system(size:12)).foregroundStyle(gold)
            Spacer(minLength:0)
            Text(value).font(.system(size:13,weight:.semibold)).monospacedDigit()
        }.frame(height:20)
    }

    var birthday: some View {
        let target = SkyDate.parse(input)
        return VStack(spacing:13) {
            Image(systemName:"calendar").font(.system(size:29)).foregroundStyle(gold)
            Text("Birthday sky").font(.custom("Georgia",size:21))
            Text("Enter any date from\n1800 through 2200.").font(.system(size:13))
            TextField("YYYY-MM-DD",text:$input)
                .textFieldStyle(.plain).font(.system(size:17,weight:.medium)).monospacedDigit()
                .multilineTextAlignment(.center).focused($focused)
                .padding(9).background(.black.opacity(0.42),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).stroke(gold.opacity(0.67)))
                .onChange(of:input) { _,v in
                    library.draft = String(v.prefix(40))
                    if v.count > 40 { input = library.draft }
                }
                .onSubmit { if let target { jump(target) } }
                .onAppear { if !c.isPreview { focused = true } }
            Text(target.map(SkyDate.label) ?? (input.isEmpty ? "Year, month, day":"Use a valid YYYY-MM-DD"))
                .font(.system(size:12)).foregroundStyle(gold)
            Button { if let target { jump(target) } } label: {
                Text("Show sky").frame(width:174,height:32)
            }.buttonStyle(Inlay(lit:true)).disabled(target == nil).opacity(target == nil ? 0.56:1)
            Button { mode = .clock } label: { Text("Back").frame(width:174,height:30) }.buttonStyle(Inlay())
            Text("Choose Save sky after you jump to keep the date on this device.")
                .font(.system(size:12)).foregroundStyle(ivory.opacity(0.8))
        }.multilineTextAlignment(.center)
    }

    var collection: some View {
        VStack(spacing:15) {
            Text("Saved skies").font(.custom("Georgia",size:21)).padding(.top,6)
            if !library.ready {
                Spacer()
                recovery
                Spacer()
            } else if library.book.days.isEmpty {
                Spacer()
                Image(systemName:"bookmark").font(.system(size:32)).foregroundStyle(gold)
                Text("No skies saved yet").font(.system(size:15,weight:.medium))
                Text("Turn the crank or choose a birthday, then select Save sky.")
                    .font(.system(size:13)).multilineTextAlignment(.center).foregroundStyle(gold)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:8) {
                        ForEach(library.book.days,id:\.self) { n in
                            Button { jump(n) } label: {
                                HStack {
                                    Text(SkyDate.label(n)).font(.system(size:14,weight:.medium))
                                    Spacer()
                                    Image(systemName:"chevron.right")
                                }.padding(.horizontal,11).frame(width:160,height:37)
                            }.buttonStyle(Inlay(lit:date == n))
                        }
                    }.padding(.vertical,2)
                }
                Text("Open a sky to remove it.").font(.system(size:12)).foregroundStyle(gold)
            }
            Button { mode = .clock } label: { Text("Back to orrery").frame(width:174,height:32) }.buttonStyle(Inlay())
        }
    }
}
