import DockMagicKit
import SwiftUI
import Combine
import AppKit

struct OneThing: DockWidget {
    let id = "one-thing"
    let name = "One Thing"
    let symbol = "flag.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Finished", "Long sentence"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 378, height: 390)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { BannerTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Desk(c: c) }
}

struct Ledger: Codable, Equatable {
    struct Entry: Codable, Equatable { let text: String; let date: Date }
    var draft = ""
    static func input(_ raw: String) -> String { String(raw.prefix(40).map { $0.isNewline ? Character(" ") : $0 }) }
    var entries: [Entry] = []
    var title: String { draft.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ") }
    func day(_ offset: Int, at now: Date, calendar: Calendar = .current) -> [Entry] {
        guard let date = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return [] }
        return Array(entries.filter { calendar.isDate($0.date, inSameDayAs: date) }.prefix(3))
    }
    mutating func prune(_ now: Date, calendar: Calendar = .current) {
        entries = day(0, at: now, calendar: calendar) + day(-1, at: now, calendar: calendar)
    }
    mutating func finish(_ now: Date, calendar: Calendar = .current) {
        guard !title.isEmpty else { return }
        entries.insert(Entry(text: title, date: now), at: 0)
        draft = ""
        prune(now, calendar: calendar)
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ raw: String?) throws -> Ledger {
        guard let raw else { return Ledger() }
        return try JSONDecoder().decode(Self.self, from: Data(raw.utf8))
    }
}

@MainActor final class DeskModel: ObservableObject {
    static let shared = DeskModel()
    @Published var ledger = Ledger()
    @Published var ready = false
    @Published var error = false
    @Published var crossed = ""
    private var writer: Task<Void, Never>?
    private let key = "one-thing-ledger"
    private var loading = false

    // Only live surfaces have a storage connection. Share one read across
    // the tile and popup, even if either disappears during startup.
    func start() {
        guard !ready, !loading else { return }
        loading = true
        Task { await load() }
    }
    private func load() async {
        defer { loading = false }
        error = false
        do {
            ledger = try Ledger.decode(try await DM.storageGet(key))
            ready = true
            rollover()
        } catch { self.error = true }
    }
    func rollover() {
        guard ready else { return }
        let old = ledger
        ledger.prune(.now)
        if ledger != old { save() }
    }
    func save() {
        guard ready else { return }
        let previous = writer, snapshot = ledger
        writer = Task {
            await previous?.value
            do { try await DM.storageSet(key, snapshot.encoded()); error = false }
            catch { self.error = true }
        }
    }
    func finish() {
        guard ready, crossed.isEmpty, !ledger.title.isEmpty else { return }
        crossed = ledger.title
        ledger.finish(.now)
        save()
        Task {
            try? await Task.sleep(for: .milliseconds(1350))
            crossed = ""
        }
    }
}

let ink = Color(red: 0.16, green: 0.105, blue: 0.08)
let cream = Color(red: 1, green: 0.94, blue: 0.79)
let coral = Color(red: 1, green: 0.39, blue: 0.24)
let mint = Color(red: 0.52, green: 0.84, blue: 0.73)
let desk = Color(red: 0.065, green: 0.15, blue: 0.15)

func sample(_ empty: Bool, _ example: String?) -> String {
    empty ? "" : example == "Long sentence" ? "Send the revised proposal before lunch" : "Finish the sketch"
}

struct Lettering {
    let lines: [String]
    let size: CGFloat
    init(_ value: String, width: CGFloat, height: CGFloat) {
        let font = NSFont(name: "MarkerFelt-Wide", size: 30) ?? .boldSystemFont(ofSize: 30)
        func measure(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: [.font: font]).width }
        let words = value.split(separator: " ").map(String.init)
        var best = [value], widest = measure(value)
        if words.count > 1 {
            for i in 1..<words.count {
                let pair = [words[..<i].joined(separator: " "), words[i...].joined(separator: " ")]
                let extent = max(measure(pair[0]), measure(pair[1]))
                if extent < widest { best = pair; widest = extent }
            }
        }
        if widest > width * 29 / 10 && value.count > 1 {
            let mid = (value.count+1)/2
            let pair = [String(value.prefix(mid)),String(value.dropFirst(mid))]
            let extent = max(measure(pair[0]),measure(pair[1]))
            if extent < widest * 0.8 { best = pair; widest = extent }
        }
        lines = best
        size = min(height * (best.count == 1 ? 0.69 : 0.36), width * 29 / max(1,widest))
    }
}

