import AppKit
import SwiftUI
import DockMagicKit

private struct ChartButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.semibold))
            .padding(.horizontal,15).frame(height:38)
            .foregroundStyle(primary ? Color.parchment : .ink)
            .background(primary ? Color.tide : .white.opacity(0.42),in:RoundedRectangle(cornerRadius:11))
            .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(Color.ink.opacity(0.22)))
            .opacity(configuration.isPressed ? 0.65:1)
    }
}

private func heading(_ title:String) -> some View {
    Text(title).font(.system(size:12,weight:.bold)).tracking(1.5).foregroundStyle(Color.tide)
}

struct IslandPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Harbor.shared
    @State private var pick = 0
    @State private var landing: Hex?
    @State private var page = "Play"
    @State private var photo = 0
    @State private var copied = ""
    @State private var today = Logbook.today()
    private var game: Voyage { c.isPreview ? sampleGame(c.previewState,c.previewExample) : model.game }
    private var best: [Logbook] {
        if c.isPreview && c.previewExample == "Album" {
            var sample = Atlas(run:game.log)
            for seed in 20260713...20260718 { sample.record(.example(24,seed:seed)) }
            return sample.best
        }
        if c.isPreview { return game.over ? [game.log] : [] }
        return model.atlas.best
    }

    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : model.phase == .loading
        let failed = c.isPreview ? c.previewState == .failed : model.phase == .failed
        let showing = c.isPreview ? c.previewExample ?? "Play" : page
        let v = game
        Group {
            if loading || failed {
                waiting(failed)
            } else if showing == "Guide" {
                guide
            } else if showing == "Album" {
                album(best)
            } else if showing == "New game" {
                newGame(v)
            } else {
                play(v)
            }
        }
        .frame(width:678,height:608)
        .padding(16)
        .foregroundStyle(Color.ink)
        .background(LinearGradient(colors:[.parchment,Color(red:0.96,green:0.905,blue:0.79)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.colorScheme,.light)
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in today = .today() }
    }

    func play(_ v: Voyage) -> some View {
        let kind = v.hand.indices.contains(pick) ? v.hand[pick] : v.hand.first
        return VStack(spacing:12) {
            HStack(spacing:12) {
                Islet(kind:.home).frame(width:56,height:56)
                VStack(alignment:.leading,spacing:3) {
                    Text("Atoll Builder").font(.system(size:29,weight:.bold,design:.serif))
                    Label(v.log.title,systemImage:v.log.daily ? "sun.max.fill" : "shuffle")
                        .font(.system(size:13,weight:.semibold)).foregroundStyle(Color.mutedInk)
                }
                Spacer()
                stat("Score",v.score)
                divider
                stat("Tiles left",v.left)
                Button { var old = v; old.undo(); update(old) } label: {
                    Label("Undo",systemImage:"arrow.uturn.backward")
                }.buttonStyle(ChartButton()).disabled(v.log.moves.isEmpty).opacity(v.log.moves.isEmpty ? 0.46:1)
                 .keyboardShortcut("z",modifiers:.command)
            }.frame(height:58)
            HStack(spacing:16) {
                VStack(spacing:0) {
                    Chart(game:v,selected:kind,context:c,landing:landing) { pos in
                        guard let kind else { return }
                        var next = v
                        if next.place(kind,at:pos) { update(next,landing:pos) }
                    }
                    .frame(width:450,height:440)
                    status(v)
                        .font(.system(size:14,weight:.medium))
                        .foregroundStyle(Color.parchment)
                        .frame(width:450,height:42).background(Color.ink)
                }
                .clipShape(RoundedRectangle(cornerRadius:17,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:17).strokeBorder(Color.ink.opacity(0.25)))
                VStack(spacing:0) {
                    if v.over { results(v) } else { choices(v) }
                    Spacer(minLength:6)
                    goals(v)
                }.frame(width:212,height:482)
            }
            HStack(spacing:10) {
                Button { page = "Guide" } label: { Label("How to play",systemImage:"book") }
                    .buttonStyle(ChartButton())
                Button { photo = 0; copied = ""; page = "Album" } label: { Label("Album",systemImage:"photo.on.rectangle.angled") }
                    .buttonStyle(ChartButton())
                Spacer()
                if model.saveFailed && !c.isPreview {
                    Button("Save failed · Retry") { model.save() }.buttonStyle(ChartButton())
                } else if v.gained > 0 {
                    Text("Last move  +\(v.gained)").font(.system(size:14,weight:.semibold)).foregroundStyle(Color.tide)
                }
                Button { today = .today(); page = "New game" } label: { Label("New game",systemImage:"plus") }
                    .buttonStyle(ChartButton(primary:true))
            }.frame(height:44)
        }
    }
    func update(_ v: Voyage,landing hex: Hex? = nil) {
        copied = ""
        guard !c.isPreview else { return }
        landing = hex
        pick = 0
        model.apply(v)
        page = "Play"
    }
    var divider: some View { Rectangle().fill(Color.ink.opacity(0.2)).frame(width:1,height:34) }
    func stat(_ title:String,_ value:Int) -> some View {
        VStack(spacing:0) {
            Text("\(value)").font(.system(size:32,weight:.bold,design:.serif)).monospacedDigit()
            Text(title).font(.system(size:13,weight:.medium)).foregroundStyle(Color.mutedInk)
        }.frame(width:76)
    }

    @ViewBuilder func status(_ v: Voyage) -> some View {
        if v.over {
            Label("Island complete · All 24 tiles placed",systemImage:"flag.fill")
        } else if !v.storm.isEmpty {
            Label("Storm! Cloudy hexes are closed this turn.",systemImage:"cloud.bolt.rain.fill")
        } else if let new = v.unlocked.first {
            Label("\(new.name) unlocked · Try it on a gold hex",systemImage:"lock.open.fill")
        } else {
            Label("Choose a tile, then click a gold hex to score.",systemImage:"hand.tap.fill")
        }
    }
    func choices(_ v:Voyage) -> some View {
        VStack(alignment:.leading,spacing:8) {
            heading("CHOOSE A TILE").frame(height:22)
            ForEach(Array(v.hand.enumerated()),id:\.offset) { i,t in
                let on = i == pick
                Button { pick = i } label: {
                    HStack(spacing:7) {
                        Islet(kind:t).frame(width:59,height:59)
                        VStack(alignment:.leading,spacing:4) {
                            Text(t.name).font(.system(size:17,weight:.bold,design:.serif))
                            Text(t.rule).font(.system(size:12,weight:.medium)).lineLimit(2).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer(minLength:0)
                    }
                    .foregroundStyle(on ? Color.parchment : .ink)
                    .padding(.horizontal,8)
                    .frame(width:212,height:75)
                    .background(on ? Color.tide : .white.opacity(0.56),in:RoundedRectangle(cornerRadius:13))
                    .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(on ? Color.saffron : .ink.opacity(0.17),lineWidth:on ? 2:1))
                    .overlay(alignment:.topTrailing) {
                        if on { Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.saffron).font(.system(size:14)).padding(7) }
                    }
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).keyboardShortcut(KeyEquivalent(Character("\(i+1)")),modifiers:[])
            }
        }
    }
    func goals(_ v:Voyage) -> some View {
        VStack(alignment:.leading,spacing:6) {
            heading(v.over ? "GOALS" : "UNLOCK GOALS")
            ForEach(Voyage.rewards,id:\.self) { t in
                let goal = v.goal(t)
                let done = v.earned(t)
                HStack(spacing:9) {
                    Islet(kind:t).frame(width:42,height:42)
                    VStack(alignment:.leading,spacing:2) {
                        Text(t.name).font(.system(size:15,weight:.bold,design:.serif))
                        Text(done ? "Unlocked" : goal.label).font(.system(size:12,weight:.medium)).foregroundStyle(Color.mutedInk)
                    }
                    Spacer(minLength:2)
                    if done {
                        Image(systemName:"checkmark.seal.fill").foregroundStyle(Color.tide).font(.system(size:20))
                    } else {
                        Text("\(goal.count)/\(goal.target)").font(.system(size:14,weight:.bold,design:.rounded)).foregroundStyle(Color.rust)
                    }
                }.frame(height:46)
            }
        }.padding(.horizontal,4)
    }
    func results(_ v:Voyage) -> some View {
        VStack(spacing:10) {
            Image(systemName:"trophy.fill").font(.system(size:32)).foregroundStyle(Color.rust)
            Text("Island complete").font(.system(size:21,weight:.bold,design:.serif))
            Text("\(v.score) points").font(.system(size:26,weight:.bold,design:.serif))
            Text("\(v.rings.count) surrounded · \(Voyage.rewards.filter(v.earned).count) unlocked").font(.system(size:13))
            Text(best.contains(v.log) ? "In your best six" : "Your best six stay in the album.")
                .font(.system(size:13,weight:.semibold)).multilineTextAlignment(.center)
            Button("Copy picture") { copy(v) }.buttonStyle(ChartButton(primary:true))
            if !copied.isEmpty { Text(copied).font(.system(size:12)) }
        }.frame(width:212,height:274).background(.white.opacity(0.45),in:RoundedRectangle(cornerRadius:14))
    }

    func top(_ title:String) -> some View {
        HStack {
            Text(title).font(.system(size:29,weight:.bold,design:.serif))
            Spacer()
            Button { copied = ""; page = "Play" } label: { Label("Back to island",systemImage:"arrow.left") }.buttonStyle(ChartButton())
        }
    }
    var guide: some View {
        VStack(alignment:.leading,spacing:15) {
            top("How to play")
            Text("Pick one of three tiles (keys 1–3), then click a gold hex next to land. The number shows your gain. Build for 24 turns to finish your island.")
            Text("Each placement earns 1 point plus the bonus below. Count only neighbors touching the new tile. Open sides include the map edge.")
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
                ForEach(Isle.allCases.dropLast(),id:\.self) { t in
                    HStack(spacing:12) {
                        Islet(kind:t).frame(width:52,height:52)
                        VStack(alignment:.leading,spacing:2) {
                            Text(t.name).font(.system(size:17,weight:.bold,design:.serif))
                            Text(t.rule).font(.system(size:14))
                        }
                        Spacer()
                    }.padding(6).background(.white.opacity(0.5),in:RoundedRectangle(cornerRadius:12))
                }
            }
            Label("Surround a tile on all six sides for 6 extra points and circling gulls.",systemImage:"bird.fill")
            Label("Storm clouds block spaces for one turn. Undo also rewinds the storm.",systemImage:"cloud.bolt.rain.fill")
            Label("Meet goals to add tiles to this game’s draws. Home is the red flag.",systemImage:"flag.fill")
        }.font(.system(size:15))
    }
    func newGame(_ v:Voyage) -> some View {
        VStack(spacing:18) {
            top("New game")
            ZStack {
                Sea()
                Islet(kind:.home).frame(width:222,height:222)
                SeaLife(time:0,roosts:[])
            }.frame(height:275).clipShape(RoundedRectangle(cornerRadius:17))
            Text("Where will you build?").font(.system(size:25,weight:.bold,design:.serif))
            Text("The daily seed changes at local midnight. Repeat a seed to replay its weather and draws with the same choices, or start a random island.")
                .frame(width:510).multilineTextAlignment(.center)
            HStack(spacing:16) {
                Button(today.title) { update(Voyage(.today())!) }.buttonStyle(ChartButton(primary:true))
                Button("Random island") { update(Voyage(.random())!) }.buttonStyle(ChartButton())
                if v.log.seed != today.seed {
                    Button("Replay \(String(v.log.seed))") { update(Voyage(seed:v.log.seed,daily:v.log.daily)) }.buttonStyle(ChartButton())
                }
            }
            Text("Starting a game replaces your current island. Your album stays safe.").foregroundStyle(Color.mutedInk)
        }.font(.system(size:15))
    }
    func waiting(_ failed:Bool) -> some View {
        VStack(spacing:20) {
            ZStack {
                Sea()
                Compass().frame(width:170,height:170)
            }.frame(height:350).clipShape(RoundedRectangle(cornerRadius:16))
            Text("Atoll Builder").font(.system(size:30,weight:.bold,design:.serif))
            Text(failed ? "Couldn’t read your island. Your saved game hasn’t been replaced." : "Preparing your island map").font(.system(size:16))
            if failed { Button("Try again") { model.load() }.buttonStyle(ChartButton(primary:true)) }
        }
    }

    func copy(_ v:Voyage) {
        guard let data = Harbor.picture(v) else { copied = "Picture unavailable"; return }
        Task {
            do { try await DM.copyImage(png:data); copied = "Picture copied" }
            catch { copied = "Copy failed" }
        }
    }
    func album(_ entries:[Logbook]) -> some View {
        VStack(spacing:15) {
            top("Island album")
            Text("Your six highest scores, one picture per seed.").frame(maxWidth:.infinity,alignment:.leading)
            if entries.isEmpty {
                ZStack {
                    Sea()
                    Islet(kind:.dock).frame(width:205,height:205)
                }.frame(height:372).clipShape(RoundedRectangle(cornerRadius:17))
                Text("Your first picture awaits").font(.system(size:23,weight:.bold,design:.serif))
                Text("Finish all 24 turns to save your island here.")
            } else {
                let chosen = entries[min(photo,entries.count-1)]
                if let v = Voyage(chosen) {
                    HStack(spacing:16) {
                        VStack {
                            Group {
                                if let bytes = c.isPreview ? Harbor.picture(v) : model.pictures[chosen.seed], let img = NSImage(data:bytes) {
                                    Image(nsImage:img).resizable()
                                } else if c.isPreview { Text("Picture unavailable") } else { Chart(game:v) }
                            }.frame(width:460,height:440).clipShape(RoundedRectangle(cornerRadius:16))
                            HStack {
                                Button("Copy picture") { copy(v) }.buttonStyle(ChartButton(primary:true))
                                Text(copied).font(.system(size:13))
                                Spacer()
                                Text("\(v.score) points").font(.system(size:21,weight:.bold,design:.serif))
                            }
                        }
                        VStack(spacing:10) {
                            ForEach(Array(entries.enumerated()),id:\.offset) { i,entry in
                                if let item = Voyage(entry) {
                                    Button { photo = i; copied = "" } label: {
                                        HStack {
                                            Miniature(game:item).frame(width:52,height:52).clipShape(RoundedRectangle(cornerRadius:8))
                                            VStack(alignment:.leading) {
                                                Text("\(item.score) points").font(.system(size:16,weight:.bold,design:.serif))
                                                Text(entry.title).font(.system(size:12))
                                            }
                                            Spacer(minLength:0)
                                        }.padding(8).background(.white.opacity(0.6),in:RoundedRectangle(cornerRadius:12))
                                            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(photo == i ? Color.tide : .clear,lineWidth:2))
                                    }.buttonStyle(.plain)
                                }
                            }
                            Spacer(minLength:0)
                        }.frame(height:484)
                    }
                }
            }
        }.font(.system(size:15))
    }
}
