import DockMagicKit
import SwiftUI

struct TrailTime: DockWidget {
    let id = "trail-time"
    let name = "Trail Time"
    let symbol = "figure.hiking"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var previewExamples:[String] { ["Overnight"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:452,height:554)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Sheet(c:c) }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    var body:some View {
        let (plan,state) = book.display(c.isPreview,c.previewState,c.previewExample)
        let full = c.tier == .full
        let side = c.edge != .bottom
        let e = plan.result
        let title = state == .loading ? "Loading" : state == .failed ? "Retry" : state == .unsaved ? "Unsaved" : plan.legs.isEmpty ? "Plan hike" : e == nil ? "Edit hike" : "Arrive"
        let arrival = e.map{Plan.time($0.arrival)} ?? title
        let turn = e?.turn.map{Plan.time($0)} ?? "Too late"
        let color = (e?.spare ?? 0) < 0 ? rust : pine
        let day = (e?.arrival ?? 0)/1440
        let map = Survey(legs:plan.legs)
            .overlay(alignment:.topLeading) {
                if day > 0 {
                    Text("+\(day)d").font(.system(size:10,weight:.bold)).foregroundStyle(paper).minimumScaleFactor(0.7).lineLimit(1).padding(.horizontal,2).background(pine).padding(.leading,3)
                }
            }
        let info = VStack(spacing:0) {
            if full {
                Text(e == nil ? "Trail Time" : state == .unsaved ? "Unsaved" : "Hike arrival")
                    .font(.system(size:side ? 10:12,weight:.bold,design:.serif))
            }
            Text(day == 0 ? arrival : String(arrival.prefix(5))).font(.system(size:e == nil ? (full ? 13:11) : full ? (side ? 18:min(38,c.size.height*0.4)) : c.tier == .compact ? 15:11,weight:.heavy,design:.rounded))
                .foregroundStyle(color)
            if full && e != nil {
                Text(e?.turn == nil ? "Too late":"Turn "+turn).font(.system(size:side || turn.count > 5 ? 10:12,weight:.bold))
            }
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.68).padding(.horizontal,3)
        .frame(maxWidth:.infinity)
        Group {
            if side {
                VStack(spacing:0) {
                    map
                    info.padding(.top,full ? 2:0).padding(.bottom,full ? 4:2)
                }
            } else {
                HStack(spacing:0) {
                    map.frame(width:c.size.width*(full ? 0.43:0.38))
                    info
                }
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .foregroundStyle(pine).background(c.isPressed ? Color.yellow:paper)
        .clipShape(RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(c.isPopupOpen ? rust:c.isHovered ? pine:ochre.opacity(0.5),lineWidth:c.isPopupOpen || c.isHovered ? 2.5:0.7))
        .scaleEffect(c.isPressed ? 0.94:1)
        .tileValue(e == nil ? title:"Arrival \(arrival), turn back \(turn)")
        .task { if !c.isPreview { await book.load() } }
    }
}

struct Sheet:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    func edit(_ change:(inout Plan)->Void) {
        guard !c.isPreview else { return }
        change(&book.plan)
        book.save()
    }
    func field(_ label:String,_ key:WritableKeyPath<Plan,String>,_ valid:Bool)->some View {
        let plan = book.display(c.isPreview,c.previewState,c.previewExample).0
        return VStack(alignment:.leading,spacing:4) {
            Text(label).font(.system(size:12,weight:.semibold))
            box(label,plan[keyPath:key],valid) { s in edit{$0[keyPath:key] = s} }
        }
    }
    func box(_ label:String,_ value:String,_ valid:Bool,_ set:@escaping(String)->Void)->some View {
        TextField(label,text:Binding(get:{value},set:set))
            .textFieldStyle(.plain).font(.system(size:14,weight:.medium,design:.rounded))
            .padding(.horizontal,8).frame(height:29)
            .background(.white.opacity(0.45),in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(valid ? ochre.opacity(0.55):rust,lineWidth:valid ? 0.8:1.5))
    }
    func summary(_ p:Plan,_ phase:Phase)->some View {
        VStack(alignment:.leading,spacing:6) {
            Text("Trail Time").font(.system(size:25,weight:.bold,design:.serif))
            if let e = p.result {
                Text("Arrival   "+Plan.time(e.arrival)).font(.system(size:18,weight:.bold)).lineLimit(1).minimumScaleFactor(0.7)
                Text("Turn back   "+(e.turn.map{Plan.time($0)} ?? "Too late")).bold()
                Text(e.status).foregroundStyle(e.spare < 0 ? rust:pine).bold()
                Text(Plan.duration(e.elapsed)+" including rests").font(.caption).lineLimit(1).minimumScaleFactor(0.85)
            } else if phase == .loading { Text("Opening your plan…") }
            else if phase == .failed {
                Text("Can’t read this plan. Saved data is untouched.")
                Button("Try again") { Task { await book.load() } }.bold()
            } else {
                Text(p.legs.isEmpty ? "When will you get back?" : "Check the marked fields.").bold()
                Text(p.legs.isEmpty ? "Add each leg, including the way back, to estimate your arrival." : "HH:mm · Pace 0.1–10 ×\nRest and margin 0–1440 min\nUp to 1000 km and 20,000 m per leg. One must exceed zero.").font(.system(size:13))
            }
        }.frame(width:190,alignment:.leading)
    }
    var body:some View {
        let (p,phase) = book.display(c.isPreview,c.previewState,c.previewExample)
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:12) {
                summary(p,phase)
                VStack(spacing:3) {
                    Survey(legs:p.legs,large:true).border(ochre.opacity(0.6))
                }
            }.frame(height:145)
            if p.legs.isEmpty { Rectangle().fill(ochre.opacity(0.5)).frame(height:1) } else { Profile(legs:p.legs) }
            if phase == .ready || phase == .unsaved {
                controls(p)
                HStack {
                    Text("Walk legs").font(.system(size:18,weight:.bold,design:.serif))
                    Spacer()
                    if phase == .unsaved { Button("Unsaved · Retry") { book.save() }.foregroundStyle(rust) }
                    if p.legs.count < 100 {
                        Button { edit{$0.legs.append(Leg())} } label:{
                            Label("Add leg",systemImage:"plus").bold().padding(.horizontal,11).frame(height:29).foregroundStyle(paper).background(pine,in:Capsule())
                        }
                    } else { Text("100 leg limit") }
                }
                rows(p)
                Text("Naismith’s rule  ·  1 h per 5 km + 1 h per 600 m climbed.\nTurn halfway to sunset after setting aside the margin. Split rests equally.")
                    .font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
            } else { Survey(legs:[],large:true) }
        }
        .padding(16).frame(width:c.size.width,height:c.size.height)
        .buttonStyle(.plain).foregroundStyle(pine).tint(rust).background(paper)
        .environment(\.colorScheme,.light)
        .task { if !c.isPreview { await book.load() } }
    }
    func controls(_ p:Plan)->some View {
        VStack(spacing:7) {
            HStack {
                field("Start",\.start,Plan.clock(p.start) != nil)
                field("Sunset",\.sunset,Plan.clock(p.sunset) != nil)
                field("Rest · min",\.rest,Plan.number(p.rest,0...1440) != nil)
                field("Margin · min",\.margin,Plan.number(p.margin,0...1440) != nil)
                field("Pace ×",\.pace,Plan.number(p.pace,0.1...10) != nil)
            }
            HStack {
                Button { edit{$0.tomorrow = !($0.tomorrow ?? false)} } label:{
                    Label("Next-day sunset",systemImage:p.tomorrow == true ? "checkmark.square.fill":"square").frame(height:22)
                }
                Spacer()
                Text("24-hour time  ·  Pace above 1 is slower")
            }.font(.system(size:12,weight:.medium))
        }
    }
    func rows(_ p:Plan)->some View {
        VStack(spacing:4) {
            if p.legs.isEmpty {
                Spacer()
                Text("No legs yet").font(.system(size:17,weight:.bold,design:.serif))
                Text("Choose Add leg, then enter kilometres and metres climbed.")
                    .font(.system(size:12))
                Spacer()
            } else {
                HStack {
                    Text("Leg").frame(width:30)
                    Text("Distance · km").frame(maxWidth:.infinity)
                    Text("Climb · m").frame(maxWidth:.infinity)
                    Text("Walking").frame(width:90)
                    Spacer().frame(width:25)
                }.font(.system(size:12,weight:.semibold))
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack {
                            ForEach(p.legs.indices,id:\.self) { i in
                                row(i,p.legs[i],Plan.number(p.pace,0.1...10)).id(i)
                            }
                        }.padding(.vertical,3)
                    }.onChange(of:p.legs.count) { old,n in if n > old { proxy.scrollTo(n-1) } }
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(ochre.opacity(p.legs.isEmpty ? 0.55:0),style:StrokeStyle(lineWidth:1,dash:[4,4])).allowsHitTesting(false))
    }
    func row(_ i:Int,_ leg:Leg,_ pace:Double?)->some View {
        HStack {
            Text("\(i+1)").frame(width:30)
            box("km",leg.km,leg.distance != nil && !(leg.distance == 0 && leg.rise == 0)) { s in edit{if $0.legs.indices.contains(i) { $0.legs[i].km = s }} }
            box("m",leg.climb,leg.rise != nil && !(leg.distance == 0 && leg.rise == 0)) { s in edit{if $0.legs.indices.contains(i) { $0.legs[i].climb = s }} }
            Group {
                if let m = leg.minutes, let pace { Text(Plan.duration(max(1,Int(ceil(m*pace-1e-9))))) }
                else { Text("—") }
            }.font(.system(size:12)).frame(width:90)
            Button { edit{if $0.legs.indices.contains(i) { $0.legs.remove(at:i) }} } label:{
                Image(systemName:"minus.circle").foregroundStyle(rust).frame(width:25,height:26)
            }.accessibilityLabel("Remove leg \(i+1)")
        }
    }
}
