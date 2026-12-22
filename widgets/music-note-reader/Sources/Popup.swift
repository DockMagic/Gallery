import SwiftUI
import DockMagicKit

struct NoteReaderPopup: View {
    let c: PopupContext
    @ObservedObject var coach: Coach
    @State var progress: Bool
    @FocusState private var focus: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    init(c: PopupContext) {
        self.c = c
        coach = c.isPreview ? Coach.example(c) : Coach.shared
        _progress = State(initialValue:c.previewExample == "Progress" || c.previewExample == "First progress")
    }
    var l: Lesson { coach.lesson }
    var scale: CGFloat { min(c.size.width/458,c.size.height/438) }
    var body: some View {
        VStack(spacing:0) {
            header.frame(height:39*scale)
            HStack(spacing:6) {
                Rule()
                Image(systemName:"music.note").font(.system(size:12*scale,weight:.bold)).foregroundStyle(wine)
                Rule().scaleEffect(x:-1,y:1)
            }.frame(height:24*scale)
            controls.frame(height:33*scale)
            if progress {
                Report(lesson:l,scale:scale)
            } else {
                if l.timed, let r = l.round, r.done {
                    VStack(spacing:4) {
                        Text("Round complete").font(.custom("Baskerville-Italic",size:22*scale))
                        Text("\(r.score) out of 10").font(.custom("Baskerville-SemiBold",size:33*scale)).foregroundStyle(wine)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    Score(c:c,coach:coach)
                        .padding(.horizontal,6).padding(.top,5*scale)
                        .accessibilityLabel(l.current.clef.rawValue + " clef, " + position(l.current))
                }
                instruction.frame(height:30*scale)
                Keyboard(pressed:coach.wrong,correct:highlight) { key in
                    focus = true
                    coach.press(key,reduced:reduced)
                }
                .frame(height:c.size.height*0.26)
                .disabled(!coach.loaded || !coach.active)
                .padding(.top,4*scale)
            }
            footer.frame(height:28*scale).padding(.top,12*scale)
        }
        .padding(.horizontal,23*scale).padding(.vertical,19*scale)
        .frame(width:c.size.width,height:c.size.height)
        .lineLimit(1)
        .foregroundStyle(ink)
        .font(.system(size:14*scale,weight:.medium,design:.serif))
        .buttonStyle(.plain)
        .background(Paper())
        .overlay {
            RoundedRectangle(cornerRadius:12)
                .strokeBorder(brass.opacity(0.72),lineWidth:0.85).padding(6)
                .allowsHitTesting(false)
        }
        .focusable().focusEffectDisabled().focused($focus)
        .onKeyPress(phases:.down) { press in
            guard !press.modifiers.contains(.command),!press.modifiers.contains(.control),
                  !press.modifiers.contains(.option),!progress,coach.active,
                  let i = Pitch.key(press.characters) else { return .ignored }
            coach.press(Pitch.semitones[i],reduced:reduced)
            return .handled
        }
        .task {
            guard !c.isPreview else { return }
            focus = true
            await coach.open()
        }
        .onDisappear { if !c.isPreview { coach.pause() } }
    }
    func position(_ p: Pitch) -> String {
        if p.step == -2 || p.step == 10 { return "ledger line " + (p.step < 0 ? "below" : "above") }
        if p.step == -1 || p.step == 9 { return "space " + (p.step < 0 ? "below" : "above") }
        return (p.step % 2 == 0 ? "line " : "space ") + String(1+p.step/2) + " from bottom"
    }
    var highlight: Int? {
        if let hit = coach.release, !l.timed || l.round?.choice != nil { return hit.pitch.index }
        if coach.wrong != nil || (l.timed && l.round?.choice != nil) { return l.current.index }
        return nil
    }
    var header: some View {
        HStack {
            Text("Note Reader").font(.custom("Baskerville-Bold",size:30*scale))
            Spacer()
            HStack(spacing:0) {
                mode("Practice",false)
                mode("Timed",true)
            }
            .padding(2)
            .background(umber.opacity(0.095),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(brass.opacity(0.55),lineWidth:0.7))
            .disabled(!coach.loaded)
        }
    }
    func mode(_ title: String,_ timed: Bool) -> some View {
        let selected = timed == l.timed
        return Button {
            guard timed != l.timed || progress else { return }
            coach.mode(timed)
            coach.reviewing = false
            coach.started = .now
            progress = false
            focus = true
        } label: {
            Text(title).font(.system(size:13.5*scale,weight:.semibold))
                .foregroundStyle(selected ? ivory : umber)
                .frame(width:(timed ? 69 : 81)*scale,height:28*scale)
                .background(selected ? wine : .clear,in:RoundedRectangle(cornerRadius:6))
                .contentShape(Rectangle())
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
    var controls: some View {
        HStack(spacing:14*scale) {
            ForEach(Clef.allCases,id:\.self) { clef in
                let selected = clef == l.note.clef
                Button {
                    coach.select(clef)
                    focus = true
                } label: {
                    HStack(spacing:5) {
                        ClefMark(clef:clef)
                        Text(clef.rawValue).font(.custom("Baskerville-SemiBold",size:17*scale))
                    }
                    .foregroundStyle(selected ? wine : umber)
                    .frame(height:32*scale)
                    .overlay(alignment:.bottom) { if selected { Rectangle().fill(wine).frame(height:1.5) } }
                    .contentShape(Rectangle())
                }.disabled(coach.running || !coach.loaded)
                 .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer(minLength:0)
            if progress {
                Text("Response times").foregroundStyle(umber)
            } else if l.timed {
                if let r = l.round, !r.done {
                    Text("\(Int(ceil(Round.duration-r.elapsed))) s")
                        .font(.system(size:17*scale,weight:.semibold,design:.serif).monospacedDigit())
                }
                Button { coach.toggle(); focus = true } label: {
                    Label(timedLabel,systemImage:coach.running ? "pause.fill" : "play.fill")
                        .padding(.horizontal,13*scale).frame(height:30*scale)
                        .foregroundStyle(ivory).background(wine,in:RoundedRectangle(cornerRadius:6))
                }.disabled(!coach.loaded)
            } else {
                Button {
                    focus = true
                    coach.play(l.current.midi)
                } label: {
                    Label("Hear note",systemImage:"speaker.wave.2")
                        .foregroundStyle(wine).frame(height:30*scale)
                        .contentShape(Rectangle())
                }.disabled(!coach.loaded)
            }
        }.padding(.horizontal,4)
    }
    var timedLabel: String {
        if coach.running { return "Pause" }
        if let r = l.round { return r.done ? "Play again" : "Resume" }
        return "Start"
    }
    var hint: String {
        if let error = coach.warning { return error }
        if !coach.loaded { return "Restoring your practice" }
        if l.timed && !coach.running {
            if let r = l.round { return r.done ? "Play again to beat the bar line" : "Paused · resume when ready" }
            return "10 notes · 3 seconds each"
        }
        if !coach.response.isEmpty { return coach.response }
        if l.timed, let choice = l.round?.choice {
            return (choice == l.current.index ? "Correct · " : "It’s ") + l.current.name
        }
        if l.timed { return "Name the red note before the bar" }
        return "Press A–G or click a white key"
    }
    var instruction: some View {
        HStack(spacing:13) {
            Rule()
            Text(hint).font(.custom("Baskerville-Italic",size:18*scale))
                .foregroundStyle(hint.hasPrefix("Correct") ? moss : coach.wrong == nil ? umber : wine)
                .fixedSize()
            Rule().scaleEffect(x:-1,y:1)
        }
    }
    var footer: some View {
        HStack(spacing:12*scale) {
            if !coach.loaded {
                Text(coach.warning == nil ? "Note Reader" : "Practice paused").foregroundStyle(umber)
                Spacer()
                if coach.warning == "Saved scores unreadable" {
                    Button("Reset scores") { coach.restartScores() }
                } else if coach.warning != nil {
                    Button("Retry") { Task { await coach.open() } }
                }
            } else {
                Label(scoreText,systemImage:"checkmark.circle")
                Text("·").foregroundStyle(brass)
                Text("\(compact(l.streak)) in a row")
                Spacer(minLength:0)
                Button {
                    if !progress { coach.pause() }
                    coach.started = .now
                    progress.toggle()
                    coach.reviewing = progress
                    focus = true
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:progress ? "chevron.left" : "chart.bar.fill")
                        Text(progress ? "Back" : "Progress")
                    }.foregroundStyle(wine).frame(height:26*scale).contentShape(Rectangle())
                }
            }
        }
        .font(.system(size:13*scale,weight:.medium))
        .foregroundStyle(umber)
        .padding(.horizontal,3)
    }
    var scoreText: String {
        if l.timed, let r = l.round, !progress { return "\(r.score) of 10 correct" }
        let t = l.totals
        return t.tries == 0 ? "0 correct" : "\(compact(t.wins))/\(compact(t.tries)) correct"
    }
    func compact(_ n: Int) -> String {
        if n < 10000 { return String(n) }
        return n.formatted(.number.notation(.compactName).locale(Locale(identifier:"en_US")))
    }
}

struct Report: View {
    let lesson: Lesson
    let scale: CGFloat
    var body: some View {
        let notes = lesson.pitches(lesson.note.clef).sorted {
            let a = lesson.records[$0.id]?.seconds ?? 0
            let b = lesson.records[$1.id]?.seconds ?? 0
            return a == b ? $0.step < $1.step : a > b
        }
        let peak = max(1,lesson.records[notes[0].id]?.seconds ?? 0)
        VStack(alignment:.leading,spacing:0) {
            Spacer(minLength:0)
            Text(lesson.records[notes[0].id] == nil ? "Name a note to start tracking your time." : "Slower notes and misses come up more often.")
                .font(.custom("Baskerville-Italic",size:17*scale)).foregroundStyle(umber)
            Spacer(minLength:0)
            HStack(spacing:18*scale) {
                ForEach(0...1,id:\.self) { col in
                    VStack(spacing:0) {
                        ForEach(0..<7) { i in
                            let n = i+7*col
                            if n < notes.count {
                                let p = notes[n]
                                row(p,lesson.records[p.id],peak)
                            } else { Color.clear }
                        }
                    }
                }
            }.frame(maxHeight:220*scale)
            Spacer(minLength:0)
            Text("Recent average in seconds · first attempts only")
                .font(.system(size:12*scale)).foregroundStyle(umber)
            Spacer(minLength:0)
        }.padding(.horizontal,4)
    }
    func row(_ pitch: Pitch,_ record: Record?,_ peak: Double) -> some View {
        HStack(spacing:6) {
            Text(pitch.name).frame(width:27*scale,alignment:.leading)
            GeometryReader { g in
                Capsule().fill(brass.opacity(0.17)).overlay(alignment:.leading) {
                    Capsule().fill(wine).frame(width:g.size.width*(record?.seconds ?? 0)/peak)
                }
            }.frame(height:5)
            Text(record.map { String(format:"%.1f s",$0.seconds) } ?? "—")
                .monospacedDigit().frame(width:47*scale,alignment:.trailing)
        }.frame(maxHeight:.infinity)
    }
}
