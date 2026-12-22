import SwiftUI
import DockMagicKit

extension Person {
    var tag: String {
        guard name.count > 10 else { return name }
        var cut = (name.count + 1)/2
        if let separator = name.lastIndex(where: { $0 == " " || $0 == "-" }) {
            let n = name.distance(from:name.startIndex,to:separator)
            if n <= 10 && name.count - n <= 10 { cut = n }
        }
        return String(name.prefix(cut)) + "\n" + String(name.dropFirst(cut)).trimmingCharacters(in:.whitespaces)
    }
}

struct Trade: Equatable {
    let id: Int
    let day: Int
}

struct RotaPopup: View {
    let c: PopupContext
    @ObservedObject var model = Kitchen.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var editing = false
    @State var week = 0
    @State var sheet: Int?
    @State var totalsPage = 0
    @State var trading: Trade?
    @State var removing: Int?
    @State var showPeople = false
    @State var editPage = 0
    var snap: Snapshot { Snapshot(model,c.isPreview,c.previewState,c.previewExample) }
    var animate: Bool { !reduced && !c.isPreview }
    var body: some View {
        let s = snap
        let setup = editing || s.face == .setup || c.previewExample == "Edit rota" || c.previewExample == "People"
        let trade = c.previewExample == "Swap turns" ? Trade(id:6,day:s.today):trading
        VStack(spacing:0) {
            HStack(spacing:10) {
                Doodle(kind:.pot,size:45).rotationEffect(.degrees(-6))
                Text("Chore Rota").font(.chalk(29)).foregroundStyle(Color.cream)
                Spacer()
                if s.face == .board || (s.face == .setup && !s.rota.members.isEmpty) {
                    if setup && !s.rota.needsSetup {
                        action("Done","checkmark",primary:true) { editing = false; removing = nil; week = 0; sheet = nil }
                    } else if trade != nil {
                        action("Back","chevron.left") { trading = nil }
                    } else if !setup {
                        action("Edit rota","pencil") { editing = true; editPage = 0; showPeople = false }
                    }
                }
            }.frame(height:57)
            Scribble(color:.butter)
            if model.ready && model.error && !c.isPreview {
                Button("Changes not saved. Click to retry.") { model.edit { _ in } }
                    .foregroundStyle(Color.rose).frame(height:26)
            }
            Group {
            switch s.face {
            case .failed, .loading:
                status(s.face)
            default:
                if setup {
                    editor(s.rota,s.today)
                } else if let trade, let job = s.rota.chores.first(where: { $0.id == trade.id }) {
                    swapPanel(s.rota,job,trade.day,s.today)
                } else {
                    board(s.rota,s.today)
                }
            }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .rewrite(setup ? "edit" : trade != nil ? "trade" : "week \(week)",enabled:animate)
        }
        .font(.hand(15)).foregroundStyle(Color.cream)
        .buttonStyle(.plain)
        .padding(.horizontal,24).padding(.vertical,17)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Slate())
        .environment(\.locale,Locale(identifier:"en_US"))
        .onAppear { if !c.isPreview { model.today = Day.local() } }
    }
    func action(_ title: String,_ symbol: String,primary: Bool = false,_ perform: @escaping () -> Void) -> some View {
        Button(action:perform) {
            HStack(spacing:6) {
                Image(systemName:symbol).font(.system(size:13,weight:.bold))
                Text(title).font(.hand(15,bold:true))
            }.padding(.horizontal,12).frame(height:32)
                .foregroundStyle(primary ? Color.ink:.butter)
                .background(RoundedRectangle(cornerRadius:8).fill(primary ? Color.butter:.clear))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Color.butter.opacity(0.8),lineWidth:1.3))
                .contentShape(Rectangle())
        }
    }
    func status(_ face: Face) -> some View {
        VStack(spacing:15) {
            Doodle(kind:face == .loading ? .wait:.house,size:80)
            Text(face == .loading ? "Loading the rota" : "Couldn’t open the rota").font(.chalk(24))
            if face == .failed {
                Text("Your saved board hasn’t been changed.").foregroundStyle(Color.faded)
                action("Try again","arrow.clockwise",primary:true) { Task { await model.load() } }
            }
        }.frame(maxHeight:.infinity)
    }
    func arrow(_ next: Bool, label: String, _ perform: @escaping () -> Void) -> some View {
        Button(action:perform) {
            Image(systemName: next ? "chevron.right":"chevron.left").font(.system(size:14,weight:.heavy))
                .foregroundStyle(Color.butter).frame(width:27,height:29).contentShape(Rectangle())
        }.accessibilityLabel(label).help(label)
    }
    func board(_ r: Rota,_ today: Int) -> some View {
        let first = Day.monday(today)+week*7
        let rows = r.weekRows(starting:first)
        let pages = (rows.count+6)/7
        let startPage = (rows.firstIndex { $0.day == today } ?? 0)/7
        let page = min(sheet ?? startPage,pages-1)
        let visible = rows.dropFirst(page*7).prefix(7)
        let last = Day.month(first) == Day.month(first+6) ? String(Day.parts(first+6).day!) : Day.label(first+6)
        return VStack(spacing:0) {
            HStack(spacing:3) {
                arrow(false,label:"Previous week") { week -= 1; sheet = nil }
                Button { week = 0; sheet = nil } label: {
                    HStack(spacing:7) {
                        Text(week == 0 ? "This week":"Today").foregroundStyle(Color.butter)
                        Text("\(Day.label(first))–\(last)").foregroundStyle(Color.cream)
                    }.font(.hand(15,bold:true))
                }.help("Show this week")
                arrow(true,label:"Next week") { week += 1; sheet = nil }
                Spacer(minLength:4)
                Text("My tile").font(.hand(14)).foregroundStyle(Color.faded)
                Menu {
                    ForEach(r.members) { p in
                        Button(p.name) { model.edit { $0.me = p.id } }
                    }
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:"chevron.down").font(.system(size:11,weight:.bold))
                        let name = r.person(r.me)?.name ?? "Choose"
                        Text(name).font(.hand(name.count > 12 ? 13:15,bold:true)).lineLimit(1).minimumScaleFactor(0.8)
                    }.foregroundStyle(Color.sea).padding(.horizontal,5).frame(minHeight:26)
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(horizontal:false,vertical:true)
                    .frame(width:(r.person(r.me)?.name.count ?? 0) > 10 ? 155:105,alignment:.trailing).help("Choose whose chores appear on the Dock")
            }.frame(height:43)
            Scribble(color:.faded.opacity(0.56))
            VStack(spacing:0) {
                ForEach(first..<(first+7),id:\.self) { day in
                    let group = visible.filter { $0.day == day }
                    if !group.isEmpty {
                        dayRow(r,day,today,group.compactMap(\.job))
                        if day != visible.last?.day { Scribble(color:.faded.opacity(0.26)) }
                    }
                }
            }.frame(maxHeight:.infinity,alignment:.top)
                .rewrite(String(page),enabled:animate)
            Scribble(color:.butter)
            scoreboard(r,today,page,pages)
        }
    }
    func dayRow(_ r: Rota,_ day: Int,_ today: Int,_ jobs: [Chore]) -> some View {
        let current = today == day
        return HStack(alignment:.top,spacing:7) {
            HStack(spacing:5) {
                Text(Day.weekdays[day-Day.monday(day)]).font(.chalk(15))
                Text(String(Day.parts(day).day!)).font(.hand(15,bold:true))
            }.frame(width:82,height:45)
                .foregroundStyle(current ? Color.butter:Color.cream)
                .overlay {
                    if current {
                        Ellipse().stroke(Color.butter, lineWidth:1.6).frame(width:82,height:35).rotationEffect(.degrees(-4))
                    }
                }
            VStack(spacing:0) {
                if jobs.isEmpty {
                    Text("Day off").foregroundStyle(Color.faded).padding(.leading,8)
                        .frame(maxWidth:.infinity,minHeight:45,alignment:.leading)
                }
                ForEach(jobs) { job in
                    if let person = r.person(job.owner(day)) {
                        taskRow(r,job,person,day,today)
                    }
                }
            }
        }.padding(.leading,2)
    }
    func taskRow(_ r: Rota,_ job: Chore,_ p: Person,_ day: Int,_ today: Int) -> some View {
        let done = job.ticks[day] != nil
        let canSwap = !done && p.active && job.end == nil && r.members.count > 1
        return HStack(spacing:8) {
            Doodle(kind:.forChore(job.title),size:30)
            Text(job.title).font(.hand(job.title.count > 24 ? 15:17,bold: day == today)).foregroundStyle(done ? Color.faded:day == today ? .butter:.cream)
                .lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth:.infinity,alignment:.leading)
                .help(job.title + " · " + job.frequency)
            if canSwap {
                Button { trading = Trade(id:job.id,day:day) } label: {
                    magnet(p,swap:true)
                }.help("Swap \(p.name)’s turn").accessibilityLabel("Swap \(p.name)’s turn")
            } else {
                magnet(p).help(p.name)
            }
            Button { model.edit { $0.tick(job.id,day:day,today:today) } } label: {
                ZStack {
                    RoundedRectangle(cornerRadius:5).strokeBorder(done ? Color.sea:day == today ? .butter:.cream.opacity(day > today ? 0.43:0.85),lineWidth:1.8)
                        .frame(width:23,height:23).rotationEffect(.degrees(-3))
                    if done { Doodle(kind:.check,size:20) }
                }.frame(width:31,height:34).contentShape(Rectangle())
            }.disabled(day > today)
                .accessibilityLabel((done ? "Undo ":"Complete ") + job.title)
                .help(day > today ? "Available on \(Day.label(day))":done ? "Undo checkmark":"Mark done")
        }.frame(minHeight:45)
            .rewrite("\(job.id)-\(day)-\(p.id)-\(done)",enabled:animate)
    }
    func magnet(_ p: Person,swap: Bool = false) -> some View {
        let tint = Color.magnet(p.id-1)
        let long = p.name.count > 10
        return HStack(spacing:4) {
            Text(p.tag).font(.hand(long ? 12:15,bold:true)).lineLimit(long ? 2:1).minimumScaleFactor(long ? 0.85:0.73)
                .multilineTextAlignment(.center)
            if swap { Image(systemName:"arrow.left.arrow.right").font(.system(size:11,weight:.bold)) }
        }.foregroundStyle(Color.ink)
            .padding(.horizontal,6).frame(width:long ? 113:100,height:long ? 35:25)
            .background(RoundedRectangle(cornerRadius:6).fill(LinearGradient(colors:[tint,tint.opacity(0.88)],startPoint:.top,endPoint:.bottom)))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color.cream.opacity(0.38),lineWidth:1))
            .background(RoundedRectangle(cornerRadius:6).fill(tint.opacity(0.65)).offset(y:1.6))
            .shadow(color:.black.opacity(0.25),radius:1.2,y:2)
            .rotationEffect(.degrees(p.id%2 == 1 ? -1.5:1.4))
    }
    func scoreboard(_ r: Rota,_ today: Int,_ page: Int,_ pages: Int) -> some View {
        let scores = r.scores(today)
        let last = max(0,(scores.count-1)/3)
        let index = min(last,totalsPage)
        let shown = Array(scores.dropFirst(index*3).prefix(3))
        return VStack(spacing:4) {
            HStack {
                Text("Done in " + Day.months[Day.parts(today).month!-1]).font(.chalk(16)).foregroundStyle(Color.butter)
                Spacer()
                if pages > 1 {
                    arrow(false,label:"Previous chores") { sheet = page-1 }.disabled(page == 0)
                    Text("Week page \(page+1) of \(pages)").font(.hand(14))
                    arrow(true,label:"More chores") { sheet = page+1 }.disabled(page == pages-1)
                } else if r.members.count > 1 {
                    Text("Click a name tag to swap").font(.hand(13)).foregroundStyle(Color.faded)
                }
            }.frame(height:29)
            HStack(spacing:5) {
                if last > 0 {
                    arrow(false,label:"Previous totals") { totalsPage = index-1 }.disabled(index == 0)
                }
                ForEach(shown,id:\.0.id) { p,n in
                    HStack(spacing:6) {
                        Text(p.tag).font(.hand(p.name.count > 10 ? 12:16,bold:true)).foregroundStyle(Color.magnet(p.id-1))
                            .lineLimit(2).minimumScaleFactor(0.85)
                        if (1...10).contains(n) && p.name.count <= (n > 5 ? 4:7) { Tallies(n:n) }
                        Text(String(n)).font(.chalk(19)).fixedSize()
                    }.frame(maxWidth:.infinity,minHeight:32)
                        .help("\(p.name) completed \(n)")
                        .rewrite("\(p.id):\(n)",enabled:animate)
                }
                if last > 0 {
                    arrow(true,label:"More totals") { totalsPage = index+1 }.disabled(index == last)
                }
            }.frame(height:38)
        }.frame(height:86)
    }
}

struct Tallies: View {
    let n: Int
    func span(_ k: Int) -> CGFloat { CGFloat(k/5)*26 + CGFloat(k%5)*5 }
    var body: some View {
        Canvas { ctx,_ in
            for i in 0..<n {
                var path = Path()
                let x = span(i)+3
                if i%5 == 4 {
                    path.move(to:CGPoint(x:x-22,y:15))
                    path.addLine(to:CGPoint(x:x-1,y:5))
                } else {
                    path.move(to:CGPoint(x:x,y:2+CGFloat(i%2)))
                    path.addLine(to:CGPoint(x:x-1,y:18))
                }
                ctx.stroke(path,with:.color(.cream.opacity(0.88)),style:StrokeStyle(lineWidth:1.9,lineCap:.round))
            }
        }.frame(width:span(n)+2,height:20)
    }
}
