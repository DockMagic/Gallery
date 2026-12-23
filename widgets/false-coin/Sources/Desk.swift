import SwiftUI
import DockMagicKit

struct Desk:View {
    let c:PopupContext
    @ObservedObject var mint = Mint.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var selected:Int?
    @State var pending:Int?
    @GestureState var drag:(Int,CGPoint)?
    var g:Assay {
        guard c.isPreview else { return mint.game }
        if c.previewState == .empty { return Assay() }
        var a = Assay(count:c.previewExample == "Eight" ? 8:c.previewExample == "Nine" ? 9:12,solved:14,streak:4)
        a.left = [1,2,3,4]
        a.right = [5,6,7,8]
        a.weigh()
        if c.previewExample == "Solved" {
            a.clear()
            a.left = [9,10,11]
            a.right = [1,2,3]
            a.weigh()
            a.clear()
            a.left = [9]
            a.right = [10]
            a.weigh()
            a.call(11)
        }
        return a
    }
    func edit(_ change:(inout Assay)->Void) {
        guard !c.isPreview else { return }
        var a = mint.game
        change(&a)
        selected = nil
        pending = nil
        mint.save(a)
    }
    func key(_ title:String,_ active:Bool = false,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(title).bold().padding(.horizontal,13).frame(height:32)
                .foregroundStyle(active ? ink:cream)
                .background(active ? gilt:Color.black.opacity(0.28),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(gilt.opacity(0.45)))
        }.buttonStyle(.plain)
    }
    func start(_ n:Int) {
        if g.guess == nil && !g.history.isEmpty { pending = n }
        else { edit { $0.start(n) } }
    }
    var body:some View {
        let failed = c.isPreview ? c.previewState == .failed:mint.failed
        let loading = c.isPreview ? c.previewState == .loading:!mint.ready
        VStack(spacing:0) {
            HStack {
                Sovereign(number:"",d:43)
                VStack(alignment:.leading,spacing:1) {
                    Text("ROYAL MINT").tracking(2).font(.system(size:11,weight:.bold)).foregroundStyle(gilt)
                    Text("False Coin").font(.system(size:26,weight:.bold,design:.serif))
                }
                Spacer()
                if !loading {
                    VStack(alignment:.trailing) {
                        Text("Solved  \(String(g.solved))")
                        Text("Streak  \(String(g.streak))").foregroundStyle(gilt)
                    }.bold().monospacedDigit()
                }
            }.frame(height:58)
            if failed || loading {
                Spacer()
                Image(systemName:failed ? "exclamationmark.triangle":"hourglass").font(.largeTitle)
                Text(failed ? (loading ? "Couldn’t open the saved game." : "Your latest moves haven’t been saved.") : "Opening the assay ledger").padding()
                if failed { key("Retry",true) {
                    if mint.ready { mint.save(mint.game) } else { Task { await mint.load() } }
                } }
                Spacer()
            } else {
                HStack {
                    Text("Coins").foregroundStyle(gilt)
                    ForEach([8,9,12],id:\.self) { n in
                        if n == g.count {
                            Text(String(n)).bold().padding(.horizontal,13).frame(height:32).foregroundStyle(ink).background(gilt,in:RoundedRectangle(cornerRadius:8))
                        } else { key(String(n)) { start(n) } }
                    }
                    Spacer()
                    Text("\(g.history.count) of 3 weighings").bold()
                    key("New game") { start(g.count) }
                }.frame(height:50)
                board
                controls.frame(height:50)
                ledger
                verdict.frame(height:54)
            }
        }.font(.system(size:14)).foregroundStyle(cream)
        .frame(width:504,height:566).frame(width:552,height:610)
        .background(Hide())
        .overlay(RoundedRectangle(cornerRadius:13).stroke(gilt.opacity(0.53),style:StrokeStyle(lineWidth:1.2,dash:[5,4])).padding(8).allowsHitTesting(false))
        .overlay {
            if let n = pending {
                ZStack {
                    Color.black.opacity(0.72).onTapGesture { pending = nil }
                    VStack(spacing:16) {
                        Text("Starting over ends your streak.").bold()
                        HStack {
                            key("Keep playing") { pending = nil }
                            key("Start with \(n) coins",true) { edit { $0.start(n) } }
                        }
                    }.padding(24).background(ink,in:RoundedRectangle(cornerRadius:14))
                }.foregroundStyle(cream)
            }
        }.task { if !c.isPreview { await mint.load() } }
    }
    func destination(_ p:CGPoint)->Int {
        guard (0...174).contains(p.y), (0...504).contains(p.x) else { return 0 }
        return p.x < 225 ? 1:p.x > 279 ? -1:0
    }
    var tilt:Int { g.showing ? g.history.last?.result ?? 0:0 }
    func pan(_ side:Int)->some View {
        let list = side == 1 ? g.left:g.right
        let target = drag.map { destination($0.1) == side } ?? false
        return ZStack {
            Path { p in
                p.move(to:CGPoint(x:6,y:91))
                p.addLine(to:CGPoint(x:103,y:0))
                p.addLine(to:CGPoint(x:200,y:91))
            }.stroke(gilt,lineWidth:1.5)
            Circle().fill(brass).frame(width:12,height:12).position(x:103,y:1)
            Path { p in
                p.move(to:CGPoint(x:0,y:90))
                p.addLine(to:CGPoint(x:206,y:90))
                p.addCurve(to:CGPoint(x:0,y:90),control1:CGPoint(x:181,y:129),control2:CGPoint(x:25,y:129))
            }.fill(brass)
            Capsule().fill(cream).frame(width:206,height:3).position(x:103,y:90)
            if list.isEmpty {
                Text(side == 1 ? "Left pan":"Right pan").bold().foregroundStyle(target ? ink:cream)
                    .padding(.horizontal,12).padding(.vertical,6).background(target ? gilt:ink,in:Capsule()).position(x:103,y:69)
            } else {
                VStack(spacing:1) {
                    ForEach(0..<((list.count+5)/6),id:\.self) { row in
                        HStack(spacing:2) {
                            ForEach(Array(list.dropFirst(row*6).prefix(6)),id:\.self) { n in
                                Sovereign(number:String(n),d:24)
                                    .onTapGesture { if g.editable { edit { $0.place(n,0) } } }
                            }
                        }
                    }
                }.padding(3).background(target ? gilt:ink,in:RoundedRectangle(cornerRadius:9)).position(x:103,y:list.count > 6 ? 61:74)
            }
        }.frame(width:206,height:120).position(x:side == 1 ? 108:396,y:90+CGFloat(side*tilt)*20)
    }
    var board:some View {
        VStack(spacing:0) {
            ZStack {
                Capsule().fill(brass).frame(width:13,height:121).position(x:252,y:85)
                ForEach(0..<3,id:\.self) { i in
                    Capsule().fill(brass).frame(width:CGFloat(34+i*25),height:8).position(x:252,y:135+CGFloat(i*7))
                }
                Capsule().fill(brass).frame(width:292,height:8).rotationEffect(.degrees(Double(tilt)*(-8))).position(x:252,y:30)
                Sovereign(number:"",d:36).position(x:252,y:30)
                pan(1)
                pan(-1)
            }.frame(width:504,height:174).animation(reduce ? nil:.easeInOut(duration:0.34),value:tilt)
            HStack(spacing:5) {
                ForEach(g.coins,id:\.self) { n in
                    let placed = g.editable && (g.left.contains(n) || g.right.contains(n))
                    Sovereign(number:String(n),d:36)
                        .opacity(placed ? 0.38:1)
                        .overlay(Circle().stroke(cream,lineWidth:selected == n ? 2:0).padding(-2))
                        .contentShape(Circle())
                        .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("board"))
                            .updating($drag) { v,state,_ in if g.editable { state = (n,v.location) } }
                            .onEnded { v in
                                let side = destination(v.location)
                                if side != 0 && g.editable { edit { $0.place(n,side) } }
                            })
                        .onTapGesture {
                            if placed { edit { $0.place(n,0) } }
                            else if g.guess == nil { selected = selected == n ? nil:n }
                        }
                }
            }.frame(width:504,height:56).background(.black.opacity(0.26),in:RoundedRectangle(cornerRadius:12))
            Text(hint).foregroundStyle(gilt).frame(height:30)
        }.coordinateSpace(name:"board")
        .overlay { if let drag { Sovereign(number:String(drag.0),d:40).position(drag.1).allowsHitTesting(false) } }
    }
    var hint:String {
        if g.guess != nil { return g.won ? "Only one answer fits every weighing." : "The mint can prove a different answer fits." }
        if g.history.count == 3 { return "No weighings left. Select a coin and call its weight." }
        if g.showing { return "Clear the pans to weigh again, or select a coin for your verdict." }
        if g.canWeigh && g.left.count != g.right.count { return "Unequal counts will use a weighing without ruling anything out." }
        if selected != nil { return "Heavy or Light ends the game. Only a unique answer wins." }
        return "Drag coins to both pans. Click a placed coin to return it."
    }
    var controls:some View {
        HStack {
            Text("\(g.possible.count) possible " + (g.possible.count == 1 ? "answer":"answers")).bold()
            Spacer()
            if g.guess == nil && g.history.count < 3 {
                key("Clear pans",g.showing) { edit { $0.clear() } }.disabled(g.left.isEmpty && g.right.isEmpty)
                if !g.showing { key("Weigh",g.canWeigh) { edit { $0.weigh() } }.disabled(!g.canWeigh) }
            }
            if g.showing { Text(g.history.last?.label ?? "").bold().foregroundStyle(gilt) }
        }
    }
    func row(_ l:String,_ m:String,_ r:String)->some View {
        HStack(spacing:0) {
            Text(l).frame(width:183)
            Text(m).bold().frame(width:105)
            Text(r).frame(width:183)
        }.lineLimit(1).minimumScaleFactor(0.78)
    }
    var ledger:some View {
        VStack(spacing:5) {
            row("LEFT PAN","RESULT","RIGHT PAN").font(.system(size:11,weight:.bold)).tracking(1)
            ForEach(0..<3,id:\.self) { i in
                Rectangle().fill(ink.opacity(0.22)).frame(height:1)
                if i < g.history.count {
                    let r = g.history[i]
                    row(numbers(r.left),r.label,numbers(r.right))
                } else { row("","Weighing \(i+1)","").opacity(0.66) }
            }
        }.font(.system(size:14,design:.serif)).padding(.horizontal,12).frame(width:504,height:110)
            .foregroundStyle(ink).background(LinearGradient(colors:[gilt,cream,gilt],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:6))
    }
    func numbers(_ list:[Int])->String { list.map(String.init).joined(separator:"  ") }
    func description(_ n:Int)->String { "\(abs(n)) " + (n > 0 ? "heavy":"light") }
    @ViewBuilder var verdict:some View {
        if let guess = g.guess, let truth = g.truth {
            Text(g.won ? "Solved · Coin \(description(truth))" : "You chose \(description(guess))  ·  Mint’s answer \(description(truth))").font(.system(size:18,weight:.bold,design:.serif))
        } else {
            HStack {
                Text(selected.map { "Your verdict for coin \($0)" } ?? "Select the false coin to make a call").bold()
                Spacer()
                key("Heavy",selected != nil) { if let selected { edit { $0.call(selected) } } }
                key("Light",selected != nil) { if let selected { edit { $0.call(-selected) } } }
            }.disabled(selected == nil)
        }
    }
}
