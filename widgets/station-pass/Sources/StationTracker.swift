import DockMagicKit
import SwiftUI

struct StationTracker: DockWidget {
    let id = "station-tracker"
    let name = "Station Tracker"
    let symbol = "globe"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred:CGSize(width:430,height:560),min:CGSize(width:390,height:515),max:CGSize(width:500,height:630))
    }
    var refreshInterval: TimeInterval? { 30 }
    var previewStates: [PreviewState] { [.loading,.empty,.failed] }
    var previewExamples: [String] { ["Close pass","City search","Last reading","Sunlight"] }
    func tile(_ c:TileContext) -> some View { StationTrackerTile(c:c) }
    func popup(_ c:PopupContext) -> some View { StationTrackerPopup(c:c) }
}

struct Display {
    let track:Track?
    let home:City?
    let issue:String?
    let now:Int
    var old:Bool { (issue != nil && issue != "Place unavailable") || track?.isOld(now) == true }
    var distance:Double? {
        guard let home,let track else {return nil}
        return home.point.distance(track.latest.point)
    }
    var near:Bool { !old && (distance ?? .infinity) <= 1000 }
    var focus:PointLL {
        let p=track?.latest.point ?? PointLL(17,124)
        return PointLL(p.lat*0.68,p.lon-18)
    }
    init(_ model:Monitor,_ preview:Bool,_ state:PreviewState?,_ example:String?,_ clock:Int) {
        if preview {
            if example=="Sunlight" {
                var sample=Track.example
                sample.fixes=[Fix(id:25544,latitude:37.77,longitude:-122.42,altitude:418,velocity:27590,visibility:"daylight",timestamp:Track.sampleTime,units:"kilometers")]
                sample.code="US"
                track=sample
            } else {
                track = state == .empty || state == .loading || state == .failed ? nil : .example
            }
            issue = state == .failed || example=="Last reading" ? "Offline":nil
            home = state == .empty || example=="City search" ? nil : example=="Close pass" ?
                City(name:"Manila, PH",point:PointLL(14.6,120.98)) : City(name:"Tokyo, JP",point:PointLL(35.68,139.69))
            now=Track.sampleTime+(example=="Last reading" ? 570:12)
        } else {
            track=model.state.track
            issue=model.failure
            home=model.state.home
            now=clock
        }
    }
}

struct StationTrackerTile:View {
    let c:TileContext
    @ObservedObject var model=Monitor.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            face(Display(model,c.isPreview,c.previewState,c.previewExample,Int(time.date.timeIntervalSince1970)))
        }
        .task { if !c.isPreview { await model.start() } }
        .onChange(of:c.isPopupOpen) { _,v in if !c.isPreview {model.open=v} }
    }
    func face(_ d:Display) -> some View {
        let h=c.size.height, w=c.size.width, side=min(w,h)
        let tiny=c.tier == .glyph || side<31
        let label=c.tier == .full && h>=51 && w>=47
        let font=min(h*0.18,w*0.194,16)
        let sphere=min(w-5,h-(label ? font+10:5))
        let box=RoundedRectangle(cornerRadius:side*0.24,style:.continuous)
        let title=d.old ? (d.track == nil ? "No data":"Stale"):d.track?.short ?? "ISS"
        let marker=tiny ? side*0.74 : sphere*0.42
        let lens=Lens(d.focus,CGSize(width:sphere,height:sphere),small:true)
        let pos=d.track.flatMap {lens.project(Vector($0.latest.point))} ?? lens.center
        return ZStack {
            box.fill(c.isPressed ? beam.opacity(0.34):ink)
            box.strokeBorder(beam.opacity(c.isHovered || c.isPopupOpen ? 0.96:0.36),lineWidth:c.isPopupOpen ? 2:1)
            VStack(spacing:0) {
                ZStack {
                    if !tiny {Globe(focus:d.focus,small:true)}
                    if d.track != nil {
                        DMAnimation(c,fps:6) { t in Pulse(t:t,stale:d.old) }
                        .frame(width:marker,height:marker)
                        .offset(x:tiny ? 0:pos.x-sphere/2,y:tiny ? 0:pos.y-sphere/2)
                    } else {
                        Image(systemName:d.issue == nil ? "circle.dotted":"exclamationmark.circle.fill")
                            .font(.system(size:sphere*(tiny ? 0.62:0.4))).foregroundStyle(d.issue == nil ? ice:amber)
                            .background(ink,in:Circle())
                    }
                }.frame(width:sphere,height:sphere)
                if label {
                    Text(title).font(.system(size:font,weight:.semibold,design:.rounded))
                        .foregroundStyle(d.old ? amber:ice).lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width:w-10,height:font*1.18)
                }
            }
        }
        .padding(1.5)
        .scaleEffect(c.isPressed ? 0.92:1)
        .tileValue(d.old ? "Last reading, \(d.track?.title ?? "no signal")":d.track?.title ?? "Connecting")
    }
}

