import DockMagicKit
import SwiftUI
import AVFoundation

struct MyWordPress: DockWidget {
    let id = "my-word-press", name = "My Word Press", symbol = "character.book.closed"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:396,height:420)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.loading,.empty,.failed] }
    var previewExamples: [String] { ["Add word","Review","Japanese"] }
    func tile(_ c: TileContext) -> some View { PressTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PressPopup(c:c) }
}

private let ink = Color(red:0.105,green:0.12,blue:0.13)
private let paper = Color(red:1,green:0.945,blue:0.817)
private let brass = Color(red:0.94,green:0.69,blue:0.36)
private let red = Color(red:0.68,green:0.195,blue:0.105)

struct Slugs: View {
    let word: String
    let w,h: CGFloat
    var expanded = false
    var locked = true
    var body: some View {
        let n = CGFloat(max(1,word.count))
        let pitch = min((expanded ? w-40 : w)/n,h*0.81)
        let size = min(h*0.83,pitch*1.32)
        if size >= 12 && word.allSatisfy({$0.isASCII && $0.isLetter}) {
            HStack(spacing:0) {
                ForEach(Array(word.enumerated()),id:\.offset) { i,ch in
                    Text(String(ch)).font(.custom("Georgia-Bold",size:size))
                        .minimumScaleFactor(0.74).lineLimit(1)
                        .foregroundStyle(paper).shadow(color:.black,radius:0,y:1)
                        .padding(.horizontal,1)
                        .frame(width:pitch-1,height:h)
                        .background(LinearGradient(colors:[.white.opacity(0.36),.white.opacity(0.16),.white.opacity(0.06)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:2))
                        .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(.white.opacity(0.25),lineWidth:0.6))
                        .frame(width:pitch)
                        .offset(x:locked ? 0 : (CGFloat(i)-(n-1)/2)*min(10,max(0,(w - pitch*n)/n)))
                }
            }
        } else {
            let point = min(h*0.65,max(10.5,w/n * (word.allSatisfy { $0.isASCII } ? 1.55 : 0.94)))
            ViewThatFits(in:.horizontal) {
                Text(word).tracking(locked ? 0 : min(6,24/n)).font(.custom("Georgia-Bold",size:point)).fixedSize()
                Text(word).font(.custom("Georgia-Bold",size:max(10.5,point*0.78))).fixedSize()
                Text(word).font(.custom("Georgia-Bold",size:10.5)).fixedSize()
                if expanded {
                    ScrollView(.horizontal) { Text(word).font(.custom("Georgia-Bold",size:24)).fixedSize() }
                } else {
                    Text(word).font(.system(size:10.5,weight:.bold,design:.serif)).lineLimit(1).truncationMode(.tail)
                }
            }.foregroundStyle(paper).frame(width:w,height:h)
                .scaleEffect(x:locked ? 1 : 0.86,y:1)
        }
    }
}

struct PressTile: View {
    let c: TileContext
    @ObservedObject var model = Press.shared
    var body: some View {
        let d = c.isPreview ? Deck() : model.deck
        let word = c.previewExample == "Japanese" ? "木漏れ日" : (c.isPreview ? c.previewState == .failed : model.failed) ? "Retry" : d.entries[d.index].word
        let w = c.size.width-10, h = c.size.height
        let accent = c.isPopupOpen ? Color.orange : c.isHovered ? paper : brass
        VStack(spacing:3) {
            if h >= 40 { rail(accent) }
            Slugs(word:word,w:w,h:h >= 40 ? h-22 : h-10)
            if h >= 40 { rail(accent) }
        }
        .frame(width:c.size.width-2,height:h-2)
        .background(c.isPressed ? red : ink,in:RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(accent,lineWidth:c.isHovered || c.isPopupOpen ? 2 : 0.8))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(word)
        .task { if !c.isPreview { await model.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in if model.ready { model.deck.advance(Deck.serial(.now)) } }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in if model.ready { model.deck.advance(Deck.serial(.now)) } }
    }
    func rail(_ color:Color) -> some View {
        HStack(spacing:4) {
            Circle().frame(width:3,height:3)
            Rectangle().frame(height:1)
            Circle().frame(width:3,height:3)
        }.foregroundStyle(color).padding(.horizontal,6)
    }
}