struct Swing {
    static let limit = 3.0
    static let stops: [(degrees: Double, ms: Int)] = [(limit,160),(-1.9,320),(1.05,310),(-0.52,300),(0.19,280),(0,220)]
    static func fiberCount(width: CGFloat, height: CGFloat) -> Int {
        let count = width * height / 24
        guard count.isFinite, width > 0, height > 0 else { return 0 }
        return Int(min(count, 2400))
    }
    static func inset(_ size: CGSize) -> CGSize {
        // Reserve the maximum travel about the pin, even at the widest Dock size.
        let sine = sin(limit * .pi / 180)
        return CGSize(width: ceil(size.height * sine) + 1, height: ceil(size.width * sine / 2) + 1)
    }
}

struct Sign: View {
    let title: String
    let done: Bool
    var tiny = false
    var popup = false
    var preview = false
    var hovered = false
    var visible = true
    @State private var swingID = 0
    @State private var angle = 0.0
    @State private var editID = 0
    private var canMove: Bool { visible && !preview && !reduced && !tiny }
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var progress = 0.0
    var body: some View {
        GeometryReader { geo in
            let inset = Swing.inset(geo.size)
            let w = max(1,geo.size.width - 2 * inset.width)
            let h = max(1,geo.size.height - 2 * inset.height)
            let display = title.isEmpty ? (popup ? "What matters most?" : "One Thing") : title
            let lettering = Lettering(display, width: w * 0.88, height: h * 0.72)
            let flag = tiny || (!popup && w < 120 && lettering.size < 7.4)
            let p = preview || reduced || !visible ? (done ? 0.72 : 0.0) : progress
            ZStack {
                if flag {
                    Image(systemName: done ? "checkmark.seal.fill" : "flag.fill")
                        .font(.system(size: min(w,h)*0.72, weight: .bold))
                        .foregroundStyle(done ? mint : coral)
                        .shadow(color: ink, radius: 1, y: 1)
                } else {
                    ZStack {
                    Canvas { ctx, s in
                        func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x: x*w,y: y*h) }
                        func circle(_ x: CGFloat,_ y: CGFloat,_ r: CGFloat,_ color: Color) {
                            ctx.fill(Path(ellipseIn: CGRect(x:x*w-r,y:y*h-r,width:r*2,height:r*2)),with:.color(color))
                        }
                        let rect = CGRect(x: 0,y: h*0.19,width:w,height:h*0.79)
                        let board = Path(roundedRect:rect,cornerRadius:h*0.048)
                        ctx.fill(board.offsetBy(dx:0,dy:h*0.02),with:.color(ink))
                        ctx.fill(board,with:.linearGradient(Gradient(colors:[
                            Color(red:0.96,green:0.78,blue:0.53),Color(red:0.83,green:0.59,blue:0.35)
                        ]),startPoint:point(0,0.2),endPoint:point(0.26,1)))
                        var fibers = Path()
                        for i in 0..<Swing.fiberCount(width:w,height:h) {
                            let x = CGFloat((i*157)%997)/1000
                            let y = CGFloat((i*313+i*i*7)%991)/1350+0.215
                            fibers.move(to:point(x,y))
                            fibers.addLine(to:point(min(0.99,x+0.009),y+0.003))
                        }
                        ctx.stroke(fibers,with:.color(ink.opacity(0.16)),lineWidth:0.65)
                        for x in [0.105,0.895] {
                            circle(x,0.27,h*0.047,cream.opacity(0.65))
                            circle(x,0.27,h*0.037,ink)
                            var rope = Path()
                            rope.move(to:point(x,0.27))
                            rope.addQuadCurve(to:point(0.5,0.064),control:point((x+0.5)/2,0.19))
                            ctx.stroke(rope,with:.color(ink),lineWidth:h*0.041)
                            ctx.stroke(rope,with:.color(cream),lineWidth:h*0.023)
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(lettering.lines.indices,id:\.self) { i in
                            Text(verbatim: lettering.lines[i])
                                .font(.custom("MarkerFelt-Wide",size:lettering.size))
                                .lineLimit(1).minimumScaleFactor(0.5)
                        }
                    }.foregroundStyle(ink).frame(width:w*0.89,height:h*0.68)
                        .position(x:w/2,y:h*0.605)
                    }
                    .frame(width:w,height:h)
                    .rotationEffect(.degrees(preview && hovered ? Swing.limit : (canMove ? angle : 0)),anchor:UnitPoint(x:0.5,y:0.061))
                    ZStack {
                        Circle().fill(ink).frame(width:h*0.132,height:h*0.132).offset(y:h*0.01)
                        Circle().fill(coral).frame(width:h*0.11,height:h*0.11)
                        Circle().fill(cream).frame(width:h*0.032,height:h*0.032).offset(x:-h*0.018,y:-h*0.018)
                    }.position(x:w/2,y:h*0.061)
                    if done { Scraps(progress:p) }
                }
            }.frame(width:w,height:h)
                .position(x:geo.size.width/2,y:geo.size.height/2)
                .onChange(of:title) { _, _ in
                    if canMove && !flag { editID += 1 }
                }
                .onChange(of:hovered) { _, entered in
                    if entered && canMove && !flag { swingID += 1 }
                }
                .onHover { entered in
                    if popup && entered && canMove { swingID += 1 }
                }
                .onChange(of:canMove && !flag) { _, enabled in
                    if !enabled { swingID = 0; editID = 0; angle = 0 }
                }
        }
        .task(id:editID) {
            guard editID != 0, canMove else { return }
            // Let a burst of keystrokes produce one swing.
            do { try await Task.sleep(for:.milliseconds(160)) } catch { return }
            if !Task.isCancelled { swingID += 1 }
        }
        .task(id:swingID) {
            guard swingID != 0, canMove else { return }
            let direction = angle > 0 ? -1.0 : 1.0
            for stop in Swing.stops {
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration:Double(stop.ms)/1000)) {
                    angle = direction * stop.degrees
                }
                do { try await Task.sleep(for:.milliseconds(stop.ms)) } catch { return }
            }
        }
        .onChange(of:done,initial:true) { _, active in
            progress = 0
            if active && canMove {
                withAnimation(.linear(duration:1.2)) { progress = 1 }
            }
        }
    }
}

