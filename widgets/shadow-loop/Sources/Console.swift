import DockMagicKit
import SwiftUI

struct KeyStyle: ButtonStyle {
    var lit = false
    var height: CGFloat = 32
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let face = RoundedRectangle(cornerRadius:6, style:.continuous)
        let down = configuration.isPressed
        let colors: [Color] = lit ? [.amber,.flame] : [.ivory, Color(red:0.76,green:0.77,blue:0.68)]
        configuration.label.font(.system(size:13,weight:.bold))
            .foregroundStyle(Color.deep)
            .lineLimit(1)
            .padding(.horizontal,9).frame(minWidth:height).frame(height:height)
            .background {
                face.fill(LinearGradient(colors:down ? Array(colors.reversed()) : colors,startPoint:.top,endPoint:.bottom))
                    .overlay(face.strokeBorder(Color.white.opacity(0.6),lineWidth:0.8))
                    .shadow(color:.black.opacity(0.9), radius:down ? 0 : 1,y:down ? 0 : 2)
            }.opacity(enabled ? 1 : 0.5).contentShape(Rectangle())
    }
}
struct FlatKey: ButtonStyle {
    var highlight = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .foregroundStyle(highlight ? Color.rust : .enamel)
            .padding(.horizontal,5).frame(minWidth:26,minHeight:26)
            .background(Color.enamel.opacity(configuration.isPressed ? 0.2 : 0.001),in:RoundedRectangle(cornerRadius:4))
            .opacity(enabled ? 1 : 0.38).contentShape(Rectangle())
    }
}
struct ConsoleDial: View {
    let title: String
    let value: String
    let current: Int
    let range: ClosedRange<Int>
    let change: (Int) -> Void
    var body: some View {
        VStack(spacing:5) {
            Text(title).font(.system(size:12,weight:.medium)).foregroundStyle(Color.frost)
            HStack(spacing:2) {
                Button { change(current - 1) } label: { Image(systemName:"minus") }
                    .accessibilityLabel("Decrease " + title).disabled(current <= range.lowerBound)
                Text(value).font(.system(size:16,weight:.bold,design:.monospaced)).foregroundStyle(Color.amber)
                    .frame(maxWidth:.infinity)
                Button { change(current + 1) } label: { Image(systemName:"plus") }
                    .accessibilityLabel("Increase " + title).disabled(current >= range.upperBound)
            }.buttonStyle(KeyStyle(height:25)).padding(4).background(Well(radius:7))
        }
    }
}

