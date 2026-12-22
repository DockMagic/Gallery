import DockMagicKit
import SwiftUI
struct Curve: View, Animatable {
    let day:Daylight
    let time:Double
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body:some View {
        VStack(spacing:5){
            HStack {
                Text(day.normal ? "TODAY’S UV" : "24-HOUR UV")
                Spacer()
                Text("Peak \(Int(day.peak.v.rounded())) at \(day.clock(day.peak.t))")
            }.font(.system(size:12,weight:.bold))
            Canvas { ctx,size in
                let top=max(9,day.peak.v)
                func xy(_ t:Double,_ v:Double)->CGPoint {
                    CGPoint(x:5+(size.width-10)*(t-day.rise)/(day.set-day.rise),y:size.height-6-(size.height-13)*v/top)
                }
                for v in [0.0,3,6,9] {
                    var p=Path()
                    p.move(to:xy(day.rise,v)); p.addLine(to:xy(day.set,v))
                    ctx.stroke(p,with:.color(navy.opacity(0.23)),style:StrokeStyle(lineWidth:1,dash:[3,3]))
                }
                guard progress > 0 else { return }
                var drawing = ctx
                if progress < 1 {
                    let edge = 5 + (size.width - 10) * progress
                    drawing.clip(to: Path(CGRect(x:0,y:0,width:edge,height:size.height)))
                }
                var p=Path()
                p.addLines(day.points.map{xy($0.t,$0.v)})
                var fill=p
                fill.addLine(to:xy(day.set,0)); fill.addLine(to:xy(day.rise,0)); fill.closeSubpath()
                drawing.fill(fill,with:.linearGradient(Gradient(colors:[ink(0xff7144),ink(0xffc737).opacity(0.25)]),startPoint:xy(day.rise,top),endPoint:xy(day.rise,0)))
                drawing.stroke(p,with:.color(sea),style:StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
                if progress >= 1 && (day.rise...day.set).contains(time) {
                    let dot=xy(time,day.uv(time))
                    var line=Path()
                    line.move(to:dot); line.addLine(to:xy(time,0))
                    ctx.stroke(line,with:.color(navy),lineWidth:1.5)
                    for r in [6.0,4.0] {
                        ctx.fill(Path(ellipseIn:CGRect(x:dot.x-r,y:dot.y-r,width:r*2,height:r*2)),with:.color(r==6 ? paper:navy))
                    }
                }
            }.frame(height:83)
            HStack {
                Label(day.clock(day.rise),systemImage:day.normal ? "sunrise.fill":"clock")
                Spacer()
                Text("Now  \(day.clock(time))")
                Spacer()
                Label(day.clock(day.set),systemImage:day.normal ? "sunset.fill":"clock")
            }.font(.system(size:12,weight:.semibold)).foregroundStyle(sea)
        }
    }
}
struct Poster:View {
    let c:PopupContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @ObservedObject var m=ShieldModel.shared
    let skinColors=[0xffdfbf,0xf5bd8d,0xd99057,0xb46b40,0x82402b,0x482721]
    let sensitivity=["Always burns","Burns easily","Sometimes burns","Rarely burns","Very rarely burns","Least prone to burning"]
    var preview:Bool { c.isPreview }
    var body:some View {
        TimelineView(.periodic(from:.now,by:30)){ tick in
            let date=tick.date
            let time=preview ? (c.previewExample=="Night" ? 75600.0:46200.0) : date.timeIntervalSince1970
            let demo=Daylight.demo
            let sample=c.previewExample=="Extreme" ? Daylight(zone:demo.zone,points:demo.points.map{PointUV($0.t,$0.v*1.35)}) : demo
            let day=preview ? sample:m.state.forecast?.day(date)
            let empty=preview ? c.previewState == .empty : m.editing || (m.ready && m.state.place == nil)
            let loading=preview ? c.previewState == .loading : !m.ready || (m.busy && day == nil)
            let age=preview ? 72:Int(date.timeIntervalSince(m.state.fetched ?? date)/60)
            let old=preview ? c.previewState == .failed : m.failed || age>60
            VStack(alignment:.leading,spacing:12){
                HStack {
                    Text("Sun Shield").font(.system(size:23,weight:.black,design:.serif)).fixedSize()
                    Spacer()
                    if !empty && !loading {
                        Button {m.editing=true} label:{
                            HStack(spacing:4){
                                Image(systemName:"mappin")
                                Text(preview ? "Miami, FL":m.state.place?.name ?? "City").lineLimit(1)
                                Image(systemName:"chevron.down")
                            }.font(.system(size:13,weight:.bold)).foregroundStyle(sea)
                        }.help(m.state.place?.label ?? "Change city")
                    }
                }
                if m.storageError && !preview {Text("Local storage unavailable. Changes may be lost.")}
                if empty { search }
                else if loading {
                    Spacer()
                    Sun(n:nil,size:96)
                        .frame(maxWidth:.infinity)
                    Text("Loading Sun Shield…").frame(maxWidth:.infinity)
                    if m.storageError { retry }
                    Spacer()
                } else {
                    if let day {
                        let n=Int(day.uv(time).rounded())
                        HStack(spacing:12){
                            Sun(n:n,size:78)
                            VStack(alignment:.leading,spacing:3){
                                Text("UV INDEX   /   "+words[level(n)].uppercased()).tracking(1).font(.system(size:12,weight:.black))
                                Text(old ? "Saved · \(age) min ago" : time<day.rise || time>day.set ? "After dark" : n>=8 ? "Seek shade" : n>=3 ? "Cover up" : "Low exposure")
                                    .font(.system(size:old ? 15:25,weight:.heavy,design:.serif))
                            }
                            Spacer()
                        }.padding(.horizontal,10).padding(.vertical,4).foregroundStyle(paper)
                            .background(sea,in:RoundedRectangle(cornerRadius:16))
                        Curve(day:day,time:time,progress:preview && c.previewExample == "Drawing" ? 0.5 : (preview || reduceMotion || revealed ? 1 : 0))
                            .onAppear {
                                guard !revealed, !preview else { return }
                                if reduceMotion { revealed = true }
                                else { withAnimation(.easeInOut(duration:0.95)) { revealed = true } }
                            }
                    } else {
                        Spacer()
                        Text("Today’s UV forecast is unavailable.").font(.headline)
                        if m.state.fetched != nil {Text("Last update \(age) min ago")}
                        retry
                        Spacer()
                    }
                    Rectangle().fill(navy.opacity(0.25)).frame(height:1)
                    controls(date,uv:day?.uv(time))
                }
            }.buttonStyle(.plain).padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .foregroundStyle(navy).background(paper).environment(\.colorScheme,.light)
        }
    }
    var retry:some View { Button("Try again"){ Task { await m.refresh() } }.foregroundStyle(sea) }
    var search:some View {
        VStack(spacing:m.matches.isEmpty ? 14 : 7){
            Spacer()
            if m.matches.isEmpty { Sun(n:nil,size:88) }
            Text("Where’s your sun?").font(.system(size:24,weight:.bold,design:.serif))
            Text("Enter a city to see its local UV forecast.").font(.system(size:13))
            HStack {
                TextField("City name",text:$m.state.draft).textFieldStyle(.plain).padding(9).background(.white,in:RoundedRectangle(cornerRadius:8))
                    .onChange(of:m.state.draft){_,_ in m.matches=[];m.message=""}
                    .onSubmit{if valid {Task{await m.search()}}}
                Button(m.busy ? "Wait…" : "Search"){Task{await m.search()}}.disabled(!valid).padding(9).foregroundStyle(paper).background(sea,in:Capsule())
            }.disabled(m.busy)
            if !m.message.isEmpty { Text(m.message).font(.caption) }
            ForEach(m.matches.indices,id:\.self){i in
                let p=m.matches[i]
                Button(p.label){m.choose(p)}.help(p.label).lineLimit(1).font(.system(size:13,weight:.bold)).foregroundStyle(sea).frame(height:20)
            }
            if m.state.place != nil {Button("Cancel"){m.editing=false}}
            Spacer()
        }.frame(maxWidth:.infinity)
    }
    var valid:Bool {m.state.draft.trimmingCharacters(in:.whitespacesAndNewlines).count>=2 && !m.busy}
    func controls(_ date:Date,uv:Double?)->some View {
        let skin=preview ? 2:m.state.skin
        let estimate=Exposure(skin:skin,uv:uv)
        let state=preview ? ShieldState(skin:skin,applied:date.addingTimeInterval(-300)) : m.state
        let left=state.remaining(date,uv:uv)
        let burnText = skin == nil ? "Pick a type" : uv == 0 ? "UV zero" : estimate.label
        return VStack(alignment:.leading,spacing:8){
            HStack {
                Text("Skin type").bold()
                Spacer()
                Text(skin.map{sensitivity[$0]} ?? "Choose by sun sensitivity").font(.system(size:12)).foregroundStyle(sea)
            }
            HStack(spacing:8){
                ForEach(0..<6,id:\.self){i in
                    Button {m.state.skin=i} label:{
                        RoundedRectangle(cornerRadius:9).fill(ink(skinColors[i])).frame(height:30)
                            .overlay {if skin==i {Image(systemName:"checkmark").bold().foregroundStyle(i<3 ? navy:paper)}}
                            .overlay(RoundedRectangle(cornerRadius:9).stroke(navy.opacity(skin==i ? 1:0.15),lineWidth:skin==i ? 2:1))
                    }.help("Type \(i+1) · "+sensitivity[i]).accessibilityLabel(sensitivity[i])
                }
            }
            HStack {
                Text("Time to burn · unprotected").font(.system(size:13,weight:.semibold))
                Spacer()
                Text(burnText).bold().foregroundStyle(sea)
            }
            HStack {
                Text(left.map{$0==0 ? "Reapply now":"Reapply in ~\($0) min"} ?? "Reapply in ~\(estimate.interval) min").font(.system(size:16,weight:.bold))
                Spacer()
                Button("Applied now"){m.state.applied = .now}.font(.system(size:12,weight:.bold)).padding(9).foregroundStyle(paper).background(navy,in:Capsule())
            }
            Text("Rough estimate only at current UV. Skin damage can occur sooner. Follow the label and reapply right after swimming or sweating.").font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
        }.font(.system(size:14))
    }
}
