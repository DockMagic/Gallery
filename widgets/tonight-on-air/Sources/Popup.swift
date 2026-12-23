import SwiftUI
import DockMagicKit

struct AirPopup: View {
    let c: PopupContext
    @ObservedObject var m = Receiver.shared
    func dateText(_ episode: Episode) -> String {
        guard let d = episode.date() else { return "Date pending" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "EEE, MMM d, yyyy"
        return f.string(from:d)
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            panel(time.date)

        }
    }
    func panel(_ now: Date) -> some View {
        let g = c.isPreview ? demo(c.previewState,c.previewExample,now) : m.guide
        let list = g.lineup(now)
        let current = list.first(where:{ $0.id == m.selected }) ?? list.first
        let next = current?.next(now)
        let loading = c.isPreview ? c.previewState == .loading : !m.ready && m.error.isEmpty
        let sampleSearch = c.previewExample == "Search"
        let matches = sampleSearch ? [Series(id:11,name:"Moon Harbor",premiered:"2025",genres:["Drama"]),Series(id:12,name:"Moon Patrol",premiered:"2021",genres:["Comedy"])] : m.results
        let problem = list.contains(where: \.failed)
        return VStack(spacing:8) {
            HStack {
                Text("Tonight On Air").font(.system(size:23,weight:.black,design:.serif)).italic()
                Spacer()
                Button { Task { await m.refresh() } } label: {
                    Label(m.busy ? "Updating" : "Refresh",systemImage:"arrow.clockwise").font(.system(size:12,weight:.semibold)).frame(height:24)
                }.disabled(m.busy)
            }
            Cabinet(size:CGSize(width:370,height:106),channel:current?.id) {
                VStack(spacing:4) {
                    Text(current == nil ? "PROGRAM GUIDE" : current?.id == list.first?.id ? "UP NEXT" : "ON YOUR LIST")
                        .tracking(2).font(.system(size:10,weight:.bold))
                    Text(current?.show.name ?? (loading ? "Tuning in" : "Find your first show"))
                        .font(.system(size:22,weight:.heavy,design:.rounded)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(next.map { $0.label + "  ·  " + dateText($0) } ?? (loading || m.busy && current?.updated == nil ? "Checking the schedule" : current == nil ? "Search by title below" : current?.failed == true ? "Schedule unavailable" : "No date announced"))
                        .font(.system(size:12,weight:.medium)).lineLimit(1).minimumScaleFactor(0.87)
                }.padding(.horizontal,12).foregroundStyle(mint)
            }
            HStack(spacing:8) {
                Image(systemName:"magnifyingglass")
                TextField("Search for a show",text:Binding(get:{ sampleSearch ? "Moon" : m.guide.query },set:{ m.tune($0) }))
                    .textFieldStyle(.plain).onSubmit { m.search() }
                if !g.query.isEmpty || sampleSearch {
                    Button { m.tune("") } label: { Image(systemName:"xmark.circle.fill").frame(width:22,height:24) }.accessibilityLabel("Clear search")
                }
                Button { m.search() } label: {
                    Text("Search").fontWeight(.bold).padding(.horizontal,12).frame(height:26).foregroundStyle(ink).background(gold,in:Capsule())
                }.disabled(m.searching)
            }.padding(.horizontal,8).frame(height:38).background(cream.opacity(0.10),in:RoundedRectangle(cornerRadius:10)).disabled(!m.ready && !c.isPreview)
            HStack {
                Text(matches == nil ? "YOUR SHOWS  ·  \(list.count)" : "SEARCH RESULTS").tracking(1)
                Spacer()
                if matches != nil { Button("Back to list") { m.tune("") }.foregroundStyle(gold) }
                else { Text(problem ? "Saved dates may be old" : "Soonest first").foregroundStyle(gold) }
            }.font(.system(size:11,weight:.bold))
            Group {
                if !m.error.isEmpty { message("exclamationmark.triangle",m.error) }
                else if m.searching || loading { message("antenna.radiowaves.left.and.right",loading ? "Loading your shows" : "Looking for shows") }
                else if let matches {
                    if matches.isEmpty { message("magnifyingglass","No matches. Try a shorter title.") }
                    else {
                        ScrollView {
                            VStack(spacing:6) {
                                ForEach(matches) { s in
                                    HStack {
                                        VStack(alignment:.leading,spacing:3) {
                                            Text(s.name).bold()
                                            Text([s.premiered.map { String($0.prefix(4)) },s.genres?.first].compactMap{$0}.joined(separator:" · ")).font(.system(size:12))
                                        }
                                        Spacer()
                                        if list.contains(where:{ $0.id == s.id }) { Text("Added") }
                                        else {
                                            Button { m.add(s) } label: {
                                                Text("Add").fontWeight(.bold).frame(width:54,height:28)
                                                    .foregroundStyle(ink).background(gold,in:Capsule())
                                                    .contentShape(Capsule())
                                            }.disabled(m.busy)
                                        }
                                    }.padding(10).background(cream.opacity(0.07),in:RoundedRectangle(cornerRadius:9))
                                }
                            }
                        }
                    }
                } else if list.isEmpty {
                    message("tv","Your lineup is empty","Add a show to see its next air date here.")
                } else {
                    ScrollView {
                        VStack(spacing:5) {
                            ForEach(list) { ch in
                                row(ch,now,ch.id == current?.id)
                            }
                        }
                    }
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            HStack {
                Toggle("8 AM reminders",isOn:Binding(get:{ g.alerts },set:{ m.guide.alerts = $0; m.save(); m.reconcile() })).toggleStyle(.switch).controlSize(.small).tint(.orange).disabled(!m.ready && !c.isPreview)
                Spacer()
                Text(m.saveError ? "Changes not saved" : m.alertError ? "Reminders incomplete" : "Local time").foregroundStyle(gold)
            }.font(.system(size:12,weight:.medium)).frame(height:24)
        }.buttonStyle(.plain).foregroundStyle(cream).padding(16)
        .background(LinearGradient(colors:[Color(red:0.24,green:0.145,blue:0.105),ink],startPoint:.top,endPoint:.bottom))
    }
    func message(_ symbol:String,_ title:String,_ detail:String = "") -> some View {
        VStack(spacing:7) {
            Image(systemName:symbol).font(.system(size:30)).foregroundStyle(gold)
            Text(title).font(.system(size:15,weight:.bold))
            if !detail.isEmpty { Text(detail).font(.system(size:12)) }
        }
    }
    func row(_ ch:Channel,_ now:Date,_ selected:Bool) -> some View {
        let e = ch.next(now)
        let days = e?.days(now)
        return HStack(spacing:4) {
            Button { m.selected = ch.id } label: {
                HStack(spacing:8) {
                    Text(days.map { $0 == 0 ? "Today" : $0 == 1 ? "1 day" : "\($0) days" } ?? "Pending")
                        .font(.system(size:13,weight:.bold,design:.rounded)).foregroundStyle(selected ? ink : gold)
                        .frame(width:66,height:32).background(selected ? gold : gold.opacity(0.08),in:RoundedRectangle(cornerRadius:7))
                    VStack(alignment:.leading,spacing:2) {
                        HStack {
                            Text(ch.show.name).font(.system(size:14,weight:.bold)).lineLimit(2)
                            if ch.failed, let stamp = ch.updated { Text("Saved \(max(0,Int(now.timeIntervalSince(stamp)/60))) min ago").font(.system(size:11)).foregroundStyle(gold).fixedSize() }
                        }
                        Text(e.map { $0.label + " · " + dateText($0) } ?? (ch.failed ? "Schedule unavailable" : ch.updated == nil ? "Checking schedule" : "No date announced")).font(.system(size:11))
                    }
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }
            Button { m.remove(ch.id) } label: {
                Image(systemName:"minus.circle").frame(width:24,height:30)
            }.accessibilityLabel("Remove " + ch.show.name)
        }.padding(.horizontal,8).padding(.vertical,6).background(cream.opacity(selected ? 0.13 : 0.06),in:RoundedRectangle(cornerRadius:10))
    }
}
