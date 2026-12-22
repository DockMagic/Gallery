import SwiftUI
import DockMagicKit

struct SprintPopup: View {
    let c: PopupContext
    @ObservedObject var book = Notebook.shared
    @FocusState var focused: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var s: Sprint {
        c.isPreview ? (c.previewState == .empty ? Sprint() : .sample(c.previewExample)) : book.game
    }
    var failed: Bool { c.isPreview ? c.previewState == .failed : book.error }
    var ready: Bool { c.isPreview ? !failed && c.previewState != .loading : book.ready }
    var playing: Bool { s.problem != nil }
    var body: some View {
        ZStack {
            Blackboard(rim:11)
            VStack(spacing:0) {
                HStack {
                    Text("Math Sprint").font(script(29))
                    Spacer()
                    if playing {
                        Text("\(Int(ceil(s.remaining))) seconds").font(script(19)).foregroundStyle(honey)
                    } else {
                        Label("60 seconds",systemImage:"stopwatch").foregroundStyle(honey)
                    }
                }.frame(height:48)
                if ready {
                    HStack {
                        Text(playing ? "Score  \(s.score)" : "Best  \(s.best)")
                        Spacer()
                        TimelineView(.periodic(from:.now,by:60)) { t in
                            Text("Today’s streak  \(s.today(t.date))")
                        }
                    }.font(script(17)).foregroundStyle(mintInk).frame(height:32)
                    if let p = s.problem { round(p).frame(height:213) }
                    else if s.finished { results.frame(height:213) }
                    else { settings.frame(height:213) }
                    history
                } else {
                    Spacer()
                    Image(systemName:failed ? "exclamationmark.triangle" : "pencil.and.ruler").font(.largeTitle).foregroundStyle(honey)
                    Text(failed ? "Couldn’t open your scores" : "Getting the board ready").font(script(20)).padding()
                    if failed { action("Try again") { Task { await book.load() } } }
                    Spacer()
                }
            }.padding(28)
            if ready {
                Stars(count:min(3,(playing || s.finished ? s.score : s.best)/5),size:21)
                    .frame(maxHeight:.infinity,alignment:.top).padding(.top,2)
            }
        }
        .foregroundStyle(chalk).font(.system(size:14,weight:.semibold))
        .buttonStyle(.plain)
        .task { if !c.isPreview { await book.load() } }
        .onDisappear { if !c.isPreview && playing { book.pause() } }
    }
    func action(_ title:String, _ run:@escaping ()->Void) -> some View {
        Button(action:run) {
            Text(title).font(script(18)).foregroundStyle(slate)
                .frame(maxWidth:.infinity).frame(height:40)
                .background(honey,in:RoundedRectangle(cornerRadius:10))
        }.keyboardShortcut(.defaultAction)
    }
    func options<T:RawRepresentable & Hashable>(_ choices:[T], _ selected:T, set:@escaping(T)->Void) -> some View where T.RawValue == String {
        HStack(spacing:5) {
            ForEach(choices,id:\.self) { item in
                Button { set(item); book.save() } label: {
                    Text(item.rawValue).font(script(15))
                        .frame(maxWidth:.infinity).frame(height:34)
                        .foregroundStyle(selected == item ? slate : chalk)
                        .background(selected == item ? mintInk : chalk.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
                }.accessibilityAddTraits(selected == item ? .isSelected : [])
            }
        }
    }
    var settings: some View {
        VStack(alignment:.leading,spacing:6) {
            Text("Operation")
            options(Operation.allCases,s.mode) { book.game.mode = $0 }
            Text("Difficulty").padding(.top,6)
            options(Level.allCases,s.level) { book.game.level = $0 }
            action("Start sprint") { book.game.start(); book.save() }.padding(.top,10)
        }
    }
    var results: some View {
        VStack(spacing:10) {
            Text("Time’s up!").font(script(21)).foregroundStyle(honey)
            Text("\(s.score) of \(s.attempts) correct").font(script(28))
            Text("\(s.mode.rawValue)  ·  \(s.level.rawValue)")
            action("Play again") { book.game.start(); book.save() }
            Button("Change settings") { book.game.finished = false; book.save() }.frame(height:24)
        }
    }
    func round(_ p:Problem) -> some View {
        VStack(spacing:13) {
            GeometryReader { area in
                Capsule().fill(chalk.opacity(0.18))
                    .overlay(alignment:.leading) {
                        Capsule().fill(honey).frame(width:area.size.width*s.remaining/60)
                    }
            }.frame(height:5)
            HStack(spacing:10) {
                Text(p.label+" =").font(script(31)).minimumScaleFactor(0.8)
                TextField("",text:Binding(get:{s.input},set:{ v in
                    if v.isEmpty || Problem.parse(v) != nil { book.game.input = v; book.save() }
                })).textFieldStyle(.plain).focused($focused).multilineTextAlignment(.center)
                    .font(script(27)).frame(width:95,height:48)
                    .background(chalk.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
                    .overlay(RoundedRectangle(cornerRadius:9).stroke(mintInk,lineWidth:1.5))
                    .onSubmit { book.enter(); focused = true }
            }
            Text("Type your answer and press Return")
            HStack {
                if !s.feedback.isEmpty {
                    if s.correct {
                        Image(systemName:"checkmark").font(.system(size:23,weight:.bold)).rotationEffect(.degrees(-9))
                            .transition(.scale.combined(with:.opacity))
                    } else { Text("Answer") }
                    Text(s.feedback)
                }
            }.font(script(19)).foregroundStyle(s.correct ? mintInk : honey)
                .id(s.attempts).transition(.opacity).frame(height:32)
                .animation(reduce ? nil : .easeOut(duration:0.18),value:s.attempts)
        }
        .task {
            guard !c.isPreview else { return }
            focused = true
            book.resume()
            while !Task.isCancelled && book.game.problem != nil {
                do { try await Task.sleep(for:.seconds(min(1,book.game.remaining))) } catch { return }
                book.tick()
            }
        }
        .onChange(of:c.isKey) { _, key in if key { focused = true } }
    }
    var history: some View {
        VStack(spacing:6) {
            HStack {
                Text("Last 20 rounds").font(script(16))
                Spacer()
                if book.savingFailed && !c.isPreview {
                    Button("Unsaved · Retry") { book.save() }.foregroundStyle(honey)
                } else if let score = s.scores.last {
                    Text("Latest  \(score)").foregroundStyle(honey)
                }
            }
            if s.scores.isEmpty {
                Label("Finish a sprint to plot your first score.",systemImage:"chart.bar.fill")
                    .font(.system(size:13,weight:.medium)).foregroundStyle(chalk.opacity(0.85))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(chalk.opacity(0.055),in:RoundedRectangle(cornerRadius:10))
            } else {
                HStack(alignment:.bottom,spacing:4) {
                    ForEach(0..<20,id:\.self) { i in
                        let n = i < s.scores.count ? s.scores[i] : 0
                        RoundedRectangle(cornerRadius:3)
                            .fill(i >= s.scores.count ? Color.clear : i == s.scores.count-1 ? honey : mintInk.opacity(0.82))
                            .frame(height: max(3,61*CGFloat(n)/CGFloat(max(1,s.scores.max() ?? 1))))
                            .help("Round \(i+1) · \(n) correct")
                    }
                }.frame(height:62,alignment:.bottom)
            }
        }.padding(.top,10).frame(maxHeight:.infinity)
    }
}
