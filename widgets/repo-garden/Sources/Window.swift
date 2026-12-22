import SwiftUI
import DockMagicKit

struct RepoGardenPopup: View {
    let c: PopupContext
    @ObservedObject private var model = GardenModel.shared
    @State private var confirming: String?
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var preview: Bool { c.isPreview }
    private var garden: Garden { preview ? Showroom.sample(c.previewState,c.previewExample) : model.garden }
    private var waiting: Bool { preview ? c.previewState == .loading : !model.ready && model.notice.isEmpty }
    private var note: String { preview ? "" : model.notice }

    var body: some View {
        let data = garden
        let index = data.pots.firstIndex { $0.id == data.selected } ?? 0
        let page = index/3
        let pots = Array(data.pots.dropFirst(3*page).prefix(3))
        TimelineView(.periodic(from:.now,by:60)) { timeline in
            let now = preview ? Showroom.now : timeline.date
            VStack(spacing:0) {
                header
                Spacer().frame(height:14)
                window(pots,page:page,total:data.pots.count,now:now)
                Spacer().frame(height:12)
                if let p = pots.first(where: { $0.id == data.selected }) ?? pots.first {
                    details(p,now)
                } else {
                    welcome
                }
            }
            .padding(.horizontal,18).padding(.vertical,16)
            .frame(width:c.size.width,height:c.size.height,alignment:.top)
            .foregroundStyle(Color.ink)
            .font(.system(size:13,weight:.medium))
            .background(Color.paper)
            .buttonStyle(.plain)
            .environment(\.colorScheme,.light)
            .lineLimit(1)
        }
    }