struct Impression: View {
    let entry: Entry
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var locked = false
    @State private var printed = false
    var body: some View {
        VStack(spacing:14) {
            Slugs(word:entry.word,w:324,h:65,expanded:true,locked:locked || reduced || preview)
                .frame(width:354,height:82).background(ink,in:RoundedRectangle(cornerRadius:7)).clipped()
            ScrollView {
                VStack(alignment:.leading,spacing:7) {
                    Text("MEANING").tracking(1.6).font(.system(size:11,weight:.bold)).foregroundStyle(red)
                    Text(entry.meaning).font(.custom("Georgia",size:18))
                    Text("“" + entry.example + "”").font(.custom("Georgia-Italic",size:16)).foregroundStyle(ink.opacity(0.83)).padding(.top,4)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,4).padding(.vertical,6)
            }
            .mask(alignment:.top) { Rectangle().scaleEffect(x:1,y:printed || reduced || preview ? 1 : 0,anchor:.top) }
            .overlay {
                if !preview && !reduced {
                    GeometryReader { g in
                        Capsule().fill(LinearGradient(colors:[ink,.gray,ink,.black],startPoint:.top,endPoint:.bottom))
                            .frame(height:14).offset(y:printed ? g.size.height : -14)
                    }.clipped().allowsHitTesting(false)
                }
            }
        }
        .onAppear {
            guard !preview && !reduced else { return }
            withAnimation(.easeOut(duration:0.42)) { locked = true }
            withAnimation(.easeInOut(duration:0.68).delay(0.43)) { printed = true }
        }
    }
}

struct PressPopup: View {
    let c: PopupContext
    @ObservedObject var live = Press.shared
    @StateObject var sample = Press()
    @State var adding = false
    var model: Press { c.isPreview ? sample : live }
    var body: some View {
        let d = model.deck
        let known = d.known.contains(d.index)
        let review = d.due[d.index] != nil || c.previewExample == "Review"
        VStack(spacing:12) {
            HStack {
                Text("My Word Press").font(.custom("Georgia-Bold",size:20))
                Spacer()
                Text(c.isPreview ? "December 23" : Date.now.formatted(.dateTime.locale(Locale(identifier:"en_US")).month(.wide).day()))
                    .font(.system(size:13,weight:.medium,design:.monospaced))
            }
            Rectangle().fill(ink).frame(height:2)
            if c.isPreview ? c.previewState == .failed : model.failed {
                Spacer()
                Label("Couldn’t read your words",systemImage:"book.closed").font(.headline)
                action("Try again",true) { Task { await model.load() } }
                Spacer()
            } else if c.isPreview ? c.previewState == .loading : !model.ready {
                Spacer()
                Slugs(word:"glean",w:300,h:58).padding(10).background(ink,in:RoundedRectangle(cornerRadius:6))
                Text("Preparing today’s word").font(.headline)
                Spacer()
            } else if adding || c.previewExample == "Add word" {
                Editor(model:model,adding:$adding)
            } else {
                Impression(entry:c.previewExample == "Japanese" ? Entry(word:"木漏れ日",meaning:"Sunlight filtering through leaves.",example:"木漏れ日が美しい。") : d.entries[d.index],preview:c.isPreview).id(d.index)
                HStack {
                    Button { model.speak() } label: { Label("Listen",systemImage:"speaker.wave.2.fill") }
                    Spacer()
                    Button { adding = true } label: { Label("Add word",systemImage:"plus") }
                }.buttonStyle(.plain).font(.system(size:14,weight:.semibold)).foregroundStyle(red).frame(height:24)
                HStack {
                    action(known ? "✓ Known" : "I know it",known) { model.deck.mark(true) }
                    action(review ? "✓ Review in 3 days" : "Review later",review) { model.deck.mark(false) }
                }
            }
            if model.unsaved { Button("Changes not saved · Retry") { model.save() }.buttonStyle(.plain).foregroundStyle(red) }
        }.padding(21).frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(ink).background(paper)
        .task {
            if !c.isPreview {
                await live.load()
                adding = live.deck.draft != Entry()
            }
        }
    }
}

private func action(_ title:String,_ selected:Bool,_ run:@escaping ()->Void) -> some View {
    Button(action:run) {
        Text(title).font(.system(size:14,weight:.semibold)).frame(maxWidth:.infinity,minHeight:38)
            .foregroundStyle(selected ? paper : ink)
            .background(selected ? red : ink.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
    }.buttonStyle(.plain)
}

struct Editor: View {
    @ObservedObject var model: Press
    @Binding var adding: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Add to the daily queue").font(.custom("Georgia-Bold",size:18))
            field("Word",$model.deck.draft.word)
            field("Meaning",$model.deck.draft.meaning)
            field("Example sentence",$model.deck.draft.example)
            Picker("Voice",selection:$model.deck.draft.language) {
                Text("Detect language").tag("")
                ForEach(Array(Set(AVSpeechSynthesisVoice.speechVoices().map(\.language))).sorted(),id:\.self) { code in
                    Text(Locale(identifier:"en").localizedString(forIdentifier:code) ?? code).tag(code)
                }
            }
            Spacer()
            HStack {
                action("Cancel",false) { model.deck.draft = Entry(); adding = false }
                let valid = model.deck.draft.cleaned.valid && !model.unsaved
                action("Add word",true) { model.deck.add(); adding = false }.disabled(!valid).opacity(valid ? 1 : 0.76)
            }
        }.environment(\.colorScheme,.light)
    }
    func field(_ title:String,_ value:Binding<String>) -> some View {
        TextField(title,text:value).font(.system(size:15)).textFieldStyle(.plain).padding(11).background(.white.opacity(0.75),in:RoundedRectangle(cornerRadius:5))
    }
}