struct ShadowLoopPopup: View {
    let c: PopupContext
    @ObservedObject var model: Player
    private var t: Session { model.tape }
    private var isEmpty: Bool { t.lines.isEmpty }
    private var available: Bool { model.access == .ready }
    private var editor: Bool { t.composing || isEmpty }
    private var hasDraft: Bool { !t.draft.isEmpty || t.editing != nil }
    private var state: String {
        model.status
    }
    private var header: some View {
        HStack(spacing:7) {
            HStack(spacing:3) {
                ForEach(0..<3,id:\.self) { i in
                    Capsule().fill([Color.flame, .amber,.ivory][i]).frame(width:5,height:16)
                }
            }.rotationEffect(.degrees(15)).padding(.horizontal,3)
            Text("Shadow Loop").font(.system(size:21,weight:.bold,design:.rounded)).foregroundStyle(Color.ivory)
            Spacer()
            if available && (t.seconds > 0 || !isEmpty) {
                Image(systemName:"clock").foregroundStyle(Color.amber)
                Text(ScriptRules.minutes(t.seconds) + " practised").monospacedDigit().font(.system(size:13,weight:.semibold))
            } else {
                Label("Playback only",systemImage:"speaker.wave.2.fill").font(.system(size:12,weight:.medium))
            }
        }.foregroundStyle(Color.frost).frame(height:26)
    }
    private var mechanism: some View {
        HStack(spacing:14) {
            MovingDeck(clock:model.clock,running:model.running,tape:t,popup:c)
                .frame(width:224,height:138)
            VStack(alignment:.leading,spacing:6) {
                HStack(spacing:7) {
                    Circle().fill(model.active ? Color.flame : Color.frost)
                        .frame(width:8,height:8)
                        .overlay(Circle().strokeBorder(.white.opacity(0.6)))
                    Text(state.uppercased()).tracking(1.5).font(.system(size:12,weight:.bold))
                    Spacer()
                    if !isEmpty && t.finished == nil {
                        Text("\(model.shownRate)%").font(.system(size:13,weight:.bold,design:.monospaced))
                    }
                }.foregroundStyle(Color.amber)
                if !isEmpty {
                    if let end = t.finished {
                        Text(ScriptRules.count(t.queue.count)).font(.system(size:22,weight:.bold))
                        Text(ScriptRules.day(end, now: model.day)).font(.system(size:14,weight:.medium))
                    } else {
                        HStack(alignment:.firstTextBaseline,spacing:6) {
                            Text("Sentence").font(.system(size:15,weight:.medium))
                            Text("\(t.position) of \(t.lines.count)").monospacedDigit().font(.system(size:24,weight:.bold,design:.rounded)).minimumScaleFactor(0.82)
                        }.lineLimit(1)
                        Text("Round \(t.round+1) of \(t.rounds)").font(.system(size:14,weight:.medium)).monospacedDigit().foregroundStyle(Color.frost)
                    }
                    GeometryReader { g in
                        HStack(spacing:3) {
                            ForEach(0..<t.rounds,id:\.self) { n in
                                RoundedRectangle(cornerRadius:1.5)
                                    .fill(t.finished != nil || n < t.round ? Color.amber : n == t.round ? Color.flame : Color.enamel)
                            }
                        }.frame(width:g.size.width)
                    }.frame(height:6).padding(.top,4)
                } else {
                    Text(!available ? "Practice tape" : "New tape").font(.system(size:23,weight:.bold,design:.rounded))
                    Text(available ? "Start with a short passage." : "Local practice library").foregroundStyle(Color.frost).font(.system(size:13))
                }
            }.foregroundStyle(Color.ivory).padding(14)
                .frame(maxWidth:.infinity,minHeight:124,maxHeight:124,alignment:.leading)
                .background(Well())
        }.frame(height:140)
    }
    private var keys: some View {
        HStack(spacing:8) {
            Button { model.rewind() } label: { Image(systemName:"backward.end.fill").frame(width:20) }
                .accessibilityLabel("Restart").help(t.loop ? "Restart sentence" : "Restart tape")
            Button { model.toggle() } label: {
                Label(model.active ? "Pause" : t.finished == nil ? "Play" : "Replay",systemImage:model.active ? "pause.fill" : "play.fill")
                    .frame(maxWidth:.infinity)
            }.buttonStyle(KeyStyle(lit:true,height:35))
            Button { model.configure { $0.loop.toggle() } } label: {
                Label(t.loop ? "Loop on" : "Loop one",systemImage:"repeat.1").frame(width:93)
            }.buttonStyle(KeyStyle(lit:t.loop,height:35)).disabled(t.finished != nil)
                .help("Repeat the selected sentence until you switch off looping")
            Button {
                if !t.hidden && t.composing { model.closeEditor() }
                model.configure { $0.hidden.toggle() }
            } label: {
                Label(t.hidden ? "Show text" : "Hide text",systemImage:t.hidden ? "eye" : "eye.slash").frame(width:100)
            }.buttonStyle(KeyStyle(lit:t.hidden,height:35))
        }.buttonStyle(KeyStyle(height:35)).disabled(isEmpty || !available)
    }
    private var settings: some View {
        VStack(spacing:10) {
            HStack(spacing:14) {
                ConsoleDial(title:"Gap × speech",value:ScriptRules.factor(t.quarters),current:t.quarters,range:1...12) { q in model.configure { $0.quarters = q } }
                ConsoleDial(title:"Rounds",value:String(t.rounds),current:t.rounds,range:1...9) { r in model.configure { $0.rounds = r } }
                ConsoleDial(title:"Speed per round",value:t.step == 0 ? "Off" : "+\(t.step)%",current:t.step,range:0...10) { v in model.configure { $0.step = v } }
            }
            Button {
                if !model.voices { model.codes = VoiceList.choices }
                model.voices.toggle()
            } label: {
                HStack(spacing:8) {
                    Image(systemName:"speaker.wave.2.fill")
                    Text("Voice").fontWeight(.medium)
                    Spacer()
                    Text(VoiceList.label(t.language)).lineLimit(1).truncationMode(.middle)
                    Image(systemName:model.voices ? "chevron.down" : "chevron.up")
                }
            }.buttonStyle(KeyStyle(height:28))
        }.disabled(!available)
    }
    private var voicePicker: some View {
        VStack(spacing:6) {
            Text("Voice language").font(.headline)
            Text("Changes apply to the next reading.").font(.system(size:12))
            ScrollView {
                LazyVStack(spacing:1) {
                    ForEach([""] + model.codes, id:\.self) { code in
                        Button {
                            model.configure { $0.language = code }
                            model.failure = nil
                            model.voices = false
                        } label: {
                            HStack {
                                Text(VoiceList.label(code))
                                Spacer()
                                if code == t.language { Image(systemName:"checkmark") }
                            }.contentShape(Rectangle())
                        }.buttonStyle(FlatKey(highlight:code == t.language))
                    }
                }
            }
        }.padding(12)
    }
    @ViewBuilder private var library: some View {
        if !available {
            VStack(spacing:12) {
                Image(systemName:model.access == .loading ? "tray" : "lock").font(.title)
                Text(model.access == .loading ? "Opening your practice tape" : "Couldn’t read the saved tape").font(.headline)
                Text(model.access == .loading ? "Your sentences and settings will appear here." : "Your saved copy has been left untouched.").font(.system(size:13))
                if model.access == .failed {
                    Button("Try again") { Task { await model.load() } }.buttonStyle(KeyStyle(lit:true))
                }
            }
        } else if let id = model.deleting {
            VStack(spacing:14) {
                Text("Delete sentence \((t.lines.firstIndex { $0.id == id } ?? 0)+1)?").font(.headline)
                Text("This also removes its hard mark.").font(.system(size:13))
                HStack(spacing:12) {
                    Button("Keep") { model.deleting = nil }.buttonStyle(KeyStyle())
                    Button("Delete sentence") { model.remove(id) }.buttonStyle(KeyStyle(lit:true))
                }
            }
        } else if model.discard {
            VStack(spacing:14) {
                Text("Discard this draft?").font(.headline)
                HStack(spacing:12) {
                    Button("Keep writing") { model.discard = false }.buttonStyle(KeyStyle())
                    Button("Discard draft") { model.closeEditor(clear:true) }.buttonStyle(KeyStyle(lit:true))
                }
            }
        } else if model.voices {
            voicePicker
        } else if editor {
            composer
        } else {
            list
        }
    }
    private var composer: some View {
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Text(t.editing == nil ? "Add sentences" : "Edit sentence").font(.system(size:15,weight:.bold))
                Spacer()
                if hasDraft {
                    Button("Discard") { model.discard = true }.buttonStyle(FlatKey(highlight:true))
                }
                if !isEmpty {
                    Button(hasDraft ? "Keep draft" : "Back") { model.closeEditor() }.buttonStyle(FlatKey())
                }
            }.frame(height:25)
            TextEditor(text:Binding(get:{ model.tape.draft },set:{ model.type($0) }))
                .scrollContentBackground(.hidden).font(.system(size:15)).foregroundStyle(Color.deep)
                .environment(\.colorScheme,.light)
                .padding(7)
                .background(Color.white.opacity(0.48),in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color.enamel.opacity(0.4)))
                .overlay(alignment:.topLeading) {
                    if t.draft.isEmpty {
                        Text("Paste or type your passage here…").font(.system(size:15)).foregroundStyle(Color.enamel.opacity(0.7))
                            .padding(.leading,12).padding(.top,8).allowsHitTesting(false)
                    }
                }.accessibilityLabel("Practice text")
            HStack {
                Text(model.inputError ?? "Sentences split automatically. Start a new line to force a break.")
                    .font(.system(size:12,weight:.medium)).foregroundStyle(model.inputError == nil ? Color.enamel : .rust)
                    .fixedSize(horizontal:false,vertical:true)
                Spacer()
                Button(t.editing == nil ? "Add to tape" : "Save changes") { model.submit() }
                    .buttonStyle(KeyStyle(lit:true)).disabled(ScriptRules.clean(t.draft).isEmpty)
            }
        }.padding(12)
    }
    private func row(_ phrase: Phrase, _ n: Int) -> some View {
        let playing = phrase.id == t.current && t.finished == nil
        return HStack(spacing:3) {
            Button { model.choose(phrase.id) } label: {
                HStack(spacing:7) {
                    Text(t.hidden ? "" : "\(n)").font(.system(size:12,weight:.bold,design:.monospaced))
                        .foregroundStyle(playing ? Color.rust : .enamel).frame(width:t.hidden ? 2 : 23)
                    Text(t.hidden ? "Sentence \(n)" : phrase.text)
                        .font(.system(size:14,weight:playing ? .semibold : .regular))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal:false,vertical:true)
                        .frame(maxWidth:.infinity,alignment:.leading)
                }.contentShape(Rectangle())
            }.buttonStyle(FlatKey()).help("Play and loop this sentence")
            Button { model.star(phrase.id) } label: {
                Image(systemName:phrase.hard ? "star.fill" : "star")
            }.buttonStyle(FlatKey(highlight:phrase.hard)).accessibilityLabel(phrase.hard ? "Unmark hard" : "Mark hard")
            Button { model.compose(phrase) } label: { Image(systemName:"pencil") }
                .buttonStyle(FlatKey()).disabled(hasDraft || t.hidden)
                .accessibilityLabel("Edit sentence").help(hasDraft ? "Finish your draft before editing" : "Edit sentence")
            Button { model.deleting = phrase.id } label: { Image(systemName:"trash") }
                .buttonStyle(FlatKey()).disabled(t.editing == phrase.id).accessibilityLabel("Delete sentence")
        }.padding(.vertical,5).padding(.horizontal,6)
            .background(playing ? Color.amber.opacity(0.44) : .clear)
            .overlay(alignment:.leading) { if playing { Rectangle().fill(Color.flame).frame(width:4) } }
            .overlay(alignment:.bottom) { Rectangle().fill(Color.enamel.opacity(0.15)).frame(height:1) }
    }
    private var list: some View {
        let count = t.lines.filter(\.hard).count
        return VStack(spacing:0) {
            HStack(spacing:6) {
                Text(t.hardOnly ? "Hard sentences" : "Tap to loop").font(.system(size:13,weight:.bold))
                Spacer()
                Button { model.filter() } label: {
                    Label(t.hardOnly ? "Show all" : "Hard (\(count))",systemImage:"star.fill")
                }.buttonStyle(FlatKey(highlight:t.hardOnly)).disabled(count == 0)
                Button { model.compose() } label: {
                    Label(hasDraft ? "Draft" : "Add text",systemImage:hasDraft ? "pencil" : "plus")
                }.buttonStyle(KeyStyle(lit:true,height:25))
            }.padding(.horizontal,12).frame(height:38).background(Color.enamel.opacity(0.10))
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(t.queue) { line in
                            row(line, (t.lines.firstIndex { $0.id == line.id } ?? 0)+1).id(line.id)
                        }
                    }
                }
                .onChange(of:t.current,initial:true) { _, item in
                    if let item { proxy.scrollTo(item,anchor:.center) }
                }
            }
        }
    }
    var body: some View {
        VStack(spacing:11) {
            header
            mechanism
            keys
            if model.saveError {
                HStack {
                    Text("Changes aren’t saved. Keep this tape open.").font(.system(size:12))
                    Spacer()
                    Button("Retry save") { model.save() }.buttonStyle(KeyStyle(height:24))
                }.foregroundStyle(Color.amber)
            } else if let error = model.failure {
                Text(error).font(.system(size:13,weight:.medium)).foregroundStyle(Color.amber)
            }
            library.frame(maxWidth:.infinity,maxHeight:.infinity)
                .foregroundStyle(Color.deep)
                .background(LinearGradient(colors:[Color.ivory,.paper],startPoint:.top,endPoint:.bottom))
                .clipShape(RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(.black.opacity(0.32),lineWidth:1))
            settings
        }.padding(16).frame(width:c.size.width,height:c.size.height)
            .background(Housing(radius:16))
    }
}
