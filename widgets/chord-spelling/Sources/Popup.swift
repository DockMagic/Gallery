import DockMagicKit
import SwiftUI

struct ChordBuilderPopup: View {
    let c: PopupContext
    @ObservedObject private var studio = Studio.shared
    @State private var confirm = false
    @State private var initialSign = Sign.natural
    @State private var initialQuality = Quality.major
    var phase: Studio.Phase {
        guard c.isPreview else { return studio.phase }
        if c.previewState == .loading { return .loading }
        if c.previewState == .failed { return .failed }
        return .ready
    }
    var p: Practice {
        if c.isPreview {
            if c.previewState == .empty || phase != .ready { return Practice() }
            return Practice.preview(c.previewExample)
        }
        return studio.state
    }
    var active: Chord? { p.quiz ? p.question : p.current }
    var revealed: Bool { !p.quiz || p.checked == true }
    var tones: [Tone] { revealed ? active?.tones(p.quiz ? 0:p.position) ?? [] : [] }
    var quality: Quality { p.current?.quality ?? initialQuality }
    var sign: Sign { p.current?.sign ?? initialSign }
    var modes: [String] { ["Root","First","Second","Third"] }
    var today: Chord? { p.today(studio.day) }
    var playable: Bool { phase == .ready && !confirm }
    var body: some View {
        ZStack {
            Felt()
            RoundedRectangle(cornerRadius:13).strokeBorder(brass.opacity(0.55)).padding(6)
            VStack(spacing:0) {
                header.frame(height:66)
                paper.frame(height:126)
                Group {
                    if confirm { resetPanel }
                    else if phase != .ready { status }
                    else if p.quiz { quiz }
                    else { builder }
                }.frame(height:204)
                Piano(mini:false,tones:tones,picks:p.quiz ? p.selection : [],graded:p.quiz && revealed,
                      strike:studio.strike,hit: playable ? playKey : nil)
                    .frame(height:126)
                    .clipShape(RoundedRectangle(cornerRadius:5))
                    .padding(4)
                    .background(wash([0x170b08,0x8a5133,0x32160e,0x683523,0x27110a],across:true),
                                in:RoundedRectangle(cornerRadius:8))
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(brass.opacity(0.72)))
            }
            .padding(.horizontal,20).padding(.bottom,18)
        }
        .frame(width:c.size.width,height:c.size.height)
        .foregroundStyle(cream).lineLimit(1)
        .task { if !c.isPreview { await studio.load() } }
    }
    var header: some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[paint(0xffda73).opacity(0.42),.clear],center:.center,startRadius:2,endRadius:38))
                .frame(width:76,height:76).scaleEffect(x:3.5,y:1).offset(y:24)
            GlassShade().frame(width:158,height:52).offset(y:3)
            HStack(spacing:6) {
                Text("Chord Builder").font(.system(size:25,weight:.semibold,design:.serif))
                Spacer()
                mode("Build",false)
                mode("Quiz",true)
            }.padding(.top,5)
        }
    }
    func mode(_ title: String,_ quiz: Bool) -> some View {
        Button {
            if quiz {
                studio.change { draft in
                    if draft.question == nil { draft.start(today ?? Chord.pool.randomElement() ?? Chord(letter:.C)) }
                    else { draft.quizzing = true }
                }
            } else { studio.change { $0.quizzing = false } }
        } label: {
            Text(title).frame(width:66,height:31).contentShape(Rectangle())
        }.buttonStyle(Inlay(selected:p.quiz == quiz)).disabled(!playable || p.quiz == quiz)
    }

    var paper: some View {
        ZStack {
            RoundedRectangle(cornerRadius:7)
                .fill(RadialGradient(colors:[paint(0xfffce0),paint(0xffefc7),paint(0xe2c08a)],
                                     center:.top,startRadius:35,endRadius:355))
                .shadow(color:.black.opacity(0.45),radius:3,y:3)
            RoundedRectangle(cornerRadius:5).strokeBorder(paint(0x94672d).opacity(0.44)).padding(5)
            HStack(spacing:16) {
                ScoreStaff(tones:tones).frame(width:212,height:116)
                Rectangle().fill(ink.opacity(0.22)).frame(width:1,height:88)
                VStack(alignment:.leading,spacing:8) {
                    if let active {
                        HStack(spacing:6) {
                            NoteName(active.root,size:26)
                            Text(active.quality.rawValue.lowercased())
                                .font(.system(size:26,weight:.bold,design:.serif))
                                .minimumScaleFactor(0.8)
                        }
                        if revealed {
                            HStack(spacing:12) {
                                ForEach(tones,id:\.degree) { note in
                                    VStack(spacing:0) {
                                        NoteName(note.name,size:22).foregroundStyle(pine)
                                        Text(note.role).font(.system(size:12,weight:.medium))
                                    }.frame(width:60)
                                }
                            }
                        } else {
                            Text("Choose \(active.quality.intervals.count) different notes.").font(.system(size:16,weight:.medium))
                            Text("Any octave or inversion counts.").font(.system(size:14))
                        }
                    } else {
                        Text(phase == .failed ? "Practice unavailable" : phase == .ready ? "Pick a root" : "Opening your music")
                            .font(.system(size:25,weight:.bold,design:.serif))
                        Text(phase == .ready ? "Choose a letter below to build your first chord. You can also play the keys." :
                                phase == .failed ? "Your saved chords are untouched." : "Reading your saved practice on this Mac.")
                            .font(.system(size:15)).lineLimit(3).fixedSize(horizontal:false,vertical:true)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,21).foregroundStyle(ink)
        }
    }
    func caption(_ s: String) -> some View {
        Text(s).font(.system(size:12,weight:.semibold)).foregroundStyle(brass).frame(width:62,alignment:.leading)
    }
    func control(_ label:String, selected:Bool = false, gold:Bool = false, action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(label).minimumScaleFactor(0.88).frame(maxWidth:.infinity).frame(height:30).contentShape(Rectangle())
        }.buttonStyle(Inlay(selected:selected,gold:gold))
    }
    func select(_ root:Letter, _ accidental:Sign,_ kind:Quality) {
        studio.change { draft in
            draft.current = Chord(letter:root,sign:accidental,quality:kind)
            draft.inversion = draft.position
        }
    }
    var builder: some View {
        VStack(spacing:8) {
            HStack(spacing:5) {
                caption("Root")
                ForEach(Letter.allCases,id:\.self) { letter in
                    control(letter.rawValue,selected:p.current?.letter == letter) { select(letter,sign,quality) }
                }
                Spacer().frame(width:9)
                ForEach(Sign.allCases,id:\.self) { option in
                    Button {
                        initialSign = option
                        if let root = p.current?.letter { select(root,option,quality) }
                    } label: {
                        Text(option.label).font(.system(size:20,weight:.bold))
                            .frame(maxWidth:.infinity).frame(height:30).contentShape(Rectangle())
                    }
                    .buttonStyle(Inlay(selected:sign == option))
                    .accessibilityLabel(option == .flat ? "Flat" : option == .sharp ? "Sharp" : "Natural")
                }
            }
            ForEach(0..<2,id:\.self) { row in
                HStack(spacing:5) {
                    caption(row == 0 ? "Type":"")
                    ForEach(Quality.allCases.dropFirst(row*4).prefix(4),id:\.self) { kind in
                        control(kind.short,selected:quality == kind) {
                            initialQuality = kind
                            if let root = p.current?.letter { select(root,sign,kind) }
                        }
                    }
                }
            }
            HStack(spacing:5) {
                caption("Inversion")
                ForEach(quality.intervals.indices,id:\.self) { i in
                    control(modes[i],selected:p.position == i) { studio.change { $0.inversion = i } }
                }
                playButton.frame(width:145)
            }.disabled(active == nil).opacity(active == nil ? 0.55:1)
            footer
        }
    }
    var playButton: some View {
        Button { studio.play(tones.map(\.midi)) } label: {
            Label("Play chord",systemImage:"play.fill").frame(maxWidth:.infinity).frame(height:30).contentShape(Rectangle())
        }.buttonStyle(Inlay(gold:true)).keyboardShortcut(.space,modifiers:[])
    }
    var footer: some View {
        HStack {
            if studio.soundFailed {
                Text("Audio unavailable. Try playing again.").foregroundStyle(cream)
            } else if let today {
                Button {
                    if p.quiz { studio.change { $0.start(today) } }
                    else { select(today.letter,today.sign,today.quality); studio.change { $0.inversion = 0 } }
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:"music.note")
                        Text("Today’s practice ·").underline()
                        NoteName(today.root,size:12,design:.default)
                        Text(today.quality.rawValue.lowercased()).underline()
                    }
                }.buttonStyle(.plain)
            } else { Text("Quiz results guide your daily practice.") }
            Spacer()
            if p.question != nil || p.current != nil {
                Button("Reset practice") { confirm = true }.buttonStyle(.plain)
            }
        }.font(.system(size:12,weight:.medium)).foregroundStyle(cream).frame(height:22)
    }
    var quiz: some View {
        VStack(spacing:10) {
            if let q = p.question {
                let grade = q.grade(p.selection)
                if revealed {
                    Text(grade.correct ? "Well played" : "Check the highlighted tones")
                        .font(.system(size:21,weight:.bold,design:.serif)).foregroundStyle(brass)
                    Text(grade.feedback).lineLimit(2).minimumScaleFactor(0.82).multilineTextAlignment(.center)
                        .font(.system(size:16,weight:.medium)).frame(height:48)
                } else {
                    HStack(spacing:10) {
                        ForEach(q.quality.intervals.indices,id:\.self) { index in
                            let key = index < p.selection.count ? p.selection[index] : nil
                            HStack(spacing:2) {
                                if let key {
                                    let names = pitchNames[key%12].components(separatedBy:"/")
                                    ForEach(names,id:\.self) { name in
                                        if name != names.first { Text("/") }
                                        NoteName(name,size:19)
                                    }
                                } else { Text("—") }
                            }
                                .frame(width:90,height:42)
                                .background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:7))
                                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(brass.opacity(0.5)))
                        }
                    }
                    Text(p.retry == true ? "A correct retry keeps your practice score unchanged." :
                         "Click a piano key to select it. Click it again to remove it.").font(.system(size:14))
                }
                HStack(spacing:10) {
                    if revealed {
                        playButton
                        control("Try again") { studio.change { $0.start(q) } }
                    } else {
                        control("Clear keys") { studio.change { $0.keys = [] } }
                            .disabled(p.selection.isEmpty).opacity(p.selection.isEmpty ? 0.55:1)
                        let complete = p.selection.count == q.quality.intervals.count
                        control("Check answer",gold:true) { studio.change { $0.check() } }
                            .disabled(!complete).opacity(complete ? 1:0.55)
                    }
                    control("Next chord",gold:revealed) {
                        if let next = Chord.pool.filter({ $0 != q }).randomElement() { studio.change { $0.start(next) } }
                    }
                }
            }
            footer
        }
    }
    var resetPanel: some View {
        VStack(spacing:15) {
            Text("Clear your chord, quiz and practice history?").font(.headline)
            HStack {
                control("Cancel") { confirm = false }
                control("Clear practice",gold:true) {
                    studio.change { $0 = Practice() }
                    initialSign = .natural
                    initialQuality = .major
                    confirm = false
                }
            }.frame(width:310)
        }
    }
    var status: some View {
        VStack(spacing:16) {
            if phase == .failed || phase == .unsaved {
                Text(phase == .failed ? "Couldn’t read your saved practice." : "Changes are in memory. Saving failed.")
                control(phase == .failed ? "Retry opening" : "Retry saving",gold:true) {
                    if phase == .failed { Task { await studio.load() } }
                    else { studio.persist() }
                }.frame(width:165)
            } else { Text("Preparing the keyboard…").font(.system(size:19,design:.serif)) }
        }
    }
    func playKey(_ key:Int) {
        if p.quiz && !revealed { studio.change { $0.toggle(key) } }
        studio.play([key])
    }
}
