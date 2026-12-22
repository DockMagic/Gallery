import DockMagicKit
import SwiftUI
import Combine

struct ReadLens: DockWidget {
    let id = "read-lens"
    let name = "Read Lens"
    let symbol = "text.magnifyingglass"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 450, height: 510)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Finished","Playing"] }
    func tile(_ c: TileContext) -> some View { LensTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Reader(c:c) }
}

struct Passage {
    var words = [String]()
    var starts = [0]
    var index = 0
    init(_ source:String, _ position:Int = 0) {
        var boundary = false
        for token in source.split(whereSeparator: \.isWhitespace) {
            if boundary { starts.append(words.count) }
            words.append(String(token))
            let last = token.last { !"\"'”’)]}»".contains($0) }
            boundary = last.map { ".!?。！？…".contains($0) } ?? false
        }
        index = min(max(position,0),words.count)
    }
    var done:Bool { !words.isEmpty && index == words.count }
    var percent:Int { words.isEmpty ? 0 : index * 100 / words.count }
    var word:String { words.isEmpty ? "" : words[min(index,words.count-1)] }
    mutating func back() {
        let current = starts.lastIndex(where:{$0 <= index}) ?? 0
        index = starts[max(0,current - (done ? 0 : 1))]
    }
    static func sample(_ example:String?) -> Passage {
        Passage("The little boat moved in silence across the silver water beneath a sky full of stars.", example == "Finished" ? 16 : 8)
    }
    static func rate(_ n:Int)->Int { min(900,max(60,n)) }
    static func interval(_ n:Int)->Double { 60 / Double(rate(n)) }
    static func dial(_ angle:Double)->Int {
        Int(((max(-140,min(140,angle))+140)*0.3).rounded())*10+60
    }
    static func pivot(_ chars:[Character])->Int {
        let letters = chars.indices.filter { chars[$0].isLetter || chars[$0].isNumber }
        return letters.isEmpty ? chars.count/2 : letters[letters.count/2]
    }
}

final class Book: ObservableObject {
    static let shared = Book()
    @Published var page = Passage("")
    @Published var ready = false
    @Published var failed = false
    @Published var saveError = false
    @Published var speed = 300
    @Published var source = ""
    @Published var playing = false
    private var writes: Task<Void,Never>?
    init(autoload:Bool = true) { if autoload { Task { await load() } } }
    func restore(_ raw:String,_ pace:String,_ mark:String) {
        source = raw
        speed = Passage.rate(Int(pace) ?? 300)
        page = Passage(raw,Int(mark) ?? 0)
        playing = false
        ready = true
    }
    @MainActor func load() async {
        failed = false
        do {
            let raw = try await DM.storageGet("passage") ?? ""
            let pace = try await DM.storageGet("pace") ?? ""
            let mark = try await DM.storageGet("mark") ?? ""
            restore(raw,pace,mark)
        } catch { failed = true }
    }
    func write(_ key:String,_ value:String) {
        let previous = writes
        writes = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet(key,value) }
            catch { self.saveError = true }
        }
    }
    func pause() {
        playing = false
        if ready { write("mark",String(page.index)) }
    }
    func change(_ value:String) {
        playing = false
        source = value
        page = Passage(value)
        write("mark","0")
        write("passage",value)
    }
    func toggle() {
        if playing { pause() }
        else if !page.words.isEmpty {
            if page.done { page.index = 0 }
            playing = true
        }
    }
    @MainActor func run() async {
        let clock = ContinuousClock()
        var next = clock.now
        while playing && !Task.isCancelled {
            next += .seconds(Passage.interval(speed))
            do { try await clock.sleep(until:next) } catch { return }
            guard playing && !Task.isCancelled else { return }
            if clock.now > next + .seconds(0.5) { pause(); return }
            if clock.now > next + .milliseconds(40) { next = clock.now }
            page.index += 1
            if page.done { pause() }
            else if page.index % 10 == 0 { write("mark",String(page.index)) }
        }
    }
}

private let cream = Color(red:1,green:0.94,blue:0.79)
private let gold = Color(red:0.97,green:0.76,blue:0.43)
private let ink = Color(red:0.085,green:0.15,blue:0.15)
private let red = Color(red:0.79,green:0.19,blue:0.09)
private let metal = LinearGradient(colors:[cream,gold,.brown,cream,gold,.brown],startPoint:.topLeading,endPoint:.bottomTrailing)

