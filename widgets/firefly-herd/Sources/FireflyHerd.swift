import DockMagicKit
import SwiftUI

struct FireflyHerd: DockWidget {
    let id = "firefly-herd"
    let name = "Firefly Herd"
    let symbol = "sparkles"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let page = CGSize(width:624,height:536)
        return PopupSizing(preferred:page,min:page,max:page)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Level clear","All caught"] }
    func tile(_ c: TileContext) -> some View { JarTile(c:c) }
    func popup(_ c: PopupContext) -> some View { BookView(c:c) }
}

struct JarTile: View {
    let c:TileContext
    @ObservedObject var book = ProgressBook.shared
    var body: some View {
        let sample = c.previewExample == "All caught" ? 8 : c.previewExample == "Level clear" ? 1 : 3
        let count = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? 0 : sample) : book.lights
        let hover = c.isHovered
        let open = c.isPopupOpen
        let pressed = c.isPressed
        let loading = c.isPreview ? c.previewState == .loading : book.status == .loading
        let failed = c.isPreview ? c.previewState == .failed : book.status == .unavailable
        JarArt(count:count, hover:hover, open:open, pressed:pressed, loading:loading, failed:failed)
        .tileValue(loading ? "Opening the meadow" : failed ? "Unable to load progress" : "\(count) of 8 levels cleared")
    }
}

struct JarArt:View {
    let count:Int
    var hover = false, open = false, pressed = false, loading = false, failed = false
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let d = min(w,h)
            let scale = min((w-3)/117,(h-3)/148)
            let box = Path(roundedRect:CGRect(x:1,y:1,width:w-2,height:h-2),cornerRadius:d*0.25)
            g.fill(box,with:.linearGradient(.init(colors:[Color(ink:hover ? 0x37568e : 0x243f78),.night]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            g.stroke(box,with:.color(open ? .honey : hover ? .milk : .mist.opacity(0.3)),lineWidth:open ? 2:1)
            g.clip(to:box)
            g.star(w*0.15,h*0.23,d*0.083,.milk)
            g.star(w*0.87,h*0.73,d*0.059,.honey)
            g.oval(w*0.85,h*0.13,d*0.05,d*0.05,.milk)
            g.translateBy(x:w/2,y:h/2)
            g.scaleBy(x:scale,y:scale)
            g.jar(at:.zero,scale:1,light:pow(Double(count)/8,0.75),tile:true)
            if count == 0 {
                if failed {
                    g.arc(0,-9,0,0,0,13,.honey,9)
                    g.oval(0,28,10,10,.honey)
                } else if loading {
                    g.star(0,12,22,.mist)
                } else {
                    g.firefly(V(0,16),0.51,0.5,2.6,radius:14)
                }
            }
            let spots = [V(-7,12),V(16,-9),V(13,34),V(-18,-14),V(-16,39),V(23,14),V(0,-4),V(1,28)]
            for p in spots.prefix(count) {
                g.halo(p.x,p.y,35,.honey,0.78)
                g.oval(p.x,p.y,13,13,.milk)
                g.star(p.x,p.y,13,.white)
            }
        }.scaleEffect(pressed ? 0.89 : 1)
    }
}

struct BookView: View {
    let c:PopupContext
    @ObservedObject var book = ProgressBook.shared
    static let landscape = DMResources.image("Meadow.png")
    var sample: Meadow {
        var game = Meadow()
        if c.previewExample == "All caught" || c.previewExample == "Level clear" {
            game.records = [21,26,22,25,34,39,43,52.4]
            if c.previewExample == "Level clear" {
                game.records = [52.4,0,0,0,0,0,0,0]
                game.reset(1)
            } else {
                game.reset(8)
            }
            game.started = true
            game.elapsed = 52.4
            game.t = 55
            game.improved = true
            for i in game.flies.indices { game.flies[i].landing = 1 }
        } else if c.previewState != .empty {
            game.records[0] = 24
            game.records[1] = 29
            game.records[2] = 32.8
            game.reset(3)
            game.t = 19.6
            game.started = true
            game.elapsed = 17.3
            for i in 0..<5 { game.flies[i].landing = 1 }
        }
        return game
    }

    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : book.status == .loading
        let failed = c.isPreview ? c.previewState == .failed : book.status == .unavailable
        ZStack {
            Color.night
            Self.landscape?.resizable().frame(width:624,height:416).offset(y:4)
            if loading || failed {
                VStack(spacing:0) {
                    title.frame(height:64)
                    Canvas { g,_ in
                        g.jar(at:.init(x:312,y:244),scale:1.25,light:0.15)
                        g.firefly(V(270,140),1,0.5,1.4)
                        g.firefly(V(319,153),0.61,-0.3)
                    }.frame(height:416)
                    HStack(spacing:18) {
                        Text(failed ? "Couldn’t open your saved meadow." : "Opening the meadow…")
                        if failed {
                            Button("Try again") { Task { await book.load() } }.buttonStyle(Pill())
                        }
                    }.frame(height:56)
                }
            } else if c.isPreview {
                Page(game:sample)
            } else {
                LivePage(c:c, round:book.session, unsaved:book.status == .unsaved)
            }
        }
        .foregroundStyle(Color.milk)
        .font(.system(size:14,weight:.medium,design:.rounded))
        .frame(width:624,height:536)
    }
}

