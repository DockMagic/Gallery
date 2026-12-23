import SwiftUI
import DockMagicKit

struct Stamp:ButtonStyle {
    var filled = false
    func makeBody(configuration:Configuration)->some View {
        let shape = RoundedRectangle(cornerRadius:6)
        configuration.label.font(.system(size:12,weight:.semibold))
            .padding(.horizontal,8).frame(minHeight:27)
            .foregroundStyle(filled ? paper:cloth)
            .background(shape.fill(filled ? cloth : gold.opacity(0.14)))
            .overlay(shape.strokeBorder(cloth.opacity(0.38)))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}
struct PocketPopup:View {
    let c:PopupContext
    @ObservedObject var lib = Library.shared
    @State private var query = ""
    @State private var selection:String?
    @State private var centers:[String:CGFloat] = [:]
    var tab:String? { c.previewExample == "Pinned tab" ? "Bakery" : selection }
    var colours:[String:Int] {
        Dictionary(uniqueKeysWithValues:book.tabs.enumerated().map { ($0.element.folded,$0.offset) })
    }
    @State private var large:Phrase?
    @State private var deleting:UUID?
    @State private var notice = ""
    var book:Book {
        if !c.isPreview { return lib.book }
        if c.previewExample == "Pinned tab" { return Book.cyclingExample }
        if c.previewExample == "No voice" { return Book.longExample }
        var b = c.previewState == .empty ? Book() : Book.example
        if c.previewExample == "New phrase" { b.draft = Phrase() }
        return b
    }
    var stage:Stage { face(c.isPreview,c.previewState,lib.stage) }
    var display:Phrase? { c.previewExample == "Show large" ? book.phrases.last : large }
    var body:some View {
        ZStack {
            BindingCover(big:true)
            HStack(spacing:0) {
                VStack(spacing:10) {
                    ForEach(0..<3,id:\.self) { _ in
                        Capsule().fill(gold).frame(width:14,height:2)
                    }
                    Spacer()
                    Image(systemName:"text.bubble").font(.system(size:18)).foregroundStyle(paper)
                    Spacer()
                    ForEach(0..<3,id:\.self) { _ in
                        Capsule().fill(gold).frame(width:14,height:2)
                    }
                }.frame(width:32).padding(.vertical,28)
                ZStack {
                    Leaves(big:true)
                    VStack(spacing:10) {
                        if !lib.warning.isEmpty {
                            HStack { Text(lib.warning).foregroundStyle(rust); Button("Retry"){lib.save()} }.font(.system(size:12))
                        }
                        if let p = display {
                            ViewThatFits(in:.vertical) {
                                sign(p.text,98)
                                sign(p.text,84)
                                sign(p.text,70)
                                sign(p.text,56)
                                sign(p.text,44)
                                ScrollView { sign(p.text,38) }
                            }.frame(maxWidth:.infinity,maxHeight:.infinity)
                            Button("Back to phrases"){large = nil}.buttonStyle(Stamp(filled:true))
                        } else {
                            HStack {
                                Text("Phrase Pocket").font(serif(24))
                                Spacer()
                                if stage == .ready && book.draft == nil && !book.phrases.isEmpty {
                                    Button { edit(Phrase(situation:tab ?? "")) } label:{ Label("Add",systemImage:"plus") }.buttonStyle(Stamp(filled:true)).keyboardShortcut("n")
                                }
                            }
                            Rectangle().fill(rust.opacity(0.6)).frame(height:1)
                            if stage != .ready || (book.phrases.isEmpty && book.draft == nil) { front }
                            else if let draft = book.draft { editor(draft) }
                            else { index }
                        }
                    }.padding(21).padding(.bottom,6).padding(.trailing,4)
                    Fan(turn:c.previewExample == "Page turn" ? PageTurn(height:0.22) : lib.turn,previewPeak:c.previewExample == "Page turn").padding([.bottom,.trailing],6)
                }.padding(.vertical,12)
                if display == nil && book.draft == nil {
                    tabs.frame(width:110).padding(.vertical,26)
                } else { Color.clear.frame(width:15) }
            }.padding(.trailing,10)
        }.coordinateSpace(name:"book")
            .onPreferenceChange(TabCenters.self) { centers = $0 }
            .onAppear { if !c.isPreview { selection = book.pinnedTab } }
            .foregroundStyle(ink).buttonStyle(Stamp()).environment(\.colorScheme,.light)
            .task { if !c.isPreview { await lib.load() } }
            .onDisappear { lib.stop() }
    }

