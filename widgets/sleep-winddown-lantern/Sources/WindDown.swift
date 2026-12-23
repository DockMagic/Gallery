import SwiftUI
import DockMagicKit

struct WindDown: DockWidget {
    let id = "wind-down"
    let name = "Wind Down"
    let symbol = "moon.stars.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Finished","Edit","No steps"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:410,height:480)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Panel(c:c) }
}

struct SceneData {
    let n:Night
    let minutes:Int
    let done:Set<Int>
    let week:[String]
    let today:String
    init(_ model:Night,_ now:Date,_ sample:Bool,_ example:String?) {
        var value = model
        let date = sample ? Date(timeIntervalSince1970:1767225600):now
        let end = value.target(date)
        today = Night.key(end,.current)
        week = value.week(end)
        if sample {
            if example == "No steps" { value.steps = [] }
            value.day = today
            value.done = example == "Finished" ? [0,1,2]:[0]
            let key = today
            value.wins = Set(week.prefix(while:{$0 != key}).prefix(2))
            if example == "Edit" { value.steps += ["Stretch","Water"] }
            if example == "Finished" { value.wins.insert(today) }
        }
        n = value
        minutes = sample ? (example == "Finished" ? 0:42):max(0,Int(ceil(end.timeIntervalSince(date)/60)))
        done = value.day == today ? value.done.intersection(value.active):[]
    }
    var light:Double { 0.26+0.74*min(1,Double(minutes)/60) }
    var time:String { minutes == 0 ? "Bedtime":minutes<60 ? "\(minutes) min":String(format:"%d:%02d",minutes/60,minutes%60) }
}

// Keep the countdown on its own row when the lantern would crowd it.
func fitsBesideLantern(_ size: CGSize) -> Bool {
    size.width >= 96 && size.height >= 49 && size.width >= 1.75 * size.height
}

struct Face:View {
    let c:TileContext
    @ObservedObject var model = Journal.shared
    var body: some View {
        TimelineView(.periodic(from:Calendar.current.dateInterval(of:.minute,for:.now)?.start ?? .now,by:60)) { tick in
            let d = SceneData(c.isPreview ? Night():model.night,tick.date,c.isPreview && c.previewState != .empty,c.previewExample)
            let w = c.size.width
            let h = c.size.height
            let glyph = c.tier == .glyph && w<52
            let large = fitsBesideLantern(c.size)
            let compact = !large && !glyph
            let waiting = c.isPreview ? c.previewState == .loading:!model.ready && model.error.isEmpty
            let failed = c.isPreview ? c.previewState == .failed:!model.ready && !model.error.isEmpty
            let word = failed ? "Retry":waiting ? "Sleep":d.time
            let shape = RoundedRectangle(cornerRadius:min(15,h*0.25))
            HStack(spacing:large ? 4:0) {
                if !compact || (h<37 && w>=58 && !waiting && !failed && d.minutes>0) {
                    Paper(light:waiting || failed ? 0.85:d.light)
                        .frame(width:compact ? 14:min(w*0.36 + (glyph ? w*0.45:0),h*0.68),height:h*0.82)
                }
                if !glyph {
                    VStack(spacing:0) {
                        if compact && (h>=37 || w<58) {
                            Paper(light:waiting || failed ? 1:d.light).frame(width:h*0.46,height:h<37 ? h*0.39:h*0.47)
                        }
                        Text(w < 70 && word == "Bedtime" ? "Bed":word)
                            .font(.system(size:large ? min(30,h*0.34):min(22,max(13,h*0.36)),weight:.semibold,design:.rounded))
                            .monospacedDigit().minimumScaleFactor(0.66)
                        if large && !waiting && !failed && d.minutes>0 {
                            Text("until bed").font(.system(size:max(11,h*0.17))).foregroundStyle(lilac)
                        }
                    }.lineLimit(1)
                }
            }
            .foregroundStyle(.white).padding(.horizontal,glyph ? 1:4)
            .frame(width:w,height:h)
            .background(shape.fill(LinearGradient(colors:[c.isHovered ? dusk.opacity(0.8):dusk,ink],startPoint:.topLeading,endPoint:.bottomTrailing)))
            .overlay(shape.strokeBorder(c.isPopupOpen ? gold:c.isHovered ? .white:.clear,lineWidth:1.6))
            .scaleEffect(c.isPressed ? 0.91:0.98)
        }.task { if !c.isPreview { await model.load() } }
    }
}

struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = Journal.shared
    @State var edit = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        TimelineView(.periodic(from:Calendar.current.dateInterval(of:.minute,for:.now)?.start ?? .now,by:60)) { tick in
            let d = SceneData(c.isPreview ? Night():model.night,tick.date,c.isPreview && c.previewState != .empty,c.previewExample)
            VStack(spacing:0) {
                if c.isPreview ? c.previewState == .loading || c.previewState == .failed : !model.ready {
                    Paper(light:1).frame(width:80,height:110)
                    Text("Wind Down").font(.title)
                    if !model.error.isEmpty || c.previewState == .failed {
                        Button("Couldn’t load routine · Retry"){Task { await model.load() }}
                    } else { Text("Opening your routine").foregroundStyle(lilac) }
                } else if edit || c.previewExample == "Edit" {
                    editor(d.n)
                } else {
                    routine(d)
                }
                if !model.error.isEmpty && model.ready {
                    Button(model.error + " · Retry"){model.save()}
                }
            }.frame(width:410,height:480).background(ink).foregroundStyle(.white)
        }.environment(\.locale,Locale(identifier:"en_US")).preferredColorScheme(.dark)
            .task { if !c.isPreview { await model.load() } }
    }
    func routine(_ d:SceneData) -> some View {
        VStack(spacing:0) {
            ZStack(alignment:.topLeading) {
                DMAnimation(c,fps:8) { t in Sky(count:d.done.count,t:t) }
                VStack(alignment:.leading,spacing:3) {
                    Text("Wind Down").font(.system(size:16,weight:.medium)).foregroundStyle(gold)
                    HStack(alignment:.firstTextBaseline) {
                        Text(d.time).font(.system(size:35,weight:.medium,design:.serif)).monospacedDigit()
                        if d.minutes>0 { Text("until bed").foregroundStyle(lilac) }
                    }
                }.padding(.leading,22).padding(.top,15)
                HStack(alignment:.top,spacing:4) {
                    ForEach(d.n.active,id:\.self) { i in
                        let out = d.done.contains(i)
                        Button {
                            model.night.toggle(i,at:.now)
                            model.save()
                        } label:{
                            VStack(spacing:6) {
                                DMAnimation(c,fps:12) { t in
                                    Paper(light:out ? 0:1)
                                        .animation(reduced ? nil:.easeInOut(duration:0.6),value:out)
                                        .rotationEffect(.degrees(2.6*sin(t*0.85+Double(i))),anchor:.top)
                                }.frame(height:118)
                                Image(systemName:out ? "checkmark.circle.fill":"circle").foregroundStyle(out ? gold:lilac)
                                Text(d.n.steps[i]).font(.system(size:14,weight:.medium)).multilineTextAlignment(.center).lineLimit(2).foregroundStyle(out ? lilac:.white)
                            }.frame(maxWidth:.infinity).contentShape(Rectangle())
                        }.buttonStyle(.plain).help(d.n.steps[i]).accessibilityValue(out ? "Done":"To do")
                    }
                    if d.n.active.isEmpty {
                        Button("Add your first step"){
                            if model.night.steps.isEmpty { model.night.steps.append(""); model.save() }
                            edit = true
                        }.buttonStyle(.borderedProminent).tint(ink).frame(maxWidth:.infinity).padding(.top,125)
                    }
                }.padding(.horizontal,14).padding(.top,90)
            }.frame(height:280)
            .background(ink)
            Text(d.n.active.isEmpty ? "Your sky is ready" : d.done.count == d.n.active.count ? (d.n.wins.contains(d.today) ? "On time · Sleep well":"All done · Sleep well"):"Tap a lantern to put it out")
                .font(.system(size:13)).foregroundStyle(gold).frame(height:30)
            VStack(spacing:9) {
                HStack {
                    Text("This week").font(.headline)
                    Spacer()
                    Text("\(d.n.wins.intersection(d.week).count) of 7 on time").foregroundStyle(lilac)
                }
                HStack {
                    ForEach(0..<7,id:\.self) { i in
                        VStack(spacing:5) {
                            Image(systemName:d.n.wins.contains(d.week[i]) ? "star.fill":"star").foregroundStyle(d.n.wins.contains(d.week[i]) ? gold:lilac.opacity(0.6))
                            Text(["Mon","Tue","Wed","Thu","Fri","Sat","Sun"][i]).font(.system(size:12,weight:.medium)).foregroundStyle(d.week[i]==d.today ? gold:lilac)
                        }.frame(maxWidth:.infinity)
                    }
                }
            }.padding(12).background(dusk.opacity(0.42),in:RoundedRectangle(cornerRadius:15)).padding(.horizontal,18).padding(.top,6)
            HStack {
                VStack(alignment:.leading,spacing:2) {
                    Text("Bedtime  " + Night.clock(d.n.bed)).font(.headline)
                    Text(model.alertError.isEmpty ? (d.n.alert ? "Reminder at "+Night.clock(d.n.reminder):"Reminder off"):model.alertError).font(.system(size:12)).foregroundStyle(lilac)
                }
                Spacer()
                Button("Edit routine"){edit = true}.buttonStyle(.bordered).controlSize(.large)
            }.padding(.horizontal,22).frame(height:66)
        }
    }
    func editor(_ n:Night) -> some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Text("Edit routine").font(.title2.bold())
                Spacer()
                Button("Done"){edit = false}.keyboardShortcut(.defaultAction)
            }
            DatePicker("Bedtime",selection:Binding(get:{
                Calendar.current.date(from:DateComponents(year:2026,month:1,day:10,hour:n.bed/60,minute:n.bed%60))!
            },set:{ date in
                let cal = Calendar.current
                model.night.bed = cal.component(.hour,from:date)*60 + cal.component(.minute,from:date)
                model.save(schedule:true)
            }),displayedComponents:.hourAndMinute)
            Toggle("Remind me one hour before bed",isOn:Binding(get:{n.alert},set:{ model.night.alert = $0; model.save(schedule:true) })).toggleStyle(.switch)
            if !model.alertError.isEmpty {
                Button(model.alertError+" Retry"){model.save(schedule:true)}.foregroundStyle(gold)
            }
            Divider()
            HStack {
                Text("Lanterns").font(.headline)
                Spacer()
                Button("Add step") { model.night.steps.append(""); model.save() }.disabled(n.steps.count>=5)
            }
            ForEach(n.steps.indices,id:\.self) { i in
                HStack {
                    TextField("Step name",text:Binding(get:{n.steps[i]},set:{ text in
                        guard model.night.steps.indices.contains(i) else {return}
                        model.night.steps[i] = String(text.prefix(20))
                        model.night.done.remove(i)
                        model.save()
                    })).textFieldStyle(.roundedBorder)
                    Button {
                        model.night.steps.remove(at:i)
                        model.night.done = Set(model.night.done.filter{$0 != i}.map{$0>i ? $0-1:$0})
                        model.save()
                    } label:{Image(systemName:"minus.circle").frame(width:22,height:22)}.buttonStyle(.plain).accessibilityLabel("Remove step")
                }
            }
            Spacer(minLength:0)
            Text("Up to five steps, 20 characters each. Blank steps stay hidden. Finish all steps by bedtime to earn a star.").font(.system(size:13)).foregroundStyle(lilac)
        }.padding(24)
    }
}
