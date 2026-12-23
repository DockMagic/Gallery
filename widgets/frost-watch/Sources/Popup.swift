import SwiftUI
import DockMagicKit

struct Glaze:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,9).frame(minWidth:29,minHeight:29)
            .background {
                let r = RoundedRectangle(cornerRadius:8)
                r.fill(LinearGradient(colors:[ice.opacity(configuration.isPressed ? 0.08:0.23),teal.opacity(0.42)],startPoint:.top,endPoint:.bottom))
                    .overlay(r.strokeBorder(ice.opacity(0.34)))
            }.opacity(enabled ? 1:0.48).contentShape(Rectangle())
    }
}
extension View {
    func insetGlass()->some View {
        background(RoundedRectangle(cornerRadius:9).fill(glass.opacity(0.68))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(ice.opacity(0.26))))
    }
}
struct WatchPopup:View {
    let c:PopupContext
    @ObservedObject var m = Plot.shared
    @State private var changing = false
    @State private var removing = false
    @State private var deletion:UUID?
    var o:Outlook {Outlook(m,c.isPreview,c.previewState,c.previewExample)}
    var body:some View {
        let f = o
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("Frost Watch").font(.system(size:21,weight:.semibold,design:.serif))
                Spacer()
                if let town = f.g.town {
                    Button {changing.toggle();removing = false;m.resetSearch()} label:{
                        HStack {Image(systemName:"mappin.and.ellipse");Text(changing ? "Back":town.name).lineLimit(1)}
                    }.help(town.label)
                    if !changing {
                        Button {Task {await m.refresh()}} label:{Image(systemName:"arrow.clockwise")}.disabled(f.busy).accessibilityLabel("Refresh forecast")
                    }
                }
            }
            if !m.storage.isEmpty {
                Button(m.storage){Task {if m.ready {await m.save()} else {await m.start()}}}.foregroundStyle(gold)
            }
            if !f.ready {
                Spacer()
                artwork(f,180)
                Text(f.error.isEmpty ? "Opening your garden":"Garden unavailable").frame(maxWidth:.infinity)
                Spacer()
            } else if changing || f.g.town==nil {
                finder(f)
            } else if let town = f.g.town {
                forecast(f,town)
                controls(f)
                plants(f,town)
            }
            HStack {
                Text("Weather by Open-Meteo")
                Spacer()
                Text("6 pm – 9 am · Town time")
            }.font(.system(size:11)).foregroundStyle(ice.opacity(0.85))
        }.padding(17).frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
            .background(Surface(radius:17)).foregroundStyle(.white).tint(mint)
            .buttonStyle(Glaze()).font(.system(size:14)).textFieldStyle(.plain)
            .task {
                if !c.isPreview {await m.start();m.now = Date()}
            }
    }
    func artwork(_ f:Outlook,_ size:CGFloat)->some View {
        Pane(low:f.shown?.low,line:f.g.line,preview:c.isPreview,covers:f.covers).id(f.key)
            .frame(width:size,height:size).frame(maxWidth:.infinity)
    }
    func field(_ hint:String,_ path:WritableKeyPath<Garden,String>)->some View {
        TextField("",text:Binding(get:{m.g[keyPath:path]},set:{v in
            if path == \Garden.query {m.resetSearch()}
            m.change{$0[keyPath:path] = v}
        }),prompt:Text(hint).foregroundColor(ice.opacity(0.7)))
        .padding(.horizontal,10).frame(height:32).insetGlass().accessibilityLabel(hint)
    }
    @ViewBuilder func finder(_ f:Outlook)->some View {
        let empty = m.matches.isEmpty
        if empty {Spacer()}
        artwork(f,empty ? 158:66)
        Text(changing ? "Change town":"Where’s your allotment?").font(.system(size:22,weight:.medium,design:.serif)).frame(maxWidth:.infinity)
        Text("Choose a match to watch seven nights for frost.").foregroundStyle(ice).frame(maxWidth:.infinity)
        HStack {
            field("Town or village",\Garden.query).onSubmit{Task {await m.search()}}
            Button(m.searching ? "Searching":"Find town"){Task {await m.search()}}.foregroundStyle(mint).disabled(m.searching)
        }
        if !m.message.isEmpty {Text(m.message).foregroundStyle(gold)}
        if empty {Spacer()} else {
            ScrollView {
                VStack {
                    ForEach(Array(m.matches.enumerated()),id:\.offset){_,t in
                        Button {m.select(t);changing = false} label:{
                            HStack {Text(t.label).multilineTextAlignment(.leading);Spacer();Image(systemName:"chevron.right")}
                        }
                    }
                }
            }
        }
        if changing {
            HStack {
                Button(removing ? "Confirm removal":"Remove town"){
                    if removing {m.select(nil);changing = false;removing = false} else {removing = true}
                }.foregroundStyle(coral)
                if removing {Button("Cancel"){removing = false}}
                Text("Keeps your plant list.").font(.caption)
            }
        }
    }
    @ViewBuilder func forecast(_ f:Outlook,_ town:Town)->some View {
        let age = f.g.age(f.now)
        HStack(spacing:14) {
            Pane(low:f.shown?.low,line:f.g.line,preview:c.isPreview,covers:f.covers).id(f.key).frame(width:105,height:105)
            VStack(alignment:.leading,spacing:4) {
                Text(f.title).font(.system(size:25,weight:.semibold,design:.serif)).foregroundStyle(f.tint)
                if let n = f.risk {
                    Text(f.when+" · "+town.format(n.day,"d MMM")+"  "+degrees(n.low)+"C").font(.system(size:18,weight:.semibold))
                } else if let n = f.shown {
                    Text("Lowest reading  "+degrees(n.low)+"C")
                } else {
                    Text(f.busy ? "Checking overnight lows":"Use refresh to try again.")
                }
                Text([f.error==f.title ? "":f.error,f.partial && f.shown != nil ? "Some lows missing":"",f.busy && !age.isEmpty ? "Refreshing":"",age].filter{!$0.isEmpty}.joined(separator:" · "))
                    .font(.system(size:12,weight:.medium)).foregroundStyle(f.old ? gold:ice)
            }
            Spacer()
        }.frame(height:106)
        if f.shown != nil {
            HStack(spacing:5) {
                ForEach(0..<7,id:\.self){i in
                    let n = f.week[i]
                    let risky = n?.risk(f.g.line) ?? false
                    let tone = n==nil ? ice:risky ? (n?.hard==true ? coral:gold):mint
                    VStack(spacing:4) {
                        Text(i==0 ? "Tonight":town.format(town.night(f.now,offset:i),"EEE d")).font(.system(size:11,weight:.medium))
                        Image(systemName:n==nil ? "questionmark":risky ? (n?.hard==true ? "exclamationmark.triangle.fill":"snowflake"):"leaf.fill").foregroundStyle(tone)
                        Text(n.map{degrees($0.low)} ?? "—").font(.system(size:15,weight:.bold)).minimumScaleFactor(0.7).lineLimit(1)
                    }.frame(maxWidth:.infinity).frame(height:72)
                        .background(RoundedRectangle(cornerRadius:10).fill(tone.opacity(0.105)).overlay(RoundedRectangle(cornerRadius:10).strokeBorder(tone.opacity(i==0 ? 0.96:0.29),lineWidth:i==0 ? 1.6:1)))
                }
            }
        } else {
            VStack(spacing:5) {
                Text(f.busy ? "Looking ahead seven nights":"No current lows available").font(.headline)
                Text(f.busy ? "Your plant list is ready below.":"Check your connection and network access.").foregroundStyle(ice)
            }.frame(maxWidth:.infinity).frame(height:72).insetGlass()
        }
    }
    @ViewBuilder func controls(_ f:Outlook)->some View {
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:6){
                Text("Frost at or below").font(.system(size:13))
                Button("−"){adjust(-1)}.disabled(f.g.line <= -2)
                Text(degrees(Double(f.g.line))+"C").fontWeight(.bold).frame(width:44)
                Button("+"){adjust(1)}.disabled(f.g.line>=20)
                Spacer()
                Button {
                    m.alertError = ""
                    m.change{$0.alerts.toggle()}
                    if m.g.alerts {Task {await m.refresh()}}
                } label:{Label(f.g.alerts ? "Alerts on":"Alerts off",systemImage:f.g.alerts ? "bell.fill":"bell.slash")}.foregroundStyle(f.g.alerts ? mint:ice)
            }
            Text(m.alertError.isEmpty ? "Hard frost below −2°C  ·  Alerts on a fresh risky forecast":m.alertError).font(.system(size:12)).foregroundStyle(ice)
        }
    }
    func adjust(_ delta:Int){
        m.change{$0.line = max(-2,min(20,$0.line+delta))}
        if m.error.isEmpty && !o.old {Task {await m.notify()}}
    }
    @ViewBuilder func plants(_ f:Outlook,_ town:Town)->some View {
        let day = town.night(f.now)
        let covered = f.g.plants.filter{$0.covered==day}.count
        let edit = f.g.editing != nil
        Rectangle().fill(ice.opacity(0.23)).frame(height:1)
        HStack {
            Text("Tender plants").font(.system(size:18,weight:.semibold,design:.serif))
            Spacer()
            Text("\(covered) of \(f.g.plants.count) covered tonight").font(.system(size:12)).foregroundStyle(mint)
        }
        HStack {
            field(edit ? "Edit plant":"Plant name",\Garden.draft).onSubmit{m.change{$0.commit()}}
            Button(edit ? "Save":"Add plant"){m.change{$0.commit()}}.foregroundStyle(mint).disabled(f.g.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            if edit {Button("Cancel"){m.change{$0.editing = nil;$0.draft = ""}}}
        }
        if f.g.plants.isEmpty {
            VStack(spacing:6) {
                Image(systemName:"leaf").font(.system(size:24)).foregroundStyle(mint)
                Text("Add tender plants, then tick each one as you cover it.").font(.system(size:13))
            }.frame(maxWidth:.infinity,maxHeight:.infinity).insetGlass()
        } else {
            ScrollView {
                LazyVStack(spacing:4) {
                    ForEach(f.g.plants){plant in
                        let done = plant.covered==day
                        HStack(spacing:6) {
                            Button {
                                m.change{g in if let i = g.plants.firstIndex(where:{$0.id==plant.id}) {g.plants[i].covered = done ? nil:town.night(Date())}}
                            } label:{
                                HStack {
                                    Image(systemName:done ? "checkmark.square.fill":"square").font(.system(size:17)).foregroundStyle(done ? mint:ice)
                                    Text(plant.name).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                                    Spacer()
                                }
                            }.accessibilityLabel(plant.name+(done ? ", covered":", uncovered"))
                            if deletion==plant.id {
                                Button("Confirm delete"){
                                    m.change{g in
                                        g.plants.removeAll{$0.id==plant.id}
                                        if g.editing==plant.id {g.editing = nil;g.draft = ""}
                                    }
                                    deletion = nil
                                }.foregroundStyle(coral)
                                Button("Cancel"){deletion = nil}
                            } else {
                                Button {m.change{$0.editing = plant.id;$0.draft = plant.name}} label:{Image(systemName:"pencil")}.disabled(edit || !f.g.draft.isEmpty).accessibilityLabel("Edit plant")
                                Button {deletion = plant.id} label:{Image(systemName:"trash")}.accessibilityLabel("Delete plant")
                            }
                        }
                    }
                }
            }
        }
    }
}
