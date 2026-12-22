import SwiftUI
import DockMagicKit
import simd

enum Panel { case tray, sets, history }

struct TrayPopup: View {
    let c: PopupContext
    @ObservedObject private var store = TrayStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var panel = Panel.tray
    @State private var pressedIndex: Int?
    @State private var deleting: Int?

    private var game: Game {
        guard c.isPreview else { return store.game }
        if c.previewState == .empty { return Game() }
        if c.previewExample == "Clear tray" {
            var g = Game.example
            g.select([])
            return g
        }
        if c.previewExample == "Mixed dice" {
            var g = Game(kinds)
            for i in g.dice.indices {
                g.dice[i].value = kinds[i]
                g.dice[i].held = true
            }
            g.history = [ThrowRecord(when:Date(timeIntervalSince1970: 1768043400),dice:g.dice)]
            return g
        }
        if c.previewExample == "Full tray" {
            var g = Game(Array(repeating:20,count:15))
            for i in g.dice.indices { g.dice[i].value = 20 }
            g.history = [ThrowRecord(when:Date(timeIntervalSince1970: 1768043400),dice:g.dice)]
            return g
        }
        return .example
    }
    private var page: Panel {
        guard c.isPreview else { return panel }
        return c.previewExample == "Sets" ? .sets : c.previewExample == "History" ? .history : .tray
    }
    private var playback: Playback? { c.isPreview ? nil : store.playback }
    private var loading: Bool { c.isPreview ? c.previewState == .loading : !store.ready && !store.failed }
    private var failed: Bool { c.isPreview ? c.previewState == .failed : store.failed }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("Felt Dice Tray").font(.system(size:25,weight:.semibold,design:.serif)).foregroundStyle(Color.cream)
                Spacer()
                if !failed && !loading {
                    if page == .tray {
                        Button { panel = .sets } label: { Label("Sets",systemImage:"bookmark") }
                        Button { panel = .history } label: { Label("History",systemImage:"clock.arrow.circlepath") }
                    } else {
                        Button { panel = .tray; deleting = nil } label: { Label("Back to tray",systemImage:"chevron.left") }
                    }
                }
            }.buttonStyle(TrayButton()).frame(height:34).disabled(playback != nil)
            Spacer(minLength:10)
            if loading || failed {
                VStack(spacing:14) {
                    Gem(sides:20).frame(width:72,height:72)
                    Text(failed ? "Couldn’t open the tray" : "Opening your tray").font(.system(size:22,weight:.semibold,design:.serif))
                    Text(failed ? "Your saved rolls haven’t been changed." : "Getting your dice and saved sets ready.").foregroundStyle(Color.cream.opacity(0.84))
                    if failed { Button("Try again") { Task { await store.load() } }.buttonStyle(TrayButton(primary:true)) }
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Felt())
            } else {
                switch page {
                case .tray: main(game)
                case .sets: sets(game)
                case .history: history(game)
                }
            }
        }
        .padding(22).frame(width:c.size.width,height:c.size.height)
        .font(.system(size:13,weight:.medium)).foregroundStyle(Color.cream)
        .background(Leather()).preferredColorScheme(.dark)
    }

    @ViewBuilder private func main(_ g: Game) -> some View {
        let held = g.dice.count-g.unlocked
        let busy = playback != nil
        ZStack {
            Felt()
            if g.dice.isEmpty {
                VStack(spacing:9) {
                    Image(systemName:"dice").font(.system(size:36)).foregroundStyle(Color.brass)
                    Text("Choose your dice").font(.system(size:22,weight:.semibold,design:.serif))
                    Text("Use the plus buttons below or open a saved set.")
                }
            } else if let play = playback {
                DMAnimation(c,fps:30) { _ in
                    let elapsed = max(0,Date().timeIntervalSince(play.start))
                    let index = min(play.frames.count-1,Int(elapsed*Table.fps))
                    field(g.dice, frame:play.frames[index], start:play.previous, step:index, end:play.frames.count-1)
                }
            } else {
                field(g.dice)
            }
        }
        .frame(width:Table.width,height:Table.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0)
            .onChanged { if !busy && pressedIndex == nil { pressedIndex = nearest($0.startLocation,g.dice) } }
            .onEnded { v in
                pressedIndex = nil
                guard !busy else { return }
                let d = Point(v.translation.width,v.translation.height)
                if simd_length(d) > 9 {
                    let predicted = Point(v.predictedEndTranslation.width,v.predictedEndTranslation.height)
                    store.roll(6*d + 2*predicted,reduced:reduced)
                } else if let i = nearest(v.startLocation,g.dice) { store.edit { $0.hold(i) } }
            })
        HStack(spacing:10) {
            if store.unsaved && !c.isPreview {
                Button("Changes unsaved · Retry") { store.persist() }.foregroundStyle(Color.brass)
            } else if busy {
                Label("Rolling",systemImage:"dice")
            } else if g.dice.isEmpty {
                Text("Choose up to 15 dice")
            } else if held > 0 {
                Label("\(held) locked",systemImage:"lock.fill")
                Button("Unlock all") { store.edit { state in
                    for i in state.dice.indices { state.dice[i].held = false }
                } }.foregroundStyle(Color.brass)
            } else {
                Text(g.dice.count == Game.limit ? "Tray full · Click a rolled die to lock it" : "Flick to roll  ·  Click a rolled die to lock it")
            }
            Spacer()
            Button("Clear tray") { store.edit { $0.select([]) } }.disabled(g.dice.isEmpty || busy)
        }
        .font(.system(size:12,weight:.medium)).foregroundStyle(Color.blush).buttonStyle(.plain).frame(height:36)
        HStack(spacing:8) {
            ForEach(kinds,id:\.self) { kind in
                let count = g.dice.filter { $0.sides == kind }.count
                VStack(spacing:6) {
                    HStack(spacing:4) {
                        Gem(sides:kind).frame(width:30,height:30)
                        Text("d\(kind)").font(.system(size:15,weight:.bold,design:.rounded))
                    }
                    HStack(spacing:0) {
                        step("minus",kind,-1).disabled(!g.dice.contains { $0.sides == kind && !$0.held })
                        Text("\(count)").font(.system(size:15,weight:.semibold)).monospacedDigit().frame(maxWidth:.infinity)
                        step("plus",kind,1).disabled(g.dice.count == Game.limit)
                    }
                    .background(.black.opacity(0.28),in:RoundedRectangle(cornerRadius:8))
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Color.brass.opacity(0.26)))
                }.frame(maxWidth:.infinity)
            }
        }.disabled(busy)
        Spacer(minLength:10)
        Rectangle().fill(Color.brass.opacity(0.22)).frame(height:1)
        Spacer(minLength:10)
        HStack(spacing:13) {
            let total = busy ? g.history.dropFirst().first?.total : g.last
            if let total {
                Text("\(total)").font(.system(size:39,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(Color.brass)
            }
            VStack(alignment:.leading,spacing:3) {
                Text(total == nil ? (g.dice.isEmpty ? "No rolls yet" : "Ready to roll") : "Last total").font(.system(size:15,weight:.semibold))
                Text(g.dice.isEmpty ? "Tray empty" : formula(g.dice.map(\.sides)))
                    .font(.system(size:12,weight:.medium)).foregroundStyle(Color.blush).lineLimit(1).minimumScaleFactor(0.9)
            }
            Spacer(minLength:0)
            Button {
                store.roll(.zero,reduced:reduced)
            } label: {
                Label(busy ? "Rolling" : held > 0 ? (g.unlocked > 0 ? "Reroll \(g.unlocked)" : "All locked") : "Roll dice",systemImage:"dice.fill").frame(minWidth:98)
            }.keyboardShortcut(.defaultAction).buttonStyle(TrayButton(primary:true))
                .disabled(g.unlocked == 0 || busy)
        }.frame(height:48)
    }

    private func nearest(_ location: CGPoint,_ dice: [Die]) -> Int? {
        let p = Point(location.x,location.y)
        return dice.indices.first { simd_distance(p,dice[$0].point) <= Table.radius(dice.count) }
    }

    private func field(_ dice:[Die],frame: Frame? = nil,start:[Die] = [],step:Int = 0,end:Int = 0) -> some View {
        Canvas { canvas,_ in
            let radius = Table.radius(dice.count)
            for i in dice.indices {
                let d = dice[i]
                let b = frame?[i] ?? DieBody(p:d.point,yaw:d.yaw)
                let lift = min(b.z*0.15,max(0,b.p.y-radius))
                let pressed = pressedIndex == i
                let extent = d.sides == 6 ? 1.14 : (d.sides == 4 ? 1.06 : 1.0)
                let distanceToEdge = min(b.p.x,Table.width-b.p.x,b.p.y-lift,Table.height-b.p.y+lift)
                let base = min(radius-4,(radius-2)/extent)
                let size = min((distanceToEdge-3)/extent,base*(1+lift*0.012))*(pressed ? 0.94 : 1)
                let value = step == 0 && !start.isEmpty ? start[i].value : d.value
                let face = value == 0 ? "d\(d.sides)" : "\(value)"
                let opacity = frame == nil || d.held || step == 0 ? 1.0 : min(1,max(0,Double(4-end+step)/3))
                let jewel = Jewel(sides:d.sides,yaw:b.yaw,tilt:b.tilt,label:opacity > 0 ? face : "",held:d.held,lift:lift,reveal:opacity)
                jewel.draw(canvas,at:CGPoint(x:b.p.x,y:b.p.y-lift),radius:size)
            }
        }.allowsHitTesting(false)
    }

    private func step(_ icon:String,_ kind:Int,_ amount:Int) -> some View {
        Button { store.edit { $0.change(kind,by:amount) } } label: {
            Image(systemName:icon).font(.system(size:12,weight:.bold)).foregroundStyle(Color.brass)
                .frame(width:26,height:29).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("\(amount > 0 ? "Add" : "Remove") a d\(kind)")
    }

    private func sets(_ g:Game) -> some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Saved sets").font(.system(size:21,weight:.semibold,design:.serif))
            Text(g.dice.isEmpty ? "Add dice to save a new set." : "Current tray   ·   "+formula(g.dice.map(\.sides)))
            HStack(spacing:10) {
                TextField("Set name, such as Attack",text:Binding(get:{ game.draft },set:{ input in
                    store.edit { $0.draft = String(input.prefix(28)) }
                })).textFieldStyle(.plain).padding(12)
                    .background(.black.opacity(0.29),in:RoundedRectangle(cornerRadius:8))
                    .onSubmit { store.edit { $0.saveSet() }; deleting = nil }
                Button(g.existing == nil ? "Save set" : "Update set") { store.edit { $0.saveSet() }; deleting = nil }
                    .buttonStyle(TrayButton(primary:true)).disabled(!g.canSave)
            }
            if g.sets.count == Game.setLimit { Text("40 sets saved. Remove or update one to make changes.") }
            if g.sets.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:"bookmark").font(.system(size:30)).foregroundStyle(Color.brass)
                    Text("Your saved sets will appear here.")
                    Text("Sets remember dice types and counts.").foregroundStyle(Color.cream.opacity(0.8))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:8) {
                        ForEach(g.sets.indices,id:\.self) { i in
                            let set = g.sets[i]
                            HStack(spacing:8) {
                                VStack(alignment:.leading,spacing:4) {
                                    Text(set.name).font(.system(size:16,weight:.semibold)).lineLimit(2)
                                    Text(formula(set.sides)).font(.system(size:12)).foregroundStyle(Color.cream.opacity(0.85))
                                }
                                Spacer()
                                if deleting == i {
                                    Button("Cancel") { deleting = nil }
                                    Button("Delete") { store.edit { $0.sets.remove(at:i) }; deleting = nil }
                                } else {
                                    Button("Load") { store.edit { $0.select(set.sides) }; panel = .tray; deleting = nil }
                                    Button { deleting = i } label: { Image(systemName:"trash") }.accessibilityLabel("Delete set")
                                }
                            }.buttonStyle(TrayButton()).padding(12).background(.black.opacity(0.2),in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }
            }
        }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(Felt())
    }

    private func history(_ g:Game) -> some View {
        VStack(spacing:16) {
            HStack {
                Text("Roll history").font(.system(size:21,weight:.semibold,design:.serif))
                Spacer()
                Text("Last 80 rolls").foregroundStyle(Color.cream.opacity(0.8))
            }
            if g.history.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:"clock.arrow.circlepath").font(.system(size:30)).foregroundStyle(Color.brass)
                    Text("Roll some dice to start your history.")
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:8) {
                        ForEach(g.history.indices,id:\.self) { i in
                            let roll = g.history[i]
                            HStack(spacing:12) {
                                Text("\(roll.total)").font(.system(size:27,weight:.bold,design:.rounded)).foregroundStyle(Color.brass).frame(width:58)
                                VStack(alignment:.leading,spacing:5) {
                                    Text(roll.timestamp).font(.system(size:12)).foregroundStyle(Color.cream.opacity(0.78))
                                    Text(roll.dice.map { "d\($0.sides) → \($0.value)" + ($0.held ? " (locked)" : "") }.joined(separator:"   ·   ")).fixedSize(horizontal:false,vertical:true)
                                }
                                Spacer()
                            }.padding(12).background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }
            }
        }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity).background(Felt())
    }
}