private var title: some View {
    HStack(spacing:10) {
        Canvas { g,_ in
            g.firefly(V(18,21),0.94,0.85,1.65,radius:9)
            g.star(6,27,4,.milk)
            g.star(30,8,3,.honey)
        }.frame(width:36,height:36)
        Text("Firefly Herd").font(.system(size:26,weight:.bold,design:.serif)).foregroundStyle(Color.honey)
    }
}

private struct LivePage:View {
    let c:PopupContext
    @ObservedObject var round:Round
    let unsaved:Bool
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        Page(game:round.game,round:round,unsaved:unsaved)
            .background {
                if !round.game.finished {
                    if reduceMotion {
                        TimelineView(.periodic(from:.now,by:1)) { moment in
                            Color.clear.onChange(of:moment.date) { _,date in
                                round.tick(date.timeIntervalSinceReferenceDate)
                            }
                        }
                    } else {
                        DMAnimation(c,fps:round.game.started ? 24 : 12) { seconds in
                            Color.clear.onChange(of:seconds) { _,_ in
                                round.tick(Date.timeIntervalSinceReferenceDate)
                            }
                        }
                    }
                }
            }
            .onAppear { round.last = Date.timeIntervalSinceReferenceDate }
            .onDisappear {
                round.pointer = nil
                round.last = nil
                if round.game.started && !round.game.finished { ProgressBook.shared.save() }
            }
    }
}

private struct Pill:ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.bold,design:.rounded))
            .padding(.horizontal,13).frame(height:32)
            .foregroundStyle(primary ? Color.night : .milk)
            .background(primary ? Color.honey : Color(ink:0x283c61),in:Capsule())
            .opacity(configuration.isPressed ? 0.68 : 1)
    }
}

private struct Page:View {
    let game:Meadow
    var round:Round? = nil
    var unsaved = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func score(_ label:String,_ value:String) -> some View {
        VStack(spacing:2) {
            Text(label).font(.system(size:12,weight:.medium,design:.rounded)).foregroundStyle(Color.mist)
            Text(value).font(.system(size:18,weight:.bold,design:.rounded)).monospacedDigit()
        }.frame(minWidth:75)
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:20) {
                title
                Spacer(minLength:2)
                score("In jar","\(game.caught) / \(game.total)")
                score("Time",Meadow.clock(game.elapsed))
                score("Best",game.best == 0 ? "—" : Meadow.clock(game.best))
            }.padding(.horizontal,20).frame(height:64).background(Color.night)
            Canvas { g,_ in
                g.meadow(game,pointer:round?.pointer)
            }.frame(width:624,height:416)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                guard let round, !game.finished else { return }
                switch phase {
                case .active(let location):
                    round.pointer = V(location.x,location.y)
                    if reduceMotion {
                        let now = Date.timeIntervalSinceReferenceDate
                        if now - (round.last ?? 0) >= 1/24 { round.tick(now) }
                    }
                case .ended: round.pointer = nil
                }
            }
            .accessibilityLabel("Guide the fireflies to the glass jar on the right. Stay behind them with the pointer.")
            Controls(game:game,round:round,unsaved:unsaved).equatable()
        }
    }
}

// Keep the native menu and controls stable while the flock is moving.
private struct Controls: View, Equatable {
    let game: Meadow
    let round: Round?
    let unsaved: Bool
    static func == (lhs: Controls, rhs: Controls) -> Bool {
        lhs.round === rhs.round && lhs.unsaved == rhs.unsaved &&
        lhs.game.level == rhs.game.level && lhs.game.finished == rhs.game.finished &&
        lhs.game.improved == rhs.game.improved && lhs.game.records == rhs.game.records
    }

    var body: some View {
        HStack(spacing:12) {
            Menu {
                ForEach(1...Meadow.levels,id:\.self) { level in
                    let best = game.records[level-1]
                    Button(best > 0 ? "Level \(level)   ·   \(Meadow.clock(best))" : "Level \(level)") { round?.start(level) }
                        .disabled(level > game.cleared+1 || level == game.level)
                }
            } label: {
                HStack(spacing:8) {
                    Text("Level \(game.level)")
                    Image(systemName:"chevron.down").font(.system(size:11,weight:.bold))
                }.font(.system(size:14,weight:.bold,design:.rounded))
                .padding(.horizontal,13).frame(height:32)
                .background(Color(ink:0x283c61),in:Capsule())
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            Spacer(minLength:0)
            if unsaved {
                Button("Progress not saved · Retry") { ProgressBook.shared.save() }.buttonStyle(Pill())
            } else if game.finished {
                Text(game.improved ? "All tucked in!  New best time" : "All tucked in!")
                    .foregroundStyle(Color.honey)
            } else {
                Text("Move behind the fireflies to guide them into the jar.")
                    .foregroundStyle(Color.mist)
            }
            Spacer(minLength:0)
            if game.finished {
                Button("Replay") { round?.start(game.level) }.buttonStyle(Pill())
                if game.level < Meadow.levels {
                    Button("Next level") { round?.start(game.level+1) }.buttonStyle(Pill(primary:true))
                }
            } else {
                Button { round?.start(game.level) } label: {
                    Image(systemName:"arrow.counterclockwise").font(.system(size:15,weight:.bold))
                }.buttonStyle(Pill()).help("Restart level").accessibilityLabel("Restart level")
            }
        }.padding(.horizontal,18).frame(height:56).background(Color.night)
    }
}
