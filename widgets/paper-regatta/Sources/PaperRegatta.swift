import DockMagicKit
import SwiftUI

struct PaperRegatta: DockWidget {
    let id = "paper-regatta"
    let name = "Paper Regatta"
    let symbol = "sailboat.fill"
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred:CGSize(width:468,height:610),min:CGSize(width:436,height:536),max:CGSize(width:560,height:700))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Racing","Finish"] }
    func tile(_ c:TileContext)->some View { RegattaTile(c:c) }
    func popup(_ c:PopupContext)->some View { RaceView(c:c) }
}

struct RegattaTile:View {
    let c:TileContext
    @ObservedObject var model = Records.shared
    var body:some View {
        let wins = c.isPreview ? (c.previewState == .empty ? 0 : 3) : model.book.wins
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let size = full ? max(17.0,min(24.0,c.size.height*0.26)) : 13.0
        let narrow = c.size.width < 36
        let unknown = (!c.isPreview && !model.ready) || c.previewState == .loading || c.previewState == .failed
        VStack(spacing:0) {
            DMAnimation(c,fps:8) { t in
                Canvas { g,s in
                    let width = min(s.width*0.81,s.height*1.15)
                    g.boat(s.width/2,s.height/2,width,0,t,0,true)
                }
            }
            if !tiny {
                HStack(spacing:narrow ? 0 : 2) {
                    if unknown || wins < 10 || c.size.width >= size*3.0 {
                        Image(systemName:"trophy.fill").font(.system(size:full ? size*0.76 : 10)).foregroundStyle(Color.yellow)
                    }
                    if unknown {
                        Image(systemName:"water.waves").font(.system(size:11))
                    } else {
                        Text(wins>99 ? "99+" : String(wins)).minimumScaleFactor(0.8).font(.system(size:size,weight:.bold,design:.rounded))
                    }
                }.foregroundStyle(.white).padding(.horizontal,narrow ? 1 : 3).background(ink,in:Capsule())
            }
        }.padding(.vertical,max(0,c.size.height*0.17-10)).task { if !c.isPreview { await model.load() } }
    }
}

