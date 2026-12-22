import SwiftUI
import DockMagicKit

struct LetterKiln: DockWidget {
    let id = "letter-kiln"
    let name = "Letter Kiln"
    let symbol = "flame.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Cracking","Free play"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:488,height:430)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { KilnFace(c:c) }
    func popup(_ c:PopupContext) -> some View { Workshop(c:c) }
}
private let cream = Color(red:1,green:0.92,blue:0.79)
private let honey = Color(red:1,green:0.68,blue:0.36)
private let ink = Color(red:0.19,green:0.09,blue:0.07)
private let jade = Color(red:0.52,green:0.84,blue:0.76)

private struct Ceramic: View {
    var cold = false
    var radius:CGFloat = 10
    var body:some View {
        let edge = RoundedRectangle(cornerRadius:radius)
        let colors = cold ? [jade,Color(red:0.29,green:0.63,blue:0.57)] :
            [Color(red:1,green:0.8,blue:0.48),Color(red:0.95,green:0.43,blue:0.21)]
        edge.fill(cold ? Color(red:0.12,green:0.33,blue:0.32) : Color(red:0.56,green:0.19,blue:0.1))
            .overlay {
                edge.fill(LinearGradient(colors:colors,startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay {
                        Canvas { ctx,s in
                            for i in 1...48 {
                                let x = CGFloat(i*37%101)/101, y = CGFloat(i*i*17%103)/103
                                if x > 0.09 && x < 0.91 { continue }
                                let r = CGFloat(i%3+1)*0.55
                                ctx.fill(Path(ellipseIn:CGRect(x:x*s.width,y:y*s.height,width:r,height:r)),with:.color(ink.opacity(0.24)))
                            }
                        }.clipShape(edge)
                    }
                    .overlay(edge.strokeBorder(.white.opacity(0.42),lineWidth:1))
                    .padding(.bottom,2)
            }
    }
}
private struct KilnFace:View {
    let c:TileContext
    @ObservedObject var model = Studio.shared
    var body:some View {
        let h = c.size.height
        let tiny = c.tier == .glyph
        let cold = c.isPopupOpen
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let score = c.isPreview ? (c.previewState == .empty ? 0 : 126) : model.book.daily.score
        let short = c.size.width < 50 && score >= 10000
        let value = loading ? (model.failed ? "Help" : "Kiln") : short ? String(score/1000) + "k" : String(score)
        ZStack {
            Ceramic(cold:cold,radius:min(13,h*0.22))
                .brightness(c.isPressed ? -0.19 : c.isHovered ? 0.13 : 0)
            VStack(spacing:c.tier == .compact ? -2 : 0) {
                if !tiny && !loading {
                    HStack(spacing:3) {
                        if c.size.width > 65 { Image(systemName:"flame.fill") }
                        Text("Today")
                    }.font(.system(size:max(10,h*0.2),weight:.bold))
                }
                Text(value).font(.system(size:h*(tiny ? 0.56 : c.tier == .compact ? 0.42 : 0.44),weight:.heavy,design:.rounded))
                    .minimumScaleFactor(0.4).lineLimit(1)
            }.foregroundStyle(ink).padding(.horizontal,4).offset(y:-1)
        }.padding(2).scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(loading ? "Opening kiln" : "Today, \(score) glaze points")
    }
}

private struct Stone:View {
    let letter:String
    let cold:Bool
    let selected:Bool
    let broken:Bool
    var body:some View {
        ZStack {
            Ceramic(cold:cold)
                .shadow(color:cold ? .clear : .orange.opacity(0.58),radius:7)
            if broken {
                Path { p in
                    p.move(to:CGPoint(x:21,y:0))
                    for (x,y) in [(31,15),(19,27),(34,38),(24,51),(29,66)] {
                        p.addLine(to:CGPoint(x:x,y:y))
                    }
                    p.move(to:CGPoint(x:19,y:27))
                    p.addLine(to:CGPoint(x:9,y:25))
                    p.addLine(to:CGPoint(x:0,y:33))
                    p.move(to:CGPoint(x:34,y:38))
                    p.addLine(to:CGPoint(x:56,y:29))
                }.stroke(ink,lineWidth:3)
            } else {
                VStack(spacing:5) {
                    Text(letter).font(.custom("Georgia-Bold",size:30))
                    HStack(spacing:5) {
                        ForEach(0..<(cold ? 1 : 2),id:\.self) { _ in Circle().frame(width:5,height:5) }
                    }
                }.foregroundStyle(ink).padding(.bottom,3)
            }
        }.frame(width:56,height:66)
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(cream,lineWidth:selected ? 2 : 0))
        .offset(y:selected ? -6 : 0)
    }
}

private struct Workshop:View {
    let c:PopupContext
    @ObservedObject var model = Studio.shared
    @State private var arrived = false
    @State private var message = ""
    @State private var cracks = Set<Int>()
    @State private var before:Rack?
    @FocusState private var focused:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    var book:Journal {
        guard c.isPreview else { return model.book }
        var b = Journal(20260101)
        if c.previewExample == "Free play" { b.free = true; b.play = Rack(31) }
        if c.previewState != .empty && c.previewState != .loading {
            b.daily.letters = "TNAEPRI".map(String.init)
            b.daily.cool = [1,4,6]
            b.daily.score = 126
            b.daily.draft = [4,2,6,5]
            b.best = ["PLANET","STONE","FIRE"]
        }
        return b
    }
    var motion:Animation? { reduced ? nil : .easeInOut(duration:0.24) }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !model.ready }
    func action(_ key:String) {
        focused = true
        guard !c.isPreview, model.ready, cracks.isEmpty else { return }
        model.check()
        var b = model.book
        message = ""
        switch key {
        case "Daily","Free play": b.free = key == "Free play"
        case "New set": b.play = Rack(Int.random(in:1...9999999))
        case "erase": _ = b.rack.draft.popLast()
        case "fire":
            let old = b.rack
            guard old.draft.count >= 3 else { message = "Use at least three letters."; return }
            guard let spent = b.submit() else { message = "That word isn’t in the kiln’s small word list."; return }
            message = "\(old.word)   +\(old.points) glaze points"
            if !spent.isEmpty {
                before = old
                cracks = spent
                Task { @MainActor in
                    try? await Task.sleep(for:.milliseconds(850))
                    withAnimation(motion) { cracks = []; before = nil }
                }
            }
        default:
            if let i = Int(key), let n = b.rack.draft.firstIndex(of:i) { b.rack.draft.remove(at:n) }
            else if !b.rack.type(Int(key).map { b.rack.letters[$0] } ?? key) {
                message = "Choose an unused tile from this set."
                return
            }
        }
        withAnimation(motion) { model.book = b }
        model.save()
    }
    var body:some View {
        let b = book
        let r = b.rack
        VStack(spacing:0) {
            HStack(spacing:10) {
                Image(systemName:"flame.fill").font(.system(size:26)).foregroundStyle(honey).shadow(color:.orange,radius:9)
                Text("Letter Kiln").font(.custom("Georgia-Bold",size:25))
                Spacer()
                HStack(spacing:2) {
                    ForEach(["Daily","Free play"],id:\.self) { mode in
                        Button { action(mode) } label:{
                            Text(mode).font(.system(size:13,weight:.semibold)).padding(.horizontal,14).frame(height:30)
                                .foregroundStyle((mode == "Daily") != b.free ? ink : cream)
                                .background((mode == "Daily") != b.free ? jade : .clear,in:Capsule())
                        }
                    }
                }.padding(3).background(.black.opacity(0.32),in:Capsule())
            }
            HStack {
                Text(loading ? "Warming up" : String(r.score)).font(.system(size:29,weight:.bold,design:.rounded)).foregroundStyle(honey)
                if !loading { Text("glaze points") }
                Spacer()
                if b.free { Button("New set") { action("New set") }.foregroundStyle(jade) }
                else { Text(Date.now.formatted(.dateTime.locale(Locale(identifier:"en_US")).weekday(.wide).month(.wide).day())) }
            }.font(.system(size:14,weight:.medium)).frame(height:58)
            HStack(spacing:8) {
                ForEach(0..<7,id:\.self) { i in
                    let broken = cracks.contains(i) || c.previewExample == "Cracking" && i == 1
                    let letter = before?.letters[i] ?? r.letters[i]
                    Button { action(String(i)) } label:{
                        Stone(letter:letter,cold:broken || r.cool.contains(i),selected:r.draft.contains(i),broken:broken)
                            .id(letter).transition(.opacity.combined(with:.offset(y:reduced ? 0 : -9)))
                    }.offset(y:arrived || reduced || c.isPreview ? 0 : -12)
                    .opacity(arrived || reduced || c.isPreview ? 1 : 0)
                    .animation(reduced ? nil : .easeOut(duration:0.32).delay(Double(i)*0.045),value:arrived)
                    .accessibilityLabel("\(r.letters[i]), \(r.cool.contains(i) ? "one use" : "two uses")")
                }
            }.frame(height:94)
            HStack(spacing:8) {
                Text("Hot ••  Two uses").foregroundStyle(honey)
                Spacer()
                Text("Cool •  One use").foregroundStyle(jade)
                Spacer()
                Text("Points = length²")
            }.font(.system(size:13,weight:.medium))
            HStack(spacing:10) {
                HStack {
                    Text(r.word.isEmpty ? "Type or click tiles" : r.word)
                        .font(.system(size:r.word.isEmpty ? 16 : 22,weight:.semibold,design:.rounded))
                        .tracking(r.word.isEmpty ? 0 : 3).opacity(r.word.isEmpty ? 0.65 : 1)
                    Spacer()
                    Button { action("erase") } label:{ Image(systemName:"delete.left").font(.title3).frame(width:36,height:38) }.accessibilityLabel("Remove last letter")
                }.padding(.horizontal,12).frame(height:48).background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:12))
                Button { action("fire") } label:{
                    Text(r.draft.count < 3 ? "Fire" : "Fire  +\(r.points)").font(.system(size:16,weight:.bold)).foregroundStyle(ink)
                        .frame(width:112,height:48).background(Ceramic(cold:true))
                }
            }.padding(.top,21)
            Text(model.failed ? "Couldn’t save changes." : message.isEmpty ? "Make a word of 3–7 letters. Press Return to fire." : message)
                .font(.system(size:13)).foregroundStyle(cream).frame(height:38)
            VStack(alignment:.leading,spacing:9) {
                Text("Best words").font(.custom("Georgia-Bold",size:17))
                if b.best.isEmpty {
                    Text("Your three highest-scoring words will appear here.").font(.system(size:14)).frame(maxWidth:.infinity,alignment:.leading)
                } else {
                    HStack {
                        ForEach(b.best,id:\.self) { word in
                            HStack {
                                Text(word).bold().minimumScaleFactor(0.8).lineLimit(1)
                                Spacer(minLength:3)
                                Text("+\(word.count*word.count)").foregroundStyle(jade)
                            }.font(.system(size:14,design:.rounded)).padding(9).frame(maxWidth:.infinity).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                        }
                    }
                }
            }.frame(maxWidth:.infinity,minHeight:70,alignment:.topLeading).padding(.top,9)
        }.buttonStyle(.plain).foregroundStyle(cream).padding(20).frame(width:488,height:430)
        .background(RadialGradient(colors:[Color(red:0.4,green:0.19,blue:0.12),Color(red:0.15,green:0.105,blue:0.1)],center:UnitPoint(x:0.5,y:0.36),startRadius:10,endRadius:265))
        .overlay {
            if loading {
                VStack(spacing:16) {
                    Image(systemName:"flame.fill").font(.largeTitle).foregroundStyle(honey)
                    Text("Letter Kiln").font(.custom("Georgia-Bold",size:25))
                    Text(model.failed ? "Your game couldn’t be opened." : "Warming the tiles…")
                    if model.failed { Button("Retry") { Task { await model.load() } } }
                }.foregroundStyle(cream).frame(maxWidth:.infinity,maxHeight:.infinity).background(ink)
            }
        }
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true; model.check(); arrived = !loading }
        .onChange(of:loading) { _, wait in arrived = !wait }
        .onKeyPress { k in
            guard !k.modifiers.contains(.command) else { return .ignored }
            if k.key == .return { action("fire") }
            else if k.key == .delete { action("erase") }
            else if k.characters.first?.isLetter == true { action(k.characters) }
            else { return .ignored }
            return .handled
        }
    }
}
