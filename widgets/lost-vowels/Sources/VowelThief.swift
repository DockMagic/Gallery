import DockMagicKit
import SwiftUI

struct VowelThief: DockWidget {
    let id = "vowel-thief"
    let name = "Vowel Thief"
    let symbol = "character.bubble"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:382)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Caught","Missed","Complete"] }
    func tile(_ c: TileContext) -> some View { ThiefTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Comic(c:c) }
}

func sampleRound(_ state:PreviewState,_ example:String?) -> Round {
    var r = Round(date:739800)
    if state == .empty || state == .loading { return r }
    r.streak = 5
    r.results = [true,true,false,true]
    r.hinted = true
    if example == "Caught" { r.type(r.clue.answer); r.submit() }
    if example == "Missed" {
        r.date = 739804
        r.results = Array(repeating:true,count:9)
        r.misses = 3
        r.results.append(false)
        r.revealed = true
    }
    if example == "Complete" { r.results += Array(repeating:true,count:6) }
    return r
}

struct ThiefTile:View {
    let c:TileContext
    @ObservedObject var den = Den.shared
    var body: some View {
        let w = c.size.width
        let h = c.size.height
        let small = w < 56
        let stacked = !small && w/h < 1.55
        let r = c.isPreview ? sampleRound(c.previewState,c.previewExample) : den.game
        let loading = c.isPreview ? c.previewState == .loading : !den.ready
        let value = loading ? (den.failed ? "!" : "?") : (small ? String(r.results.count) : "\(r.results.count)/10")
        let font = small ? min(h*0.5,w*0.32) : stacked ? min(h*0.36,w*0.245) : min(h*0.44,w*(value.count == 5 ? 0.153:0.176))
        let label = Text(value).font(.system(size:max(10,font),weight:.black,design:.rounded))
            .foregroundStyle(ink).fixedSize()
        Group {
            if small {
                HStack(spacing:1) {
                    Bandit()
                    label
                }.padding(.horizontal,4).padding(.vertical,3)
            } else if stacked {
                VStack(spacing:0) {
                    Bandit()
                    label
                }.padding(.vertical,3)
            } else {
                HStack(spacing:2) {
                    Bandit()
                    label.padding(.horizontal,w < 80 ? 2:5).padding(.vertical,1)
                        .background(.white,in:Capsule())
                }.padding(.horizontal,5).padding(.vertical,3)
            }
        }.frame(width:w-2,height:h-2)
        .background(c.isPopupOpen ? aqua : c.isHovered ? paper : gold)
        .overlay(RoundedRectangle(cornerRadius:h*0.21).strokeBorder(ink,lineWidth:1.5))
        .clipShape(RoundedRectangle(cornerRadius:h*0.21))
        .scaleEffect(c.isPressed ? 0.91:1)
        .frame(width:w,height:h)
        .tileValue(loading ? "Opening puzzle" : "\(r.results.count) of 10 finished")
    }
}

