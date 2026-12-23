import DockMagicKit
import SwiftUI
import Combine

struct StampLayers: DockWidget {
    let id = "stamp-layers"
    let name = "Stamp Layers"
    let symbol = "square.3.layers.3d"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:540,height:484)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Solved","Try again"] }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Counter(c:c) }
}

final class Clerk: ObservableObject {
    static let shared = Clerk()
    let key = "stamp-ledger"
    var book = Ledger()
    @Published var job = PrintJob(PrintJob.day(Date()))
    @Published var round = Round()
    @Published var ready = false
    @Published var warning = ""
    private var reading = false
    private var writing = false
    private var dirty = false
    var won: Bool { book.wins.contains(job.day) }
    @MainActor func sync() {
        let today = PrintJob.day(Date())
        if today != job.day { job = PrintJob(today); restore() }
    }
    @MainActor func restore() {
        round = book.rounds[job.day] ?? Round()
        if won, book.rounds[job.day] == nil, let tries = book.archived?[job.day] { round = Round(order:job.answer,tries:tries) }
        if !round.valid(job) || won != job.matches(round.order) {
            ready = false
            warning = "Couldn’t read progress"
            round = Round()
        }
    }
    @MainActor func load() async {
        sync()
        guard !reading, !ready else { return }
        reading = true
        warning = ""
        defer { reading = false }
        do {
            book = try Ledger.read(try await DM.storageGet(key))
            ready = true
            restore()
        } catch { warning = "Couldn’t read progress" }
    }
    @MainActor func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key,try book.encoded())
                    warning = ""
                } catch { warning = "Progress unsaved" }
            }
        }
    }
    @MainActor func play(_ id: Int?, day: Int, clear: Bool = false) {
        sync()
        guard day == job.day, ready, !won else { return }
        var r = round
        if let id { r.press(id,on:job) }
        else if clear { r.order = [] }
        else { _ = r.order.popLast() }
        book.record(r,job:job)
        round = r
        save()
    }
}