struct Scraps: View, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { ctx, s in
            let w = s.width, h = s.height
            let end = min(1,progress*4)
            for i in 0..<9 {
                var brush = Path()
                let y = 0.63+Double(i)*0.012
                brush.move(to:CGPoint(x:w*0.045,y:h*y))
                brush.addLine(to:CGPoint(x:w*(0.045+end*(0.91-Double(i%3)*0.012)),y:h*(y-end*0.18)))
                ctx.stroke(brush,with:.color(Color(red:0.74,green:0.15,blue:0.065).opacity(0.88)),lineWidth:h*0.025)
            }
            let t = max(0,(progress-0.18)/0.82)
            for i in 0..<26 {
                let a = Double(i*37)
                let x = w*(0.5+0.46*sin(a)*sqrt(t))
                let y = h*(0.59-(1.42+0.44*cos(a*4))*t+1.61*t*t)
                var copy = ctx
                copy.translateBy(x:x,y:y)
                copy.rotate(by:.radians(a+t*6))
                copy.opacity = min(1,min(t*12,(1-t)*4))
                copy.fill(Path(CGRect(x:-h*0.02,y:-h*0.04,width:h*0.04,height:h*0.08)),with:.color([cream,mint,coral,.yellow][i%4]))
            }
        }.clipped()
    }
}

struct BannerTile: View {
    let c: TileContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @ObservedObject var model = DeskModel.shared
    var body: some View {
        let done = c.isPreview ? c.previewExample == "Finished" : !model.crossed.isEmpty
        let value = c.isPreview ? sample(c.previewState == .empty,c.previewExample) : done ? model.crossed : model.ledger.title
        Sign(title:value,done:done,tiny:c.tier == .glyph,preview:c.isPreview,hovered:c.isHovered,visible:c.dockVisible)
            .background(RoundedRectangle(cornerRadius:7).fill(cream.opacity(c.isHovered ? 0.22 : 0)))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(mint,lineWidth:c.isPopupOpen ? 2 : 0))
            .scaleEffect(c.isPressed ? 0.91 : 1)
            .brightness(c.isHovered ? 0.07 : 0)
            .animation(reduced || !c.dockVisible ? nil : .easeOut(duration:0.16),value:c.isPressed)
            .tileValue(value.isEmpty ? "Choose a task" : value)
            .onAppear { if !c.isPreview { model.start() } }
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in if !c.isPreview { model.rollover() } }
    }
}

