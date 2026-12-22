import SwiftUI
import DockMagicKit

struct RainLayer: View {
    let round: Round
    var body: some View {
        Canvas { g, size in
            let time = round.elapsed
            for i in 1...42 {
                let x = CGFloat((i*179)%515)
                let y = (Double(i*97)+time*Double(44+i%7*15)).truncatingRemainder(dividingBy:size.height+30)-15
                let length = CGFloat(i%5+2)*3
                g.fill(Path(roundedRect:CGRect(x:x,y:y-length,width:1.2,height:length),cornerRadius:0.6),with:.linearGradient(Gradient(colors:[.clear,.pool.opacity(0.40)]),startPoint:.init(x:x,y:y-length),endPoint:.init(x:x,y:y)))
            }
            for s in round.splashes {
                let t = (time-s.birth)/0.72
                let x = CGFloat(s.lane)*160+100
                let y = max(123,57+s.position*330)
                let color: Color = s.caught ? .pool : .coral
                for delay in [0.0,0.16,0.32] where t > delay {
                    let phase = (t-delay)/(1-delay)
                    let radius = 5+62*sqrt(phase)
                    let ring = Path(ellipseIn:CGRect(x:x-radius,y:y-radius*0.22,width:2*radius,height:radius*0.44))
                    g.stroke(ring,with:.color(color.opacity(1-phase)),lineWidth:2.3-1.5*phase)
                }
                for j in -3...3 where j != 0 && t < 0.65 {
                    let dx = Double(j)*27*t
                    let dy = 180*t*t - (164-Double(abs(j))*20)*t
                    g.fill(Path(ellipseIn:CGRect(x:x+dx,y:y+dy,width:4-4*t,height:6-6*t)),with:.color(color.opacity(1-t)))
                }
            }
        }.allowsHitTesting(false)
    }
}

struct Playfield: View {
    let round: Round
    var body: some View {
        ZStack {
            WindowGlass().equatable()
            Color.ink.opacity(0.24)
            Rectangle().fill(LinearGradient(colors:[Color(0x42779d),Color(0x122a46),Color.ink],startPoint:.top,endPoint:.bottom))
                .frame(height:26).position(x:260,y:420)
            RainLayer(round:round)
            ForEach(0..<3,id:\.self) { i in
                let d = round.lanes[i]
                let selected = round.target == i
                let missed = round.wrongLane == i && round.elapsed-round.wrongAt < 0.35
                let hue: Color = missed ? .coral : .pool
                VStack(spacing:3) {
                    Jewel(width:16)
                    HStack(spacing:0) {
                        Text(String(d.word.prefix(d.index))).foregroundStyle(Color.pool)
                        Text(d.next).foregroundStyle(missed ? Color.coral : .white)
                        Text(String(d.word.dropFirst(d.index+1))).foregroundStyle(.white)
                    }.font(.system(size:23,weight:.semibold,design:.monospaced))
                        .padding(.horizontal,14).frame(height:42)
                        .background(Capsule().fill(Color(0x081d38)))
                        .overlay(Capsule().strokeBorder(hue.opacity(selected || missed ? 1 : 0.48),lineWidth:selected || missed ? 2 : 1))
                        .shadow(color:hue.opacity(selected || missed ? 0.38 : 0.12),radius:8)
                }.position(x:CGFloat(i)*160+100,y:36+330*round.position(i))
            }
        }.frame(width:520,height:432).clipped()
    }
}

enum Page { case setup, play, pause, results }

