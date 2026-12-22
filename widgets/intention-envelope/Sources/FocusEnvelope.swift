import SwiftUI
import DockMagicKit

struct FocusEnvelope: DockWidget {
    let id = "focus-envelope"
    let name = "Focus Envelope"
    let symbol = "envelope.open"
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Writing","Ready","Reflection","Folding","Inserting","Stamping"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:392,height:394)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        Face(preview:c.isPreview ? Letter.sample(c.previewExample,empty:c.previewState == .empty) : nil, visible:c.dockVisible)
    }
    func popup(_ c: PopupContext) -> some View {
        Stationery(frameTime:["Folding":0.77,"Inserting":1.23,"Stamping":2.15][c.previewExample ?? ""],preview:c.isPreview ? Letter.sample(c.previewExample,empty:c.previewState == .empty) : nil)
    }
}

struct Countdown: TimelineSchedule {
    let end: Date?
    var visible = true
    func entries(from start: Date, mode: Mode) -> StrideThrough<Date> {
        let finish = visible ? (end ?? start) : start
        let ticks = max(0, min(3600, ceil(finish.timeIntervalSince(start))))
        return stride(from:start, through:start.addingTimeInterval(ticks), by:1)
    }
}

struct Face: View {
    let preview: Letter?
    let visible: Bool
    @ObservedObject var desk = Desk.shared
    var body: some View {
        let l = preview ?? desk.letter
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let font = min(w*0.39,h*0.34)
            VStack(spacing:1) {
                if l.end == nil || l.opened {
                    Post(open:true)
                } else {
                    Post(open:false)
                    TimelineView(Countdown(end:l.end,visible:visible)) { time in
                        let n = l.seconds(time.date)
                        Text(n == 0 ? "Open" : Letter.clock(n))
                            .font(.system(size:font,weight:.bold,design:.rounded)).monospacedDigit()
                            .foregroundStyle(.white).minimumScaleFactor(0.5)
                            .padding(.horizontal,w*0.075)
                            .frame(width:w,height:font*1.2)
                            .background(ink,in:Capsule())
                    }.frame(height:font*1.2).id(visible)
                }
            }.frame(width:w,height:h).scaleEffect(0.92)
        }
    }
}