    private var header: some View {
        HStack(spacing:8) {
            Text("Repo Garden").font(.system(size:25,weight:.bold,design:.serif))
            Spacer(minLength:4)
            TextField("",text:Binding(get:{ preview ? "" : model.draft },set:model.edit),
                      prompt:nil)
                .textFieldStyle(.plain)
                .overlay(alignment:.leading) {
                    if preview || model.draft.isEmpty {
                        Text("owner/repository").foregroundStyle(Color.muted).allowsHitTesting(false)
                    }
                }.padding(.horizontal,11)
                .frame(width:186,height:34)
                .background(Color(0xfffdf3),in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.ink.opacity(0.24)))
                .onSubmit { model.add(); confirming = nil }
                .disabled(!model.ready && !preview)
            Button { model.add(); confirming = nil } label: {
                Label("Plant",systemImage:"plus").font(.system(size:13,weight:.bold))
                    .frame(width:76,height:34)
                    .background(Color.pine,in:RoundedRectangle(cornerRadius:10))
                    .foregroundStyle(Color.paper)
            }.disabled(!model.ready && !preview)
        }.frame(height:34)
    }
    private func window(_ pots: [Plant],page: Int,total: Int,now: Date) -> some View {
        ZStack {
            WindowPainting()
            HStack(spacing:0) {
                if pots.isEmpty {
                    ForEach(0..<3,id:\.self) { i in
                        VStack(spacing:0) {
                            Spacer(minLength:0)
                            Specimen(plant:nil,seconds:0,age:nil,seedling:i == 1)
                                .frame(width:i == 1 ? 150 : 100,height:i == 1 ? 180 : 120)
                            Spacer().frame(height:36)
                        }.frame(maxWidth:.infinity)
                    }
                } else {
                    ForEach(pots) { p in
                        Button { model.select(p.id); confirming = nil } label: {
                            VStack(spacing:4) {
                                DMAnimation(c,fps:8) { seconds in
                                    Specimen(plant:p,seconds:seconds,age:reduced ? nil : model.flashes[p.id].map { -$0.timeIntervalSinceNow },
                                             seedling:p.history.isEmpty,now:now)
                                }.frame(width:150,height:180)
                                Text(Copy.fitted(p.name,limit:12))
                                    .font(.system(size:12,weight:.bold,design:.rounded))
                                    .minimumScaleFactor(0.88).padding(.horizontal,9).frame(maxWidth:122,minHeight:24)
                                    .background(p.id == garden.selected ? Color.ink : Color(0xffedc4),in:Capsule())
                                    .foregroundStyle(p.id == garden.selected ? Color.paper : Color.ink)
                            }.padding(.top,6).padding(.bottom,8)
                                .frame(maxWidth:.infinity).contentShape(Rectangle())
                        }.help(p.id)
                    }
                }
            }
            if pots.isEmpty {
                Text(waiting ? "Opening your garden" : "Room to grow")
                    .font(.system(size:14,weight:.semibold,design:.serif))
                    .padding(.horizontal,22).frame(height:24)
                    .background(Color(0xffedc4),in:Capsule())
                    .frame(maxHeight:.infinity,alignment:.bottom).padding(.bottom,6)
            }
            Grain()
            if total > 3 {
                HStack {
                    pageButton(-1,page,total)
                    Spacer()
                    pageButton(1,page,total)
                }.padding(8).frame(maxHeight:.infinity,alignment:.top)
            }
        }.frame(height:222).clipShape(RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Color.ink.opacity(0.14)))
    }
    private func pageButton(_ delta:Int,_ page:Int,_ total:Int) -> some View {
        Button {
            let count = (total+2)/3
            model.select(garden.pots[((page+delta+count)%count)*3].id)
            confirming = nil
        } label: {
            Image(systemName:delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:13,weight:.bold)).frame(width:28,height:28)
                .background(Color.paper,in:Circle())
        }.accessibilityLabel(delta < 0 ? "Previous plants" : "Next plants")
    }

    private var welcome: some View {
        VStack(spacing:12) {
            Text(waiting ? "Gathering your plants" : "Plant your first repository")
                .font(.system(size:22,weight:.bold,design:.serif))
            Text(!note.isEmpty ? note : waiting ? "Looking for locally saved readings." : "Enter a public owner/repository above, then choose Plant.")
                .foregroundStyle(note.isEmpty ? Color.muted : Color.sienna)
            VStack(spacing:14) {
                key("star.fill","Stars","Taller stems as the count grows",0xb76916)
                key("leaf.fill","Open issues","Weeds around the rim",0x80802c)
                key("camera.macro","Fresh commits","Flowers for seven days",0xcc5233)
                key("moon.fill","Quiet projects","Drooping leaves after 60 days",0x53798c)
            }.padding(17).background(Color(0xf4ecd4),in:RoundedRectangle(cornerRadius:14))
            Text("Star history starts with your first reading.").foregroundStyle(Color.muted).font(.system(size:12))
        }.frame(maxHeight:.infinity)
    }
    private func key(_ icon: String,_ title:String,_ sub:String,_ rgb:Int) -> some View {
        HStack(spacing:10) {
            Image(systemName:icon).foregroundStyle(Color(rgb)).frame(width:22)
            Text(title).fontWeight(.semibold)
            Spacer()
            Text(sub).foregroundStyle(Color.muted)
        }
    }
    private func details(_ p:Plant,_ now:Date) -> some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text(Copy.fitted(p.id,limit:confirming == p.id ? 18 : 42)).font(.system(size:18,weight:.bold,design:.serif))
                    .minimumScaleFactor(0.72)
                    .truncationMode(.middle).help(p.id)
                if !p.history.isEmpty && confirming != p.id {
                    Text(p.phase(now)).font(.system(size:11,weight:.bold))
                        .padding(.horizontal,9).padding(.vertical,4)
                        .background(Color(0xe1ebc9),in:Capsule()).fixedSize()
                }
                Spacer(minLength:0)
                if confirming == p.id {
                    Button("Cancel") { confirming = nil }.frame(height:28)
                    Button("Remove plant & history") { model.remove(p.id); confirming = nil }
                        .foregroundStyle(Color.sienna).frame(height:28)
                } else {
                    Button { confirming = p.id } label: {
                        Image(systemName:"trash").frame(width:28,height:28)
                    }.foregroundStyle(Color.muted).help("Remove plant")
                }
            }.frame(height:28)
            if let last = p.history.last {
                Spacer().frame(height:8)
                HStack(spacing:4) {
                    metric("star.fill","Stars",Copy.number(p.stars),0xb9660d)
                    metric("arrow.triangle.branch","Forks",Copy.number(p.forks),0x327162)
                    metric("exclamationmark.circle","Open issues",p.issues.map(Copy.number) ?? "Unavailable",0xac4a2b)
                }.frame(height:59).background(Color(0xf4ecd4),in:RoundedRectangle(cornerRadius:12))
                HStack(spacing:16) {
                    field("Latest release",p.release ?? (p.warning?.contains("release") == true ? "Unavailable" : "None yet"))
                    field("Last commit",p.commit.map { Copy.since($0,now) } ?? (p.warning?.contains("commit") == true ? "Unavailable" : "None yet"))
                        .help(p.commit.map { Copy.stamp($0,pattern:"MMM d, yyyy · HH:mm") } ?? "")
                }.frame(height:56)
                HistoryPlot(readings:p.history).frame(height:93)
                Spacer(minLength:4)
                HStack {
                    Text(note.isEmpty ? (model.busy.contains(p.id) ? "Updating" : p.warning ?? "Recorded locally") : note)
                        .foregroundStyle(note.isEmpty && p.warning == nil ? Color.muted : Color.sienna)
                    Spacer()
                    Text("Stars · "+Copy.since(last.time,now)).foregroundStyle(Color.muted)
                }.font(.system(size:11,weight:.medium)).frame(height:16)
            } else {
                let checking = preview ? c.previewExample == "New planting" : model.busy.contains(p.id)
                Spacer()
                Image(systemName:checking ? "leaf.fill" : "exclamationmark.circle").font(.system(size:30)).foregroundStyle(Color.pine)
                Text(checking ? "Checking the repository" : p.warning ?? "Waiting for the next update")
                    .font(.system(size:19,weight:.bold,design:.serif)).padding(.vertical,10)
                Text(note.isEmpty ? (checking ? "Gathering the first star count and project details." : "Check the name above. Updates are limited to once an hour.") : note)
                    .foregroundStyle(Color.muted)
                Spacer()
            }
        }
    }
    private func metric(_ icon:String,_ label:String,_ value:String,_ color:Int) -> some View {
        VStack(spacing:1) {
            HStack(spacing:5) {
                Image(systemName:icon).foregroundStyle(Color(color))
                Text(label)
            }.font(.system(size:12,weight:.semibold))
            Text(value).font(.system(size:21,weight:.bold,design:.rounded)).monospacedDigit()
                .minimumScaleFactor(0.6)
        }.frame(maxWidth:.infinity)
    }
    private func field(_ label:String,_ value:String) -> some View {
        HStack(spacing:8) {
            Text(label).foregroundStyle(Color.muted).fixedSize()
            Text(Copy.fitted(value,limit:38)).fontWeight(.bold).lineLimit(2)
                .minimumScaleFactor(0.85).truncationMode(.middle).help(value)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct HistoryPlot: View {
    let readings: [Reading]
    @State private var cursor: Double?
    var body: some View {
        let first = readings.first!, last = readings.last!
        let span = max(1,last.time.timeIntervalSince(first.time))
        let picked = cursor.map { x in
            let target = first.time.addingTimeInterval(span*x)
            return readings.min { abs($0.time.timeIntervalSince(target)) < abs($1.time.timeIntervalSince(target)) }!
        }
        let change = last.stars-first.stars
        VStack(spacing:4) {
            HStack {
                Text("Star history").font(.system(size:15,weight:.bold,design:.serif))
                Spacer()
                if let picked {
                    Text(Copy.stamp(picked.time,pattern:"MMM d, HH:mm")+"  ·  "+Copy.number(picked.stars)+" stars")
                } else if readings.count > 1 {
                    Text((change > 0 ? "+" : "")+Copy.number(change)+" across \(readings.count) readings")
                        .foregroundStyle(Color.pine)
                }
            }.frame(height:19)
            if readings.count == 1 {
                Text("First reading saved. The next one will start your chart.")
                    .foregroundStyle(Color.muted).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(Color(0xf4ecd4),in:RoundedRectangle(cornerRadius:10))
            } else {
                GeometryReader { geo in
                    Canvas { g,s in
                        let low = readings.map(\.stars).min()!, high = readings.map(\.stars).max()!
                        func point(_ v: Reading) -> CGPoint {
                            let t = v.time.timeIntervalSince(first.time)/span
                            let y = high == low ? 0.5 : Double(high-v.stars)/Double(high-low)
                            return CGPoint(x:6+(s.width-12)*t,y:6+(s.height-14)*y)
                        }
                        let path = Path { $0.addLines(readings.map(point)) }
                        var fill = path
                        fill.addLine(to:CGPoint(x:s.width-6,y:s.height))
                        fill.addLine(to:CGPoint(x:6,y:s.height))
                        fill.closeSubpath()
                        g.fill(fill,with:.linearGradient(Gradient(colors:[Color(0x79a875,0.56),Color(0x96bd79,0.07)]),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
                        g.stroke(path,with:.color(Color.pine),style:StrokeStyle(lineWidth:2.4,lineCap:.round,lineJoin:.round))
                        let dot = point(picked ?? last)
                        g.fill(Path(ellipseIn:CGRect(x:dot.x-5,y:dot.y-5,width:10,height:10)),with:.color(Color.paper))
                        g.fill(Path(ellipseIn:CGRect(x:dot.x-3.6,y:dot.y-3.6,width:7.2,height:7.2)),with:.color(Color.sienna))
                    }.contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let point): cursor = (point.x-6)/(geo.size.width-12)
                            case .ended: cursor = nil
                            }
                        }
                }
                HStack {
                    Text(Copy.stamp(first.time,pattern:"MMM d, HH:mm")+"  ·  "+Copy.number(first.stars))
                    Spacer()
                    Text(Copy.stamp(last.time,pattern:"MMM d, HH:mm")+"  ·  "+Copy.number(last.stars))
                }.foregroundStyle(Color.muted).frame(height:14)
            }
        }.font(.system(size:12,weight:.medium)).monospacedDigit()
    }
}