extension View {
    func watch(_ m: Clerk,_ preview: Bool) -> some View {
        task { if !preview { await m.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            if !preview { Task { @MainActor in m.sync() } }
        }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in
            if !preview { Task { @MainActor in m.sync() } }
        }
    }
}
func inkColor(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double(n>>8 & 255)/255,blue:Double(n & 255)/255)
}
let navy = inkColor(0x19374a), paper = inkColor(0xfff4d9), redInk = inkColor(0xb83429)
let example = PrintJob(3)
struct Impression: View, Equatable {
    let pixels: [Int]
    var body: some View {
        let w = PrintJob.width
        let rgb: [UInt8] = pixels.enumerated().flatMap { p,id -> [UInt8] in
            guard id >= 0 else { return [0,0,0,0] }
            let color = PrintJob.colors[id]
            let seed = ((p*17891+id*8173) ^ (p*p*13)) % 997
            let alpha = seed<26 ? 116 : 224+seed%32
            return [UInt8(color>>16),UInt8(color>>8 & 255),UInt8(color & 255),UInt8(alpha)]
        }
        if let provider = CGDataProvider(data:Data(rgb) as CFData),
           let img = CGImage(width:w,height:w,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
            provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) {
            Image(decorative:img,scale:1).resizable().aspectRatio(1,contentMode:.fit)
        }
    }
}
struct Stripe: View {
    var body: some View {
        Canvas { g,s in
            for i in -1...Int(s.width/16) {
                let x = CGFloat(i)*16
                var path = Path()
                path.move(to:CGPoint(x:x,y:s.height))
                path.addLine(to:CGPoint(x:x+6,y:0))
                g.stroke(path,with:.color(i%2==0 ? redInk : navy),lineWidth:7)
            }
        }.background(paper).clipped()
    }
}
struct Face: View {
    let c: TileContext
    @ObservedObject var m = Clerk.shared
    var body: some View {
        let j = c.isPreview ? example : m.job
        let full = c.tier == .full
        let wide = c.edge == .bottom
        let solved = c.isPreview ? c.previewExample == "Solved" : m.won
        let error = c.isPreview ? c.previewState == .failed : !m.warning.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : !m.ready
        let streak = c.isPreview ? (c.previewState == .empty ? 0 : 4) : m.book.streak(j.day)
        let label = error ? "Retry" : loading ? "Loading" : "Streak \(streak)"
        let layout = wide ? AnyLayout(HStackLayout(spacing:1)) : AnyLayout(VStackLayout(spacing:0))
        let size = wide ? min(21,max(10,c.size.height*0.19)) : 10
        layout {
            Impression(pixels:j.target).equatable()
                .overlay(alignment:.bottomLeading) {
                    if full && solved && !wide { Postmark(size:10).offset(x:-11,y:-4) }
                }
            if full {
                VStack(spacing:wide ? 1 : 0) {
                    Text("\(j.tray.count) layers").font(.system(size:solved ? size : size*1.08,weight:.bold,design:.serif))
                    Text(label).font(.system(size:size,weight:.semibold)).minimumScaleFactor(0.9)
                    if solved && wide { Postmark(size:max(10,size*0.8)).padding(.top,1) }
                }.lineLimit(1).layoutPriority(1)
            }
        }.foregroundStyle(navy).padding(.vertical,1).padding(.horizontal,full ? 4 : 1)
        .frame(width:c.size.width,height:c.size.height)
        .background(c.isHovered ? Color.white : paper)
        
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPopupOpen ? redInk : navy.opacity(0.25),lineWidth:c.isPopupOpen ? 3 : 1))
        .clipShape(RoundedRectangle(cornerRadius:7)).scaleEffect(c.isPressed ? 0.9 : 1)
        .tileValue("Today’s print, \(j.tray.count) stamps, \(label)")
        .watch(m,c.isPreview)
    }
}

