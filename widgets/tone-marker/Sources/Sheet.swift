import SwiftUI
import DockMagicKit

struct StrokeCell: View {
    let s:Syllable
    let preview:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var drawn = false
    var body: some View {
        VStack(spacing:5) {
            ZStack {
                GridPaper(step:36)
                Path { p in
                    p.move(to:.init(x:0,y:36))
                    p.addLine(to:.init(x:72,y:36))
                }.stroke(seal.opacity(0.36),style:StrokeStyle(lineWidth:1,dash:[3,3]))
                Brush(tone:s.spoken).fill(s.spoken == s.tone ? ink : seal)
                    .frame(width:58,height:48)
                    .mask(alignment:.leading) { Rectangle().frame(width:drawn || preview || reduce ? 58 : 0) }
            }.frame(width:72,height:72).border(seal.opacity(0.55))
            Text(s.render(s.spoken)).lineLimit(1).minimumScaleFactor(0.68).font(.system(size:19,weight:.semibold,design:.serif))
                .foregroundStyle(s.spoken == s.tone ? ink : seal)
        }.onAppear {
            if !preview && !reduce && !drawn { withAnimation(.easeOut(duration:0.48)) { drawn = true } }
        }
    }
}

struct Stamp: ButtonStyle {
    var solid = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,12).frame(height:30)
            .foregroundStyle(solid ? paper : seal)
            .background(solid ? seal : paper)
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(seal.opacity(0.65)))
            .clipShape(RoundedRectangle(cornerRadius:5))
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}
struct Sheet: View {
    let c:PopupContext
    @ObservedObject var model:Book
    @State private var quiz = false
    @State private var copyFailed = false
    @State private var copied = false
    @State private var voice = false
    @State private var limit = false
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Strokes(items:[]).frame(width:60,height:22)
                Text("Tone Marker").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                Button(quiz || c.previewExample == "Practice" ? "Phrase" : "Practice") { quiz.toggle() }
            }
            Group {
                if quiz || c.previewExample == "Practice" { Practice() }
                else if model.phase == .loading || model.phase == .failed {
                    VStack(spacing:16) {
                        Strokes(items:[]).frame(width:140,height:32)
                        Text(model.phase == .loading ? "Opening your phrase…" : "Your saved phrase couldn’t be opened.")
                        if model.phase == .failed { Button("Try again") { Task { await model.load() } } }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else { editor }
            }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .background(paper).border(seal.opacity(0.45))
            Text("Mark a or e first, then o in ou, otherwise the last vowel.")
                .font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity).background(paper)
        }.padding(18).foregroundStyle(ink).font(.system(size:14))
            .buttonStyle(Stamp()).tint(seal).environment(\.colorScheme,.light)
            .background(GridPaper(step:32))
            .task {
                if !c.isPreview && model.phase == .loading { await model.load() }
                voice = Book.voice != nil
            }
    }
    func field(_ title:String,_ key:WritableKeyPath<Notebook,String>) -> some View {
        TextField(title,text:Binding(get:{model.data[keyPath:key]},set:{ value in
            limit = value.utf8.count > 4096
            guard !limit else { return }
            model.data[keyPath:key] = value
            if key == \Notebook.draft { model.data.mark(); copied = false; copyFailed = false }
            model.save()
        })).textFieldStyle(.plain).padding(9).background(.white.opacity(0.68))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink.opacity(0.23)))
    }
    var editor: some View {
        let p = Phrase(model.data.draft)
        return VStack(alignment:.leading,spacing:9) {
            HStack {
                Text("NUMBERED PINYIN").font(.system(size:11,weight:.bold)).tracking(1).foregroundStyle(seal)
                Spacer()
                Text("v = ü   ·   0 or 5 = neutral").font(.system(size:12))
            }
            field("Type a tone number after each syllable",\.draft)
            if limit { Text("Each field holds up to 4,096 bytes.").foregroundStyle(seal) }
            if model.phase == .unsaved {
                HStack { Text("Changes aren’t saved."); Button("Retry") { model.save() } }
            } else if let p {
                HStack {
                    ScrollView(.horizontal) {
                        Text(p.written).font(.system(size:p.written.count > 18 ? 18 : 29,weight:.bold,design:.serif)).fixedSize().textSelection(.enabled)
                    }.frame(height:42)
                    Spacer()
                    Button(copied ? "Copied" : copyFailed ? "Retry copy" : "Copy") {
                        Task { do { try await DM.copy(p.written)
                        if Phrase(model.data.draft)?.written == p.written { copied = true } } catch { copyFailed = true } }
                    }.buttonStyle(Stamp(solid:true))
                }
                Text(p.spoken == p.written ? "Spoken tones" : "Two third tones meet. The first sounds like tone 2.")
                    .font(.system(size:13,weight:.medium)).foregroundStyle(seal)
                ScrollView(.horizontal) {
                    LazyHStack(spacing:10) {
                        ForEach(p.list.indices,id:\.self) { i in
                            StrokeCell(s:p.list[i],preview:c.isPreview).id("\(i)-\(p.list[i].spoken)")
                        }
                    }
                }.frame(height:116)
            } else {
                let empty = model.data.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
                VStack(spacing:16) {
                    Strokes(items:[]).frame(width:188,height:42)
                    Text(empty ? "Start with a syllable" : "Check your pinyin")
                        .font(.system(size:22,weight:.bold,design:.serif))
                    Text(empty ? "Add 1–4 for the tone. Your marks and pitch lines will appear here." : "Use standard syllables followed by 0–5, up to 256 syllables. Check for missing numbers.")
                        .multilineTextAlignment(.center)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            Spacer(minLength:0)
            Divider()
            Text(voice || c.isPreview ? "Chinese characters for speech (optional)" : "No Mandarin system voice available.")
                .font(.system(size:12,weight:.medium))
            HStack {
                field("Enter Chinese characters",\.characters)
                if voice || c.isPreview {
                    let disabled = model.data.characters.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
                    Button("Listen") { model.hear() }.disabled(disabled).opacity(disabled ? 0.45 : 1)
                }
            }
        }
    }
}
struct Practice: View {
    let questions = ["liu2","hao3","gui4","xue2","kou3","nv3","shui3","tian1","lüe4","jiao4","you3","dui4"]
    @State private var index = 0
    @State private var answer:Int?
    var body: some View {
        let q = questions[index]
        if let s = Phrase(q)?.list.first {
            VStack(spacing:19) {
                Text("Which vowel gets the mark?").font(.system(size:19,weight:.semibold,design:.serif))
                Text(q).font(.system(size:38,weight:.bold,design:.serif))
                HStack(spacing:10) {
                    ForEach(s.letters.indices,id:\.self) { i in
                        let letter = Text(String(s.letters[i])).font(.system(size:24,design:.serif)).frame(width:28,height:28)
                        if s.vowels.contains(i) {
                            Button { answer = i } label: { letter }.buttonStyle(Stamp(solid:answer == i))
                        } else { letter }
                    }
                }
                if let answer {
                    Text(answer == s.target ? "Correct!  " + s.written : "Try another vowel.").foregroundStyle(seal).font(.headline)
                } else { Text("Choose a red letter.") }
                if answer == s.target {
                    Button("Next syllable") { answer = nil; index = (index+1)%questions.count }.buttonStyle(Stamp(solid:true))
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }
}