struct Walnut: View {
    var body: some View {
        Canvas { ctx,s in
            for i in 0..<Int(s.height*1.3) {
                let y = Double(i)*0.8
                var line = Path()
                for j in 0...30 {
                    let x = Double(j)*s.width/30
                    let wave = sin(x/77+y/40)*5 + cos(x/30+y/17)*1.3
                    let p = CGPoint(x:x,y:y+wave+sin(Double(i)*43))
                    if j == 0 { line.move(to:p) } else { line.addLine(to:p) }
                }
                ctx.stroke(line,with:.color(i%3 == 0 ? gold.opacity(0.085) : .black.opacity(0.12)),lineWidth:0.8+0.55*sin(y*17))
            }
        }.background(LinearGradient(colors:[Color(red:0.34,green:0.16,blue:0.09),Color(red:0.52,green:0.29,blue:0.15),Color(red:0.24,green:0.105,blue:0.06)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .clipped().drawingGroup()
    }
}

struct LensTile: View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    var body:some View {
        let p = c.isPreview ? Passage.sample(c.previewExample) : book.page
        let empty = c.isPreview ? c.previewState == .empty : p.words.isEmpty
        let failed = c.isPreview ? c.previewState == .failed : book.failed
        let loading = c.isPreview ? c.previewState == .loading : !book.ready
        let label = failed ? "Retry" : loading ? "Loading" : empty ? "Paste text" : "\(p.percent)%"
        let h = c.size.height
        let w = c.size.width
        let small = h < 33
        let active = !failed && !loading && !empty
        let shape = RoundedRectangle(cornerRadius:h*0.25)
        VStack(spacing:h*0.05) {
            if c.tier == .full && h >= 78 && w >= 90 { Label("Read Lens",systemImage:"text.magnifyingglass").font(.system(size:11,weight:.semibold)).foregroundStyle(gold) }
            if !active && w < 64 {
                Image(systemName:failed ? "exclamationmark.circle" : loading ? "hourglass" : "text.magnifyingglass").font(.system(size:h*0.52))
            } else {
                Text(label).font(.system(size:active ? min(h*0.42,w*0.305) : max(10,min(h*0.30,w*0.16)),weight:.bold,design:.rounded))
                    .monospacedDigit().minimumScaleFactor(0.8)
            }
            if active && !small { Track(percent:p.percent).frame(height:max(3,h*0.07)) }
        }.foregroundStyle(cream).padding(.horizontal,small ? 4 : 8)
        .frame(width:w-2,height:h-2)
        .background(c.isPressed ? Color.black : c.isPopupOpen ? ink : Color(red:0.26,green:0.13,blue:0.08))
        .overlay(shape.strokeBorder(metal,lineWidth:c.isHovered ? 3 : 1.3))
        .clipShape(shape).brightness(c.isHovered ? 0.12 : 0).scaleEffect(c.isPressed ? 0.93 : 1)
        .frame(width:w,height:h).tileValue(label)
    }
}

struct Track:View {
    let percent:Int
    var body:some View {
        GeometryReader { g in
            Capsule().fill(cream.opacity(0.23)).overlay(alignment:.leading) {
                Capsule().fill(gold).frame(width:g.size.width*Double(percent)/100)
            }
        }
    }
}

struct Glass:View {
    let word:String
    let playing:Bool
    var body:some View {
        ZStack {
            Capsule().fill(metal).frame(width:119,height:32)
                .overlay(Capsule().fill(ink.gradient).padding(4).padding(.leading,24).padding(.trailing,6))
                .rotationEffect(.degrees(39)).offset(x:137,y:111)
            Circle().fill(metal)
            Circle().fill(ink).padding(6)
            Circle().fill(RadialGradient(colors:[.white,cream,Color(red:0.64,green:0.74,blue:0.65),ink],center:.center,startRadius:79,endRadius:131)).padding(10)
            Circle().strokeBorder(.white.opacity(0.55),lineWidth:2).padding(14)
            Circle().trim(from:0.57,to:0.74).stroke(.white.opacity(0.65),style:StrokeStyle(lineWidth:6,lineCap:.round)).padding(23)
            ForEach([-1,1],id:\.self) { sign in
                Image(systemName:sign == 1 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                    .font(.system(size:11)).foregroundStyle(red).offset(y:Double(sign)*(playing ? 42 : 49))
                    .animation(.easeOut(duration:0.25),value:playing)
            }
            focusedWord.frame(width:218,height:76)
        }.frame(width:278,height:278).compositingGroup().shadow(color:.black.opacity(0.5),radius:7,y:7)
    }
    var focusedWord:some View {
        Canvas { ctx,s in
            let chars = Array(word)
            guard !chars.isEmpty else { return }
            let mid = Passage.pivot(chars)
            if chars.count > 20 {
                let marked = Text(verbatim:String(chars[..<mid])).foregroundColor(ink)
                    + Text(verbatim:String(chars[mid])).foregroundColor(red)
                    + Text(verbatim:String(chars.dropFirst(mid+1))).foregroundColor(ink)
                let run = ctx.resolve(marked.font(.system(size:13,weight:.semibold,design:.serif)))
                let height = min(66,run.measure(in:s).height)
                ctx.draw(run,in:CGRect(x:0,y:(s.height-height)/2,width:s.width,height:height))
                return
            }
            let parts = [String(chars[..<mid]),String(chars[mid]),String(chars.dropFirst(mid+1))]
            let runs = parts.enumerated().map { i,str in
                ctx.resolve(Text(verbatim:str).font(.system(size:44,weight:.semibold,design:.serif)).foregroundColor(i == 1 ? red : ink))
            }
            let widths = runs.map { $0.measure(in:CGSize(width:10000000,height:90)).width }
            let half = widths[1]/2
            let scale = min(1,107/max(1,half+max(widths[0],widths[2])))
            ctx.translateBy(x:s.width/2,y:s.height/2)
            ctx.scaleBy(x:scale,y:scale)
            ctx.draw(runs[0],at:CGPoint(x:-half,y:0),anchor:.trailing)
            ctx.draw(runs[1],at:.zero,anchor:.center)
            ctx.draw(runs[2],at:CGPoint(x:half,y:0),anchor:.leading)
        }.accessibilityLabel(word)
    }
}

struct SpeedDial:View {
    let speed:Int
    let set:(Int)->Void
    var body:some View {
        ZStack {
            ForEach(0..<29,id:\.self) { i in
                Capsule().fill(gold).frame(width:i%7 == 0 ? 2 : 1,height:i%7 == 0 ? 8 : 4)
                    .offset(y:-33).rotationEffect(.degrees(Double(i)*10-140))
            }
            Circle().fill(metal).padding(12).shadow(radius:3,y:2)
            Circle().fill(ink.gradient).padding(15)
            Capsule().fill(gold).frame(width:4,height:14).offset(y:-14)
                .rotationEffect(.degrees(Double(speed-60)/3-140))
        }.frame(width:78,height:78).contentShape(Circle())
        .gesture(DragGesture(minimumDistance:0).onChanged { v in
            let x = v.location.x-39, y = 39-v.location.y
            guard hypot(x,y)>7 else { return }
            let angle = atan2(Double(x),Double(y))*180/Double.pi
            if abs(angle)<155 { set(Passage.dial(angle)) }
        }).accessibilityLabel("Words per minute").accessibilityValue(String(speed))
        .accessibilityAdjustableAction { set(Passage.rate(speed+($0 == .increment ? 10 : -10))) }
    }
}

struct Reader:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    @State var editing = false
    @State var tooLarge = false
    @FocusState var typing:Bool
    var page:Passage { c.isPreview ? (c.previewState == .empty ? Passage("") : Passage.sample(c.previewExample)) : book.page }
    var playing:Bool { c.isPreview ? c.previewExample == "Playing" : book.playing }
    var speed:Int { c.isPreview ? 300 : book.speed }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Image(systemName:"text.magnifyingglass").foregroundStyle(gold)
                Text("Read Lens").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if !page.words.isEmpty && !editing && (!c.isPreview || c.previewState != .loading && c.previewState != .failed) {
                    Button { book.pause(); editing = true } label: {
                        Label("Edit text",systemImage:"square.and.pencil").padding(8).background(.black.opacity(0.32),in:Capsule())
                    }
                }
            }.frame(height:36)
            if c.isPreview ? c.previewState == .failed : book.failed {
                status("Couldn’t load your reading","exclamationmark.circle")
                Button("Try again") { Task { await book.load() } }.buttonStyle(.bordered)
            } else if c.isPreview ? c.previewState == .loading : !book.ready {
                status("Loading your reading","hourglass")
            } else if editing || page.words.isEmpty {
                editor
            } else {
                Glass(word:page.word,playing:playing).padding(.top,11)
                HStack {
                    Text(page.done ? "Finished" : "Word \(page.index+1) of \(page.words.count)")
                    Track(percent:page.percent).frame(height:5)
                    Text("\(page.percent)%")
                }.font(.system(size:13,weight:.semibold)).monospacedDigit().padding(.horizontal,12)
                    .frame(height:34).background(.black.opacity(0.42),in:Capsule()).padding(.top,14)
                controls.padding(.top,10)
            }
            if book.saveError && !c.isPreview { Text("Couldn’t save changes").font(.caption) }
        }.buttonStyle(.plain).foregroundStyle(cream).font(.system(size:14,weight:.medium))
        .padding(18).frame(width:450,height:510).background(Walnut())
        .task(id:playing) { if !c.isPreview && playing { await book.run() } }
        .onDisappear { if !c.isPreview { book.pause() } }
    }
    func status(_ message:String,_ icon:String)->some View {
        VStack(spacing:18) {
            Image(systemName:icon).font(.system(size:45)).foregroundStyle(gold)
            Text(message).font(.title3)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    var editor:some View {
        VStack(alignment:.leading,spacing:14) {
            Label("Paste your text here",systemImage:"doc.on.clipboard").font(.headline)
            TextEditor(text:Binding(get:{book.source},set:{ value in
                tooLarge = value.utf8.count > 475000
                if !tooLarge { editing = true; book.change(value) }
            })).focused($typing).scrollContentBackground(.hidden).font(.system(size:17,design:.serif))
                .foregroundStyle(ink).padding(12).background(cream,in:RoundedRectangle(cornerRadius:10))
                .environment(\.colorScheme,.light).onAppear { typing = true }
            Text(tooLarge ? "Text too large. Paste up to 475 KB at a time." : "Keep your eyes on the red letter. Press Space to pause.")
                .font(.system(size:13))
            HStack {
                Text("\(page.words.count) words").monospacedDigit()
                Spacer()
                Button("Clear") { editing = true; tooLarge = false; book.change("") }.disabled(book.source.isEmpty)
                Button("Open lens") { editing = false; typing = false }
                    .padding(.horizontal,18).frame(height:38).foregroundStyle(ink).background(gold,in:Capsule())
                    .disabled(page.words.isEmpty || tooLarge).opacity(page.words.isEmpty || tooLarge ? 0.55 : 1)
            }
        }.padding(16).background(ink,in:RoundedRectangle(cornerRadius:16)).padding(.top,16)
    }
    var controls:some View {
        HStack(spacing:16) {
            Button { book.page.back(); book.pause() } label: {
                VStack { Image(systemName:"backward.end.fill").font(.title2); Text("Back").font(.system(size:12)) }
            }.help("Back one sentence")
            Button { book.toggle() } label: {
                Label(playing ? "Pause" : page.done ? "Replay" : "Play",systemImage:playing ? "pause.fill" : "play.fill")
                    .font(.headline).frame(width:96,height:42).foregroundStyle(ink).background(metal,in:Capsule())
            }.keyboardShortcut(.space,modifiers:[])
            Spacer(minLength:0)
            VStack(spacing:1) {
                Text("\(speed)").font(.system(size:25,weight:.bold)).monospacedDigit()
                Text("words/min").font(.system(size:12))
            }
            SpeedDial(speed:speed) { value in
                if book.speed != value { book.speed = value; book.write("pace",String(value)) }
            }
        }.padding(.horizontal,18).frame(height:90).background(ink,in:RoundedRectangle(cornerRadius:17))
        .overlay(RoundedRectangle(cornerRadius:17).strokeBorder(metal))
    }
}