struct Comic:View {
    let c:PopupContext
    @ObservedObject var den = Den.shared
    @FocusState var focus:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var landed = true
    @State var sneaking = false
    var r:Round { c.isPreview ? sampleRound(c.previewState,c.previewExample) : den.game }
    var won:Bool { r.revealed && r.results.last == true }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text("VOWEL THIEF").font(.system(size:29,weight:.black,design:.rounded)).italic()
                    .foregroundStyle(gold).shadow(color:ink,radius:0,x:2,y:3)
                    .padding(.horizontal,7).padding(.vertical,1).background(ink,in:RoundedRectangle(cornerRadius:6))
                Spacer()
                Label("\(r.streak) day\(r.streak == 1 ? "" : "s")",systemImage:"flame.fill")
                    .padding(.horizontal,12).padding(.vertical,7).panel(paper,18,2)
                    .help("Finish ten puzzles each day to keep your streak.")
            }.padding(.horizontal,18).frame(height:66).background(Dots()).background(aqua)
            Rectangle().fill(ink).frame(height:3)
            if c.isPreview ? c.previewState == .loading : !den.ready {
                Spacer()
                Bandit(carrying:true).frame(height:115)
                if den.failed {
                    Text("Couldn’t read saved progress.").padding()
                    Button("Try again") { Task { await den.load() } }.padding(10).panel(gold)
                } else { Text("Gathering the vowels…").padding() }
                Spacer()
            } else {
                content
            }
        }.font(.system(size:14,weight:.bold,design:.rounded))
        .foregroundStyle(ink).buttonStyle(.plain)
        .frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
        .onAppear { if !c.isPreview { den.edit { _ in }; focus = true } }
        .onChange(of:den.ready) { _,_ in focus = true }
        .onChange(of:r.revealed) { _,show in
            if show && won && !reduced {
                landed = false
            } else { landed = true; focus = true }
        }
        .task(id:landed) {
            guard !landed else { return }
            try? await Task.sleep(for:.milliseconds(45))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration:0.5,bounce:0.38)) { landed = true }
        }
    }

    var content:some View {
        VStack(spacing:0) {
            HStack(spacing:5) {
                Text(r.finished ? "Today" : "Puzzle \(r.index+1) of 10").frame(width:108,alignment:.leading)
                ForEach(0..<10,id:\.self) { i in
                    let done = i < r.results.count
                    RoundedRectangle(cornerRadius:4).fill(done ? (r.results[i] ? aqua:coral) : i == r.index ? gold:.white)
                        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink,lineWidth:1.5))
                        .overlay { if done { Image(systemName:r.results[i] ? "checkmark":"xmark").font(.system(size:11,weight:.black)) } }
                }
            }.frame(height:19).padding(.top,15)
            Spacer()
            HStack(spacing:14) {
                Bandit(carrying:true).frame(width:87)
                    .rotationEffect(.degrees(sneaking ? 4:-4))
                    .offset(x:sneaking ? 31:-31,y:sneaking ? -2:2)
                    .frame(width:160)
                    .id(r.index)
                    .task(id:r.index) {
                        guard !reduced && !c.isPreview else { return }
                        try? await Task.sleep(for:.milliseconds(140))
                        guard !Task.isCancelled else { return }
                        withAnimation(.easeInOut(duration:3.2)) { sneaking.toggle() }
                    }
                VStack(spacing:4) {
                    Text(r.finished ? "Case closed!" : r.clue.category).font(.system(size:21,weight:.black,design:.rounded))
                    if r.finished { Text("See you tomorrow!") }
                    else if r.hinted || r.revealed { Text(r.clue.hint).multilineTextAlignment(.center) }
                    else {
                        Button { den.edit { $0.hinted = true }; focus = true } label: {
                            Label("Second hint",systemImage:"lightbulb.fill").padding(.horizontal,10).frame(height:25).background(gold,in:Capsule())
                        }
                    }
                }.padding(.horizontal,8).frame(maxWidth:.infinity).frame(height:79)
                .panel(.white,21)
                .overlay(alignment:.leading) {
                    Path { p in
                        p.move(to:.init(x:2,y:42)); p.addLine(to:.init(x:-14,y:57)); p.addLine(to:.init(x:2,y:55))
                    }.stroke(ink,lineWidth:3)
                    Path { p in
                        p.move(to:.init(x:3,y:43)); p.addLine(to:.init(x:-11,y:56)); p.addLine(to:.init(x:3,y:54))
                    }.fill(.white)
                }
            }.padding(.horizontal,12).frame(height:108).background(Dots()).background(gold).overlay(RoundedRectangle(cornerRadius:10).strokeBorder(ink,lineWidth:2)).clipShape(RoundedRectangle(cornerRadius:10))
            Spacer()
            if r.finished {
                Text("\(r.results.filter{$0}.count) of 10 solved").font(.system(size:32,weight:.black,design:.rounded))
                Text("Finish all ten each day to grow your streak.").padding(.vertical,14)
            } else {
                letters
                Spacer()
                controls
            }
            if den.unsaved { Button("Progress not saved · Retry") { den.edit { _ in } }.padding(.top,4) }
        }.padding(.horizontal,19).padding(.bottom,18)
    }

    var letters:some View {
        let word = Array(r.clue.word)
        let width = min(36, (382 - CGFloat(word.count-1)*4)/CGFloat(word.count))
        let show = landed || reduced || c.isPreview
        return HStack(spacing:4) {
            ForEach(word.indices,id:\.self) { i in
                let vowel = Clue.vowels.contains(word[i])
                let n = word[..<i].filter { Clue.vowels.contains($0) }.count
                let typed = vowel && n < r.draft.count
                if word[i] == " " { Color.clear.frame(width:width*0.45) }
                else {
                    ZStack {
                        RoundedRectangle(cornerRadius:6).fill(vowel ? (won ? aqua:gold):.white)
                            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ink,lineWidth:2))
                        if vowel && !r.revealed && !typed {
                            Capsule().fill(ink).frame(width:width*0.53,height:3).offset(y:11)
                        } else {
                            Text(vowel && !r.revealed ? String(Array(r.draft)[n]):String(word[i]))
                                .font(.system(size:min(26,width*0.79),weight:.black,design:.rounded))
                                .id("\(i)-\(won)")
                                .scaleEffect(vowel && won && !show ? 0.5:1)
                                .offset(x:vowel && won && !show ? -120 + CGFloat(n)*15 - (CGFloat(i)-CGFloat(word.count-1)/2)*(width+4):0,y:vowel && won && !show ? -52:0)
                                .animation(vowel && won && show ? .spring(duration:0.46,bounce:0.45).delay(Double(n)*0.07):nil,value:show)
                        }
                    }.frame(width:width).zIndex(vowel ? 1:0)
                }
            }
        }.frame(height:44)
    }

    @ViewBuilder var controls:some View {
        if r.revealed {
            HStack {
                Text(won ? "POP!  You got it!" : "Out of tries!").font(.system(size:19,weight:.black,design:.rounded)).italic()
                    .padding(9).panel(won ? aqua:coral,16)
                    .scaleEffect(won && !landed && !reduced && !c.isPreview ? 0.6:1)
                Spacer()
                Button(r.results.count == 10 ? "See score →":"Next puzzle →") { den.edit { $0.submit() } }
                    .keyboardShortcut(.defaultAction).padding(12).panel(gold)
            }.frame(height:68)
        } else {
            VStack(spacing:8) {
                HStack {
                    Text(r.misses > 0 && r.draft.isEmpty ? "Try again · Type the vowels" : "Type the missing vowels in order")
                    Spacer()
                    Text(r.misses == 2 ? "Last try":"\(3-r.misses) tries")
                }
                HStack(spacing:10) {
                    TextField("",text:Binding(get:{r.draft},set:{ input in den.edit { $0.type(input) } }),prompt:Text("A  E  I  O  U").foregroundColor(ink.opacity(0.6)))
                        .textFieldStyle(.plain).focused($focus).font(.system(size:18,weight:.heavy,design:.monospaced))
                        .onSubmit { den.edit { $0.submit() } }
                        .padding(.horizontal,12).frame(height:40).panel(.white)
                        .environment(\.colorScheme,.light)
                    Button("Check  ↵") { den.edit { $0.submit() } }
                        .frame(width:108,height:40).panel(r.draft.count == r.clue.answer.count ? aqua:gold)
                        .disabled(r.draft.count != r.clue.answer.count)
                }
            }
        }
    }
}