    func sign(_ text:String,_ size:CGFloat)->some View {
        Text(text).font(serif(size)).multilineTextAlignment(.center)
            .fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity).textSelection(.enabled)
    }
    func fan(_ name:String?) {
        let center = centers[name ?? ""].map { Double($0-12)/434 }
        lib.fan(to:name,height:center)
    }

    var tabs:some View {
        let palette = colours
        return ScrollView {
            VStack(spacing:8) {
                if book.phrases.isEmpty || stage != .ready {
                    ForEach(0..<4,id:\.self) { i in
                        RoundedRectangle(cornerRadius:7).fill(dyes[i]).frame(width:62,height:49)
                            .overlay(RoundedRectangle(cornerRadius:6).inset(by:4).stroke(ink.opacity(0.4),style:StrokeStyle(lineWidth:1,dash:[3,2])))
                            .frame(maxWidth:.infinity,alignment:.leading)
                    }
                } else {
                    thumb(nil,colour:paper)
                    ForEach(book.tabs,id:\.self) { s in thumb(s,colour:dye(palette[s.folded] ?? 0)) }
                }
            }
        }
    }
    func thumb(_ s:String?,colour:Color)->some View {
        let active = tab == s
        return Button {
            selection = s
            deleting = nil
            notice = ""
            fan(s)
        } label:{
            HStack(spacing:4) {
                if active || (s != nil && s == book.pinnedTab) { Image(systemName:s != nil && s == book.pinnedTab ? "pin.fill":"bookmark.fill").font(.system(size:11)) }
                Text(s ?? "All phrases").font(.system(size:13,weight:.bold,design:.serif)).lineLimit(3)
            }.padding(8).frame(maxWidth:.infinity).frame(minHeight:49)
                .background(colour,in:RoundedRectangle(cornerRadius:7))
                .background(GeometryReader { geo in
                    Color.clear.preference(key:TabCenters.self,value:[s ?? "":geo.frame(in:.named("book")).midY])
                })
                .overlay(RoundedRectangle(cornerRadius:6).inset(by:4).stroke(ink.opacity(0.38),style:StrokeStyle(lineWidth:1,dash:[3,2])))
                .padding(.trailing,active ? 0:7)
        }.buttonStyle(.plain).help(s ?? "All phrases")
    }

