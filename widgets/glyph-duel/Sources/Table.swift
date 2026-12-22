import SwiftUI
import DockMagicKit

struct Table: View {
    let c: PopupContext
    @ObservedObject private var store = DuelStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var rules = false
    @State private var revealing: Clash?
    @State private var beforePush = 0
    private var marker: Int { revealing == nil ? game.marker : beforePush }
    @State private var hovered: Int?
    @State private var concede = false
    var game: Duel {
        if !c.isPreview { return store.game }
        if c.previewState == .empty { return Duel() }
        var g = Duel(streak:7,best:11)
        if ["Repeat","Victory","Clash","Rules"].contains(c.previewExample ?? "") {
            g.rival = c.previewExample == "Rules" ? .smith : .echo
            g.marker = c.previewExample == "Victory" ? 4 : 1
            g.remaining = 78
            g.committed = 2
            g.play(0,rare:false,enemyRare:false)
            g.hand[1] = .wild
        }
        return g
    }
    var status: DuelStore.Status {
        if !c.isPreview { return store.status }
        if c.previewState == .loading { return .loading }
        if c.previewState == .failed { return .failed }
        return .ready
    }
    var showRules: Bool { rules || c.previewExample == "Rules" }
    var hit: Clash? { c.previewExample == "Clash" ? game.last : revealing }
    var body: some View {
        ZStack {
            RadialGradient(colors:[Color(ink:0x29213b),Color(ink:0x151424),Color(ink:0x0e101c)],
                           center: .init(x:0.5,y:0.36),startRadius:0,endRadius:370)
            VStack(spacing:0) {
                header.frame(height:44)
                Rectangle().fill(Color.foil.opacity(0.32)).frame(height:1).padding(.vertical,8)
                if status != .ready { loading }
                else if showRules { instructions }
                else { board }
            }
            .padding(.horizontal,20).padding(.top,10).padding(.bottom,14)
            .disabled(hit != nil)
            if let hit { Reveal(hit: hit,still:reduced || c.isPreview) }
        }
        .font(.system(size:14,weight:.medium))
        .foregroundStyle(Color.ivory)
        .buttonStyle(.plain)
        .onAppear { if !c.isPreview && !rules { store.resume() } }
        .onDisappear { if !c.isPreview { store.pause() } }
        .task(id: revealing) {
            guard revealing != nil else { return }
            do {
                try await Task.sleep(for:.milliseconds(reduced ? 850 : 1420))
                revealing = nil
            } catch { return }
        }
    }
    var header: some View {
        HStack(spacing:12) {
            Canvas { ctx,_ in
                let p = Plate(g:ctx)
                p.rays(17,17,10,17,24,.foil)
                p.dot(17,17,8,.foil,ring:1)
                p.star(17,17,5,.ivory)
            }.frame(width:34,height:34)
            Text("Sigil Duel").font(.system(size:26,weight:.bold,design:.serif))
            Spacer()
            if status == .ready {
                HStack(spacing:6) {
                    Image(systemName:"hourglass")
                    if !c.isPreview && game.phase == .playing && !rules {
                        TimelineView(.periodic(from:Date(timeIntervalSince1970:0),by:1)) { clock in
                            Text(game.time).onChange(of:clock.date) { _,_ in store.update() }
                        }
                    } else { Text(game.time) }
                }
                .monospacedDigit().font(.system(size:17,weight:.semibold))
                .foregroundStyle(game.remaining < 16 ? Color(ink:0xff9975) : .foil)
                Button {
                    if rules { store.resume() } else { store.pause() }
                    rules.toggle()
                    concede = false
                } label: {
                    Label(showRules ? "Back" : "Rules",systemImage:showRules ? "chevron.left" : "book")
                        .font(.system(size:13,weight:.semibold))
                        .padding(.horizontal,12).frame(height:30)
                        .background(Capsule().fill(Color.foil.opacity(0.09)))
                        .overlay(Capsule().stroke(Color.foil.opacity(0.48)))
                }.keyboardShortcut("r",modifiers:[])
            }
        }
    }
    var loading: some View {
        VStack(spacing:18) {
            Spacer()
            Tarot(sigil:nil)
            Text(status == .failed ? "Couldn’t read your duel" : "Opening the deck")
                .font(.system(size:22,weight:.bold,design:.serif))
            Text(status == .failed ? "Your saved game is untouched." : "Checking your hand and win streak.")
            if status == .failed { action("Try again") { store.load() } }
            Spacer()
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    var board: some View {
        VStack(spacing:0) {
            HStack(spacing:14) {
                if game.phase == .ready { cycle(-1) }
                VStack(spacing:3) {
                    Text(game.rival.rawValue).font(.system(size:20,weight:.bold,design:.serif))
                    Text(game.rival.clue).font(.system(size:13)).foregroundStyle(Color(ink:0xd5c8b5))
                }.frame(width:226)
                if game.phase == .ready { cycle(1) }
            }.frame(height:55)
            ZStack {
                Canvas { ctx,s in
                    let p = Plate(g:ctx)
                    for sign: Double in [-1,1] {
                        let x = s.width/2+sign*177
                        p.star(x,60,7,.foil)
                        p.star(x+sign*21,38,3,.foil)
                        p.star(x-sign*23,89,4,.foil)
                        p.dot(x-sign*22,24,2,.foil)
                        p.dot(x+sign*28,81,1.5,.foil)
                        p.dot(x+sign*13,99,1,.foil)
                    }
                }
                HStack(spacing:12) {
                    ForEach(0..<3) { index in
                        Tarot(sigil:nil).scaleEffect(0.56).frame(width:77,height:108)
                            .rotationEffect(.degrees(Double(index-1)*7))
                            .offset(y:index == 1 ? -5 : 4)
                    }
                }.accessibilityElement(children:.ignore).accessibilityLabel("Three face-down cards")
            }.frame(height:135)
            track.frame(height:43)
            if game.ended {
                VStack(spacing:12) {
                    Text(game.result).font(.system(size:32,weight:.bold,design:.serif))
                    Text(game.remaining == 0 ? "Time ran out" : abs(game.marker) == 5 ? "The marker reached the end" : "You conceded")
                    if let last = game.last { Text(last.report).foregroundStyle(Color.foil) }
                    action("Play again") { store.game.restart(); store.save() }
                }.frame(height:246)
            } else {
                Text(game.last?.report ?? "Choose a card to begin")
                    .font(.system(size:game.last == nil ? 18 : 16,weight:.semibold,design:.serif))
                    .frame(height:44)
                HStack(spacing:16) {
                    ForEach(0..<3) { i in choice(i) }
                }.frame(height:202)
            }
            Spacer(minLength:0)
            HStack(spacing:13) {
                if store.saveFailed {
                    Button("Save failed · Retry") { store.save() }
                } else {
                    stat("Win streak",game.streak)
                    Rectangle().fill(Color.foil.opacity(0.5)).frame(width:1,height:15)
                    stat("Best",game.best)
                }
            }.frame(height:30)
        }
    }
    func stat(_ label:String,_ value:Int) -> some View {
        HStack(spacing:7) {
            Text(label).font(.system(size:13)).foregroundStyle(Color(ink:0xd5c8b5))
            Text(String(value)).font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(Color.foil)
        }
    }
    func cycle(_ dir:Int) -> some View {
        Button { store.game.cycle(dir); store.save() } label: {
            Image(systemName:dir < 0 ? "chevron.left" : "chevron.right")
                .frame(width:32,height:32).background(Circle().fill(Color.foil.opacity(0.09)))
                .overlay(Circle().stroke(Color.foil.opacity(0.4)))
                .foregroundStyle(Color.foil)
        }.accessibilityLabel(dir < 0 ? "Previous rival" : "Next rival")
    }
    var track: some View {
        HStack(spacing:8) {
            Text("Rival").frame(width:44).foregroundStyle(Color(ink:0xffaa86))
            ZStack {
                Rectangle().fill(Color.foil.opacity(0.5)).frame(width:310,height:2)
                HStack(spacing:11) {
                    ForEach(-5...5,id:\.self) { i in
                        let color: Color = i == -5 ? Color(ink:0xff9469) : i == 5 ? Color(ink:0x77e6cd) : .foil
                        let end = abs(i) == 5
                        ZStack {
                            Rectangle().fill(Color.night)
                            Rectangle().stroke(color,lineWidth:end ? 2 : 1.2)
                            if end { Rectangle().fill(color).padding(3) }
                        }
                        .frame(width:end ? 14 : 8,height:end ? 14 : 8)
                        .rotationEffect(.degrees(45)).frame(width:20)
                    }
                }
                Circle().fill(Color.foil).frame(width:23,height:23)
                    .overlay(Circle().strokeBorder(Color.night,lineWidth:2).padding(2))
                    .overlay(Circle().fill(Color.night).frame(width:6,height:6))
                    .shadow(color:Color.foil.opacity(0.4),radius:6)
                    .offset(x:Double(marker)*31)
                    .animation(reduced ? nil : .easeInOut(duration:0.32),value:marker)
            }.frame(width:340)
            Text("You").frame(width:44).foregroundStyle(Color(ink:0x92e6ce))
        }.accessibilityElement(children:.ignore)
            .accessibilityLabel(game.marker == 0 ? "Marker centered" : "\(abs(game.marker)) toward \(game.marker > 0 ? "you" : "rival")")
    }
    func choice(_ i: Int) -> some View {
        let sigil = game.hand[i]
        let penalty = game.last?.player == sigil
        return Button {
            guard revealing == nil else { return }
            if store.game.phase == .ready { store.resume() } else { store.update() }
            guard !store.game.ended else { return }
            beforePush = store.game.marker
            store.game.play(i)
            revealing = store.game.last
            store.save()
            hovered = nil
        } label: {
            Tarot(sigil:sigil,repeatPlay:penalty)
                .shadow(color:hovered == i ? Color.foil.opacity(0.47) : .black.opacity(0.32),radius:7,y:3)
                .offset(y:hovered == i && !reduced ? -5 : 0)
                .animation(reduced ? nil : .easeOut(duration:0.16),value:hovered)
        }
        .keyboardShortcut(KeyEquivalent(Character(String(i+1))),modifiers:[])
        .onHover { over in hovered = over ? i : hovered == i ? nil : hovered }
        .accessibilityLabel("Play \(sigil.rawValue)\(penalty ? ", repeat costs one power" : "")")
        .help("Play \(sigil.rawValue) (\(i+1))")
    }
    func action(_ title:String, _ run:@escaping ()->Void) -> some View {
        Button(action:run) {
            Text(title).font(.system(size:15,weight:.bold)).foregroundStyle(Color.night)
                .padding(.horizontal,24).frame(height:36).background(Capsule().fill(Color.foil))
        }
    }
    func rule(_ name:String,_ detail:String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(name).font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(Color.foil)
            Text(detail).font(.system(size:14)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
        }
    }
    var instructions: some View {
        VStack(alignment:.leading,spacing:16) {
            rule("Take the track","Pick a rival with the arrows. Click a card or press 1, 2 or 3. Your rival has already chosen. Both cards turn together.")
            rule("Count your power","Start at 2. Gain 1 for the winning element. Flame beats Stone, Stone beats Tide, and Tide beats Flame. Repeating your last sigil costs 1, even for your rival.")
            rule("Draw a Wild","Your card returns after play. If you have no Wild, it has a 1 in 12 chance to return as one. Wild beats any element, ties another Wild and leaves after use. Both hands follow this rule.")
            rule("Push toward your end","Higher power moves the marker by the difference. Equal power holds it still. Reach your end, five steps from center, to win.")
            rule("Beat the clock","The first play starts two minutes. Rules and closing the popup pause the clock. The leader wins at zero. A draw keeps your streak. Losing or conceding resets it.")
            if game.phase == .playing {
                HStack(spacing:18) {
                    action(concede ? "Confirm loss" : "Concede") {
                        if concede {
                            store.game.finish(concede:true)
                            store.save()
                            rules = false
                            concede = false
                        } else { concede = true }
                    }
                    if concede { Button("Cancel") { concede = false } }
                }
            }
            Spacer(minLength:0)
        }.padding(.top,8).frame(maxWidth:.infinity,alignment:.leading)
    }
}
