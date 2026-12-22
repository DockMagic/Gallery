import DockMagicKit
import SwiftUI

struct FlowCounter: DockWidget {
    let id = "flow-counter"
    let name = "Flow Counter"
    let symbol = "circle"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:360,height:440)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Saved","Break"] }
    func tile(_ c: TileContext) -> some View {
        Face(preview:c.isPreview,empty:c.previewState == .empty,example:c.previewExample,tile:c)
    }
    func popup(_ c: PopupContext) -> some View {
        Face(preview:c.isPreview,empty:c.previewState == .empty,example:c.previewExample,tile:nil)
    }
}

struct Face: View {
    let preview: Bool
    let empty: Bool
    let example: String?
    let tile: TileContext?
    @ObservedObject var model = FlowModel.shared

    var body: some View {
        let active = !preview && (model.anchor != nil || model.book.resting(Date()))
        TimelineView(.periodic(from:.now,by:active ? 1 : 60)) { tick in
            let now = tick.date
            let b = preview ? (empty ? Ledger() : Ledger.sample(example,at:now)) : model.book
            let resting = b.resting(now)
            let running = preview ? b.progress != nil : model.anchor != nil
            let saved = !running && b.credit > 0 && b.rest == nil
            let focus = preview ? b.progress ?? 0 : model.elapsed()
            let seconds = resting ? max(0,now.timeIntervalSince(b.rest ?? now)) : (saved ? b.credit*5 : focus)
            let fraction = resting ? seconds/b.credit : lap(seconds)
            Group {
                if let tile {
                    small(tile,seconds,fraction,resting,saved)
                } else {
                    panel(b,now,seconds,fraction,resting,running,saved)
                }
            }
            .foregroundStyle(ink)
            .onChange(of:tick.date) { _, date in
                if !preview {
                    model.checkpoint()
                    if model.book.rest != nil && !model.book.resting(date) { model.takeBreak() }
                }
            }
        }
    }

    func small(_ c: TileContext,_ seconds: Double,_ fraction: Double,_ rest: Bool,_ saved: Bool) -> some View {
        let d = min(c.size.width,c.size.height)
        let n = Int(seconds)
        let compact = n < 60 ? "\(n)s" : (n < 3600 ? "\(n/60)m" : "\(n/3600)h")
        let value = d < 51 ? compact : (n < 3600 ? clockText(seconds) : String(format:"%d:%02d",n/3600,n/60%60))
        let shape = RoundedRectangle(cornerRadius:d*0.21,style:.continuous)
        return ZStack {
            Wash()
            if c.isHovered { Color.white.opacity(0.55) }
            Brush(amount:fraction == 0 ? 0.105 : fraction).frame(width:d*0.96,height:d*0.96)
            VStack(spacing:0) {
                if rest && d >= 51 { Text("REST").font(.system(size:d*0.14,weight:.bold)) }
                Text(value).font(.system(size:d*(d < 51 ? 0.35 : 0.265),weight:.bold,design:.serif))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.46).frame(width:d*0.66)
            }
            if saved { Seal().scaleEffect(d/105).offset(x:d*0.27,y:d*0.26) }
            if c.isPressed { ink.opacity(0.2) }
        }.frame(width:c.size.width,height:c.size.height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(ink.opacity(c.isPopupOpen ? 0.9 : c.isHovered ? 0.4 : 0.1),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.92 : 0.97)
        .tileValue((rest ? "Break " : "Focus ") + clockText(seconds))
    }

