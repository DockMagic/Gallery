import DockMagicKit
import SwiftUI

private struct Receipt: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x:rect.width,y:0))
        for i in 0...86 {
            path.addLine(to: CGPoint(x:rect.width * (1-CGFloat(i)/86),y:rect.height - (i.isMultiple(of:2) ? 4 : 0)))
        }
        path.closeSubpath()
        return path
    }
}

private struct TillButton: ButtonStyle {
    var primary = false
    var dark = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius:8)
        configuration.label
            .font(.system(size:14,weight:.bold,design:.rounded))
            .lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(primary || dark ? Color.paper : .darkInk)
            .padding(.horizontal,12).frame(height:35)
            .background {
                shape.fill(enamel(primary ? [0xd95530,0xa8321d] : dark ? jade : ivory))
                    .shadow(color:.black.opacity(0.28),radius:1,y:2)
                shape.strokeBorder(enamel(primary ? [0xff9561,0x6d1b10] : [0xd6a851,0x88562a]),lineWidth:1.2)
            }.offset(y:configuration.isPressed ? 2 : 0).opacity(enabled ? 1 : 0.55)
    }
}

enum EarSheet { case language, lesson, results, clear }

struct NumberEarPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Counter.shared
    @State private var sheet: EarSheet?
    @FocusState private var typing: Bool
    var face: Screen { c.isPreview ? .example(c.previewState,c.previewExample) : model.screen }
    var lesson: Lesson { face.lesson }
    var record: Record { face.record }
    var session: Session? { face.session }
    var draft: String { session?.draft ?? "" }
    var valid: Bool { lesson.parse(draft) != nil && !model.tooLong }
    var resumed: Bool { c.isPreview || model.resumed }
    var heading: Font { .system(size:21,weight:.bold,design:.serif) }
    var body: some View {
        ZStack {
            Wood()
            VStack(spacing:6) {
                HStack(spacing:10) {
                    picker(languageName(face.book.language),symbol:"globe",sheet:.language)
                    picker(lesson.title,symbol:"graduationcap.fill",sheet:.lesson)
                }.frame(width:398,height:42)
                    .disabled(face.condition == .loading || face.condition == .failed || face.condition == .unsaved)
                Till(face:face,live:!c.isPreview,tap:tap)
                slip
            }.padding(.top,4).disabled(sheet != nil)
            if let sheet = c.isPreview && c.previewExample == "Mix-ups" ? EarSheet.results : sheet {
                Color.black.opacity(0.58).onTapGesture { self.sheet = nil }
                panel(sheet)
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .foregroundStyle(Color.darkInk).font(.system(size:14,weight:.medium,design:.rounded))
        .buttonStyle(TillButton())
        .onAppear {
            guard !c.isPreview else { return }
            model.refreshVoices()
            typing = face.playable
        }
        .onDisappear { if !c.isPreview { model.pause() } }
        .onChange(of: face.playable) { _,playable in typing = playable }
        .onChange(of: sheet) { _,value in typing = value == nil && face.playable }
    }

    func picker(_ title:String,symbol:String,sheet: EarSheet) -> some View {
        Button { self.sheet = sheet } label: {
            HStack(spacing:7) {
                Image(systemName:symbol).foregroundStyle(Color.brass)
                Text(title).frame(maxWidth:.infinity,alignment:.leading)
                Image(systemName:"chevron.down").font(.system(size:11,weight:.bold))
            }
        }.buttonStyle(TillButton(dark:true))
    }

    func tap(_ key: String) {
        typing = true
        switch key {
        case "⌫": model.edit(String(draft.dropLast()))
        case "C": model.edit("")
        default: model.edit(draft+key)
        }
    }
    var slip: some View {
        VStack(spacing:9) {
            switch face.condition {
            case .loading: message("Opening your till","Reading your saved rounds and looking for voices.")
            case .failed: message("Couldn’t open your records","Your saved data hasn’t been changed. Try reading it again.")
            case .unsaved: message("Changes still in memory","Saving failed. Keep the widget open and try again.")
            case .missing: message("Voice needed",voiceHelp)
            case .ready:
                if let s = session {
                    if s.done { summary(s) }
                    else { question(s) }
                } else { welcome }
                footer
            }
        }
        .padding(.horizontal,19).padding(.top,12).padding(.bottom,15)
        .frame(width:392,height:210)
        .background {
            Receipt().fill(enamel([0xd6b27f,0xffedc5,0xfff5d9,0xfbe6ba]))
                .shadow(color:.black.opacity(0.45),radius:5,y:5)
            VStack {
                Capsule().fill(enamel([0x140c09,0x59311a])).frame(width:402,height:7).offset(y:-4)
                Spacer()
            }
        }
    }
    var voiceHelp: String {
        "In System Settings → Accessibility → Read & Speak (or Spoken Content), open System voice and use Info or Manage Voices. Download a voice for your language, then check again."
    }
    func message(_ title:String,_ detail:String) -> some View {
        VStack(spacing:12) {
            Text(title).font(heading)
            Text(detail).multilineTextAlignment(.center).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
            if face.condition != .loading {
                HStack {
                    if face.condition == .missing { Button("Languages") { sheet = .language } }
                    Button(face.condition == .missing ? "Check again" : "Try again") { model.retry() }
                        .buttonStyle(TillButton(primary:true))
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    var welcome: some View {
        VStack(spacing:8) {
            Text("Listen and type the digits").font(heading)
            Text(lesson.hint)
            Text("Ten prompts per round. Replay as often as you like.")
                .font(.system(size:13,weight:.medium,design:.rounded))
            Button { model.start() } label: {
                Label("Start round",systemImage:"play.fill").frame(width:148)
            }.buttonStyle(TillButton(primary:true)).keyboardShortcut(.defaultAction).padding(.top,4)
        }.frame(maxHeight:.infinity)
    }

    func question(_ s: Session) -> some View {
        VStack(spacing:9) {
            HStack {
                let n = s.answers.count + (s.feedback ? 0 : 1)
                Text((s.review ? "Review " : "Prompt ") + "\(n) of \(s.prompts.count)").font(heading)
                Spacer()
                HStack(spacing:5) {
                    ForEach(s.prompts.indices,id:\.self) { i in
                        if i < s.answers.count {
                            Image(systemName:s.answers[i].correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(s.answers[i].correct ? Color.darkInk : .ruby)
                        } else {
                            Circle().strokeBorder(Color.darkInk.opacity(i == s.answers.count && !s.feedback ? 1 : 0.32),lineWidth:2).frame(width:12,height:12)
                        }
                    }
                }.font(.system(size:12,weight:.bold))
            }
            HStack(spacing:8) {
                if let answer = s.last {
                    Text(answer.correct ? "Correct!" : "Heard \(lesson.display(answer.heard))")
                        .font(.system(size:18,weight:.bold,design:.rounded)).foregroundStyle(answer.correct ? Color.darkInk : .ruby)
                        .frame(maxWidth:.infinity,alignment:.leading)
                    Button("Next") { model.next() }.buttonStyle(TillButton(primary:true)).keyboardShortcut(.defaultAction)
                } else {
                    TextField("",text:Binding(get:{draft},set:{model.edit($0)}),prompt:Text("Type digits").foregroundColor(Color.darkInk.opacity(0.55)))
                        .textFieldStyle(.plain).focused($typing)
                        .font(.system(size:19,weight:.bold,design:.monospaced)).foregroundStyle(Color.darkInk)
                        .padding(.horizontal,10).frame(height:38)
                        .background {
                            RoundedRectangle(cornerRadius:6).fill(Color(ink:0xfff9e6))
                            RoundedRectangle(cornerRadius:6).strokeBorder(typing ? Color.darkInk : .brass,lineWidth:1.5)
                        }.onSubmit { if resumed { model.submit() } else { model.play() } }
                    Button(resumed ? "Check" : "Resume") {
                        if resumed { model.submit() } else { model.play(); typing = true }
                    }.buttonStyle(TillButton(primary:true)).disabled(resumed && !valid)
                }
            }
            HStack(spacing:8) {
                Button { model.play(); typing = face.playable } label: { Label("Replay",systemImage:"speaker.wave.2.fill") }
                Button { model.play(slow:true); typing = face.playable } label: { Label("Slow",systemImage:"tortoise.fill") }
                Spacer()
                if s.review { Text("Unscored").font(.caption.bold()) }
            }
            Text(helper(s)).font(.system(size:13,weight:.semibold,design:.rounded))
                .foregroundStyle(!s.feedback && !valid && !draft.isEmpty ? Color.ruby : .darkInk)
                .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth:.infinity,alignment:.leading)
        }.frame(maxHeight:.infinity)
    }

    func helper(_ s: Session) -> String {
        if let a = s.last { return a.correct ? "Heard \(lesson.display(a.heard))" : "You entered \(lesson.display(a.typed))" }
        if model.tooLong { return "That entry is too long. Edit or clear it." }
        if !draft.isEmpty && !valid {
            switch lesson {
            case .prices: return "Enter up to four digits or a price up to €99.99."
            case .phone: return "Enter all ten digits, including the first zero."
            case .years: return "Enter a four-digit year."
            case .small: return "Enter digits from 0 to 20."
            case .hundred: return "Enter digits from 0 to 100."
            }
        }
        return resumed ? lesson.hint : "Resume to hear this prompt again. It’s untimed."
    }

    func lastAnswer(_ answer:Attempt) -> String {
        let heard = lesson.display(answer.heard)
        if answer.correct { return "Last answer correct • " + heard }
        let typed = lesson.display(answer.typed)
        return "Heard " + heard + "  •  Entered " + typed
    }
    func summary(_ s: Session) -> some View {
        VStack(spacing:10) {
            Text((s.review ? "Review" : "Round") + " complete • \(s.score) correct").font(heading)
            if let a = s.answers.last {
                Text(lastAnswer(a))
                    .font(.system(size:14,weight:.bold,design:.rounded))
                    .foregroundStyle(a.correct ? Color.darkInk : .ruby).lineLimit(1).minimumScaleFactor(0.8)
            }
            HStack {
                if !s.missed.isEmpty {
                    Button("See misses") { sheet = .results }
                }
                Button("New round") { model.start() }.buttonStyle(TillButton(primary:true)).keyboardShortcut(.defaultAction)
            }
        }.frame(maxHeight:.infinity)
    }

    var footer: some View {
        VStack(spacing:4) {
            Rectangle().fill(Color.darkInk.opacity(0.25)).frame(height:1)
            HStack {
                Text(record.played ? "Streak \(record.streak)" : "No streak yet")
                Text("•").opacity(0.5)
                Text(face.bestText)
                Spacer()
                Button { sheet = .results } label: {
                    HStack(spacing:4) { Text("Records"); Image(systemName:"chevron.right") }
                        .foregroundStyle(Color.ruby).frame(height:24).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }.font(.system(size:13,weight:.bold,design:.rounded)).monospacedDigit()
        }
    }

    func panel(_ mode: EarSheet) -> some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(panelName(mode)).font(heading)
                Spacer()
                Button("Done") { sheet = nil }
            }
            Divider().overlay(Color.darkInk.opacity(0.4))
            switch mode {
            case .language: languages
            case .lesson:
                ForEach(Lesson.allCases,id:\.self) { level in
                    let r = face.book.records[face.book.language + "/" + level.rawValue] ?? Record()
                    Button {
                        model.select(level:level)
                        sheet = nil
                    } label: {
                        VStack(alignment:.leading,spacing:4) {
                            HStack {
                                Text(level.title).font(.system(size:16,weight:.bold,design:.rounded))
                                Spacer()
                                if level == lesson { Image(systemName:"checkmark") }
                            }
                            Text(level.hint).font(.system(size:13,weight:.medium))
                            if r.played {
                                Text("Streak \(r.streak)    " + (r.best.map { "Best \(elapsedText($0))" } ?? "No best yet"))
                                    .font(.system(size:13,weight:.bold))
                            }
                        }.padding(8).background(RoundedRectangle(cornerRadius:7).fill(Color.darkInk.opacity(level == lesson ? 0.13 : 0.05)))
                    }.buttonStyle(.plain)
                }
            case .results: results
            case .clear:
                Text("Delete the current round, streak, best time and mix-ups for \(languageName(face.book.language)) • \(lesson.title)? This can’t be undone.")
                    .fixedSize(horizontal:false,vertical:true)
                HStack {
                    Button("Cancel") { sheet = .results }
                    Button("Delete records") { model.clear(); sheet = nil }.buttonStyle(TillButton(primary:true))
                }
            }
        }.frame(width:346).padding(22)
            .background(Receipt().fill(enamel([0xffe8b8,0xfff5d9,0xffe5b1])))
    }
    func panelName(_ mode: EarSheet) -> String {
        switch mode {
        case .language: "Language"
        case .lesson: "Level"
        case .results: lesson.title + " records"
        case .clear: "Clear this level?"
        }
    }

    var languages: some View {
        let options = Set(model.installed + [face.book.language,"fr-FR","en-US","de-DE","nl-NL","es-ES","it-IT","ja-JP","pt-BR","zh-CN"])
            .sorted { languageName($0) < languageName($1) }
        return VStack(alignment:.leading,spacing:12) {
            ScrollView {
                LazyVStack(spacing:4) {
                    ForEach(options,id:\.self) { tag in
                        Button {
                            model.select(language:tag)
                            sheet = nil
                        } label: {
                            HStack {
                                Text(languageName(tag))
                                Spacer()
                                if !model.installed.contains(tag) { Text("Add voice").foregroundStyle(Color.ruby) }
                                if tag == face.book.language { Image(systemName:"checkmark") }
                            }.padding(9).background(RoundedRectangle(cornerRadius:6).fill(Color.darkInk.opacity(0.07)))
                        }.buttonStyle(.plain)
                    }
                }
            }.frame(height:270)
            Text(voiceHelp).font(.system(size:13,weight:.medium)).fixedSize(horizontal:false,vertical:true)
            Button("Check for voices") { model.refreshVoices() }
        }
    }

    var results: some View {
        let answers = session?.answers ?? []
        let misses = answers.filter { !$0.correct }
        let history = record.lastRound.filter { !$0.correct }
        return VStack(alignment:.leading,spacing:12) {
            Text((record.played ? "Streak \(record.streak)" : "No streak yet") + "    •    " + face.bestText).bold()
            Text("Best is your fastest correct answer from first play. Replays count toward time. Reviews don’t affect records.")
                .font(.system(size:13,weight:.medium))
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    Text("Heard → You typed").font(.headline)
                    if misses.isEmpty { Text("No misses this round.") }
                    ForEach(misses.indices,id:\.self) { i in
                        let a = misses[i]
                        HStack {
                            Text(lesson.display(a.heard) + " → " + lesson.display(a.typed))
                                .font(.system(size:14,weight:.bold,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.75)
                            Spacer()
                            Button { model.play(a.heard) } label: { Image(systemName:"speaker.wave.2.fill") }.accessibilityLabel("Replay \(lesson.display(a.heard))")
                        }
                    }
                    Divider()
                    Text("Common mix-ups").font(.headline)
                    Text("Heard → typed across scored rounds").font(.caption)
                    if record.patterns.isEmpty { Text("Missed digits will appear here.") }
                    ForEach(record.patterns,id:\.key) { pair in
                        HStack { Text(pair.key); Spacer(); Text("× \(pair.value)") }.bold()
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,8)
            }.frame(height:248)
            HStack {
                if session?.done == true && !history.isEmpty {
                    Button("Retry \(history.count) missed") { sheet = nil; model.start(review:true) }.buttonStyle(TillButton(primary:true))
                }
                Spacer()
                if record.played || session != nil {
                    Button("Clear level") { sheet = .clear }
                }
            }
        }
    }
}
