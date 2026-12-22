import SwiftUI
import DockMagicKit

private func labelFont(_ size: CGFloat = 12) -> Font {
    .system(size:size,weight:.bold,design:.monospaced)
}
private func number(_ n: Int) -> String { n < 10 ? "0\(n)" : String(n) }

struct PlateButton: View {
    var title: String
    var symbol: String
    var active = false
    var action: () -> Void
    var body: some View {
        Button(action:action) {
            HStack(spacing:7) {
                Image(systemName:symbol)
                Text(title)
            }.font(.system(size:14,weight:.bold))
                .padding(.horizontal,13).frame(height:34)
                .foregroundStyle(active ? Ink.paper : Ink.night)
                .background(RoundedRectangle(cornerRadius:10).fill(active ? Ink.deep : .clear))
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(active ? Ink.deep : Ink.night.opacity(0.55),lineWidth:1.5))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct TitlePrint: View {
    var body: some View {
        HStack(spacing:10) {
            Canvas { g,_ in
                for i in 0..<3 {
                    let y = 12+Double(i)*5
                    g.outline(line([V(Double(i)*4,y),V(28,y)]),[Ink.deep,Ink.teal,Ink.amber][i],3)
                }
                let star = spark(V(33,17),16)
                g.outline(star,Ink.night,2)
                g.fillInk(star,Ink.gold)
            }.frame(width:49,height:34)
            Text("ORBIT SLING")
                .font(.system(size:25,weight:.black).width(.expanded).italic())
                .tracking(-0.7)
        }
    }
}

enum Page { case game, map, instructions }

struct Console: View {
    let c: PopupContext
    @ObservedObject private var log = Logbook.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var page = Page.game
    @State private var aim: V?
    @State private var run: Run?
    @State private var hint: String?

    var pull: V? {
        c.isPreview && c.previewExample == "Aiming" ? V.polar(-39 * .pi/180,255) : aim
    }
    var game: Campaign { c.isPreview ? sampleGame(c.previewExample) : log.saved }
    var level: Stage { Stage.all[game.index] }
    var record: Record { game.current }
    var activePage: Page {
        if c.isPreview && c.previewExample == "Level map" { return .map }
        if c.isPreview && c.previewExample == "How to play" { return .instructions }
        return page
    }
    var activeRun: Run? {
        if c.isPreview && c.previewExample == "In flight" {
            return Run(path:Flight(level,V.polar(-48 * .pi/180,288)),collected:0)
        }
        return run
    }
    var prior: Flight? { record.velocity.map { Flight(level,$0) } }
    var cleared: Bool { record.cleared && activeRun == nil }
    var final: Bool { game.index == Stage.all.count-1 }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                TitlePrint()
                Spacer()
                PlateButton(title:activePage == .instructions ? "Back" : "How to play",symbol:activePage == .instructions ? "arrow.left" : "questionmark.circle",active:activePage == .instructions) {
                    change(activePage == .instructions ? .game : .instructions)
                }
                PlateButton(title:activePage == .map ? "Back" : "Level map",symbol:activePage == .map ? "arrow.left" : "square.grid.2x2.fill",active:activePage == .map) {
                    change(activePage == .map ? .game : .map)
                }
            }.frame(height:63).disabled(run != nil)
            switch activePage {
            case .game:
                Field(c:c,index:game.index,record:record,last:prior,run:activeRun,aim:pull)
                    .contentShape(Rectangle())
                    .gesture(drag)
                telemetry
                message
            case .map:
                Chart(game:game,select:select)
            case .instructions:
                Manual()
            }
            Spacer(minLength:0)
        }
        .frame(width:650,height:520,alignment:.top)
        .frame(width:682,height:520)
        .foregroundStyle(Ink.night)
        .background(Ink.paper)
        .task { if !c.isPreview { await log.load() } }
        .task(id:run?.start) {
            guard let flight = run else { return }
            do {
                try await Task.sleep(for:.seconds(flight.duration))
                if run?.start == flight.start { run = nil }
            } catch { }
        }
        .onDisappear { run = nil; aim = nil }
    }

    var telemetry: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:3) {
                Text("LEVEL \(number(game.index+1)) / 15").tracking(1.1).font(labelFont()).foregroundStyle(Ink.deep)
                Text(level.title).font(.system(size:21,weight:.heavy,design:.rounded))
            }.frame(width:220,alignment:.leading)
            Rectangle().fill(Ink.deep.opacity(0.27)).frame(width:1,height:33)
            Spacer()
            stat("LAUNCHES",String(record.attempts + (c.isPreview && activeRun != nil ? 1 : 0)),icon:"paperplane.fill")
            Spacer()
            if let flight = activeRun {
                DMAnimation(c,fps:8) { _ in
                    let n = c.isPreview ? Int(0.75*Double(flight.path.last)) : flight.frame(Date())
                    let count = (flight.collected | flight.path.dust(at:n)).nonzeroBitCount
                    stat("STARDUST","\(count) / 3",icon:"sparkle")
                }.frame(width:95,height:49)
            } else {
                stat("STARDUST","\(record.dust.nonzeroBitCount) / 3",icon:"sparkle")
                    .frame(width:95)
            }
            Spacer()
            PlateButton(title:cleared ? "Replay" : "Restart",symbol:"arrow.counterclockwise") {
                var next = game
                next.current.restart()
                log.write(next)
                change(.game)
            }.disabled(run != nil)
        }.frame(height:62)
    }
    func stat(_ label: String,_ value: String,icon: String) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(label).tracking(1).font(labelFont()).foregroundStyle(Ink.deep)
            HStack(spacing:7) {
                Image(systemName:icon).font(.system(size:16,weight:.bold)).foregroundStyle(Ink.deep)
                Text(value).monospacedDigit()
            }.font(.system(size:20,weight:.heavy,design:.rounded))
        }
    }
    var message: some View {
        HStack(spacing:10) {
            if log.issue && !c.isPreview {
                Text(log.ready ? "Progress could not be saved." : "Could not read your progress.")
                Spacer()
                Button("Retry") {
                    if log.ready { log.write(game) } else { Task { await log.load() } }
                }.buttonStyle(.plain)
            } else if cleared {
                Rating(count:Record.rating(record.attempts),size:19)
                Text(final ? "All 15 levels cleared!" : "Gate reached!")
                Spacer()
                Button { if final { change(.map) } else { select(game.index+1) } } label: {
                    HStack {
                        Text(final ? "Level map" : "Next level")
                        Image(systemName:"arrow.right")
                    }.padding(.horizontal,12).frame(height:27)
                        .background(Ink.gold,in:RoundedRectangle(cornerRadius:7))
                        .foregroundStyle(Ink.night)
                }.buttonStyle(.plain)
            } else {
                Image(systemName:activeRun != nil ? "wind" : pull == nil ? "hand.draw.fill" : "scope")
                    .foregroundStyle(Ink.gold)
                Text(instruction)
                Spacer(minLength:0)
                if let aim = pull {
                    Text("Power \(Int((aim.length/3.6).rounded()))%").font(labelFont(14)).foregroundStyle(Ink.gold)
                } else if record.stars > 0 {
                    Text("Best")
                    Rating(count:record.stars,size:14)
                }
            }
        }
        .font(.system(size:14,weight:.semibold,design:.rounded))
        .padding(.horizontal,14)
        .frame(width:650,height:35)
        .foregroundStyle(Ink.paper)
        .background(Ink.dark,in:RoundedRectangle(cornerRadius:10))
    }

    var instruction: String {
        if c.previewState == .loading || (!c.isPreview && !log.ready) { return "Opening your flight log…" }
        if activeRun != nil { return "Probe in flight" }
        if pull != nil { return "Release to launch. Move back to where you started to cancel." }
        if let hint { return hint }
        if let previous = prior {
            switch previous.result {
            case .impact: return "Surface hit. Drag back from the pad to try a wider arc."
            case .timeout: return "Orbit timed out. Try a stronger pull."
            default: return level.holes.isEmpty ? "Missed the gate. Adjust your pull and try again." : "Try again. Pass through a spiral before reaching the gate."
            }
        }
        if !level.holes.isEmpty { return "Enter a spiral to activate the gate. Your heading stays the same." }
        if game.index >= 5 { return "Coral moons push you away. Skim past one to bend your path." }
        return "Drag back from the pad to aim. Release to fly toward the gold gate."
    }

    func change(_ newPage: Page) {
        page = newPage
        hint = nil
        aim = nil
    }
    func select(_ index: Int) {
        var next = game
        next.select(index)
        log.write(next)
        change(.game)
    }
    func velocity(_ event: DragGesture.Value) -> V? {
        let p = event.startLocation
        guard (level.start - V(p.x,p.y)).length < 36 else { return nil }
        return V.launch(V(event.translation.width,event.translation.height))
    }
    var drag: some Gesture {
        DragGesture(minimumDistance:0,coordinateSpace:.local)
            .onChanged { event in
                guard run == nil, !record.cleared, log.ready else { return }
                aim = velocity(event)
                hint = nil
            }
            .onEnded { event in
                defer { aim = nil }
                guard run == nil, !record.cleared, log.ready else { return }
                guard let v = velocity(event) else {
                    hint = "Start on the probe and pull back to aim."
                    return
                }
                let path = Flight(level,v)
                if !reduced { run = Run(path:path,collected:record.dust) }
                var next = game
                next.current.finish(path,velocity:v)
                log.write(next)
            }
    }
}