    func panel(_ b: Ledger,_ now: Date,_ seconds: Double,_ fraction: Double,_ rest: Bool,_ running: Bool,_ saved: Bool) -> some View {
        let entries = b.today(now)
        let paused = !running && b.progress != nil
        let status = rest ? "BREAK" : saved ? "SAVED" : running ? "FOCUS" : paused ? "PAUSED" : "READY"
        let credit = b.credit > 0 ? clockText(max(1,b.credit.rounded())) : ""
        return VStack(spacing:0) {
            HStack {
                Text("Flow Counter").font(.system(size:22,weight:.semibold,design:.serif))
                Spacer()
                if !preview && model.error {
                    Button("Retry storage") { if model.ready { model.save() } else { model.load() } }.buttonStyle(.plain)
                } else if saved { Seal() }
            }.frame(height:30).padding(.horizontal,20)
            ZStack {
                Hills().mask(LinearGradient(colors:[.black,.black.opacity(0.15),.black],startPoint:.leading,endPoint:.trailing)).frame(height:136).offset(y:32)
                Brush(amount:fraction == 0 ? 0.105 : fraction).frame(width:190,height:190)
                VStack(spacing:5) {
                    Text(status).font(.system(size:11,weight:.bold)).tracking(2)
                    Text(clockText(seconds)).font(.system(size:39,weight:.medium,design:.serif)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.45).frame(width:141)
                    Text(rest ? "of " + credit : saved ? "Break " + credit : "30 min per circle")
                        .font(.system(size:12)).foregroundStyle(ink.opacity(0.72))
                }
            }.frame(height:200)
            VStack(spacing:12) {
                HStack {
                    Image(systemName:"pencil").font(.system(size:16))
                    TextField("Task",text:Binding(get:{ preview ? b.label : model.book.label },set:{ value in
                        model.book.label = String(value.prefix(64))
                        model.save()
                    }),prompt:Text("Name your task").foregroundColor(ink.opacity(0.62)))
                    .textFieldStyle(.plain).font(.system(size:16,design:.serif))
                }.padding(.horizontal,10).frame(height:36)
                .background(ink.opacity(0.055),in:RoundedRectangle(cornerRadius:6))
                HStack(spacing:10) {
                    Button { model.toggle() } label: {
                        Label(running ? "Stop" : paused ? "Resume" : "Start",systemImage:running ? "stop.fill" : "play.fill")
                            .frame(maxWidth:.infinity).frame(height:40).foregroundStyle(paper).background(ink,in:RoundedRectangle(cornerRadius:8))
                    }.disabled(rest).opacity(rest ? 0.35 : 1).keyboardShortcut("s",modifiers:.command)
                    Button { model.takeBreak() } label: {
                        Label(rest ? "End break" : "Take break",systemImage:"cup.and.saucer")
                            .frame(maxWidth:.infinity).frame(height:40)
                            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(ink))
                    }.disabled(!saved && !rest).opacity(saved || rest ? 1 : 0.45).keyboardShortcut("b",modifiers:.command)
                }.buttonStyle(.plain).font(.system(size:14,weight:.semibold))
                HStack {
                    Text("Today").font(.system(size:17,weight:.semibold,design:.serif))
                    Spacer()
                    Text("\(entries.count) " + (entries.count == 1 ? "session" : "sessions") + "  ·  " + clockText(entries.reduce(0){ $0+$1.seconds }))
                        .font(.system(size:13,weight:.medium)).monospacedDigit()
                }.frame(height:22)
                if entries.isEmpty {
                    Text("Stop a session to leave your first ink circle.").font(.system(size:13)).frame(maxWidth:.infinity,alignment:.leading).frame(height:32)
                } else {
                    ScrollView(.horizontal,showsIndicators:false) {
                        LazyHStack(spacing:7) {
                            ForEach(entries.indices,id:\.self) { i in
                                let entry = entries[i]
                                Brush(amount:0.96).frame(width:30,height:30).rotationEffect(.degrees(Double(i)*57))
                                    .help((entry.label.isEmpty ? "Focus" : entry.label) + " · " + clockText(entry.seconds))
                            }
                        }
                    }.frame(height:32)
                }
            }.padding(.horizontal,20).disabled(!preview && !model.ready)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Wash()).environment(\.colorScheme,.light)
    }
}
