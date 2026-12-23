import SwiftUI
import DockMagicKit

struct BrambleLuck: DockWidget {
    let id = "bramble-luck"
    let name = "Bramble Luck"
    let symbol = "leaf.fill"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Drop","Cloud","Pour","Shower","Finished","Full bag"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:440,height:552)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        BrambleTile(c:c,model:c.isPreview ? .sample : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Packet(c:c,model:c.isPreview ? .sample : .shared)
    }
}

struct Paper: View {
    var tint = Color.paper
    var body: some View {
        Canvas { ctx,size in
            let p = Ink(c:ctx,fine:true)
            let w = Double(size.width), h = Double(size.height)
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[tint,Color(ink:0xfff4d7),tint,Color(ink:0xedd5a4)]),startPoint:.zero,endPoint:CGPoint(x:w*0.27,y:h)))
            p.flecks(w,h,Int(w*h/43))
        }
    }
}

struct PressedInk: ButtonStyle {
    var primary = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom("Georgia-Bold",size:17))
            .foregroundColor(primary ? .paper : .pine)
            .frame(maxWidth:.infinity).frame(height:43)
            .background {
                let plate = RoundedRectangle(cornerRadius:9)
                plate.fill(primary ? .mulberry : Color(ink:0xffe7b4))
                    .shadow(color:.pine.opacity(0.7),radius:0,y:configuration.isPressed ? 0 : 2)
                plate.strokeBorder(primary ? Color.mulberry : .pine,lineWidth:1.6)
                plate.inset(by:3.8).stroke(primary ? Color.paper.opacity(0.64) : .brass,lineWidth:0.9)
            }
            .contentShape(Rectangle())
            .offset(y:configuration.isPressed ? 1 : 0)
    }
}

