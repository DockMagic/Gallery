import SwiftUI
import DockMagicKit

func stamp(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.timeZone = TimeZone(secondsFromGMT:0)
    f.dateFormat = "MMM d, HH:mm"
    return f.string(from:date)
}

struct Plot: View {
    let points: [Reading?]
    let future: Bool
    @State private var hover: Int?
    var body: some View {
        let color = future ? lilac : ice
        let rows = points.compactMap{$0}
        let selected = hover.flatMap { points.indices.contains($0) ? points[$0] : nil }
        let peak = rows.max { $0.kp < $1.kp }
        VStack(spacing:6) {
            HStack {
                Text(future ? "Forecast" : "Last 72 hours").foregroundStyle(color).bold()
                Spacer()
                if let p = selected ?? peak {
                    Text((selected == nil ? "Peak " : "")+"Kp "+p.value+"  ·  "+stamp(p.date))
                        .monospacedDigit()
                } else { Text("No readings") }
            }
            GeometryReader { g in
                HStack(alignment:.bottom,spacing:3) {
                    ForEach(points.indices,id:\.self) { i in
                        let reading = points[i]
                        RoundedRectangle(cornerRadius:3)
                            .fill(LinearGradient(colors:[hover == i ? .white : color,color.opacity(0.4)],startPoint:.top,endPoint:.bottom))
                            .frame(height:max(2,g.size.height*(reading?.kp ?? 0)/9))
                            .opacity(reading == nil ? 0 : 1)
                            .frame(maxHeight:.infinity,alignment:.bottom)
                            .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:3))
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if case .active(let point) = phase {
                        hover = Int(point.x/max(1,g.size.width)*Double(points.count))
                    } else { hover = nil }
                }
            }.frame(height:44)
        }.font(.system(size:12))
    }
}

struct AuroraPanel: View {
    let c: PopupContext
    @ObservedObject var model = SkyModel.shared
    func setting<T>(_ path: WritableKeyPath<SkyState,T>, _ state: SkyState) -> Binding<T> {
        Binding(get:{state[keyPath:path]},set:{ value in
            guard !c.isPreview else { return }
            model.state[keyPath:path] = value
            Task { await model.save() }
        })
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = c.isPreview ? Date(timeIntervalSince1970:1797955200) : tick.date
            let failed = c.isPreview ? c.previewState == .failed : !model.error.isEmpty
            let busy = c.isPreview ? c.previewState == .loading : model.loading
            let s = c.isPreview ? (failed || busy ? SkyState() : SkyState.demo(now)) : model.state
            let p = s.current
            let fresh = p?.fresh(c.isPreview ? now : Date()) == true
            let title = fresh ? p!.verdict(s.latitude) : p != nil ? "Old reading" : busy ? "Checking sky…" : "Kp unavailable"
            VStack(spacing:12) {
                VStack(alignment:.leading,spacing:6) {
                    HStack {
                        Text("Aurora Odds").font(.system(size:15,weight:.semibold))
                        Spacer()
                        Text("Kp "+(p?.value ?? "–")).bold().monospacedDigit()
                            .padding(.horizontal,11).padding(.vertical,5)
                            .background(midnight.opacity(0.72),in:Capsule())
                    }
                    Text(title).font(.system(size:30,weight:.bold,design:.rounded))
                    Text(p.map{"Oval edge ≈ \(Int($0.edge.rounded()))°  ·  \(Int((90-$0.edge).rounded()))° from pole"} ?? "Waiting for a current Kp estimate")
                        .font(.system(size:12,weight:.medium))
                }
                .shadow(color:.black,radius:3).padding(.horizontal,16).padding(.bottom,12)
                .frame(maxWidth:.infinity).frame(height:126)
                .background(Horizon(kp:p?.kp ?? 0,time:0))
                .clipShape(RoundedRectangle(cornerRadius:16))
                VStack(spacing:5) {
                    HStack {
                        Text("Magnetic latitude").bold()
                        Spacer()
                        Text("\(Int(s.latitude))° N / S").bold().foregroundStyle(ice)
                    }
                    Slider(value:Binding(get:{s.latitude},set:{setting(\.latitude,s).wrappedValue = $0.rounded()}),in:0...90).accessibilityLabel("Magnetic latitude")
                    Text("Rough guide only. Look for clear, dark skies.")
                        .font(.system(size:12)).foregroundStyle(.white.opacity(0.75)).frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,5)
                VStack(spacing:11) {
                    Plot(points:s.bars(now,future:false),future:false)
                    Plot(points:s.bars(now,future:true),future:true)
                    HStack {
                        Text("3-hour bars  ·  UTC")
                        Spacer()
                        Text("Kp 0–9  ·  Hover for details")
                    }.font(.system(size:11)).foregroundStyle(.white.opacity(0.72))
                }.padding(12).background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:14))
                HStack {
                    Toggle("",isOn:setting(\.alerts,s)).labelsHidden().toggleStyle(.switch).controlSize(.small).accessibilityLabel("Threshold alerts")
                    Text(s.blocked && !s.alerts ? "Alerts off · Check permissions" : "Alert when Kp rises to")
                    Spacer()
                    Text("\(s.threshold)").bold()
                    Stepper("",value:setting(\.threshold,s),in:1...9).labelsHidden().accessibilityLabel("Kp threshold")
                }.padding(.horizontal,5)
                HStack {
                    Text(busy ? "Updating…" : failed ? (c.isPreview ? "Update failed" : model.error) : fresh ? "Latest Kp" : "Last Kp")
                    if let p { Text(stamp(p.date)+" UTC") }
                    Spacer()
                    Button { Task { await model.load() } } label: {
                        Image(systemName:"arrow.clockwise").frame(width:24,height:22)
                    }.buttonStyle(.plain).disabled(busy || c.isPreview).accessibilityLabel("Refresh")
                }.font(.system(size:12)).foregroundStyle(failed ? Color.orange : .white.opacity(0.78)).padding(.horizontal,5)
            }
            .disabled(!c.isPreview && !model.ready)
            .font(.system(size:14)).foregroundStyle(.white).tint(ice)
            .padding(16).frame(width:c.size.width,height:c.size.height)
            .background(LinearGradient(colors:[Color(red:0.11,green:0.13,blue:0.26),midnight],startPoint:.topLeading,endPoint:.bottomTrailing))
        }
    }
}