struct Desk: View {
    let c: PopupContext
    @ObservedObject var model = DeskModel.shared
    @FocusState var typing: Bool
    var body: some View {
        let empty = c.previewState == .empty
        let done = c.isPreview ? c.previewExample == "Finished" : !model.crossed.isEmpty
        let value = c.isPreview ? sample(empty,c.previewExample) : done ? model.crossed : model.ledger.title
        let history = c.isPreview ? (empty ? [] : ["Bind the notebook","Pick up prints","Write the first draft"]) : model.ledger.day(-1,at:.now).map(\.text)
        let failed = !c.isPreview && model.error
        let waiting = !c.isPreview && !model.ready
        VStack(spacing: 12) {
            HStack {
                Image(systemName:"flag.fill").foregroundStyle(coral)
                Text("One Thing").font(.system(size:19,weight:.bold,design:.rounded))
                Spacer()
                if failed {
                    Button(model.ready ? "Save failed · Retry" : "Load failed · Retry") {
                        if model.ready { model.save() } else { model.start() }
                    }.buttonStyle(.plain).foregroundStyle(coral)
                } else {
                    Text(done ? "FINISHED" : "TODAY").tracking(1.6).foregroundStyle(mint)
                }
            }.font(.system(size:11,weight:.bold))
            Sign(title:value,done:done,popup:true,preview:c.isPreview)
                .frame(height:142).shadow(color:.black.opacity(0.27),radius:3,y:3)
            HStack(spacing:8) {
                TextEditor(text:Binding(get:{ c.isPreview ? (done ? "" : value) : model.ledger.draft },set:{
                    guard !c.isPreview, model.ready, !done else { return }
                    model.ledger.draft = Ledger.input($0)
                    model.save()
                 }))
                .scrollContentBackground(.hidden)
                .font(.system(size:13))
                .focused($typing).disabled(done || waiting)
                .overlay(alignment:.topLeading) {
                    if done || (c.isPreview ? value.isEmpty : model.ledger.draft.isEmpty) {
                        Text(waiting ? "Loading…" : "What’s next?").foregroundStyle(cream.opacity(0.65)).padding(.leading,5).allowsHitTesting(false)
                    }
                }
                .padding(.vertical,7)
                .padding(.leading,10)
                Text("\(done ? 0 : c.isPreview ? value.count : model.ledger.draft.count)/40").font(.system(size:10,design:.monospaced)).foregroundStyle(cream.opacity(0.75))
                    .padding(.trailing,8)
            }.frame(height:64).background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(typing ? mint : cream.opacity(0.25)))
                .frame(maxWidth:.infinity)
                .padding(.trailing,94)
                .overlay(alignment:.trailing) {
                    Button { model.finish() } label: {
                        Label("Done",systemImage:"checkmark").font(.system(size:14,weight:.bold))
                            .frame(width:86,height:64).foregroundStyle(ink)
                            .background(mint,in:RoundedRectangle(cornerRadius:9))
                    }.buttonStyle(.plain).disabled(value.isEmpty || done || waiting)
                    .opacity(value.isEmpty || done ? 0.5 : 1)
                }
            Divider().overlay(cream.opacity(0.2))
            VStack(alignment:.leading,spacing:7) {
                Text("YESTERDAY").tracking(1.4).font(.system(size:11,weight:.bold)).foregroundStyle(mint)
                if history.isEmpty {
                    Text("Tasks you finish today will appear here tomorrow.").foregroundStyle(cream.opacity(0.75))
                }
                ForEach(history.indices,id:\.self) { i in
                    HStack {
                        Image(systemName:"checkmark").foregroundStyle(mint)
                        Text(verbatim:history[i]).lineLimit(1).minimumScaleFactor(0.75).help(history[i])
                    }
                }
            }.font(.system(size:13)).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }.foregroundStyle(cream).padding(18).background(desk)
        .onAppear {
            guard !c.isPreview else { return }
            model.start()
            model.rollover()
            typing = model.ready
        }
        .onChange(of:done) { _, active in typing = !active }
        .onChange(of:waiting) { _, active in typing = !active }
    }
}
