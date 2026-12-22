import DockMagicKit
import SwiftUI
import Combine

struct MorseLamp: DockWidget {
    let id = "morse-lamp"
    let name = "Morse Lamp"
    let symbol = "light.beacon.max"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:476)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Blink","Send"] }
    func tile(_ c: TileContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            DailyLamp(c:c,letter:c.isPreview ? "W" : Morse.daily(t.date))
        }
    }
    func popup(_ c: PopupContext) -> some View { Bridge(c:c) }
}

struct DailyLamp: View {
    let c: TileContext
    let letter: Character
    @State private var flash = false
    var body: some View {
        let w = c.size.width, h = c.size.height
        let side = w > h
        let d = min(w,h)
        let shape = RoundedRectangle(cornerRadius:d*0.21)
        let layout = side ? AnyLayout(HStackLayout(spacing:2)) : AnyLayout(VStackLayout(spacing:0))
        let glyph = c.tier == .glyph
        let diameter = glyph ? d*0.68 : (side ? min(h*0.67,w*0.46) : min(w*0.60,h*0.45))
        layout {
            Lamp(on:flash || (c.isPreview && c.isHovered)).frame(width:diameter,height:diameter)
            if !glyph {
                Text(String(letter)).font(.system(size:max(13,d*(side ? 0.39 : 0.36)),weight:.bold,design:.serif)).foregroundStyle(gold)
            }
        }
        .frame(width:w-4,height:h-4)
        .background(c.isPopupOpen ? Color(red:0.13,green:0.29,blue:0.36) : navy,in:shape)
        .overlay(shape.strokeBorder(gold.opacity(c.isHovered || c.isPopupOpen ? 1 : 0.45),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .frame(width:w,height:h)
        .tileValue("Letter of the day, \(letter)")
        .task(id:c.isHovered && c.dockVisible && !c.isPreview) {
            flash = false
            guard c.isHovered && c.dockVisible && !c.isPreview else { return }
            do {
                for mark in Morse.map[letter] ?? "" {
                    try Task.checkCancellation()
                    flash = true
                    try await Task.sleep(for:.milliseconds(180*Morse.units(mark)))
                    flash = false
                    try await Task.sleep(for:.milliseconds(180))
                }
            } catch {}
        }
    }
}

struct Bridge: View {
    let c: PopupContext
    @ObservedObject var radio: Radio
    @State var mode: String
    @FocusState var focused: Bool
    init(c: PopupContext) {
        self.c = c
        radio = c.isPreview ? Radio(preview:true) : Radio.shared
        _mode = State(initialValue:c.previewExample ?? "Learn")
        if c.isPreview && c.previewExample == "Blink" { radio.log.draft = "SOS" }
    }
    var sample: Bool { c.isPreview && c.previewState != .empty && c.previewState != .loading }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Text("Morse Lamp").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Button { radio.log.sound.toggle(); focus() } label: {
                    Label(radio.log.sound ? "Sound on" : "Sound off",systemImage:radio.log.sound ? "speaker.wave.2.fill" : "speaker.slash.fill").frame(height:26)
                }.foregroundStyle(gold).disabled(!radio.ready)
            }.frame(height:28)
            Harbor(on:radio.lit || sample)
            Tape(code:sample ? (mode == "Blink" ? "... --- ..." : mode == "Send" ? ".... .." : "-.-") : mode == "Send" ? radio.log.sent : radio.tape)
            HStack(spacing:4) {
                ForEach(["Learn","Blink","Send"],id:\.self) { tab in
                    Button {
                        radio.stop(); radio.tape = ""; radio.target = nil; radio.feedback = ""
                        mode = tab; focus()
                    } label: {
                        Text(tab).font(.system(size:14,weight:.semibold))
                            .frame(maxWidth:.infinity).frame(height:30)
                            .foregroundStyle(mode == tab ? navy : mist)
                            .background(mode == tab ? mist : .clear,in:RoundedRectangle(cornerRadius:7))
                            .contentShape(Rectangle())
                    }
                }
            }.padding(3).background(.black.opacity(0.27),in:RoundedRectangle(cornerRadius:10))
            Group {
                if !radio.ready || c.previewState == .loading { Text(radio.failed ? "Could not open your practice log." : "Preparing your first signal") }
                else if mode == "Learn" { learn }
                else if mode == "Blink" { blink }
                else { send }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            if radio.failed && radio.ready { Text("Changes could not be saved").foregroundStyle(gold) }
        }
        .buttonStyle(.plain).font(.system(size:13)).foregroundStyle(.white)
        .padding(16).background(navy)
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focus() }
        .onDisappear { radio.stop(); radio.target = nil; radio.tape = ""; radio.feedback = "" }
        .onChange(of:c.isKey) { _,key in if !key { radio.stop() } else { focus() } }
        .onReceive(DM.removals) { if $0 == "morse-lamp" { radio.stop() } }
        .onKeyPress(phases:[.down,.up,.repeat]) { p in
            guard radio.ready,!p.modifiers.contains(.command) else { return .ignored }
            if mode == "Send" && p.key == .space {
                if p.phase != .repeat { radio.key(p.phase == .down) }
                return .handled
            }
            if mode == "Learn" && p.phase == .down {
                if p.key == .return && !radio.playing { radio.lesson(); return .handled }
                if let l = p.characters.uppercased().first, Morse.order.contains(l) {
                    radio.guess(l); return .handled
                }
            }
            return .ignored
        }
    }
    func focus() { focused = mode != "Blink" }
    func action(_ title:String,_ icon:String,_ run:@escaping ()->Void) -> some View {
        Button { run(); focus() } label: {
            Label(title,systemImage:icon).font(.system(size:15,weight:.bold))
                .frame(maxWidth:.infinity).frame(height:37).foregroundStyle(navy)
                .background(gold,in:RoundedRectangle(cornerRadius:9))
        }
    }
    var learn: some View {
        VStack(spacing:9) {
            HStack {
                Text("\(radio.log.level) of 26 letters")
                Spacer()
                Text(radio.log.level == 26 ? "Full alphabet" : "\(radio.log.streak)/5 in a row · Next \(Morse.order[radio.log.level])")
            }.foregroundStyle(mist)
            Text(radio.feedback.isEmpty ? (radio.target == nil ? "Watch, then type the letter" : radio.playing ? "Watch the lamp" : "Type your answer") : radio.feedback)
                .font(.system(size:19,weight:.semibold,design:.serif))
            Text(radio.log.level <= 5 ? Morse.order.prefix(radio.log.level).map { "\($0)  \(Morse.map[$0] ?? "")" }.joined(separator:"    ") : "Newest letter   \(Morse.order[radio.log.level-1])  \(Morse.map[Morse.order[radio.log.level-1]] ?? "")")
                .font(.system(size:14,weight:.bold,design:.monospaced)).foregroundStyle(gold)
            action(radio.playing ? "Flashing" : radio.target != nil ? "Replay" : radio.feedback.isEmpty ? "Play letter" : "Next letter","play.fill") { radio.lesson() }.disabled(radio.playing)
        }
    }
    var blink: some View {
        let code = Morse.encode(radio.log.draft)
        let skipped = Morse.clean(radio.log.draft).contains { !$0.isWhitespace && Morse.map[$0] == nil }
        return VStack(spacing:9) {
            TextField("Type a sentence",text:$radio.log.draft,axis:.vertical)
                .lineLimit(2...2).textFieldStyle(.plain).padding(9).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
                .onChange(of:radio.log.draft) { _,_ in radio.stop(); radio.tape = "" }
            Text(skipped ? "Unsupported symbols are skipped" : "A–Z, numbers and punctuation · / separates words").foregroundStyle(mist)
            action(radio.playing ? "Stop" : "Blink message",radio.playing ? "stop.fill" : "play.fill") {
                if radio.playing { radio.stop() } else { radio.play(code) }
            }.disabled(code.isEmpty)
        }
    }
    var send: some View {
        let result = c.isPreview ? "HI" : Morse.decode(radio.log.sent)
        return VStack(spacing:9) {
            HStack {
                ScrollView(.horizontal) {
                    Text(result.isEmpty ? "Tap Space to begin" : result).font(.system(size:21,weight:.bold,design:.monospaced)).fixedSize()
                }.defaultScrollAnchor(.trailing)
                Button("Clear") { radio.stop(); radio.log.sent = ""; focus() }.foregroundStyle(gold).frame(height:26)
            }
            Text("Tap for a dot · Hold 0.3 seconds for a dash").foregroundStyle(mist)
            Text("Pause 0.55 seconds per letter or 1.45 per word").foregroundStyle(mist)
            Text(radio.lit ? "Sending" : "Space bar").font(.headline).foregroundStyle(radio.lit ? navy : gold).frame(maxWidth:.infinity).frame(height:33).background(radio.lit ? gold : .white.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
                .gesture(DragGesture(minimumDistance:0).onChanged { _ in focus(); radio.key(true) }.onEnded { _ in radio.key(false) })
        }
    }
}