struct Stationery: View {
    let frameTime: Double?
    let preview: Letter?
    @ObservedObject var desk = Desk.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var sealing = false
    @State private var elapsed = 0.0
    var l: Letter { preview ?? desk.letter }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Image(systemName:"pencil.tip").rotationEffect(.degrees(35)).foregroundStyle(ruby)
                Text("Focus Envelope").font(.custom("Baskerville-SemiBold",size:23))
                Spacer()
                TimelineView(.periodic(from:.now,by:60)) { t in
                    Text(t.date.formatted(Date.FormatStyle().month(.abbreviated).day().year().locale(Locale(identifier:"en_US"))).uppercased())
                        .lineLimit(1).minimumScaleFactor(0.8).tracking(1).font(.system(size:11,weight:.medium))
                }
            }.frame(height:34)
            Rectangle().fill(gold.opacity(0.6)).frame(height:1).padding(.top,8)
            Group {
                if !desk.ready && preview == nil {
                    if desk.failed {
                        Button("Couldn’t read your letter. Retry") { Task { await desk.load() } }
                    } else { Text("Opening…") }
                } else if l.opened {
                    reflection
                } else if l.end != nil {
                    waiting
                } else {
                    writing
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            if desk.failed && desk.ready && preview == nil {
                Button("Unsaved changes · Retry") { desk.save() }.foregroundStyle(ruby)
            } else {
                TimelineView(.periodic(from:.now,by:60)) { t in
                    HStack(spacing:6) {
                        Image(systemName:"leaf.fill").foregroundStyle(gold)
                        Text("Honesty streak · \(l.streak(t.date)) \(l.streak(t.date) == 1 ? "day" : "days")")
                        if let a = l.answer { Text("·  Last answer: \(a.rawValue)") }
                    }.font(.system(size:12,weight:.medium))
                }.help("Any answer counts once per day. Missing a day resets the streak.")
            }
        }.padding(26)
        .foregroundStyle(ink).buttonStyle(.plain).tint(ruby)
        .overlay(RoundedRectangle(cornerRadius:10).stroke(gold.opacity(0.55)).padding(10))
        .overlay(RoundedRectangle(cornerRadius:8).stroke(gold.opacity(0.25)).padding(13))
        .background(LinearGradient(colors:[cream,Color(red:0.97,green:0.91,blue:0.79)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.colorScheme,.light)
    }
    func action(_ title:String, enabled:Bool = true, perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            HStack {
                if enabled { Wax().frame(width:27,height:27) }
                Text(title).font(.system(size:14,weight:.semibold))
            }.frame(maxWidth:.infinity).frame(height:41).foregroundStyle(cream)
                .background(enabled ? ink : ink.opacity(0.6),in:RoundedRectangle(cornerRadius:8))
        }.disabled(!enabled)
    }
    var writing: some View {
        VStack(alignment:.leading,spacing:11) {
            Text("What will you finish?").font(.custom("Baskerville-Italic",size:24))
            ZStack(alignment:.topLeading) {
                if l.note.isEmpty {
                    Text("I intend to…").foregroundStyle(ink.opacity(0.54)).padding(.horizontal,13).padding(.vertical,9)
                }
                TextEditor(text: Binding(get:{l.note},set:{ value in desk.change { if $0.end == nil { $0.note = value } } }))
                    .scrollContentBackground(.hidden).padding(8)
            }.font(.custom("Baskerville-Italic",size:19))
                .frame(height:96).background(cream,in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).stroke(gold.opacity(0.44)))
            HStack {
                Text("MINUTES").tracking(1.5)
                Spacer()
                Text(l.note.utf8.count > 16000 ? "Shorten this letter" : "\(l.note.count) / 240").foregroundStyle(l.valid || l.note.isEmpty ? ink : ruby)
            }.font(.system(size:11,weight:.medium))
            HStack(spacing:6) {
                ForEach(Letter.choices,id:\.self) { m in
                    Button {
                        desk.change { $0.minutes = m }
                    } label: {
                        Text(String(m)).font(.system(size:14,weight:.semibold))
                            .frame(maxWidth:.infinity).frame(height:32)
                            .foregroundStyle(m == l.minutes ? cream : ink)
                            .background(m == l.minutes ? ruby : cream,in:RoundedRectangle(cornerRadius:6))
                    }
                }
            }
            action("Seal & start",enabled:l.valid) {
                guard !sealing, desk.letter.valid else { return }
                elapsed = 0
                sealing = !reduce
                desk.change { $0.seal(.now) }
            }.keyboardShortcut(.return,modifiers:.command)
        }
    }
    var waiting: some View {
        TimelineView(Countdown(end:l.end)) { t in
            let n = l.seconds(t.date)
            VStack(spacing:12) {
                Post(open:false,note:l.note,time:frameTime ?? (sealing && !reduce ? elapsed : Sealing.duration))
                    .frame(width:176,height:113)
                    .task {
                        guard sealing else { return }
                        do { try await Task.sleep(for:.milliseconds(35)) } catch { return }
                        withAnimation(.linear(duration:Sealing.duration),completionCriteria:.removed) {
                            elapsed = Sealing.duration
                        } completion: {
                            sealing = false
                        }
                    }
                Group {
                if n > 0 || frameTime != nil {
                    Text(Letter.clock(n)).font(.system(size:42,weight:.medium,design:.serif)).monospacedDigit()
                    Text("Sealed for \(l.minutes) minutes").font(.custom("Baskerville-Italic",size:18))
                } else {
                    Text("Time to look back").font(.custom("Baskerville-Italic",size:25))
                    action("Break the seal") {
                        withAnimation(reduce ? nil : .easeInOut(duration:0.35)) { desk.change { $0.open(.now) } }
                    }
                }
                }
                .opacity(sealing || frameTime != nil ? 0 : 1)
                .animation(reduce ? nil : .easeOut(duration:0.18),value:sealing)
            }
        }
    }
    var reflection: some View {
        VStack(spacing:14) {
            Text("Did you finish?").font(.custom("Baskerville-Italic",size:25))
            ScrollView {
                Text(l.note).font(.custom("Baskerville-Italic",size:20)).frame(maxWidth:.infinity,alignment:.leading).padding(12)
            }.frame(height:111).background(cream,in:RoundedRectangle(cornerRadius:6))
            HStack {
                ForEach(Letter.Answer.allCases,id:\.self) { a in
                    Button {
                        desk.change { $0.record(a,.now) }
                    } label: {
                        Text(a.rawValue).frame(maxWidth:.infinity).frame(height:38)
                            .background(ink,in:RoundedRectangle(cornerRadius:7)).foregroundStyle(cream)
                    }
                }
            }
            Text("Every honest answer counts.").font(.system(size:13))
        }
    }
}