struct StationSign: View {
    var body:some View {
        Canvas { g,s in
            g.translateBy(x:s.width/2,y:s.height/2)
            g.rotate(by:.degrees(-27))
            g.stroke(line(CGPoint(x:-14,y:0),CGPoint(x:14,y:0)),with:.color(ice),lineWidth:2)
            for x in [-13.0,-8,5,10] {
                for y in [-8.0,1] {
                    g.fill(Path(CGRect(x:x,y:y,width:3.4,height:7)),with:.color(beam))
                }
            }
            g.fill(Path(roundedRect:CGRect(x:-2,y:-5,width:4,height:10),cornerRadius:1),with:.color(ice))
            g.stroke(line(CGPoint(x:0,y:-9),CGPoint(x:0,y:9)),with:.color(ice),lineWidth:1)
        }.frame(width:34,height:34)
    }
}

struct StationTrackerPopup:View {
    let c:PopupContext
    @ObservedObject var model=Monitor.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotation = GlobeRotation()
    private var manual: PointLL? { rotation.manual }
    private var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }
    @FocusState private var typing:Bool
    var query:String { c.isPreview ? (c.previewExample=="City search" ? "San":"") : model.state.draft }
    var editing:Bool { c.isPreview ? c.previewExample=="City search":model.state.editing }
    var body:some View {
        TimelineView(.periodic(from:.now,by:5)) { time in
            panel(Display(model,c.isPreview,c.previewState,c.previewExample,Int(time.date.timeIntervalSince1970)))
        }
        .onAppear { if !c.isPreview { model.open=true } }
        .onDisappear {
            rotation = GlobeRotation()
            if !c.isPreview { model.open=false }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced { rotation.stop(at: uptime) }
        }
        .task { if !c.isPreview { await model.start() } }
        .preferredColorScheme(.dark)
        .environment(\.locale,Locale(identifier:"en_US"))
    }

    func panel(_ d:Display) -> some View {
        VStack(spacing:0) {
            HStack(spacing:9) {
                StationSign()
                Text("Station Tracker").font(.system(size:19,weight:.semibold,design:.rounded))
                Spacer(minLength:4)
                status(d)
            }.frame(height:38).padding(.bottom,10)
            radar(d)
            HStack(spacing:8) {
                VStack(alignment:.leading,spacing:3) {
                    Text(d.track?.title ?? (d.issue == nil ? "Locating station":"No position yet"))
                        .font(.system(size:21,weight:.semibold,design:.rounded))
                        .minimumScaleFactor(0.62)
                    Text(d.track?.latest.point.label ?? "Awaiting first reading")
                        .font(mono(12)).foregroundStyle(dim)
                }
                Spacer(minLength:2)
                Button {
                    if d.issue != nil && manual == nil {Task {await model.refresh(force:true)}}
                    else { rotation = GlobeRotation() }
                } label: {
                    Label(d.issue != nil && manual == nil ? "Retry":manual == nil ? "Following":"Recenter",
                          systemImage:d.issue != nil && manual == nil ? "arrow.clockwise":manual == nil ? "scope":"location.viewfinder")
                        .font(mono(12,.semibold)).foregroundStyle(beam)
                        .frame(width:108,height:32)
                        .background(beam.opacity(0.08),in:Capsule())
                        .overlay(Capsule().strokeBorder(beam.opacity(0.35)))
                }.buttonStyle(.plain).disabled(manual == nil && (d.issue == nil || model.busy))
            }.frame(height:64)
            rule
            HStack(spacing:0) {
                metric("SPEED",d.track.map {format($0.latest.velocity)} ?? "—","km/h")
                divider
                metric("ALTITUDE",d.track.map {String(Int($0.latest.altitude.rounded()))} ?? "—","km")
                divider
                metric("LIGHT",d.track?.latest.light ?? "—","")
            }.frame(height:73)
            rule
            homePanel(d).frame(height:72,alignment:.bottom)
        }
        .lineLimit(1).foregroundStyle(ice)
        .padding(.horizontal,18).padding(.vertical,16)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(ink)
    }
    var rule:some View { Rectangle().fill(beam.opacity(0.20)).frame(height:1) }
    var divider:some View { Rectangle().fill(beam.opacity(0.20)).frame(width:1,height:35) }
    func format(_ value:Double) -> String {
        Int(value.rounded()).formatted(.number.locale(Locale(identifier:"en_US")))
    }
    func status(_ d:Display) -> some View {
        let stale=d.old || d.issue != nil
        let text=d.track.map { (stale ? "LAST  ":"") + $0.ageLabel(d.now) } ?? (d.issue == nil ? "Connecting":"No signal")
        return HStack(spacing:6) {
            Circle().fill(stale ? amber:beam).frame(width:6,height:6)
            Text(text).font(mono(11,.semibold)).minimumScaleFactor(0.85)
        }.foregroundStyle(stale ? amber:beam).padding(.horizontal,9).padding(.vertical,6)
            .background((stale ? amber:beam).opacity(0.09),in:Capsule())
    }
    func metric(_ name:String,_ value:String,_ unit:String) -> some View {
        VStack(spacing:5) {
            Text(name).font(mono(11,.semibold)).tracking(1.2).foregroundStyle(dim)
            HStack(alignment:.lastTextBaseline,spacing:4) {
                if value=="Sunlight" || value=="Shadow" {
                    Image(systemName:value=="Sunlight" ? "sun.max.fill":"moon.fill")
                        .font(.system(size:13)).foregroundStyle(value=="Sunlight" ? amber:beam)
                }
                Text(value).font(mono(unit.isEmpty ? 17:19,.semibold))
                if !unit.isEmpty {Text(unit).font(mono(11)).foregroundStyle(dim)}
            }.minimumScaleFactor(0.8)
        }.frame(maxWidth:.infinity)
    }
    private func scene(_ d:Display, focus:PointLL, size:CGSize) -> some View {
        ZStack {
            Globe(focus:focus,track:d.track,home:d.home,age:d.track?.age(d.now) ?? 0)
            if let fix=d.track?.latest, let pt=Lens(focus,size).project(Vector(fix.point)) {
                DMAnimation(c,fps:8) { t in Pulse(t:t,near:d.near,stale:d.old) }
                    .frame(width:32,height:32).position(pt)
            }
        }
    }
    func radar(_ d:Display) -> some View {
        GeometryReader { geo in
            let size=geo.size
            let focus=manual ?? d.focus
            let radius=Lens(focus,size).radius
            ZStack {
                if let coast = rotation.coast, !reduceMotion {
                    DMAnimation(c, fps: 30) { _ in
                        let now = uptime
                        scene(d, focus: coast.position(at: now), size: size)
                            .onChange(of: now >= coast.end, initial: true) { _, done in
                                if done && rotation.coast?.started == coast.started {
                                    rotation.stop(at: coast.end)
                                }
                            }
                    }
                } else {
                    scene(d, focus: focus, size: size)
                }
                if d.track == nil {
                    Text(d.issue ?? "Acquiring signal…").font(mono(13)).foregroundStyle(d.issue == nil ? beam:amber)
                        .padding(10).background(ink,in:Capsule())
                }
            }
            .background(RadialGradient(colors:[beam.opacity(0.095),ink],center:.center,startRadius:30,endRadius:size.width*0.65))
            .overlay(alignment:.bottomLeading) {
                Text(d.track == nil ? "Drag to spin":d.issue ?? "Drag to spin").font(mono(11)).foregroundStyle(d.issue == nil || d.track == nil ? dim:amber)
                    .padding(4).background(ink.opacity(0.84),in:RoundedRectangle(cornerRadius:4)).padding(6)
            }
            .overlay {
                Canvas { g,s in
                    for x in [1.0,s.width-1] {
                        for y in [1.0,s.height-1] {
                            var p=Path()
                            p.move(to:CGPoint(x:x+(x>1 ? -13:13),y:y))
                            p.addLine(to:CGPoint(x:x,y:y))
                            p.addLine(to:CGPoint(x:x,y:y+(y>1 ? -13:13)))
                            g.stroke(p,with:.color(beam.opacity(0.65)),lineWidth:1.4)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { drag in
                rotation.drag(from:d.focus, by:drag.translation, radius:radius, at:uptime)
            }.onEnded { drag in
                let now = uptime
                rotation.drag(from:d.focus, by:drag.translation, radius:radius, at:now)
                rotation.release(velocity:drag.velocity, radius:radius, at:now, reduceMotion:reduceMotion)
            })
        }
    }
    func choose(_ city:City?) {
        model.state.home=city
        model.state.editing=false
        model.state.draft=""
        typing=false
        model.save()
    }
    func homePanel(_ d:Display) -> some View {
        let results=City.search(query)
        let searching=(editing || d.home == nil) && !query.isEmpty
        return Group {
            if let city=d.home,!editing {
                HStack(spacing:10) {
                    Image(systemName:d.near ? "sparkles":"diamond")
                        .foregroundStyle(amber).font(.system(size:17,weight:.bold))
                    VStack(alignment:.leading,spacing:4) {
                        Text(model.saveIssue ? "NOT SAVED":d.near ? "CLOSE PASS!":"HOME CITY")
                            .font(mono(11,.bold)).tracking(1).foregroundStyle(d.near ? amber:dim)
                        Text(city.name).font(.system(size:15,weight:.semibold)).minimumScaleFactor(0.7)
                    }
                    Spacer(minLength:0)
                    if let distance=d.distance {
                        VStack(alignment:.trailing,spacing:3) {
                            Text(format(distance)+" km").font(mono(17,.semibold)).foregroundStyle(d.near ? amber:beam)
                            Text("ground distance").font(mono(11)).foregroundStyle(dim)
                        }
                    }
                    Button {
                        model.state.editing=true; model.save(); typing=true
                    } label: {
                        Image(systemName:"pencil").frame(width:30,height:30).background(beam.opacity(0.1),in:Circle())
                    }.buttonStyle(.plain).accessibilityLabel("Edit home city")
                }.padding(.horizontal,12).frame(height:60)
                    .background((d.near ? amber:beam).opacity(d.near ? 0.14:0.065),in:RoundedRectangle(cornerRadius:11))
            } else {
                HStack(spacing:10) {
                    Image(systemName:"magnifyingglass").foregroundStyle(beam)
                    TextField("",text:Binding(get:{query},set:{model.state.draft=String($0.prefix(80)); model.save()}),
                              prompt:Text(d.home == nil ? "Home city or latitude, longitude":"City or coordinates").foregroundColor(dim))
                        .textFieldStyle(.plain).font(.system(size:14)).focused($typing)
                        .disabled(!model.ready && !c.isPreview)
                        .onSubmit { if let first=results.first {choose(first)} }
                    if d.home != nil {
                        Button("Clear") {choose(nil)}.buttonStyle(.plain).foregroundStyle(amber)
                        Button("Cancel") {choose(d.home)}.buttonStyle(.plain).foregroundStyle(beam)
                    } else if !query.isEmpty {
                        Button {choose(nil)} label:{Image(systemName:"xmark.circle.fill").frame(width:23,height:24)}
                            .buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }.padding(.horizontal,12).frame(height:51)
                .background(beam.opacity(0.08),in:RoundedRectangle(cornerRadius:11))
                .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(beam.opacity(typing ? 0.75:0.3)))
            }
        }.overlay(alignment:.bottom) {
            if searching {
                VStack(alignment:.leading,spacing:0) {
                    if results.isEmpty {
                        Text("No match. Try latitude, longitude.").font(mono(12)).padding(12)
                    }
                    ForEach(results,id:\.name) { city in
                        Button {choose(city)} label:{
                            HStack {
                                Text(city.name).font(.system(size:14,weight:.semibold))
                                Spacer()
                                Image(systemName:"plus.circle")
                            }.foregroundStyle(ice).padding(.horizontal,14).frame(height:29).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.vertical,4).frame(maxWidth:.infinity,alignment:.leading)
                .background(Color(red:0.035,green:0.16,blue:0.105),in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(beam.opacity(0.4)))
                .shadow(color:.black.opacity(0.45),radius:6).offset(y:-57)
            }
        }
    }
}