struct RaceView:View {
    let c: PopupContext
    @ObservedObject var model = Records.shared
    @State var play = Race()
    @State var last:Double?
    @FocusState var focused:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    let names = ["Willow Run","Lily Bend","Blue Falls"]
    let places = ["None","1st","2nd","3rd"]
    var race: Race {
        if c.previewExample == "Racing" { return Race(course:1,running:true,time:5.9,distance:570,lane:-0.2,target:-0.2,boost:64) }
        if c.previewExample == "Finish" { return Race(time:14.32,distance:1650) }
        return play
    }
    var book: Logbook {
        if !c.isPreview { return model.book }
        if c.previewState == .empty { return Logbook() }
        return Logbook(wins:3,best:[14.32,19.12,0],place:[1,2,0])
    }
    var failure:Bool { c.isPreview ? c.previewState == .failed : model.error }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !model.ready && !failure }
    func seconds(_ d:Double)->String { String(format:"%.2f s",d) }
    func action() {
        focused = true
        guard !loading else { return }
        if failure {
            if model.ready { model.persist() } else { Task { await model.load() } }
        } else if play.running {
            play.puff()
        } else {
            last = nil
            play = Race(course:play.course,running:true)
            play.stepped = reduced
            play.puff()
        }
    }
    func tick(_ now:Double) {
        guard play.running && !c.isPreview else { return }
        if let last { play.advance(now-last) }
        last = now
        if play.finished { model.save(play) }
    }
    var hint:String {
        if failure { return model.ready ? "Results couldn’t be saved." : "Couldn’t open your results." }
        if loading { return "Opening your race log…" }
        if race.finished { return "Finished in \(places[race.rank]) place  ·  \(seconds(race.time))" }
        if race.running {
            if race.time-race.lastHit < 0.62 { return "Lily pad! Slowed down" }
            if !race.charged { return race.quality + "  ·  Catching breath" }
            return "Puff in the green  ·  Arrow keys to steer"
        }
        return "You’re coral. Puff in the green and dodge lily pads."
    }
    @ViewBuilder func courseButton(_ i:Int)->some View {
        let selected = race.course == i
        Button {
            play = Race(course:i)
            focused = true
        } label: {
            Text(names[i]).font(.system(size:14,weight:.semibold,design:.serif))
                .frame(maxWidth:.infinity).frame(height:32)
                .foregroundStyle(selected ? paper : ink)
                .background(selected ? ink : ink.opacity(0.07),in:RoundedRectangle(cornerRadius:7))
        }.buttonStyle(.plain).disabled(race.running && !selected || loading || failure)
        .allowsHitTesting(!race.running)
    }
    var status:some View {
        let i = race.course
        let unknown = loading || (failure && !model.ready)
        let best = unknown || book.best[i]==0 ? "No time" : seconds(book.best[i])
        let place = unknown || book.place[i]==0 ? "No races" : places[book.place[i]]
        return HStack {
            Text(unknown ? "Last place unavailable" : race.running ? "Place  \(places[race.rank])" : "Last  \(place)")
            Spacer()
            if race.running { Text(seconds(race.time)).foregroundStyle(red) }
            Spacer()
            Text(unknown ? "Best time unavailable" : "Best  \(best)")
        }.font(.system(size:13,weight:.semibold,design:.rounded)).monospacedDigit()
    }
    var gauge:some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack {
                Capsule().fill(Color(rgb:0xe3d9bf)).frame(height:9)
                Capsule().fill(Color(rgb:0x429475)).frame(width:width*0.24,height:12)
                ForEach([-1.0,1.0],id:\.self) { sign in
                    ForEach(1..<5) { i in
                        Rectangle().fill(ink.opacity(0.4)).frame(width:1.5,height:6)
                            .offset(x:sign*Double(i)*width*0.092+sign*width*0.08)
                    }
                }
                RoundedRectangle(cornerRadius:3).fill(ink).frame(width:7,height:23)
                    .overlay(RoundedRectangle(cornerRadius:3).stroke(paper,lineWidth:1.5))
                    .offset(x:(width-10)*(race.running ? race.needle : 0)/2)
            }.frame(height:24)
        }.frame(height:24).padding(.horizontal,12)
    }
    func steerButton(_ sign:Double)->some View {
        Button {
            play.steer(sign)
            focused = true
        } label: {
            Label(sign<0 ? "Left" : "Right",systemImage:sign<0 ? "arrow.left" : "arrow.right")
                .frame(width:86,height:40).background(ink.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
        }.buttonStyle(.plain).disabled(!race.running)
    }
    var controls:some View {
        let title = failure ? "Retry" : loading ? "Getting ready" : race.running ? "Puff" : race.finished ? "Race again" : "Start race"
        return HStack(spacing:10) {
            steerButton(-1)
            Button(action:action) {
                HStack(spacing:8) {
                    Image(systemName:"wind")
                    Text(title)
                    if !loading && !failure {
                        Text("Space").font(.system(size:11,weight:.bold)).padding(3)
                            .overlay(RoundedRectangle(cornerRadius:4).stroke(paper.opacity(0.6)))
                    }
                }.frame(maxWidth:.infinity).frame(height:40)
                    .foregroundStyle(paper).background(race.charged ? red : ink,in:RoundedRectangle(cornerRadius:9))
            }.buttonStyle(.plain)
            steerButton(1)
        }.font(.system(size:14,weight:.bold,design:.rounded))
    }
    @ViewBuilder var scene:some View {
        if reduced && race.running {
            TimelineView(.periodic(from:.now,by:1)) { stamp in
                Stream(race:race,t:0).onChange(of:stamp.date) { _,date in tick(date.timeIntervalSinceReferenceDate) }
            }
        } else {
            DMAnimation(c,fps:race.running ? 24 : 8) { t in
                Stream(race:race,t:t).onChange(of:t) { _,value in tick(value) }
            }
        }
    }
    var body:some View {
        VStack(spacing:10) {
            HStack {
                Text("Paper Regatta").font(.system(size:27,weight:.bold,design:.serif)).italic()
                Spacer()
                if !loading && (!failure || model.ready) {
                    Image(systemName:"trophy.fill").foregroundStyle(Color(rgb:0xb67410))
                    Text("\(book.wins) \(book.wins == 1 ? "win" : "wins")").font(.system(size:14,weight:.bold))
                }
            }
            HStack(spacing:6) { ForEach(0..<3) { i in courseButton(i) } }
            status
            scene.contentShape(Rectangle()).onTapGesture { action() }
            Text(hint).font(.system(size:race.finished ? 17 : 13,weight:.semibold,design:.rounded))
                .foregroundStyle(race.finished || failure ? red : ink)
            gauge
            controls
        }.padding(16).foregroundStyle(ink).background(paper)
        .focusable().focusEffectDisabled().focused($focused)
        .onKeyPress(phases:.down) { key in
            guard !key.modifiers.contains(.command) else { return .ignored }
            switch key.key {
            case .space: action()
            case .leftArrow: play.steer(-1)
            case .rightArrow: play.steer(1)
            default: return .ignored
            }
            return .handled
        }
        .onAppear { focused = true }
        .task {
            guard !c.isPreview else { return }
            await model.load()
            if !play.running { play.course = model.book.course }
        }
    }
}