struct TypeDropsPopup: View {
    let c: PopupContext
    @ObservedObject private var store = Records.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var dismissedError = false
    @State private var page = Page.setup
    @State private var round = Round(rain:.drizzle,keys:[])
    @State private var previous: TimeInterval = 0
    @State private var checkpoint: Double = 0
    var preview: Bool { c.isPreview }
    var book: Logbook {
        if !preview { return store.book }
        var sample = c.previewState == .empty ? Logbook() : Logbook.sample
        if c.previewState != .empty { sample.keys = ["f","k"] }
        return sample
    }
    var shown: Page {
        if preview {
            switch c.previewExample {
            case "Play": return .play
            case "Results": return .results
            case "Pause": return .pause
            default: return .setup
            }
        }
        if page == .setup && book.paused != nil { return .pause }
        return page
    }
    func save(_ b: Logbook) {
        guard !preview else { return }
        store.book = b
        store.save()
    }
    func begin(_ r: Round) {
        round = r
        checkpoint = r.elapsed
        previous = ProcessInfo.processInfo.systemUptime
        page = .play
        store.book.paused = r
        store.save()
    }
    func pause() {
        guard page == .play, !preview else { return }
        page = .pause
        store.book.paused = round
        store.save()
    }
    func tick() {
        guard page == .play, !preview else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now-previous
        previous = now
        guard dt <= 2 else { pause(); return }
        round.advance(dt)
        if round.over {
            store.book.add(round.score(Date()))
            store.save()
            page = .results
        } else if round.elapsed-checkpoint >= 3 {
            checkpoint = round.elapsed
            store.book.paused = round
            store.save()
        }
    }
    var demo: Round {
        var r = Round(rain:.shower,keys:[])
        r.elapsed = 24
        r.lanes = [Falling(word:"glass",birth:19,index:2),Falling(word:"quiet",birth:23.7),Falling(word:"wave",birth:21)]
        r.target = 0
        r.correct = 89
        r.errors = ["g":2]
        r.caught = 19
        r.splashes = [Splash(lane:1,birth:23.7,position:0.60,caught:true)]
        return r
    }
    func play(_ r: Round) -> some View {
        VStack(spacing:0) {
            HStack(spacing:22) {
                Label("\(Int(ceil(60-r.elapsed)))s",systemImage:"stopwatch").foregroundStyle(Color.pool)
                Spacer()
                Text("\(r.caught) caught")
                Text(r.accuracy.map { "\($0)% accurate" } ?? "Accuracy —")
                Spacer()
                Button { pause() } label: { Label("Pause",systemImage:"pause.fill") }.buttonStyle(ActionStyle())
            }.font(.system(size:15,weight:.semibold)).monospacedDigit().padding(.horizontal,22).frame(height:62)
            Playfield(round:r)
            Text(r.target == nil ? "Type any word • No space needed" : "Finish the highlighted word")
                .font(.system(size:15,weight:.medium)).foregroundStyle(Color.mist).frame(height:56)
        }
    }
    func message(_ title:String,_ note:String) -> some View {
        VStack(spacing:12) {
            WaterMark(size:148)
            Text(title).font(.system(size:26,weight:.bold,design:.rounded))
            Text(note).foregroundStyle(Color.mist).font(.system(size:16,weight:.medium))
        }
    }
    @ViewBuilder var panel: some View {
        if preview ? c.previewState == .failed : store.failed {
            VStack(spacing:28) {
                message("Can’t read practice history","Your saved rounds are still untouched.")
                Button("Try again") { Task { await store.load() } }.buttonStyle(ActionStyle(primary:true,height:40))
            }
        } else if preview ? c.previewState == .loading : !store.ready {
            message("Type Drops","Loading your practice history")
        } else {
            switch shown {
            case .setup:
                Setup(book:book,results:{ page = .results },change:save,start:{ begin(Round(rain:book.rain,keys:book.keys)) })
            case .results:
                Results(book:book,back:{ page = .setup },repeatRound:{ begin(Round(rain:book.rain,keys:book.keys)) },focus:{ keys in
                    var b = book
                    b.keys = keys
                    save(b)
                    page = .setup
                })
            case .pause:
                let r = preview ? demo : (book.paused ?? round)
                VStack(spacing:28) {
                    message("Round paused","\(Int(ceil(60-r.elapsed))) seconds left · \(r.caught) caught")
                    HStack {
                        Button("Discard round") {
                            store.book.paused = nil
                            store.save()
                            page = .setup
                        }.buttonStyle(ActionStyle(height:42))
                        Button("Resume") { begin(r) }.buttonStyle(ActionStyle(primary:true,height:42)).keyboardShortcut(.defaultAction)
                    }
                }
            case .play:
                if preview {
                    play(demo)
                } else {
                    play(round)
                        .background {
                            if reduceMotion {
                                TimelineView(.periodic(from:.now,by:1)) { context in
                                    Color.clear.onChange(of:context.date) { _,_ in tick() }
                                }
                            } else {
                                DMAnimation(c,fps:24) { seconds in
                                    Color.clear.onChange(of:seconds) { _,_ in tick() }
                                }
                            }
                        }
                        .contentShape(Rectangle())
                        .focusable().focusEffectDisabled().focused($focused)
                        .onAppear { focused = true }
                        .onKeyPress(phases:.down) { press in
                            guard press.modifiers.intersection([.command,.control,.option]).isEmpty else { return .ignored }
                            if press.key == .space { return .handled }
                            guard let letter = Lexicon.letter(press.characters) else { return .ignored }
                            tick()
                            if page == .play { round.type(letter) }
                            return .handled
                        }
                }
            }
        }
    }
    var body: some View {
        ZStack {
            Color.ink
            if !preview && store.unsaved && !dismissedError && shown != .play {
                VStack(spacing:26) {
                    message("Couldn’t save progress","This round is only available until the app quits.")
                    HStack {
                        Button("Continue") { dismissedError = true }.buttonStyle(ActionStyle())
                        Button("Retry") { store.save() }.buttonStyle(ActionStyle(primary:true))
                    }
                }
            } else { panel }
        }.frame(width:520,height:550)
            .foregroundStyle(.white)
            .task { if !preview { await store.load() } }
            .onChange(of:c.isKey) { _,key in if !key { pause() } }
            .onDisappear { pause() }
    }
}
