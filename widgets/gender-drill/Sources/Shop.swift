import SwiftUI
import Combine
import DockMagicKit

struct Stamp:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.bold,design:.rounded))
            .padding(.horizontal,14).frame(height:32).foregroundStyle(active ? ink:paper)
            .background(RoundedRectangle(cornerRadius:8).fill((configuration.isPressed ? Color.orange:active ? gold:Color(rgb:0x285850)).gradient).shadow(color:ink.opacity(0.45),radius:0,y:2))
    }
}
struct Shop: View {
    @ObservedObject var m:Market
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var day = Date()
    @State var page = "Practice"
    @State var deleting:UUID?
    @State var invalid = false
    var tab:String { m.preview && ["Scores","My nouns"].contains(m.state) ? m.state:page }
    var body:some View {
        VStack(spacing:12) {
            HStack(spacing:0) {
                ForEach(0..<15) { i in
                    UnevenRoundedRectangle(bottomLeadingRadius:15,bottomTrailingRadius:15).fill((i.isMultiple(of:2) ? Color(rgb:0xe2573c):paper).gradient)
                }
            }.frame(height:25).shadow(color:.black.opacity(0.3),radius:2,y:3)
            HStack {
                ForEach(["Practice","Scores","My nouns"],id:\.self) { name in
                    Button(name){page = name; deleting = nil}.buttonStyle(Stamp(active:tab == name))
                }
            }.disabled(m.busy || ["Loading","Read error"].contains(m.state))
            if m.missedSave {
                Button("Changes unsaved · Retry"){m.persist()}.buttonStyle(Stamp(active:true))
            }
            if tab == "Scores" {scores}
            else if tab == "My nouns" {library}
            else {practice}
        }.font(.system(size:15,weight:.medium,design:.rounded)).foregroundStyle(paper)
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in day = Date() }
        .padding(.bottom,14).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background(LinearGradient(colors:[Color(rgb:0x102f2e),Color(rgb:0x20564b),Color(rgb:0x10322f)],startPoint:.top,endPoint:.bottom))
    }
    var practice:some View {
        let special = ["Loading","Read error","Add"].contains(m.state)
        let n = m.result ?? m.deck.current
        let correct = m.result?.gender == m.choice
        return VStack(spacing:10) {
            Crates(size:CGSize(width:435,height:240),tag:special ? m.state : n?.word ?? "Add a noun",target:m.choice,flying:m.travel,popup:true,highlight:m.busy || m.result != nil ? n?.gender ?? -1:-1,landed:correct && !reduce,action:{m.sort($0,reduce:reduce)})
                .overlay {
                    if let n, !special, !m.busy {
                        Text(m.result == nil ? "Choose the matching article" : correct ? "Correct!" : "Missed · returns after two nouns")
                            .font(.headline).foregroundStyle(gold).offset(y:correct && !reduce ? -54:-10)
                            .accessibilityLabel(n.word)
                    }
                }.disabled(special || m.result != nil || m.busy)
            if special {
                if m.state == "Read error" {Button("Couldn’t load nouns · Retry"){m.load()}.buttonStyle(Stamp(active:true))}
                else {Text(m.state == "Add" ? "Add your first noun in My nouns." : "Opening your collection…")}
            } else if let r = m.result {
                HStack {
                    VStack(alignment:.leading,spacing:4) {
                        ScrollView(.horizontal,showsIndicators:false) {
                            Text("\(articles[r.gender]) \(r.word)   ·   " + (r.plural == "—" ? "No usual plural":"Plural  die \(r.plural)")).bold().fixedSize()
                        }
                        Text(r.lesson).font(.system(size:14)).fixedSize(horizontal:false,vertical:true)
                    }
                    Button("Next →"){m.result = nil; m.choice = -1}.buttonStyle(Stamp(active:true))
                }.padding(.horizontal,24)
            } else {
                if let n, n.word.count > 15 {
                    ScrollView(.horizontal){Text(n.word).fixedSize()}.padding(.horizontal,24)
                } else {Text("Der Die Das  ·  \(m.deck.all.count) nouns").font(.headline)}
                if !m.missedSave {
                    let daily = m.deck.today(day)
                    HStack(spacing:0) {
                        tally("Right today",daily.hits)
                        Divider().overlay(paper.opacity(0.35))
                        tally("Wrong today",daily.tries-daily.hits)
                        Divider().overlay(paper.opacity(0.35))
                        tally("Awaiting review",m.deck.waiting?.count ?? 0)
                    }.frame(width:435,height:66)
                        .background(ink.opacity(0.32),in:RoundedRectangle(cornerRadius:10))
                        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(paper.opacity(0.25)))
                }
            }
        }
    }
    func tally(_ title:String,_ number:Int) -> some View {
        VStack(spacing:2) {
            Text(String(number)).font(.system(size:23,weight:.bold,design:.serif)).foregroundStyle(gold)
            Text(title).font(.system(size:13,weight:.semibold))
        }.frame(maxWidth:.infinity)
    }
    var scores: some View {
        VStack(spacing:8) {
            Text(m.deck.weakest.map { "Weakest group · " + $0 } ?? "Answer a noun to find your weakest clue")
                .font(.title3.bold()).foregroundStyle(gold)
            Text("Correct answers by clue · lowest accuracy first").font(.callout)
            ScrollView {
                VStack(spacing:2) {
                    ForEach(m.deck.ranked,id:\.self) { i in
                        let clue = clues[i]
                        let s = m.deck.scores[clue] ?? Score()
                        HStack {
                            Text(clue).bold().frame(width:95,alignment:.leading)
                            Text(i<5 ? "Feminine":i<7 ? "Neuter":i<10 ? "Masculine":"Mixed").frame(width:85,alignment:.leading)
                            GeometryReader { g in
                                Capsule().fill(ink.opacity(0.5))
                                Capsule().fill(s.hits < s.tries-s.hits ? Color.orange:gold).frame(width:g.size.width*CGFloat(s.hits)/CGFloat(max(1,s.tries)))
                            }.frame(height:9)
                            Text(s.tries == 0 ? "Untried":"\(s.hits) of \(s.tries)").monospacedDigit().frame(minWidth:68,alignment:.trailing)
                        }.font(.system(size:14)).padding(.horizontal,6).padding(.vertical,3).background(.black.opacity(0.14),in:RoundedRectangle(cornerRadius:6))
                    }
                    Text("The -chen in der Kuchen is not a diminutive suffix.").font(.system(size:13)).padding(.top,4)
                }
            }
        }.padding(.horizontal,22)
    }
    func field(_ label:String,_ path:WritableKeyPath<Noun,String>) -> some View {
        TextField("",text:Binding(get:{m.deck.draft?[keyPath:path] ?? ""},set:{m.deck.draft?[keyPath:path] = $0; invalid = false}),prompt:Text(label).foregroundColor(ink.opacity(0.7)))
            .textFieldStyle(.plain).foregroundStyle(ink).padding(10).background(paper,in:RoundedRectangle(cornerRadius:7)).accessibilityLabel(label)
    }
    var library:some View {
        VStack(spacing:14) {
            if let d = m.deck.draft {
                Text(m.deck.custom.contains(where:{$0.id == d.id}) ? "Edit noun":"New noun").font(.title2.bold())
                HStack {
                    ForEach(0..<3) { i in
                        Button(articles[i]){m.deck.draft?.gender = i}.buttonStyle(Stamp(active:d.gender == i))
                    }
                }
                field("Singular without article",\.word)
                field("Plural without article",\.plural)
                if invalid {Text("Use letters, spaces or hyphens in both fields (256 bytes each). Check for a duplicate or full storage.").font(.callout)}
                HStack {
                    Button("Cancel"){m.deck.draft = nil; invalid = false}
                    Button("Save noun"){
                        var updated = m.deck
                        guard updated.saveDraft(), (try? updated.encoded().utf8.count) ?? Int.max < 475000 else {invalid = true; return}
                        m.deck = updated; m.result = nil; page = "Practice"
                    }.buttonStyle(Stamp(active:true))
                }.buttonStyle(Stamp())
            } else {
                Button("Add a noun"){m.deck.draft = Noun(); deleting = nil}.buttonStyle(Stamp(active:true))
                if m.deck.custom.isEmpty {
                    Crates(size:CGSize(width:396,height:202),tag:"Your collection",target:0,flying:0,popup:true)
                    Text("Add your own words to the 80 starter nouns.")
                } else {
                    ScrollView {
                        ForEach(m.deck.custom) { n in
                            HStack {
                                Text("\(articles[n.gender]) \(n.word) · die \(n.plural)").fixedSize(horizontal:false,vertical:true)
                                Spacer()
                                if deleting == n.id {
                                    Button("Cancel"){deleting = nil}
                                    Button("Confirm delete"){m.deck.remove(n); m.result = nil; deleting = nil}.buttonStyle(Stamp(active:true))
                                } else {
                                    Button("Edit"){m.deck.draft = n; deleting = nil}
                                    Button("Delete"){deleting = n.id}
                                }
                            }.padding(.vertical,5).buttonStyle(Stamp())
                        }
                    }
                }
            }
        }.padding(.horizontal,22)
    }
}
