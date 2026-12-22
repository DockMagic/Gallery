import SwiftUI
import DockMagicKit

struct PlayKeys:View {
    let keys:[String]
    var height:CGFloat = 36
    @State private var active:Int?
    @State private var run = 0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Button { run += 1 } label:{
            HStack(spacing:5){
                ForEach(keys.indices,id:\.self){i in
                    Cap(key:keys[i],tone:i,h:height,down:active == i && !reduce)
                        .opacity(active == i && reduce ? 0.6:1)
                        .animation(reduce ? nil:.easeInOut(duration:0.095),value:active)
                }
            }.contentShape(Rectangle())
        }.accessibilityLabel("Play "+keys.joined(separator:" "))
        .task(id:run){
            guard run>0 else {return}
            for i in keys.indices {
                active = i
                do {try await Task.sleep(for:.milliseconds(175))} catch {return}
            }
            active = nil
        }
    }
}
struct Board:View {
    let c:PopupContext
    @ObservedObject var lib = Library.shared
    @State private var query = ""
    @State private var group = ""
    @State private var record = false
    @State private var practice = false
    @State private var index = 0
    @State private var answer = ""
    @State private var correct = false
    @State private var deleting = false
    var deck:Deck {
        if !c.isPreview {return lib.deck}
        return Deck(cards:[.empty,.loading,.failed].contains(c.previewState) ? []:Card.sample,draft:c.previewExample == "New card" ? Card(app:"Editor",action:"Reopen tab",combo:"⇧ ⌘ T"):nil)
    }
    var results:[Card] {deck.cards.filter{query.isEmpty ? group.isEmpty || $0.app == group : $0.matches(query)}}
    func pill(_ title:String,_ icon:String,_ primary:Bool = false,_ action:@escaping ()->Void)->some View {
        Button(action:action){
            Label(title,systemImage:icon).font(rounded(13)).padding(.horizontal,12).frame(height:34)
                .foregroundStyle(primary ? .white:ink)
                .background(primary ? grape:ink.opacity(0.075),in:Capsule())
        }
    }
    func start(_ card:Card) {
        record = false
        deleting = false
        lib.deck.draft = card
    }
    var body:some View {
        VStack(spacing:14) {
            HStack(spacing:8) {
                Cap(key:"⌘",tone:2,h:33).rotationEffect(.degrees(-9))
                Text("Key Cards").font(rounded(24,.heavy))
                Spacer()
                if deck.draft != nil || practice || c.previewExample == "Practise" {
                    pill(deck.draft != nil ? "Cancel":"Done","xmark"){
                        practice = false
                        if lib.deck.draft != nil {lib.deck.draft = nil}
                        record = false
                    }
                } else if !deck.cards.isEmpty {
                    pill("Practise","play.fill"){index = 0; practice = true; reset()}.disabled(results.isEmpty)
                    pill("Add card","plus",true){start(Card(app:group))}
                }
            }
            if (c.isPreview ? c.previewState == .failed : lib.error) {
                Spacer()
                Image(systemName:"exclamationmark.triangle").font(.largeTitle)
                Text(lib.ready ? "Changes couldn’t be saved":"Couldn’t load your cards").font(rounded(19))
                pill("Retry","arrow.clockwise",true){if lib.ready {lib.save()} else {Task {await lib.load()}}}
                Spacer()
            } else if (c.isPreview ? c.previewState == .loading : !lib.ready) {
                welcome(true)
            } else if let draft = deck.draft {
                editor(draft)
            } else if let card = results.dropFirst(index).first, practice || c.previewExample == "Practise" {
                quiz(card)
            } else if deck.cards.isEmpty {
                welcome(false)
            } else { list }
        }.buttonStyle(.plain).font(rounded(14,.medium)).foregroundStyle(ink)
        .padding(22).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(cream).overlay(RoundedRectangle(cornerRadius:15).strokeBorder(ink.opacity(0.18),style:StrokeStyle(lineWidth:1.2,dash:[4,4])).padding(6))
        .environment(\.colorScheme,.light)
    }
    func welcome(_ loading:Bool)->some View {
        VStack(spacing:16) {
            Spacer()
            PlayKeys(keys:["⇧","⌘","K"],height:66)
            Text(loading ? "Loading your cards":"Remember your shortcuts").font(rounded(23))
            Text(loading ? "Opening your app groups":"Name an app, add an action and record its keys.\nYour first card will appear on the Dock.").multilineTextAlignment(.center).lineSpacing(4)
            if !loading {pill("Add your first card","plus",true){start(Card())}}
            Spacer()
        }
    }
    var list:some View {
        VStack(spacing:11) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Search all apps, actions or keys",text:$query).textFieldStyle(.plain)
                if !query.isEmpty { Button {query = ""} label:{Image(systemName:"xmark.circle.fill")}.accessibilityLabel("Clear search") }
            }.padding(10).background(.white.opacity(0.78),in:RoundedRectangle(cornerRadius:12))
            if query.isEmpty {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach([""]+deck.groups,id:\.self){g in
                            Button{group = g} label:{
                                Text(g.isEmpty ? "All apps":g).font(rounded(13)).padding(.horizontal,11).frame(height:29)
                                    .background(group == g ? sweets[1]:ink.opacity(0.06),in:Capsule())
                            }
                        }
                    }
                }
            } else { Text("Searching all apps").font(rounded(12)).foregroundStyle(grape) }
            if results.isEmpty {Spacer();Text("No matching cards");Spacer()}
            else {
                ScrollView {
                    VStack(spacing:8) {
                        ForEach(results){card in
                            HStack(spacing:10){
                                VStack(alignment:.leading,spacing:3){
                                    Text(card.app).font(rounded(12)).foregroundStyle(grape).lineLimit(1)
                                    Text(card.action).font(rounded(16)).lineLimit(2)
                                }.help(card.app+" • "+card.action)
                                Spacer(minLength:0)
                                PlayKeys(keys:card.chord?.keys ?? [],height:card.combo.count>8 ? 30:36).fixedSize()
                                Button{start(card)}label:{Image(systemName:"pencil").frame(width:24,height:32)}.accessibilityLabel("Edit "+card.action)
                            }.padding(.horizontal,12).frame(minHeight:61)
                            .background(.white.opacity(0.63),in:RoundedRectangle(cornerRadius:14))
                        }
                    }
                }
            }
        }
    }
    func field(_ name:String,_ hint:String,_ path:WritableKeyPath<Card,String>)->some View {
        VStack(alignment:.leading,spacing:5){
            Text(name).font(rounded(13))
            TextField(hint,text:Binding(get:{lib.deck.draft?[keyPath:path] ?? deck.draft?[keyPath:path] ?? ""},set:{s in
                record = false
                lib.deck.draft?[keyPath:path] = s
            })).textFieldStyle(.plain).padding(10).background(.white.opacity(0.8),in:RoundedRectangle(cornerRadius:10))
        }
    }
    func editor(_ d:Card)->some View {
        let editing = deck.cards.contains{$0.id == d.id}
        return VStack(alignment:.leading,spacing:12) {
            field("App group","Type a new or existing app name",\.app)
            field("Action","Describe what the shortcut does",\.action)
            HStack(alignment:.bottom){
                field("Shortcut","Shift + Command + T",\.combo)
                pill(record ? "Stop":"Record",record ? "stop.fill":"record.circle"){
                    record.toggle()
                    answer = ""
                }
            }
            HStack {
                Spacer()
                if record {
                    Text(answer.isEmpty ? "Press your shortcut now":answer)
                        .background(Listener{chord in
                            if let chord {lib.deck.draft?.combo = chord.label;record = false}
                            else {answer = "Try another key or type it instead"}
                        })
                } else if let chord = d.chord { PlayKeys(keys:chord.keys,height:43) }
                else {Text(d.combo.isEmpty ? "Type the keys or choose Record":"Use modifiers and one key, like ⌘ K")}
                Spacer()
            }.frame(height:50)
            Text("System shortcuts may need to be typed.").font(rounded(12,.medium))
            Spacer(minLength:0)
            HStack {
                if editing {
                    pill(deleting ? "Confirm delete":"Delete","trash"){
                        if deleting {lib.deck.cards.removeAll{$0.id == d.id};lib.deck.draft = nil;group = "";query = ""}
                        else {deleting = true}
                    }
                }
                Spacer()
                pill("Save card","checkmark",true){lib.deck.commit();query = "";group = ""}
                    .disabled(d.chord == nil || [d.app,d.action].contains{$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty})
            }
        }
    }
    func reset(){answer = "";correct = false}
    func quiz(_ card:Card)->some View {
        VStack(spacing:16) {
            Spacer()
            Text("\(card.app)   •   \(index+1) of \(results.count)").font(rounded(14)).foregroundStyle(grape).lineLimit(1)
            ScrollView {Text(card.action).font(rounded(25)).multilineTextAlignment(.center).frame(maxWidth:.infinity)}.frame(height:66)
            if correct {PlayKeys(keys:card.chord?.keys ?? [],height:46)}
            else {
                HStack { ForEach(0..<(card.chord?.keys.count ?? 1),id:\.self){i in Cap(key:"?",tone:i,h:46)} }
                    .background(Listener{chord in
                        correct = chord != nil && chord == card.chord
                        answer = correct ? "Correct!" : (chord?.label ?? "Unknown key")+"   ·   Try again"
                    })
            }
            Text(answer.isEmpty ? "Press the shortcut":answer).font(rounded(16))
            HStack {
                if !correct {pill("Reveal","eye"){correct = true;answer = card.combo}}
                pill(index+1 == results.count ? "Finish":"Next","arrow.right",true){
                    if index+1 == results.count {practice = false} else {index += 1}
                    reset()
                }
            }
            Spacer()
        }.id(card.id)
    }
}
