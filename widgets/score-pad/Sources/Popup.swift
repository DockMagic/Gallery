import SwiftUI

struct TabStyle:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,11).frame(minHeight:29)
            .foregroundStyle(active ? paper:pine)
            .background {
                RoundedRectangle(cornerRadius:6).fill(active ? pine:paper)
                    .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(pine.opacity(0.45)))
                    .shadow(color:ink.opacity(0.2),radius:0.7,y:1)
            }.opacity(configuration.isPressed ? 0.62:1)
    }
}
struct PadPopup:View {
    @ObservedObject var store:Ledger
    init(store:Ledger) {
        self.store = store
        _tab = State(initialValue:store.previewTab)
    }
    var b:Book { store.book }
    @State private var tab = "Play"
    @State private var selected:UUID?
    @State private var person:String?
    @State private var question = ""
    @State private var pending:(()->Void)?
    @FocusState private var focus:Int?
    func confirm(_ text:String,_ action:@escaping ()->Void) {
        question = text
        pending = action
    }
    func field(_ prompt:String,_ value:Binding<String>)->some View {
        TextField(prompt,text:value).textFieldStyle(.plain).font(.system(size:15,weight:.medium,design:.rounded))
            .padding(.horizontal,8).frame(height:31).background(paper.opacity(0.94))
            .overlay(alignment:.bottom){Rectangle().fill(rule).frame(height:1.5)}
    }
    var body:some View {
        ZStack {
            Baize()
            Sheet(large:true).padding(16)
            VStack(alignment:.leading,spacing:12) {
                HStack(spacing:7) {
                    Text("Score Pad").font(script(26))
                    Pencil(length:64).rotationEffect(.degrees(-14))
                    Spacer()
                    if b.setup == nil && b.entry == nil && store.state.isEmpty {
                        ForEach(["Play","Finished","Records"],id:\.self) { t in
                            Button(t) { tab = t; selected = nil }.buttonStyle(TabStyle(active:tab == t))
                        }
                    }
                }.frame(height:42)
                if store.state == "Unsaved" {
                    HStack {
                        Text("Changes unsaved. Keep this session open. Check space or shorten entries.")
                        Button("Retry") { store.save() }
                    }.foregroundStyle(redInk)
                }
                if store.state == "Opening" || store.state == "Read error" {
                    empty(store.state == "Opening" ? "Opening your pad" : "Couldn’t read this pad",store.state == "Opening" ? "Reading local scores." : "Your saved file has been left untouched.") {
                        if store.state != "Opening" { Button("Retry") { store.load() } }
                    }
                } else if let m = b.setup { setup(m) }
                else if let e = b.entry, let m = b.games.first(where:{$0.id == e.id}) { entry(e,m) }
                else if tab == "Records" { records }
                else if tab == "Finished" && selected == nil { history }
                else if let m = selected.flatMap({ id in b.games.first{$0.id == id} }) ?? b.current { table(m) }
                else {
                    empty("Ready for a game?","Choose a game and list players in dealing order.") {
                        Button("Start a game") { store.book.setup = Match() }.buttonStyle(TabStyle(active:true))
                    }
                }
            }.padding(.leading,53).padding(.trailing,31).padding(.top,37).padding(.bottom,31)
            .disabled(pending != nil)
            if let action = pending {
                Color.black.opacity(0.38)
                VStack(spacing:16) {
                    Text(question).font(.headline).multilineTextAlignment(.center)
                    HStack {
                        Button("Cancel") { pending = nil }.keyboardShortcut(.cancelAction)
                        Button("Confirm") { pending = nil; action() }.buttonStyle(TabStyle(active:true))
                    }
                }.padding(24).frame(width:340).background(paper,in:RoundedRectangle(cornerRadius:8))
            }
        }.buttonStyle(TabStyle()).foregroundStyle(ink).tint(pine).environment(\.colorScheme,.light)
    }
    func empty<V:View>(_ title:String,_ detail:String,@ViewBuilder action:()->V)->some View {
        VStack(spacing:16) {
            Spacer()
            Pencil(length:142).rotationEffect(.degrees(-20)).frame(height:84)
            Text(title).font(script(25))
            Text(detail).multilineTextAlignment(.center)
            action()
            Spacer()
        }.frame(maxWidth:.infinity)
    }
    func choices(_ list:[String],_ choose:@escaping (String)->Void)->some View {
        ScrollView(.horizontal) {
            HStack { ForEach(list,id:\.self) { s in Button(s) { choose(s) }.fixedSize() } }.padding(.vertical,2)
        }.fixedSize(horizontal:false,vertical:true)
    }
    func setup(_ m:Match)->some View {
        let editing = b.games.contains{$0.id == m.id}
        let available = b.names.filter { n in !m.players.contains{$0.key == n.key} }
        return VStack(alignment:.leading,spacing:10) {
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    field("Game name",Binding(get:{m.title},set:{store.book.setup?.title = $0}))
                    choices(b.unique(b.games.map(\.title))) { store.book.setup?.title = $0 }
                    HStack {
                        Button("High wins") { store.book.setup?.low = false }.buttonStyle(TabStyle(active:!m.low))
                        Button("Low wins") { store.book.setup?.low = true }.buttonStyle(TabStyle(active:m.low))
                        field("Optional target",Binding(get:{m.target},set:{store.book.setup?.target = $0}))
                    }
                    Text("When anyone reaches the target, you’ll see a reminder to finish.").font(.callout)
                    Text("Players in dealing order").font(script(17))
                    if editing && !m.rows.isEmpty { Text("Scores follow seats. New seats start with zero in past rounds.") }
                    choices(available) { store.book.setup?.seat($0) }
                    ForEach(m.players.indices,id:\.self) { i in
                        HStack {
                            Text("\(i+1)").frame(width:24)
                            field("Player name",Binding(get:{m.players[i]},set:{ s in
                                if store.book.setup?.players.indices.contains(i) == true { store.book.setup?.players[i] = s }
                            }))
                            Button("Remove") { confirm("Remove this seat and its scores from this game?") { store.book.setup?.removeSeat(i) } }
                        }
                    }
                    Button("Add player") {
                        store.book.setup?.players.append("")
                        for i in m.rows.indices { store.book.setup?.rows[i].append(0) }
                    }
                }.padding(3)
            }
            HStack {
                Button("Cancel") { confirm("Discard setup changes?") { store.book.setup = nil } }
                Spacer()
                if let issue = m.issue { Text(issue).font(.callout).foregroundStyle(redInk) }
                else { Button(editing ? "Save game":"Start game") { store.book.saveSetup() }.buttonStyle(TabStyle(active:true)) }
            }
        }
    }
    
    func entry(_ e:Entry,_ m:Match)->some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Round \(e.round+1)   ·   \(m.title)").font(script(20)).lineLimit(1)
            Text("Whole points from −999999999 to 999999999. Enter 0 for no points.")
            ScrollViewReader { reader in
                ScrollView {
                    ForEach(e.values.indices,id:\.self) { i in
                        HStack {
                            Text(m.players[i]).frame(maxWidth:.infinity,alignment:.leading)
                            field("Points",Binding(get:{e.values[i]},set:{ s in
                                if store.book.entry?.values.indices.contains(i) == true { store.book.entry?.values[i] = s }
                            })).focused($focus,equals:i).frame(width:190)
                                .overlay(RoundedRectangle(cornerRadius:3).stroke(e.values[i].points == nil && !e.values[i].isEmpty ? redInk:Color.clear))
                                .onSubmit { if i+1 < e.values.count { focus = i+1 } }
                        }.padding(3).id(i)
                    }
                }.onAppear { let i = selectedSeat; reader.scrollTo(i); focus = i }
            }
            HStack {
                Button("Cancel") { confirm("Discard this round’s changes?") { store.book.entry = nil } }
                if e.round < m.rows.count {
                    Button("Delete round") {
                        confirm("Delete this round and recalculate all totals?") {
                            if let i = b.games.firstIndex(where:{$0.id == m.id}) {
                                store.book.entry = nil
                                if m.finished != nil && m.rows.count == 1 { store.book.games.remove(at:i); selected = nil }
                                else { store.book.games[i].rows.remove(at:e.round) }
                            }
                        }
                    }.disabled(m.finished != nil && m.rows.count == 1)
                }
                Spacer()
                Button("Save round") { store.lastPost = Date(); store.book.post() }.buttonStyle(TabStyle(active:true)).disabled(!e.valid).opacity(e.valid ? 1:0.45)
            }
        }
    }
    @State private var selectedSeat = 0
    func edit(_ m:Match,_ r:Int,_ i:Int) {
        selectedSeat = i
        store.book.entry = Entry(id:m.id,round:r,values:m.rows.indices.contains(r) ? m.rows[r].map(String.init) : m.players.map{_ in ""})
    }
    func table(_ m:Match)->some View {
        let totals = m.totals, leaders = m.leaders
        let live = m.finished == nil
        let goal = m.target.isEmpty ? "" : " · Target "+m.target
        let width = max((totals.contains { String($0).count > 7 } ? 170 : 90),CGFloat(384)/CGFloat(max(1,m.players.count)))
        return VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(m.title).font(script(23)).lineLimit(1).help(m.title)
                if !m.rows.isEmpty { Tally(count:m.rows.count) }
                Spacer()
                Text((m.low ? "Low wins":"High wins")+goal).font(.headline).fixedSize()
            }
            ScrollView(.horizontal) {
                HStack {
                    Text(live ? "\(m.dealer ?? "") deals next" : m.stamp).foregroundStyle(pine).bold()
                    if m.reached { Text("Target reached").foregroundStyle(redInk).bold() }
                    if !leaders.isEmpty {
                        Text("·  "+leaders.map{m.players[$0]}.joined(separator:", ")+(leaders.count > 1 ? " tied":(live ? " leads by ":" won by ")+"\(m.gap)"))
                    }
                }.fixedSize()
            }.fixedSize(horizontal:false,vertical:true)
            ScrollView([.horizontal,.vertical]) {
                VStack(alignment:.leading,spacing:0) {
                    HStack(spacing:0) {
                        Text("Round").bold().frame(width:76)
                        ForEach(m.players.indices,id:\.self) { i in
                            Text(m.players[i]).font(script(16)).frame(width:width).fixedSize(horizontal:false,vertical:true)
                        }
                    }.padding(.vertical,4)
                    HStack(spacing:0) {
                        Text("Total").bold().frame(width:76)
                        ForEach(m.players.indices,id:\.self) { i in
                            Written(token:"\(totals[i]) \(leaders)",ring:leaders.contains(i),start:store.fresh,pencil:true) {
                                Text(String(totals[i])).font(script(23)).lineLimit(1).minimumScaleFactor(0.55).padding(.horizontal,10).frame(width:width,height:46)
                            }
                        }
                    }.background(Color.yellow.opacity(0.13))
                    ForEach(m.rows.indices.reversed(),id:\.self) { r in
                        HStack(spacing:0) {
                            Button("\(r+1)") { edit(m,r,0) }.frame(width:76)
                            ForEach(m.players.indices,id:\.self) { i in
                                Button { edit(m,r,i) } label:{
                                    Text(String(m.rows[r][i])).font(script(16)).frame(width:width,height:32).contentShape(Rectangle())
                                }
                            }
                        }.buttonStyle(.plain).overlay(alignment:.bottom){ rule.opacity(0.6).frame(height:1) }
                    }
                }.background(paper.opacity(0.78)).padding(.bottom,6)
            }
            Text(m.rows.isEmpty ? "Add the first round to see a leader." : "Select any score to correct the round.").font(.callout)
            HStack {
                if live { Button("Add round") { edit(m,m.rows.count,0) }.buttonStyle(TabStyle(active:true)) }
                else { Button("Back") { selected = nil } }
                Button("Edit game") { store.book.setup = m }
                Button("Delete") { confirm("Delete this game and all its rounds?") { store.book.games.removeAll{$0.id == m.id}; selected = nil } }
                Spacer()
                if live && !m.rows.isEmpty {
                    Button("Finish game") {
                        confirm("Finish this game and count the result in Records?") {
                            if let i = b.games.firstIndex(where:{$0.id == m.id}) { store.book.games[i].finished = Date() }
                            tab = "Finished"
                        }
                    }
                }
            }
        }
    }
    var history:some View {
        let finished = b.games.filter{$0.finished != nil}
        return Group {
            if finished.isEmpty { empty("No finished games yet","Finish a game to keep its score sheet here.") { Button("Go to play") { tab = "Play" } } }
            else {
                ScrollView {
                    LazyVStack(spacing:12) {
                        ForEach(finished) { m in
                            Button { selected = m.id } label:{
                                VStack(alignment:.leading,spacing:5) {
                                    HStack { Text(m.title).font(script(19)); Spacer(); Text(m.stamp).font(.callout); Image(systemName:"chevron.right") }
                                    Text(m.leaders.map{m.players[$0]}.joined(separator:", ")+(m.leaders.count>1 ? " tied":" won by \(m.gap)")).bold().foregroundStyle(pine)
                                    Text(zip(m.players,m.totals).map{"\($0) \($1)"}.joined(separator:"   ·   "))
                                }.padding(10).background(paper.opacity(0.87)).overlay(alignment:.bottom){rule.frame(height:1)}
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
    var records:some View {
        let done = b.games.filter{$0.finished != nil}
        let people = b.unique(done.flatMap(\.players))
        let name = people.first(where:{$0 == person}) ?? people.first ?? ""
        return Group {
            if people.isEmpty { empty("No records yet","Finished games count here. Tied leaders each get a win.") { Button("Go to play") { tab = "Play" } } }
            else {
                choices(people) { person = $0 }
                ScrollView {
                    VStack(alignment:.leading,spacing:10) {
                        Text(name).font(script(22))
                        Text("Tied leaders share the win. Head-to-head compares final scores.")
                        ForEach(b.unique(done.map(\.title)),id:\.self) { title in
                            let r = b.record(name,game:title)
                            if r.played > 0 {
                                HStack {
                                    Text(title).font(script(18))
                                    Spacer()
                                    Text(r.summary).bold()
                                }.padding(6).background(pine.opacity(0.12))
                                ForEach(people,id:\.self) { other in
                                    let pair = b.record(name,against:other,game:title)
                                    if pair.played > 0 {
                                        HStack {
                                            Text("vs "+other)
                                            Spacer()
                                            Text("\(pair.wins) won  ·  \(pair.losses) lost  ·  \(pair.draws) tied").fixedSize()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