struct Rating: View {
    let count: Int
    let size: CGFloat
    var body: some View {
        HStack(spacing:4) {
            ForEach(0..<3,id:\.self) { i in
                Image(systemName:i<count ? "star.fill" : "star")
                    .font(.system(size:size,weight:.bold))
                    .foregroundStyle(i<count ? Ink.gold : Ink.paper.opacity(0.47))
            }
        }.accessibilityLabel("\(count) stars")
    }
}

struct Chart: View {
    let game: Campaign
    let select: (Int)->Void
    func position(_ i: Int) -> V {
        let row = i/5
        let col = row == 1 ? 4-i%5 : i%5
        return V(79+123*Double(col),111+119*Double(row))
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:15).fill(Ink.night)
            HStack {
                Text("Level map").font(.system(size:23,weight:.black,design:.rounded))
                Spacer()
                Image(systemName:"star.fill").foregroundStyle(Ink.gold)
                Text("\(game.records.map(\.stars).reduce(0,+)) / 45")
                Image(systemName:"sparkle").foregroundStyle(Ink.sea).padding(.leading,12)
                Text("\(game.records.map { $0.dust.nonzeroBitCount }.reduce(0,+)) / 45")
            }.font(labelFont(15)).padding(.horizontal,26).frame(height:59)
                .frame(maxHeight:.infinity,alignment:.top)
            Canvas { g,_ in
                for i in 0..<14 {
                    let a = position(i), b = position(i+1)
                    let gap = (b-a)*0.393
                    g.stroke(line([a+gap,b-gap]),with:.color(i < game.unlocked ? Ink.gold : Ink.sea.opacity(0.5)),style:StrokeStyle(lineWidth:2,dash:[4,3]))
                }
            }
            ForEach(0..<15,id:\.self) { i in
                let current = game.index == i
                let locked = i > game.unlocked
                Button { select(i) } label: {
                    VStack(spacing:5) {
                        HStack(spacing:4) {
                            if locked { Image(systemName:"lock.fill").font(.system(size:12)) }
                            Text(number(i+1)).font(.system(size:20,weight:.black,design:.rounded))
                        }
                        Text(Stage.all[i].title).font(.system(size:12,weight:.bold,design:.rounded))
                        if !locked {
                            HStack(spacing:5) {
                                Rating(count:game.records[i].stars,size:11)
                                Text("\(game.records[i].dust.nonzeroBitCount)").font(labelFont(12))
                                Image(systemName:"sparkle").font(.system(size:11)).foregroundStyle(Ink.sea)
                            }
                        }
                    }.frame(width:102,height:86)
                        .foregroundStyle(locked ? Ink.paper.opacity(0.67) : Ink.paper)
                        .background(current ? Ink.deep : Ink.dark,in:RoundedRectangle(cornerRadius:14))
                        .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(current ? Ink.gold : Ink.sea.opacity(locked ? 0.25 : 0.8),lineWidth:current ? 2.5 : 1))
                }.buttonStyle(.plain).allowsHitTesting(!locked).accessibilityHidden(locked).position(position(i).point)
            }
            Text("Clear a level to unlock the next. Replay any open level to improve your stars.")
                .font(.system(size:14,weight:.medium)).frame(maxHeight:.infinity,alignment:.bottom).padding(.bottom,17)
        }.frame(width:650,height:441).foregroundStyle(Ink.paper)
    }
}

