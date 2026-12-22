import DockMagicKit
import SwiftUI

struct FocusSkyline: DockWidget {
    let id = "focus-skyline"
    let name = "Focus Skyline"
    let symbol = "building.2"
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty] }
    var previewExamples:[String] { ["Running"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:468,height:580)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { SkylineTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SkylinePopup(c:c) }
}
func duration(_ v:Int)->String { "\(v/3600)h \(v/60%60)m" }
let peach = ink(0xffb68a)
let dim = ink(0xc2bbdf)
struct SkylineTile:View {
    let c:TileContext
    @ObservedObject var model = Ledger.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let data = c.isPreview ? Hours.sample(c.previewState == .empty,c.previewExample == "Running") : model.h
            let values = data.totals(Hours.monday(t.date))
            let today = data.totals(t.date,count:1).reduce(0,+)
            let wide = c.edge == .bottom || c.tier == .glyph
            let glyph = c.tier == .glyph
            let narrow = !wide && c.tier == .compact
            let run = data.since != nil
            let side = min(c.size.height,c.size.width)
            let shape = RoundedRectangle(cornerRadius:side*0.21)
            ZStack {
                ink(0x241e46)
                DMAnimation(c,fps:1) { seconds in
                    Dusk(ids:Array(values.indices.sorted{values[$0]>values[$1]}.prefix(3)),totals:values,phase:seconds,small:true)
                }
                    .frame(width:wide ? c.size.width*0.54 : c.size.width * (narrow ? 0.57 : 1),height:wide ? side : side*(narrow ? 0.56 : 0.67))
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:wide ? .trailing : (narrow ? .bottomLeading : .bottom))
                VStack(spacing:1) {
                    Text(String(format:"%.1fh",Double(today)/3600))
                        .font(.system(size:side*(wide ? 0.30 : (narrow ? 0.32 : 0.26)),weight:.bold,design:.rounded))
                        .minimumScaleFactor(0.64).lineLimit(1)
                        .frame(width:c.size.width*(wide ? 0.41 : 0.62))
                        .shadow(radius:2)
                    if !glyph && wide { control(run,side) }
                }
                .padding(.leading,wide ? 3 : 2)
                .padding(.top,wide ? 0 : 3)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:wide ? .leading : .topLeading)
                if !glyph && !wide { control(run,side).padding(narrow ? 2 : 4).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:narrow ? .trailing : .topTrailing) }
            }
            .foregroundStyle(.white)
            .frame(width:c.size.width,height:c.size.height)
            .clipShape(shape)
            .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.12 : 0)
            .overlay(shape.strokeBorder(c.isPopupOpen ? peach : .white.opacity(0.24),lineWidth:c.isPopupOpen ? 2 : 1))
            .tileValue("Today \(duration(today))")
        }
    }
    func control(_ run:Bool,_ side:CGFloat)->some View {
        Image(systemName:run ? "stop.fill" : "play.fill")
            .font(.system(size:max(9,side*0.15),weight:.bold))
            .foregroundStyle(ink(0x251d43))
            .frame(width:max(18,side*0.32),height:max(18,side*0.32))
            .background(run ? peach : ink(0x88efda),in:Circle())
            .tileAction("toggle",label:run ? "Stop focus" : "Start focus")
    }
}
struct SkylinePopup:View {
    let c:PopupContext
    @ObservedObject var model = Ledger.shared
    @State var offset = 0
    @State var page = 0
    @State var failed = false
    var h:Hours { c.isPreview ? Hours.sample(c.previewState == .empty,c.previewExample == "Running") : model.h }
    var running:Bool { h.since != nil }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let week = Hours.day(Hours.monday(t.date),offset*7)
            let values = h.totals(week)
            let total = values.reduce(0,+)
            VStack(spacing:10) {
                HStack {
                    Text("Focus Skyline").font(.system(size:19,weight:.bold,design:.rounded))
                    Spacer()
                    Button { offset -= 1 } label:{ Image(systemName:"chevron.left").frame(width:22,height:26) }.accessibilityLabel("Previous week")
                    Button(offset == 0 ? "This week" : dateLabel(week)) { offset = 0 }.foregroundStyle(dim)
                    Button { offset += 1 } label:{ Image(systemName:"chevron.right").frame(width:22,height:26) }.disabled(offset==0).accessibilityLabel("Next week")
                    Spacer()
                    Button { export(week) } label:{ Label(failed ? "Retry" : "CSV",systemImage:"square.and.arrow.up").foregroundStyle(peach) }
                }
                scene(values).id(offset)
                VStack(spacing:7) {
                    HStack {
                        Text(duration(total)).font(.system(size:18,weight:.bold,design:.rounded))
                        Spacer()
                        Text("Weekly goal").foregroundStyle(dim)
                        Button { model.h.goal -= 1; model.save() } label:{ Image(systemName:"minus.circle").frame(width:22,height:24) }.disabled(h.goal<=1 || (!model.ready && !c.isPreview)).accessibilityLabel("Decrease goal")
                        Text("\(h.goal)h").bold().foregroundStyle(peach)
                        Button { model.h.goal += 1; model.save() } label:{ Image(systemName:"plus.circle").frame(width:22,height:24) }.disabled(h.goal>=168 || (!model.ready && !c.isPreview)).accessibilityLabel("Increase goal")
                    }
                    GeometryReader { g in
                        Capsule().fill(.white.opacity(0.12))
                            .overlay(alignment:.leading){ Capsule().fill(peach).frame(width:g.size.width*min(1,Double(total)/Double(h.goal*3600))) }
                    }.frame(height:5)
                }
                HStack {
                    Text("PROJECTS").tracking(1.5).bold()
                    Spacer()
                    Text("1 floor per 30 min")
                }.font(.system(size:11)).foregroundStyle(dim)
                projects(values)
                if !model.problem.isEmpty && !running {
                    Button(model.problem+" · Retry") { Task { if model.ready { model.save() } else { await model.load() } } }
                } else if running {
                    HStack {
                        Text(model.problem.isEmpty ? h.names[h.selected] : model.problem).lineLimit(1)
                        Spacer()
                        TimelineView(.periodic(from:.now,by:1)) { tick in
                            let v = h.elapsed + max(0,Int(tick.date.timeIntervalSince(h.since ?? tick.date)))
                            Text(String(format:"%02d:%02d:%02d",v/3600,v/60%60,v%60)).monospacedDigit().bold()
                        }
                        startButton
                    }
                } else {
                    HStack {
                        TextField("New project",text:Binding(get:{model.h.draft},set:{ model.h.draft = String($0.prefix(48)); model.save() }))
                            .textFieldStyle(.plain).onSubmit { add() }
                            .padding(10).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:9))
                        Button { add() } label:{ Image(systemName:"plus.circle.fill").font(.title2).frame(width:30,height:34) }.accessibilityLabel("Add project")
                        startButton
                    }.disabled(!model.ready && !c.isPreview)
                }
            }
            .onAppear { page = h.selected/5 }
            .onChange(of:model.ready) { _,_ in page = h.selected/5 }
            .buttonStyle(.plain).font(.system(size:13,weight:.medium))
            .foregroundStyle(.white).padding(16)
            .frame(width:c.size.width,height:c.size.height)
            .background(LinearGradient(colors:[ink(0x282147),ink(0x15132b)],startPoint:.top,endPoint:.bottom))
        }
    }
    func dateLabel(_ d:Date)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:d)
    }
    func add() { model.h.add(); model.save(); page = model.h.selected/5 }
    var startButton:some View {
        Button {
            if !running { add(); offset = 0 }
            model.toggle()
        } label:{
            Label(running ? "Stop" : "Start focus",systemImage:running ? "stop.fill" : "play.fill")
                .bold().foregroundStyle(ink(0x241d39)).frame(width:116,height:36)
                .background(peach,in:RoundedRectangle(cornerRadius:10))
        }.disabled(h.names.isEmpty && h.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
    }
    func scene(_ values:[Int])->some View {
        let ids = Array(values.indices.dropFirst(page*5).prefix(5))
        return ZStack(alignment:.bottom) {
            DMAnimation(c,fps:1) { seconds in
                Dusk(ids:ids,totals:values,phase:seconds)
            }
            if ids.isEmpty {
                Text("Name a project below to break ground.").padding(10).background(ink(0x211942).opacity(0.9),in:Capsule()).padding(.bottom,18)
            }
            if values.count>5 {
                HStack {
                    Button { page -= 1 } label:{ Image(systemName:"chevron.left.circle.fill") }.disabled(page==0)
                    Spacer()
                    Button { page += 1 } label:{ Image(systemName:"chevron.right.circle.fill") }.disabled((page+1)*5 >= values.count)
                }.font(.title2).padding(7).frame(maxHeight:.infinity,alignment:.top)
            }
        }.frame(width:436,height:216).clipShape(RoundedRectangle(cornerRadius:13))
    }
    func projects(_ values:[Int])->some View {
        VStack(spacing:2) {
            if values.isEmpty { Text("Your first floor goes up after 30 minutes.").foregroundStyle(dim).frame(maxHeight:.infinity) }
            ForEach(Array(values.indices.dropFirst(page*5).prefix(5)),id:\.self) { i in
                Button {
                    model.h.selected = i; model.save()
                } label:{
                    HStack(spacing:9) {
                        RoundedRectangle(cornerRadius:2).fill(ink(lights[i%lights.count])).frame(width:10,height:10)
                        Text(h.names[i]).lineLimit(1)
                        if h.selected == i { Image(systemName:running ? "waveform" : "checkmark").foregroundStyle(peach) }
                        Spacer()
                        Text(duration(values[i])).monospacedDigit()
                        Text("\(values[i]/1800) fl").foregroundStyle(dim).monospacedDigit().frame(width:52,alignment:.trailing)
                    }.padding(.horizontal,9).frame(height:29)
                        .background(.white.opacity(h.selected == i ? 0.1 : 0.001),in:RoundedRectangle(cornerRadius:7))
                }.allowsHitTesting(!running)
            }
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func export(_ week:Date) {
        let csv = h.csv(week)
        Task {
            do { try await DM.saveFile(name:"Focus-\(Hours.key(week)).csv",data:Data(csv.utf8)); failed = false }
            catch { failed = true }
        }
    }
}
