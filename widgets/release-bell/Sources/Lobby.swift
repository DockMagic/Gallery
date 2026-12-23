import SwiftUI
import DockMagicKit

struct Lobby: View {
    let c: PopupContext
    @ObservedObject var desk = Desk.shared
    @State private var removing: UUID?
    var rows: [Project] {
        if !c.isPreview { return desk.book.projects }
        if c.previewState == .empty || c.previewState == .loading { return [] }
        return ["atelier/lantern","north/wayfinder","studio/folio"].enumerated().map { i,name in
            let day = Date(timeIntervalSince1970:1781697600-Double(i)*86400)
            let item = Edition(id:i,tag_name:["v4.2.0","v1.9.3","v3.1.0"][i],published_at:day,html_url:"",body:["New color profiles for night scenes.\nImproved contrast in the inspector.","Fixes route imports on slow connections.","Adds a split view for long documents."][i])
            return Project(name:name,latest:item,unseen:i<2,checked:day,error:c.previewState == .failed ? "Offline." : nil)
        }
    }
    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : !desk.loaded
        let list = rows
        let count = list.filter(\.unseen).count
        VStack(spacing:12) {
            HStack(spacing:10) {
                DecoFan()
                VStack(spacing:2) {
                    Text("Release Bell").font(.system(size:24,weight:.bold,design:.serif))
                    Text("PUBLIC PROJECTS   ◆   \(list.count) / 30").tracking(1.2).font(.system(size:10,weight:.bold))
                }.foregroundStyle(ink).frame(maxWidth:.infinity,maxHeight:.infinity).background(BrassPlate())
                DecoFan()
            }.padding(.horizontal,6).frame(height:56).background(ink,in:RoundedRectangle(cornerRadius:9))
            HStack {
                TextField("owner/repository",text:Binding(get:{desk.book.draft},set:{desk.book.draft = String($0.prefix(140)); desk.message = ""; desk.save()}))
                    .textFieldStyle(.plain).font(.system(size:14)).padding(.leading,12).onSubmit { desk.add() }
                Button("Watch") { desk.add() }.buttonStyle(.plain).font(.system(size:13,weight:.bold)).padding(.horizontal,16).frame(height:32).background(gold,in:RoundedRectangle(cornerRadius:6)).foregroundStyle(ink)
            }.padding(4).background(Color(white:0.14),in:RoundedRectangle(cornerRadius:9)).disabled(loading)
            if !desk.message.isEmpty { Text(desk.message).foregroundStyle(gold).font(.system(size:12)).padding(5).background(ink) }
            if desk.book.muted { Text("Notifications off. Check notification permissions.").font(.system(size:12)).padding(5).background(ink) }
            if list.isEmpty {
                VStack(spacing:10) {
                    CounterBell(wave:loading ? 1 : 0).frame(width:98,height:80)
                    Text(loading ? (desk.message.isEmpty ? "Checking releases" : "Watchlist unavailable") : "Watch your first project")
                        .font(.system(size:20,weight:.medium,design:.serif))
                    Text(loading ? "Your saved projects will appear here." : "Enter the owner and repository above.\nThe bell rings for versions published after your first check.")
                        .font(.system(size:13)).foregroundStyle(ivory.opacity(0.78)).multilineTextAlignment(.center).frame(maxWidth:285)
                }.padding(18).background(ink,in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(gold.opacity(0.5)))
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    VStack(spacing:9) {
                        ForEach(list) { p in card(p) }
                    }.padding(.trailing,4)
                }
            }
            HStack {
                Image(systemName:"clock")
                Text("Hourly · Includes pre-releases")
                Spacer()
                Text("\(count) unseen")
                if count > 1 {
                    Button("Mark all seen") { desk.markAllSeen() }
                        .buttonStyle(.plain).padding(.horizontal,10).frame(height:26)
                        .foregroundStyle(ink).background(BrassPlate())
                }
            }.font(.system(size:11,weight:.medium)).foregroundStyle(gold)
                .padding(.horizontal,9).frame(height:34).background(ink,in:RoundedRectangle(cornerRadius:7))
        }
        .padding(18)
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(gold.opacity(0.68)).padding(6))
        .padding(4).background(Marble()).foregroundStyle(ivory)
        .environment(\.locale,Locale(identifier:"en_US"))
    }
    func card(_ p:Project) -> some View {
        VStack(alignment:.leading,spacing:3) {
            HStack {
                Text(p.name).font(.system(size:14,weight:.semibold)).lineLimit(1).truncationMode(.middle).help(p.name)
                    .padding(.horizontal,12).frame(height:26).foregroundStyle(ink).background(BrassPlate())
                if p.unseen { Text("NEW").tracking(1).font(.system(size:10,weight:.bold)).foregroundStyle(gold) }
                Spacer()
                if removing == p.id {
                    Button("Remove") { desk.book.projects.removeAll{$0.id == p.id}; desk.save(); removing = nil }
                    Button("Cancel") { removing = nil }
                } else {
                    Button { removing = p.id } label: { Image(systemName:"xmark").frame(width:22,height:22) }.help("Stop watching").accessibilityLabel("Stop watching")
                }
            }
            if let item = p.latest {
                Button { Task { await desk.open(p) } } label: {
                    VStack(alignment:.leading,spacing:3) {
                        HStack {
                            Text(item.tag_name).font(.system(size:18,weight:.semibold,design:.serif)).lineLimit(1).help(item.tag_name)
                            Spacer()
                            Text(Edition.date(item.published_at)).fixedSize()
                            Image(systemName:"arrow.up.right")
                        }.foregroundStyle(gold)
                        Text(verbatim:item.body?.isEmpty == false ? item.body! : "No release notes.").lineLimit(2).multilineTextAlignment(.leading).foregroundStyle(ivory.opacity(0.85))
                    }.contentShape(Rectangle())
                }.help("Open release and mark as seen")
            } else if p.error == nil {
                Text(p.checked == nil ? "Checking releases…" : "No published releases yet.")
            }
            if let error = p.error { Text(error).foregroundStyle(gold) }
            HStack {
                if let checked = p.checked {
                Text((p.error == nil ? "Checked " : "Last success ") + Edition.date(checked,time:true)).font(.system(size:11)).foregroundStyle(ivory.opacity(0.68))
                }
                Spacer()
                if p.unseen {
                    Button("Mark seen") { desk.markSeen(p) }
                        .font(.system(size:12,weight:.semibold)).foregroundStyle(gold)
                        .padding(.horizontal,8).frame(height:23)
                        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(gold.opacity(0.65)))
                }
            }
        }.font(.system(size:13)).buttonStyle(.plain).padding(.horizontal,11).padding(.vertical,8)
        .background(Color(white:0.115),in:RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(gold.opacity(p.unseen ? 0.48 : 0.13)))
    }
}