struct Manual: View {
    let rows = [
        ("Launch","Drag back from the probe. Pull farther for more power. The dots show the start of your flight. Release to launch."),
        ("Gravity","Striped planets pull you in. Coral moons push you away. Avoid hitting either surface."),
        ("Stardust","Fly through gold sparks to collect them. Keep them even if you miss the gate or restart."),
        ("Wormholes","From level 11, enter a spiral to activate the gate. You’ll leave the other spiral at the same speed and heading."),
        ("Gold gate","Reach the ring in one launch for three stars, two for two stars, or more for one. Restart resets your launch count.")
    ]
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            Text("How to play").font(.system(size:23,weight:.black,design:.rounded)).padding(.bottom,6)
            ForEach(rows.indices,id:\.self) { i in
                HStack(spacing:14) {
                    Canvas { g,_ in
                        let p = V(38,34)
                        switch i {
                        case 0: g.pad(p,-0.5); g.ship(p,-0.5,parked:true)
                        case 1: g.planet(Planet(38,34,19))
                        case 2: g.dust(p)
                        case 3: g.portal(p,20,0,hole:true)
                        default: g.portal(p,18,0)
                        }
                    }.frame(width:76,height:68)
                    VStack(alignment:.leading,spacing:2) {
                        Text(rows[i].0).font(.system(size:16,weight:.bold)).foregroundStyle(Ink.gold)
                        Text(rows[i].1).font(.system(size:14,weight:.medium)).lineSpacing(1)
                    }
                }.frame(height:75)
            }
        }.padding(.horizontal,25).frame(width:650,height:441,alignment:.leading)
            .foregroundStyle(Ink.paper).background(Ink.night,in:RoundedRectangle(cornerRadius:15))
    }
}
