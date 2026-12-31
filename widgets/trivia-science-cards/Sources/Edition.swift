import DockMagicKit
import SwiftUI

struct Tear: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to:.zero)
        path.addLine(to:CGPoint(x:rect.width,y:0))
        for i in (0...60).reversed() {
            path.addLine(to:CGPoint(x:rect.width*CGFloat(i)/60,y:rect.height-CGFloat((i*17+i*i)%7)))
        }
        path.closeSubpath()
        return path
    }
}

struct Edition: View {
    let c: PopupContext
    @ObservedObject var store = Press.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var game: Game {
        if !c.isPreview { return store.game }
        var g = Game()
        if c.previewExample == "Verdict" { g.answer(true) }
        if c.previewExample == "Long claim" { g.queue = [26]; g.answer(false) }
        g.editing = c.previewExample == "Add claim"
        if c.previewState != .empty { g.streak = 7; g.count = 12; g.day = Game.key(Date(),.current) }
        return g
    }
    var body: some View {
        let g = game
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let ready = c.isPreview ? c.previewState != .loading && !failed : store.ready
        VStack(spacing:10) {
            HStack {
                Text("FACT OR MYTH").font(headline(32)).tracking(-1).fixedSize()
                Dots().frame(height:29)
                if ready {
                    Button(g.editing ? "Back" : "+ Add claim") {
                        store.game.editing.toggle()
                        store.save()
                    }.fixedSize().font(.system(size:13,weight:.bold)).padding(8).background(tape).rotationEffect(.degrees(-3))
                }
            }.frame(height:40)
            Rectangle().frame(height:3)
            if failed {
                Spacer()
                Image(systemName:"newspaper.fill").font(.system(size:45))
                Text(ready ? "Changes unsaved" : "Can’t open your deck").font(headline(28))
                Button("Retry") { if ready { store.save() } else { store.load() } }.padding(10).background(tape)
                Spacer()
            } else if !ready {
                Spacer()
                Text("Opening the edition…").font(headline(30))
                Dots().frame(width:130,height:18)
                Spacer()
            } else if g.editing {
                editor
            } else {
                TimelineView(.periodic(from:.now,by:60)) { t in
                    HStack {
                        Text(g.current.topic.uppercased()).font(headline(15)).foregroundStyle(redInk)
                        Spacer()
                        Text("\(g.today(t.date)) TODAY   /   \(g.streak) STREAK").font(.system(size:12,weight:.bold,design:.monospaced))
                    }
                }.frame(height:20)
                let claim = g.current
                let revealed = g.guess != nil
                Text(claim.title.uppercased()).font(headline(revealed ? 34 : 47))
                    .lineSpacing(-2).minimumScaleFactor(0.44).multilineTextAlignment(.center)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                if let guess = g.guess {
                    HStack(spacing:18) {
                        Text(claim.fact ? "TRUE" : "MYTH")
                            .font(headline(31)).padding(.horizontal,10)
                            .overlay(Rectangle().strokeBorder(lineWidth:3))
                            .rotationEffect(.degrees(-5))
                            .foregroundStyle(claim.fact ? Color(red:0.01,green:0.39,blue:0.28) : redInk)

                        Text(guess == claim.fact ? "You got it!" : "You guessed \(guess ? "true" : "myth").").font(.system(size:16,weight:.bold))
                    }.frame(height:50)
                    .transition(.scale(scale:1.38,anchor:.center).combined(with:.opacity))
                    Text(claim.why).font(.system(size:16,weight:.medium,design:.serif))
                        .minimumScaleFactor(0.66).padding(.horizontal,14).padding(.vertical,12)
                        .frame(maxWidth:.infinity,minHeight:94,maxHeight:94)
                        .background(Color.white.clipShape(Tear()).shadow(color:ink.opacity(0.21),radius:1,y:2))
                        .overlay(alignment:.topTrailing) { tape.frame(width:59,height:12).rotationEffect(.degrees(6)).offset(x:-12,y:-5) }
                        .transition(.offset(y:17).combined(with:.opacity).animation(reduce ? nil : .easeOut(duration:0.24).delay(0.13)))
                    Button { store.game.next(); store.save() } label: { block("NEXT CLAIM  →",ink,paper) }
                } else {
                    HStack { Dots(); Text("MAKE YOUR CALL").font(headline(15)).fixedSize(); Dots() }.frame(height:22)
                    HStack(spacing:12) {
                        ForEach([true,false],id:\.self) { v in
                            Button {
                                withAnimation(reduce ? nil : .spring(response:0.26,dampingFraction:0.73)) { store.game.answer(v) }
                                store.save()
                            } label: { block(v ? "TRUE" : "MYTH",v ? tape : ink,v ? ink : paper) }
                        }
                    }
                }
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
         .foregroundStyle(ink).background(paper).buttonStyle(.plain).environment(\.colorScheme,.light)
    }
    func block(_ label:String,_ bg:Color,_ fg:Color) -> some View {
        Text(label).font(headline(25)).foregroundStyle(fg).frame(maxWidth:.infinity).frame(height:49).background(bg)
    }
    func field(_ name:String,_ key:WritableKeyPath<Claim,String>,_ limit:Int) -> some View {
        let binding = Binding<String>(get:{ store.game.draft[keyPath:key] },set:{
            store.game.draft[keyPath:key] = String($0.map { $0.isNewline ? Character(" ") : $0 }.prefix(limit))
            store.save()
        })
        return VStack(alignment:.leading,spacing:3) {
            Text("\(name)   \(binding.wrappedValue.count)/\(limit)").font(headline(15))
            TextField(name,text:binding,axis:.vertical).lineLimit(3,reservesSpace:true)
                .font(.system(size:14)).textFieldStyle(.plain).padding(8).background(.white)
        }
    }
    @ViewBuilder var editor: some View {
        field("Claim",\.title,88)
        Picker("Answer",selection:$store.game.draft.fact) { ForEach([true,false],id:\.self) { Text($0 ? "True" : "Myth") } }
            .pickerStyle(.segmented).onChange(of:store.game.draft.fact) { _,_ in store.save() }
        field("Explanation",\.why,136)
        Spacer(minLength:0)
        Text(store.game.problem ?? "Your claim will come up next.").font(.system(size:13,weight:.medium))
        Button { store.game.add(); store.save() } label: { block("ADD TO DECK",ink,paper) }
            .disabled(store.game.problem != nil).opacity(store.game.problem == nil ? 1 : 0.55)
    }
}