    var front:some View {
        VStack(spacing:16) {
            Spacer()
            HStack {
                Rectangle().frame(width:45,height:1)
                Image(systemName:"pencil.and.scribble").font(.system(size:32))
                Rectangle().frame(width:45,height:1)
            }.foregroundStyle(rust)
            if stage == .failed {
                Text("Couldn’t open the book").font(serif(20))
                Text("Saved pages have been left untouched.")
                Button("Try again"){ Task { await lib.load() } }.buttonStyle(Stamp(filled:true))
            } else if stage != .ready {
                Text("Opening your book").font(serif(18))
            } else {
                Text("Your first page").font(serif(22))
                Text("Write down a phrase you heard and where you’d use it. Each situation gets a tab.").frame(maxWidth:260)
                Button("Add your first phrase"){edit(Phrase())}.buttonStyle(Stamp(filled:true))
            }
            Spacer()
        }.font(.system(size:14,design:.serif)).multilineTextAlignment(.center).frame(maxWidth:.infinity)
    }
    func edit(_ phrase:Phrase?) {
        lib.book.draft = phrase
        notice = ""
        deleting = nil
        lib.save()
    }
    func field(_ label:String,_ hint:String,_ key:WritableKeyPath<Phrase,String>)->some View {
        VStack(alignment:.leading,spacing:3) {
            Text(label).font(.system(size:12,weight:.bold)).foregroundStyle(cloth)
            TextField(hint,text:Binding(get:{book.draft?[keyPath:key] ?? ""},set:{ value in
                lib.book.draft?[keyPath:key] = value
                lib.save()
            }),axis:.vertical).lineLimit(1...3).textFieldStyle(.plain).font(.system(size:15,design:.serif))
                .padding(8).background(gold.opacity(0.11)).overlay(alignment:.bottom){ Rectangle().fill(gold).frame(height:1) }
        }
    }
    func editor(_ draft:Phrase)->some View {
        VStack(spacing:8) {
            ScrollView {
                VStack(spacing:10) {
                    field("Phrase","What you want to say",\.text)
                    field("Meaning","What it means",\.meaning)
                    field("Situation","Bakery or doctor’s desk",\.situation)
                    field("Language","English name or language tag",\.language)
                }
            }
            HStack {
                Button("Discard draft"){edit(nil)}
                Spacer()
                if !draft.valid { Text("Fill in all four fields").font(.caption).foregroundStyle(rust) }
                Button("Save phrase"){
                    var b = lib.book
                    b.commit()
                    guard (try? b.encoded()) != nil else { lib.warning = "Book full. Shorten the draft."; return }
                    lib.book = b
                    selection = nil
                    query = ""
                    lib.save()
                    fan(draft.situation)
                }.buttonStyle(Stamp(filled:true)).disabled(!draft.valid).opacity(draft.valid ? 1:0.45).keyboardShortcut(.return,modifiers:.command)
            }
        }
    }
    var index:some View {
        let palette = colours
        let results = book.phrases.filter{$0.matches(query,tab)}
        return VStack(spacing:8) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Search phrases, meanings or places",text:$query).textFieldStyle(.plain)
                if !query.isEmpty { Button("Clear"){query = ""; notice = ""} }
            }.padding(7).background(gold.opacity(0.14),in:RoundedRectangle(cornerRadius:6))
            if let tab {
                HStack(spacing:6) {
                    if book.pinnedTab?.folded == tab.folded {
                        Button("Unpin tab") {
                            lib.book.pinnedTab = nil
                            lib.save()
                        }
                        Spacer()
                        if book.cycle.count > 1 {
                            Button("Previous"){ lib.step(back:true) }
                            Button("Next"){ lib.step() }
                        }
                    } else {
                        Button {
                            lib.book.selectTab(tab)
                            fan(tab)
                            lib.save()
                        } label: { Label("Pin this tab",systemImage:"pin") }.buttonStyle(Stamp(filled:true))
                        Spacer()
                    }
                }
            }
            if !notice.isEmpty || c.previewExample == "No voice" { Text(c.previewExample == "No voice" ? "No voice installed for English." : notice).font(.system(size:13,weight:.medium)).foregroundStyle(rust).lineLimit(2) }
            if results.isEmpty {
                Spacer()
                Text("No matching phrases").font(serif(18))
                Button("Show all phrases"){selection = nil; query = ""; notice = ""}
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:12) {
                        ForEach(results) { p in row(p,colour:dye(palette[p.situation.folded] ?? 0)) }
                    }
                }.id(tab)
            }
        }
    }
    func row(_ p:Phrase,colour:Color)->some View {
        let current = book.featured?.id == p.id
        let pinned = current && book.pinnedTab == nil
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Circle().fill(colour).frame(width:9,height:9)
                Text(p.situation + " · " + p.language).font(.system(size:12,weight:.semibold)).foregroundStyle(rust)
                Spacer()
                Button {
                    lib.book.selectPhrase(p)
                    fan(p.situation)
                    lib.save()
                } label:{ Label(pinned ? "Pinned" : "Pin",systemImage:pinned ? "pin.fill":"pin") }
                .buttonStyle(Stamp(filled:pinned)) .disabled(pinned)
                Button("Edit"){edit(p)}
                Button { deleting = p.id } label:{ Image(systemName:"trash").foregroundStyle(rust) }.accessibilityLabel("Delete phrase")
            }
            if current && !pinned {
                Label("On the Dock",systemImage:"book.closed").font(.system(size:11,weight:.bold)).foregroundStyle(cloth)
            }
            Text(p.text).font(serif(20)).textSelection(.enabled)
            Text(p.meaning).font(.system(size:14,design:.serif))
            if deleting == p.id {
                HStack {
                    Text("Delete phrase?").foregroundStyle(rust)
                    Button("Cancel"){deleting = nil}
                    Button("Delete"){
                        lib.stop()
                        lib.book.remove(p)
                        if !lib.book.tabs.contains(tab ?? "") { selection = nil }
                        deleting = nil
                        notice = ""
                        lib.save()
                    }.buttonStyle(Stamp(filled:true))
                }
            } else {
                HStack(spacing:5) {
                    Button { notice = lib.speak(p,slow:false) } label:{Label("Hear",systemImage:"speaker.wave.2.fill")}.buttonStyle(Stamp(filled:true))
                    Button("Slow"){notice = lib.speak(p,slow:true)}
                    Button("Show large"){large = p}
                    Button("Copy"){Task {
                        do {try await DM.copy(p.text); notice = "Phrase copied."}
                        catch {notice = "Couldn’t copy. Select the text to copy it."}
                    }}
                }
            }
            Rectangle().fill(gold.opacity(0.7)).frame(height:1).padding(.top,4)
        }
    }
}

private struct TabCenters:PreferenceKey {
    static let defaultValue:[String:CGFloat] = [:]
    static func reduce(value:inout [String:CGFloat],nextValue:()->[String:CGFloat]) {
        value.merge(nextValue(),uniquingKeysWith:{ _,new in new })
    }
}
