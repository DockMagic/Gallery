import SwiftUI
import DockMagicKit

extension View {
    func plate(_ color:Color = steel)->some View {
        background(color,in:RoundedRectangle(cornerRadius:7))
          .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(paper.opacity(0.13)))
    }
}
func stamp(_ d:Date, now:Date = Date(), calendar:Calendar = .current)->String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.calendar = calendar
    f.timeZone = calendar.timeZone
    f.dateFormat = "HH:mm"
    if calendar.isDate(d,inSameDayAs:now) {return "Today " + f.string(from:d)}
    if let tomorrow = calendar.date(byAdding:.day,value:1,to:now), calendar.isDate(d,inSameDayAs:tomorrow) {
        return "Tomorrow " + f.string(from:d)
    }
    f.dateFormat = calendar.isDate(d,equalTo:now,toGranularity:.year) ? "MMM d · HH:mm" : "MMM d yyyy · HH:mm"
    return f.string(from:d)
}

extension Manifest {
    func startAdvice(_ now:Date)->String {
        if size.isEmpty || speed.isEmpty {return "Enter size and speed to compare links"}
        guard issue == nil else {return "Check your transfer details"}
        guard let limit = latest() else {return "Set a deadline to see when to start"}
        if let start {return start <= limit ? "Started on time" : "Started after the latest start"}
        let seconds = limit.timeIntervalSince(now)
        if seconds < 0 {return "Too late to finish by the deadline"}
        if seconds < 60 {return "Start now"}
        let minutes = Int(seconds/60)
        let days = minutes/1440, hours = minutes/60%24
        let parts = [(days,"d"),(hours,"h"),(minutes%60,"m")]
        return "Start within " + parts.filter{$0.0 > 0}.map{String($0.0)+$0.1}.joined(separator:" ")
    }
}
struct DispatchPanel:View {
    let c:PopupContext
    @ObservedObject var store = Depot.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var choosing = false
    @State private var draft = Date()
    func field(_ label:String,_ key:WritableKeyPath<Manifest,String>,_ p:Manifest,_ unit:WritableKeyPath<Manifest,String>?,_ choices:[String])->some View {
        VStack(alignment:.leading,spacing:6){
            Text(label).font(.system(size:12,weight:.semibold)).foregroundStyle(paper.opacity(0.82))
            HStack(spacing:3){
                TextField("0",text:Binding(get:{p[keyPath:key]},set:{s in
                    store.plan[keyPath:key] = s
                    store.save()
                })).textFieldStyle(.plain).accessibilityLabel(label).font(.system(size:16,weight:.semibold)).lineLimit(1)
                if let unit {
                    Menu {
                        ForEach(choices,id:\.self){ choice in
                            Button(choice){store.plan[keyPath:unit] = choice;store.save()}
                        }
                    } label:{
                        HStack(spacing:3){
                            Text(p[keyPath:unit])
                            Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
                        }.fixedSize().foregroundStyle(gold)
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                } else {Text("%").foregroundStyle(gold)}
            }.padding(.horizontal,10).frame(height:37).plate()
        }
    }
    func row(_ p:Manifest,_ label:String,_ speed:Double?,_ now:Date)->some View {
        let own = speed == nil
        let time = p.seconds(speed)
        let date = p.latest(speed)
        return HStack(spacing:0){
            Text(label).frame(width:100,alignment:.leading)
            Text(time.map{Manifest.label($0)} ?? (p.number(p.size) != nil && p.number(p.efficiency).map{$0<=100} == true && (!own || p.number(p.speed) != nil) ? "Out of range" : "—")).frame(width:103,alignment:.leading)
            Spacer()
            if let date {
                if date <= now {Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(gold).help("Start time has passed").padding(.trailing,4)}
                Text(stamp(date,now:now)).font(.system(size:12,weight:.medium))
            } else {Text("—")}
        }.font(.system(size:13,weight:own ? .bold : .medium)).foregroundStyle(own ? gold : paper)
        .padding(.horizontal,10).frame(height:32).background(own ? gold.opacity(0.13) : .clear,in:RoundedRectangle(cornerRadius:6))
    }
    func picker(_ p:Manifest)->some View {
        VStack(spacing:14){
            Text("Finish by").font(.headline)
            DatePicker("Date",selection:$draft,displayedComponents:.date).datePickerStyle(.graphical).labelsHidden().tint(gold)
            HStack {
                ForEach([Calendar.Component.hour,.minute],id:\.self){part in
                    HStack {
                        ForEach([-1,1],id:\.self){step in
                            if step == 1 {Text(String(format:"%02d",Calendar.current.component(part,from:draft))).font(.title2.bold())}
                            Button {
                                draft = Calendar.current.date(byAdding:part,value:step,to:draft) ?? draft
                            } label:{Image(systemName:step < 0 ? "minus" : "plus").frame(width:28,height:30).plate()}.accessibilityLabel((step < 0 ? "Subtract " : "Add ") + (part == .hour ? "hour" : "minute"))
                        }
                    }
                    if part == .hour {Text(":")}
                }
            }
            HStack {
                Button("Cancel"){choosing = false}.padding(9)
                Button("Set deadline"){store.plan.deadline = Calendar.current.dateInterval(of:.minute,for:draft)?.start;store.save();choosing = false}.padding(9).foregroundStyle(ink).plate(gold)
            }
        }.padding(18).plate(ink).shadow(radius:10)
    }
    var body:some View {
        let p = c.isPreview ? Manifest.example(c.previewState,running:c.previewExample == "On the road",finished:c.previewExample == "Finished") : store.plan
        let loading = c.isPreview ? c.previewState == .loading : store.loading
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let active = p.start != nil
        let locked = loading || failed || active
        ClockFace(plan:p,live:!c.isPreview,popup:true){ now in
            let left = p.end?.timeIntervalSince(now) ?? p.duration
            let status = loading ? "Loading plan" : failed ? "Couldn’t read saved plan" : active ? (left <= 0 ? "Estimate complete" : "\(Int(p.progress(now)*100))% · \(Manifest.label(left)) left") : p.issue ?? Manifest.label(left)
            VStack(spacing:0){
                HStack {
                    Text("Transfer Haul").font(.system(size:19,weight:.bold,design:.rounded))
                    Spacer()
                    Text(status).foregroundStyle(gold).font(.system(size:p.issue == nil ? 16 : 12,weight:.semibold))
                }.padding(.horizontal,18).frame(height:46)
                Group {
                    if !c.isPreview && !choosing && !reduceMotion && active && left > 0 && p.duration <= 300 {
                        let duration = p.duration
                        let start = p.start ?? now
                        DMAnimation(c, fps: 12) { _ in
                            Road(progress:min(1,max(0,Date().timeIntervalSince(start)/duration)))
                                .transaction { $0.disablesAnimations = true }
                        }
                    } else {
                        Road(progress:p.progress(now),dimmed:p.size.isEmpty || p.speed.isEmpty)
                    }
                }.frame(height:116)
                VStack(spacing:12){
                    HStack(spacing:9){
                        field("Backup size",\.size,p,\.unit,Manifest.units).frame(width:151)
                        field("Link speed",\.speed,p,\.rate,["Mbps","Gbps"]).frame(width:151)
                        field("Efficiency",\.efficiency,p,nil,[])
                    }.disabled(locked)
                    HStack{
                        Text("Finish by").fontWeight(.semibold)
                        Spacer()
                        Button {
                            draft = p.deadline ?? Date(timeIntervalSince1970:ceil(Date().timeIntervalSince1970/60)*60+3600)
                            choosing = true
                        } label:{
                            Label(p.deadline.map {stamp($0,now:now)} ?? "Set deadline",systemImage:"calendar").padding(.horizontal,10).frame(height:30).plate().foregroundStyle(gold)
                        }
                        if p.deadline != nil {Button("Clear"){store.plan.deadline = nil;store.save()}.frame(height:30)}
                    }.disabled(loading || failed)
                    VStack(spacing:2){
                        HStack(spacing:0){
                            Text("LINK").frame(width:100,alignment:.leading)
                            Text("DURATION")
                            Spacer()
                            Text("LATEST START")
                        }.font(.system(size:11,weight:.bold)).tracking(1).foregroundStyle(paper.opacity(0.68)).padding(.horizontal,10).frame(height:23)
                        row(p,"100 Mbps",100,now)
                        row(p,"1 Gbps",1000,now)
                        row(p,"10 Gbps",10000,now)
                        row(p,"Your link",nil,now)
                    }.padding(.vertical,5).background(Color.black.opacity(0.17),in:RoundedRectangle(cornerRadius:9))
                    Text(loading ? "Loading transfer details" : failed ? "Plan unavailable" : p.startAdvice(now))
                        .font(.system(size:17,weight:.semibold,design:.rounded))
                        .foregroundStyle(gold).frame(maxHeight:.infinity)
                    if store.unsaved && !c.isPreview {
                        Button("Changes unsaved · Retry"){store.save()}.foregroundStyle(gold)
                    } else {
                        Text(note(p,loading,failed)).font(.system(size:12)).foregroundStyle(paper.opacity(0.85))
                    }
                    Button {
                        if failed {Task {await store.load()}} else {store.toggle()}
                    } label:{
                        Text(failed ? "Retry loading" : active ? (left <= 0 ? "Back to estimate" : p.alert == true ? "Stop haul & cancel alert" : "Stop haul") : "Start haul")
                            .font(.system(size:15,weight:.bold)).frame(maxWidth:.infinity).frame(height:39)
                            .foregroundStyle(ink).plate(locked && !active && !failed || !active && p.issue != nil && !failed ? paper.opacity(0.55) : gold)
                    }.disabled(loading || store.busy || (!failed && !active && p.issue != nil))
                }.padding(16)
            }.background(ink)
            .overlay {
                if choosing || c.previewExample == "Deadline" {
                    Color.black.opacity(0.6).onTapGesture {choosing = false}
                    picker(p)
                }
            }
        }.foregroundStyle(paper).buttonStyle(.plain).monospacedDigit().environment(\.locale,Locale(identifier:"en_US")).preferredColorScheme(.dark)
    }
    func note(_ p:Manifest,_ loading:Bool,_ failed:Bool)->String {
        if failed {return "Saved data is untouched. Try reading it again."}
        if loading {return "Reading your local settings"}
        if !c.isPreview && !store.warning.isEmpty {return store.warning}
        if p.duration > 2592000 {return "Alerts off · scheduling is limited to 30 days"}
        if let end = p.end {return "Estimated finish · \(stamp(end)) · Alert \(p.alert == true ? "on" : "off")"}
        return "1 byte = 8 bits   •   MB, GB, TB are decimal   •   MiB, GiB, TiB are binary"
    }
}