struct Timber: View {
    var body: some View {
        Canvas { g,s in
            for i in 0..<Int(s.height/2) {
                let y = CGFloat(i*2)
                var line = Path()
                line.move(to:CGPoint(x:0,y:y))
                line.addCurve(to:CGPoint(x:s.width,y:y),control1:CGPoint(x:120,y:y+sin(y/5)*9),control2:CGPoint(x:380,y:y-6))
                g.stroke(line,with:.color(i%3 == 0 ? .white.opacity(0.074) : .black.opacity(0.08)),lineWidth:CGFloat(i%4+1)*0.35)
            }
        }.background(LinearGradient(colors:[inkColor(0x542715),inkColor(0xa46034),inkColor(0x68321c)],startPoint:.top,endPoint:.bottom))
    }
}
struct Landing {
    let token = UUID()
    let stamp: Int
    let origin: CGPoint
    let contact: CGPoint
    let prior: [Int]
}
struct Counter: View {
    let c: PopupContext
    @ObservedObject var m = Clerk.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var dragging: Int?
    @State private var location = CGPoint.zero
    @State private var dragDay = 0
    @State private var landing: Landing?
    @State private var phase = 0
    @State private var shake: CGFloat = 0
    var pending: Bool { landing != nil && phase < 2 && !reduced }
    var visibleOrder: [Int] { pending ? landing?.prior ?? r.order : r.order }
    var marked: Bool { won && !pending }
    func drop(_ id: Int, at point: CGPoint) {
        let prior = r.order
        m.play(id,day:dragDay)
        guard !reduced, m.round.order == prior + [id], j.masks.indices.contains(id) else { return }
        let pixels = j.masks[id]
        guard !pixels.isEmpty else { return }
        let w = PrintJob.width
        let x = pixels.reduce(0) { $0 + $1 % w } / pixels.count
        let y = pixels.reduce(0) { $0 + $1 / w } / pixels.count
        let center = CGPoint(x:303+194*x/w,y:101+194*y/w)
        phase = 0
        landing = Landing(stamp:id, origin:point, contact:center, prior:prior)
    }
    @MainActor func animateLanding() async {
        guard let mark = landing else { return }
        defer {
            if landing?.token == mark.token { landing = nil; shake = 0; phase = 0 }
        }
        do {
            try await Task.sleep(for:.milliseconds(16))
            withAnimation(.easeIn(duration:0.105)) { phase = 1 }
            try await Task.sleep(for:.milliseconds(105))
            withAnimation(.easeOut(duration:0.04)) { phase = 2; shake = 2 }
            try await Task.sleep(for:.milliseconds(42))
            withAnimation(.easeInOut(duration:0.045)) { shake = -1 }
            try await Task.sleep(for:.milliseconds(45))
            withAnimation(.easeOut(duration:0.06)) { shake = 0; phase = 3 }
            try await Task.sleep(for:.milliseconds(60))
            withAnimation(.easeOut(duration:0.15)) { phase = 4 }
            try await Task.sleep(for:.milliseconds(155))
        } catch { return }
    }
    let destination = CGRect(x:280,y:70,width:240,height:237)
    var j: PrintJob { c.isPreview ? example : m.job }
    var r: Round {
        if !c.isPreview { return m.round }
        if c.previewExample == "Solved" { return Round(order:j.answer,tries:2) }
        if c.previewExample == "Try again" { return Round(order:j.answer.reversed(),tries:1) }
        return c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? Round() : Round(order:Array(j.answer.prefix(3)))
    }
    var won: Bool { c.isPreview ? c.previewExample == "Solved" : m.won }
    var warning: String { c.isPreview ? (c.previewState == .failed ? "Couldn’t read progress" : "") : m.warning }
    var ready: Bool { c.isPreview ? c.previewState != .loading && c.previewState != .failed : m.ready }
    var over: Bool { dragging != nil && destination.contains(location) }
    var message: String {
        if !ready { return "Opening today’s tray…" }
        if pending { return "Pressing…" }
        if won { return "Exact match! Come back tomorrow." }
        if r.order.count == j.tray.count { return "Different layers. Undo or clear to retry." }
        return "Drag stamps to your sheet in order."
    }
    func sheet(_ mine: Bool) -> some View {
        VStack(spacing:0) {
            Text(mine ? "YOUR SHEET   \(r.order.count) / \(j.tray.count)" : "TODAY’S PRINT")
                .tracking(2).font(.system(size:12,weight:.bold)).frame(height:31)
            ZStack {
                RoundedRectangle(cornerRadius:2).strokeBorder(navy.opacity(0.28),style:StrokeStyle(lineWidth:1,dash:[4,4]))
                if mine && visibleOrder.isEmpty {
                    VStack(spacing:8) {
                        Image(systemName:"arrow.down.to.line").font(.title)
                        Text(ready ? "Drop here" : "Your print").font(.system(size:15,weight:.medium,design:.serif))
                    }.foregroundStyle(navy.opacity(0.7))
                } else {
                    Impression(pixels:mine ? PrintJob.compose(j.masks,visibleOrder) : j.target)
                        .equatable().transaction { $0.animation = nil }
                }
                if mine && marked {
                    Postmark(size:30).offset(y:37)
                }
            }.frame(width:194,height:194)
        }.frame(width:240,height:237,alignment:.top)
        .background(paper).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(over && mine ? redInk : .clear,lineWidth:4))
        .clipShape(RoundedRectangle(cornerRadius:4)).shadow(color:.black.opacity(0.45),radius:3,y:3)
    }
    func stamp(_ id:Int) -> some View {
        let used = r.order.contains(id)
        return ZStack {
            RoundedRectangle(cornerRadius:6).fill(.black.opacity(0.45)).frame(width:56,height:86)
            if !used && dragging != id { Handle(id:id).equatable() }
            if let index = r.order.firstIndex(of:id) {
                Text(String(index+1)).font(.system(size:18,weight:.bold,design:.serif)).foregroundStyle(paper)
                    .frame(width:30,height:30).overlay(Circle().stroke(paper.opacity(0.65)))
            }
        }.contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:2,coordinateSpace:.named("counter"))
            .onChanged { v in
                if dragging == nil { dragDay = j.day }
                dragging = id
                location = v.location
            }.onEnded { v in
                dragging = nil
                if destination.contains(v.location) {
                    drop(id,at:v.location)
                }
            })
        .allowsHitTesting(!used && ready && !won && landing == nil)
        .accessibilityElement().accessibilityLabel(PrintJob.names[id])
        .accessibilityAction { if ready && !used && landing == nil { m.play(id,day:j.day) } }
    }
    var body: some View {
        ZStack {
            Timber()
            VStack(spacing:0) {
                Stripe().frame(height:6)
                HStack(spacing:14) {
                    Text("POST OFFICE").tracking(1).font(.system(size:11,weight:.bold,design:.serif)).padding(6).overlay(Rectangle().stroke(paper))
                    Text("Stamp Layers").font(.system(size:25,weight:.bold,design:.serif))
                    Spacer()
                    Text("Streak  \(c.isPreview ? (r.order.isEmpty ? 0 : 4) : m.book.streak(j.day))")
                    Text("Tries  \(r.tries)")
                }.font(.system(size:14,weight:.bold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal,20).frame(height:52).foregroundStyle(paper).background(navy)
                HStack(spacing:20) { sheet(false); sheet(true).offset(y:reduced ? 0 : shake) }.padding(.top,12)
                HStack(spacing:8) {
                    Text(warning.isEmpty ? message : warning).font(.system(size:14,weight:.semibold))
                    Spacer()
                    if !warning.isEmpty {
                        Button("Retry") { if ready { m.save() } else { Task { await m.load() } } }
                    }
                    if ready && !won && !r.order.isEmpty && landing == nil {
                        Button("Undo") { m.play(nil,day:j.day) }.keyboardShortcut("z")
                        Button("Clear") { m.play(nil,day:j.day,clear:true) }
                    }
                }.buttonStyle(PostButton()).foregroundStyle(paper)
                .padding(.horizontal,20).frame(height:50).background(navy).padding(.top,12)
                HStack(spacing:8) {
                    InkPad().padding(.trailing,4)
                    ForEach(j.tray,id:\.self) { id in stamp(id) }
                }.frame(height:115)
            }
            Rail().position(x:270,y:58)
            Rail().position(x:270,y:369)
            if let mark = landing, !reduced {
                let pt = phase == 0 ? mark.origin : mark.contact
                Handle(id:mark.stamp).equatable()
                    .scaleEffect(x:phase == 2 ? 1.09 : 1,y:phase == 2 ? 0.82 : 1,anchor:.bottom)
                    .opacity(phase == 4 ? 0 : 1)
                    .position(x:pt.x,y:pt.y - (phase == 4 ? 90 : phase == 0 ? 32 : phase == 1 ? 55 : 40))
                    .allowsHitTesting(false)
            }
            if let dragging {
                Handle(id:dragging).equatable().position(x:location.x,y:location.y-32).allowsHitTesting(false)
            }
        }.frame(width:540,height:484).coordinateSpace(name:"counter")
        .foregroundStyle(navy).watch(m,c.isPreview)
        .task(id:landing?.token) { await animateLanding() }
        .onChange(of:reduced) { _,on in if on { landing = nil; shake = 0 } }
        .onChange(of:j.day) { _,_ in dragging = nil; landing = nil; shake = 0 }
    }
}
struct PostButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold)).padding(.horizontal,14).frame(height:30)
            .foregroundStyle(navy).background(paper,in:RoundedRectangle(cornerRadius:5))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