struct Packet: View {
    let c: PopupContext
    @ObservedObject var model: Orchard
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var clearing = false
    var table: Table { c.isPreview ? Table.example(c.previewState,c.previewExample) : model.table }
    var body: some View {
        let state = table
        let g = state.game
        VStack(spacing:0) {
            ZStack {
                Canvas { ctx,size in
                    let p = Ink(c:ctx,fine:true)
                    for side in [false,true] {
                        p.at(side ? Double(size.width)-1 : 1,18,0.59,0,mirror:side).sprig()
                    }
                }
                VStack(spacing:4) {
                    Text("Bramble Luck").font(.custom("Georgia-Bold",size:34)).foregroundColor(.mulberry)
                    Text(header(state)).font(.system(size:13,weight:.bold,design:.serif)).tracking(0.35)
                }
            }.frame(height:86)
            Group {
                if state.flight != nil && !c.isPreview && !reduce {
                    DMAnimation(c,fps:30) { _ in Harvest(table:state,time:Date()) }
                } else {
                    Harvest(table:state,time:state.today)
                }
            }
            .frame(width:400,height:210)
            .clipShape(RoundedRectangle(cornerRadius:20))
            .overlay {
                RoundedRectangle(cornerRadius:20).strokeBorder(Color.pine,lineWidth:2.4)
                RoundedRectangle(cornerRadius:18).inset(by:4).stroke(Color.paper.opacity(0.78),lineWidth:1)
            }
            HStack(spacing:0) {
                score("Jar",g.jar,g.empty,state.phase)
                Canvas { ctx,_ in
                    let p = Ink(c:ctx,fine:true)
                    p.stroke([11,1,11,37],.brass,1.2)
                    p.flower(11,19,0.9)
                }.frame(width:22,height:38)
                score("Apron",g.apron,g.empty,state.phase)
            }.frame(height:61)
            Rectangle().fill(Color.brass.opacity(0.8)).frame(height:1)
            VStack(spacing:4) {
                Text(headline(state)).font(.custom("Georgia-Bold",size:17)).foregroundColor(.mulberry)
                Text(detail(state)).font(.system(size:13,weight:.medium))
            }.frame(height:61)
            HStack(spacing:12) {
                if clearing {
                    Button("Cancel") { clearing = false }.buttonStyle(PressedInk(primary:false))
                    Button("Clear everything") { model.replace(Game()); clearing = false }.buttonStyle(PressedInk())
                } else if state.phase == .reading {
                    Text("Opening the seed packet").font(.custom("Georgia-Italic",size:16))
                } else if state.phase == .failed || state.phase == .unsaved {
                    Button(state.phase == .failed ? "Try reading again" : "Retry save") {
                        if state.phase == .failed { model.load() } else { model.persist() }
                    }.buttonStyle(PressedInk())
                } else if g.ended {
                    Button("Play again") {
                        var next = g
                        next.replay()
                        model.replace(next)
                    }.buttonStyle(PressedInk())
                } else {
                    Button("Pick") { model.play(pick:true) }.buttonStyle(PressedInk())
                        .keyboardShortcut("p",modifiers:[])
                    Button("Head home") { model.play(pick:false) }.buttonStyle(PressedInk(primary:false))
                        .keyboardShortcut("h",modifiers:[])
                        .disabled(!g.canHeadHome)
                        .opacity(g.canHeadHome ? 1 : 0.48)
                }
            }.frame(height:46)
            .disabled(model.busy || c.isPreview)
            Spacer(minLength:5)
            Text("Head home to save your berries. A second cloud empties your apron. The bag refills after each outing.")
                .font(.custom("Georgia",size:13)).multilineTextAlignment(.center).lineSpacing(2)
                .frame(width:366,height:39)
            HStack(spacing:14) {
                if !clearing && state.phase == .ready {
                    if !g.empty {
                        Button("Clear game and best") { clearing = true }
                    } else {
                        Text("Seven outings per game").italic()
                    }
                } else if state.phase == .unsaved {
                    Text("Last move · \(state.stamp)")
                } else { Text("Bramble Luck").italic() }
            }.buttonStyle(.plain).font(.system(size:12,weight:.semibold)).foregroundColor(.mulberry)
                .disabled(model.busy || c.isPreview).frame(height:27)
        }
        .padding(.horizontal,20).padding(.bottom,14)
        .frame(width:440,height:552)
        .foregroundColor(.pine)
        .background(Paper())
        .overlay {
            RoundedRectangle(cornerRadius:15).inset(by:5).stroke(Color.pine,lineWidth:2)
            RoundedRectangle(cornerRadius:13).inset(by:9).stroke(Color.brass,lineWidth:1)
        }
        .onAppear { model.reduceMotion = reduce; model.wake() }
        .onChange(of:reduce) { _,v in model.reduceMotion = v }
        .onChange(of:state.game) { _,_ in clearing = false }
    }
    func score(_ label:String,_ amount:Int,_ empty:Bool,_ phase:Phase) -> some View {
        HStack(alignment:.firstTextBaseline,spacing:10) {
            Text(label).font(.custom("Georgia-Bold",size:18))
            Text(empty ? (phase == .ready ? "Empty" : "—") : "\(amount)").font(.custom("Georgia-Bold",size:empty ? 18 : 30))
                .foregroundColor(.mulberry)
        }.frame(maxWidth:.infinity)
    }
    func header(_ t:Table) -> String {
        let g = t.game
        if g.empty { return "Blackberry picking" }
        let best = g.record.map { "Best \($0)" } ?? "No best yet"
        return (g.ended ? "Game over" : "Outing \(g.outing) of 7") + "    •    " + best
    }
    func headline(_ t:Table) -> String {
        if clearing { return "Clear your game and best score?" }
        switch t.phase {
        case .reading: return "Looking for your game"
        case .failed: return "Couldn’t read your game"
        case .unsaved: return "Couldn’t save that move"
        case .ready:
            if t.game.ended { return "Finished with \(Game.berries(t.game.jar))" }
            return t.game.recent?.line ?? "Pick your first blackberry"
        }
    }
    func detail(_ t:Table) -> String {
        if clearing { return "This will empty the jar and erase your record." }
        switch t.phase {
        case .reading: return "Your jar will be here in a moment."
        case .failed: return "Your saved game hasn’t been changed."
        case .unsaved: return "Your move is still here. Try saving it again."
        case .ready:
            let g = t.game
            if g.ended { return (g.recent?.line ?? "Game over") + "  ·  " + t.stamp }
            if g.empty { return "Each pick brings 1–5 berries or a dark cloud." }
            if g.warning { return "One cloud overhead  ·  Rain risk on next pick is 5 in \(g.left)" }
            if let flight = t.flight, flight.elapsed(t.today) < 1.01 {
                switch flight.move {
                case .rain, .home: return "Refilling the bag"
                default: break
                }
            }
            if case .rain = g.recent { return "Fresh bag  ·  6 clouds in 30 cards" }
            return "Clear skies  ·  6 clouds in \(g.left) cards"
        }
    }
}
