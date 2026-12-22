import SwiftUI
import DockMagicKit

struct Hydrograph:View {
    let w:Window
    @State private var hover:Int?
    var body:some View {
        VStack(spacing:6) {
            HStack {
                if let i = hover {
                    Text("\(stamp(w.keys[i]))   ·   \(number(w.points[i])) m³/s")
                } else {
                    Text("PAST 14 DAYS  /  m³/s")
                    Spacer()
                    Text("FORECAST  /  14 DAYS")
                }
            }.font(.system(size:11,weight:.bold,design:.monospaced))
            HStack(spacing:4) {
                VStack(alignment:.trailing) {
                    Text(number(w.top))
                    Spacer()
                    Text("0")
                }.font(.system(size:11,design:.monospaced)).padding(.vertical,4)
                GeometryReader { geo in
                Canvas { g,s in
                    let width = Double(s.width)-12
                    let h = Double(s.height)-20
                    func point(_ index:Int,_ v:Double) -> CGPoint {
                        CGPoint(x:6+width*Double(index)/28,y:9+h*(1-v/w.top))
                    }
                    func rule(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ dash:[CGFloat] = [],_ weight:CGFloat = 1) {
                        var p = Path(); p.move(to:a); p.addLine(to:b)
                        g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:weight,dash:dash))
                    }
                    for i in 0...28 {
                        rule(point(i,0),point(i,w.top),ink.opacity(i == 14 ? 0.65:i%7 == 0 ? 0.19:0.065))
                    }
                    for i in 0...4 {
                        let v = w.top*Double(i)/4
                        rule(point(0,v),point(28,v),ink.opacity(0.16))
                    }
                    for i in 1...28 {
                        guard let a = w.points[i-1],let b = w.points[i] else {continue}
                        let start = point(i-1,a), end = point(i,b)
                        var p = Path(); p.move(to:start); p.addLine(to:end)
                        p.addLine(to:point(i,0)); p.addLine(to:point(i-1,0)); p.closeSubpath()
                        g.fill(p,with:.color(moss.opacity(i>14 ? 0.1:0.23)))
                        rule(start,end,i>14 ? moss:ink,[],2.3)
                    }
                    if let v = w.limit {rule(point(0,v),point(28,v),rust,[5,3],1.7)}
                    if let i = hover {rule(point(i,0),point(i,w.top),ink,[],1.5)}
                    for i in 0...28 {
                        guard let v = w.points[i] else {continue}
                        let pt = point(i,v)
                        let big = i == w.peak || i == 14 || i == hover
                        let r:Double = big ? 5:1.6
                        let circle = Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2))
                        g.fill(circle,with:.color(i == w.peak ? rust:i>14 ? moss:ink))
                        if big {g.stroke(circle,with:.color(.white),lineWidth:1.6)}
                    }
                }.onContinuousHover { phase in
                    if case .active(let p) = phase {
                        hover = min(28,max(0,Int(((p.x-6)*28/(geo.size.width-12)).rounded())))
                    } else {hover = nil}
                }
            }
            }
            ZStack {
                HStack { Text(stamp(w.keys[0])); Spacer(); Text(stamp(w.keys[28])) }
                Text("Today · UTC").bold()
            }.font(.system(size:12,design:.monospaced))
        }.padding(12).foregroundStyle(ink).background(Color(red:0.96,green:0.97,blue:0.91),in:RoundedRectangle(cornerRadius:10))
    }
}

struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = Station.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let r = model.snapshot(c.isPreview,c.previewState,c.previewExample,clock.date)
            let w = Window(r,clock.date)
            let failed = (c.isPreview ? c.previewState == .failed:model.failed) || (r.fetched != nil && w.today == nil)
            let busy = c.isPreview ? c.previewState == .loading:model.busy
            let minutes = max(0,Int(clock.date.timeIntervalSince(r.fetched ?? clock.date)/60))
            let age = minutes < 60 ? "\(minutes) min ago":"\(minutes/60) h ago"
            VStack(alignment:.leading,spacing:11) {
                HStack {
                    Image(systemName:"water.waves").foregroundStyle(lime)
                    Text("River Gauge").font(.system(size:18,weight:.bold))
                    Spacer()
                    Text(busy ? "Loading…" : r.fetched == nil ? "" : (failed || minutes > 360 ? "Stale · ":"Updated ") + age)
                        .foregroundStyle(lime)
                    if r.site != nil {
                        Button {Task {await model.refresh()}} label:{Image(systemName:"arrow.clockwise").frame(width:22,height:22)}
                            .buttonStyle(.plain).help("Refresh discharge").disabled(busy)
                    }
                }
                HStack {
                    TextField("Town or city",text:Binding(get:{model.record.query},set:{
                        model.record.query = String($0.prefix(90)); model.matches = []; model.message = ""
                    })).onSubmit {Task {await model.search()}}
                    Button("Search") {Task {await model.search()}}
                        .disabled(model.record.query.trimmingCharacters(in:.whitespacesAndNewlines).count<2)
                }.disabled(busy || (!model.ready && !c.isPreview)).controlSize(.large)
                if !model.matches.isEmpty || !model.message.isEmpty {
                    Text(model.message.isEmpty ? "Choose a place · Changing places clears the alert line." : model.message).foregroundStyle(lime)
                    ForEach(model.matches) { place in
                        Button {
                            model.record.select(place); model.failed = false; model.matches = []
                            Task {await model.refresh()}
                        } label:{
                            HStack {Image(systemName:"mappin"); Text(place.title).lineLimit(1); Spacer(); Image(systemName:"chevron.right")}
                                .padding(10).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:7))
                        }.buttonStyle(.plain).disabled(busy)
                    }
                    Button("Dismiss") {model.matches = []; model.message = ""}
                    Spacer()
                } else if let site = r.site, w.today != nil {
                    VStack(alignment:.leading,spacing:4) {
                        Text(site.title).lineLimit(1).font(.system(size:14,weight:.semibold)).foregroundStyle(lime)
                        HStack(alignment:.center) {
                            Image(systemName:w.arrow).font(.title2.bold()).foregroundStyle(lime)
                            Text(number(w.today)).font(.system(size:29,weight:.bold,design:.rounded)).minimumScaleFactor(0.65).lineLimit(1)
                            Text("m³/s")
                            Spacer()
                            if let i = w.peak {
                                VStack(alignment:.trailing,spacing:2) {
                                    Text("●  Forecast peak · "+stamp(w.keys[i])).foregroundStyle(Color(red:1,green:0.73,blue:0.53))
                                    Text(number(w.points[i])+" m³/s").bold()
                                }
                            } else {Text("No forecast")}
                        }
                    }
                    Hydrograph(w:w)
                    HStack {
                        Text(w.warning ? "⚠ Alert" : "Alert line").bold().foregroundStyle(w.warning ? Color.orange:lime)
                        TextField("Off",text:Binding(get:{c.isPreview ? r.line:model.record.line},set:{model.record.line = String($0.prefix(24))}))
                            .frame(width:108).controlSize(.large)
                        Text("m³/s")
                        Spacer()
                        Button("Clear") {model.record.line = ""}.disabled(r.line.isEmpty)
                    }
                    Text(!r.line.isEmpty && w.limit == nil ? "Use a positive number like 1250.50 (up to 8 whole digits)." : w.warning ? "Today’s flow meets or exceeds your line." : "The tile warns when today’s flow reaches your line.")
                        .foregroundStyle(lime)
                } else {
                    Spacer()
                    VStack(spacing:12) {
                        Image(systemName:failed ? "wifi.exclamationmark":"water.waves").font(.system(size:44)).foregroundStyle(lime)
                        Text(r.site?.title ?? "Find your river").font(.title2.bold())
                        Text(r.site == nil ? "Search for a town near the river, then choose a match to see four weeks of daily flow." : failed ? "Flow unavailable. Retry or search for a nearby town." : "Fetching daily river flow…")
                            .frame(maxWidth:280).multilineTextAlignment(.center)
                    }.frame(maxWidth:.infinity)
                    Spacer()
                }
                if model.saveFailed {Text("Settings could not be saved.").foregroundStyle(.orange)}
                Text("Modelled daily flow near the place, not measured depth or an official warning. Check local flood alerts.")
                    .foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal:false,vertical:true)
            }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
                .font(.system(size:12,weight:.medium)).monospacedDigit().foregroundStyle(.white).background(ink).preferredColorScheme(.dark)
        }.task {if !c.isPreview {await model.start()}}
    }
}
