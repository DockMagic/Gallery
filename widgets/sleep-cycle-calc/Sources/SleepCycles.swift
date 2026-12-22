import DockMagicKit
import SwiftUI
import Combine

struct SleepCycles: DockWidget {
    let id = "sleep-cycles"
    let name = "Sleep Cycles"
    let symbol = "moon.stars.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 436, height: 450)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Bed now"] }
    func tile(_ c: TileContext) -> some View { NightTile(c:c) }
    func popup(_ c: PopupContext) -> some View { NightPanel(c:c) }
}

struct Plan: Equatable {
    var alarm = 420
    var delay = 15
    init(_ saved: String? = nil) {
        let parts = (saved ?? "").split(separator:",", omittingEmptySubsequences:false)
        if parts.count == 2, let a = Int(parts[0]), let d = Int(parts[1]),
           (0..<1440).contains(a), (0...60).contains(d) {
            alarm = a
            delay = d
        }
    }
    var encoded: String { "\(alarm),\(delay)" }
    static func clock(_ mins:Int) -> String {
        String(format:"%02d:%02d",mins/60,mins%60)
    }
    static func time(_ date:Date, _ cal:Calendar = .current) -> String {
        clock(cal.component(.hour,from:date)*60 + cal.component(.minute,from:date))
    }
    struct Option {
        let count:Int
        let bed, asleep, wake:Date
    }
    func options(_ now:Date, forward:Bool = false, cal:Calendar = .current) -> [Option] {
        let minute = cal.dateInterval(of:.minute,for:now)?.start ?? now
        let target = DateComponents(hour:alarm/60,minute:alarm%60,second:0)
        return [6,5,4].map { n in
            let duration = TimeInterval(n*5400)
            let buffer = TimeInterval(delay*60)
            let earliest = minute.addingTimeInterval(duration+buffer)
            let wake = forward ? earliest : cal.nextDate(after:earliest.addingTimeInterval(-1),
                matching:target,matchingPolicy:.nextTime) ?? earliest
            let asleep = wake.addingTimeInterval(-duration)
            return Option(count:n,bed:asleep.addingTimeInterval(-buffer),asleep:asleep,wake:wake)
        }.sorted { forward ? $0.wake < $1.wake : $0.bed < $1.bed }
    }
}

@MainActor final class NightModel: ObservableObject {
    static let shared = NightModel()
    @Published var plan = Plan()
    @Published var ready = false
    @Published var problem = false
    private var loading = false
    private var write:Task<Void,Never>?
    func load() async {
        guard !ready && !loading else { return }
        loading = true
        defer { loading = false }
        do {
            plan = Plan(try await DM.storageGet("night.plan"))
            ready = true
            problem = false
        } catch { problem = true }
    }
    func change(_ delta:Int, delay:Bool = false) {
        if delay { plan.delay = min(60,max(0,plan.delay+delta)) }
        else { plan.alarm = (plan.alarm+1440+delta)%1440 }
        let value = plan.encoded
        let previous = write
        write = Task {
            await previous?.value
            do { try await DM.storageSet("night.plan", value); problem = false }
            catch { problem = true }
        }
    }
}

private let ice = Color(red:0.73,green:0.83,blue:1)
private let gold = Color(red:1,green:0.86,blue:0.57)
private let sky = LinearGradient(colors:[Color(red:0.075,green:0.13,blue:0.29),
    Color(red:0.025,green:0.045,blue:0.13)],startPoint:.topLeading,endPoint:.bottomTrailing)
private func serif(_ size:CGFloat) -> Font { .system(size:size,design:.serif) }
private let sample = Calendar.current.startOfDay(for:Date()).addingTimeInterval(19*3600)

struct StarArc: View {
    let links:Int
    let seconds:Double
    var body: some View {
        Canvas { g,s in
            let r = min(5,s.height*0.24,s.width/CGFloat(links+1)*0.38)
            var line = Path()
            for i in 0...links {
                let t = CGFloat(i)/CGFloat(links)
                let x = r+2+t*(s.width-2*r-4)
                let y = s.height-r-2-(s.height-2*r-4)*4*t*(1-t)
                let point = CGPoint(x:x,y:y)
                if i == 0 { line.move(to:point) } else { line.addLine(to:point) }
            }
            g.stroke(line,with:.color(.white.opacity(0.76)),lineWidth:0.85)
            for i in 0...links {
                let t = CGFloat(i)/CGFloat(links)
                let x = r+2+t*(s.width-2*r-4)
                let y = s.height-r-2-(s.height-2*r-4)*4*t*(1-t)
                let pulse = 0.75+0.25*cos(seconds*1.2-Double(i)*1.4+Double(links))
                let a = r*(i%2 == 0 ? 1 : 0.74)
                var star = Path()
                for j in 0..<8 {
                    let angle = CGFloat(j)*CGFloat.pi/4
                    let radius = j%2 == 0 ? a : a*0.34
                    let p = CGPoint(x:x+radius*cos(angle),y:y+radius*sin(angle))
                    if j == 0 { star.move(to:p) } else { star.addLine(to:p) }
                }
                star.closeSubpath()
                g.fill(Path(ellipseIn:CGRect(x:x-a,y:y-a,width:2*a,height:2*a)),with:.color(ice.opacity(0.18*pulse)))
                g.fill(star,with:.color((i == links ? gold : .white).opacity(pulse)))
            }
        }
    }
}

struct NightTile: View {
    let c:TileContext
    @ObservedObject private var model = NightModel.shared
    var body: some View {
        TimelineView(.everyMinute) { tick in
            let plan = c.isPreview ? Plan() : model.plan
            let next = plan.options(c.isPreview ? sample : tick.date)[0]
            let w = c.size.width, h = c.size.height
            let size = min((w-9)/2.8,h >= 36 && h < 43 ? 13 : h >= 57 ? h*0.36 : h*0.42,36)
            let show = c.isPreview ? c.previewState != .loading : model.ready
            let shape = RoundedRectangle(cornerRadius:min(14,h*0.24))
            ZStack {
                shape.fill(sky)
                shape.fill(.white.opacity(c.isPressed ? 0.22 : c.isHovered ? 0.11 : 0))
                if c.isPopupOpen { shape.strokeBorder(gold,lineWidth:1.5) }
                if !show || size < 10.9 {
                    Image(systemName:"moon.stars.fill").font(.system(size:min(w,h)*0.56)).foregroundStyle(gold)
                } else {
                    VStack(spacing:0) {
                        if h >= 57 {
                            StarArc(links:next.count,seconds:0).frame(width:min(104,w*0.75),height:h*0.23)
                        }
                        Text(Plan.time(next.bed)).font(serif(size).weight(.medium)).monospacedDigit()
                        if h >= 36 && w >= 51 {
                            Text("Bedtime").font(serif(min(15,max(10,h*0.17)))).foregroundStyle(ice)
                        }
                    }
                }
            }.foregroundStyle(.white).frame(width:w,height:h)
            .tileValue(show ? "Bedtime \(Plan.time(next.bed))" : "Sleep Cycles")
        }.task { if !c.isPreview { await model.load() } }
    }
}

struct NightPanel: View {
    let c:PopupContext
    @ObservedObject private var model = NightModel.shared
    @State private var reverse = false
    var forward:Bool { c.isPreview ? c.previewExample == "Bed now" : reverse }
    var plan:Plan { c.isPreview ? Plan() : model.plan }
    func step(_ amount:Int,_ label:String, delay:Bool = false) -> some View {
        Button { model.change(amount,delay:delay) } label: {
            Image(systemName:amount < 0 ? "minus" : "plus").font(.system(size:11,weight:.medium))
                .frame(width:24,height:24).background(ice.opacity(0.13),in:Circle())
        }.accessibilityLabel(label).disabled(delay && !(0...60).contains(plan.delay+amount))
    }
    func tab(_ title:String,_ mode:Bool) -> some View {
        Button { reverse = mode } label: {
            Text(title).font(serif(15)).frame(maxWidth:.infinity).frame(height:32)
                .foregroundStyle(forward == mode ? Color.white : ice)
                .background(ice.opacity(forward == mode ? 0.19 : 0),in:Capsule())
        }
    }
    func day(_ date:Date,_ now:Date) -> String {
        let cal = Calendar.current
        if cal.isDate(date,inSameDayAs:now) { return "Today" }
        if let tomorrow = cal.date(byAdding:.day,value:1,to:now), cal.isDate(date,inSameDayAs:tomorrow) { return "Tomorrow" }
        return date.formatted(.dateTime.locale(Locale(identifier:"en_US")).weekday(.wide))
    }
    func row(_ o:Plan.Option,_ now:Date,_ first:Bool) -> some View {
        let date = forward ? o.wake : o.bed
        return HStack(spacing:14) {
            VStack(spacing:2) {
                Text(Plan.time(date)).font(serif(26)).monospacedDigit().foregroundStyle(first ? gold : .white)
                Text(day(date,now)).foregroundStyle(ice)
            }.frame(width:86)
            VStack(spacing:5) {
                DMAnimation(c,fps:6) { s in StarArc(links:o.count,seconds:s) }.frame(height:28)
                Text("\(o.count) cycles  ·  \(o.count == 5 ? "7 h 30 min" : "\(o.count*3/2) h")").foregroundStyle(ice)
            }
            VStack(spacing:4) {
                Text("Asleep by").foregroundStyle(ice)
                Text(Plan.time(o.asleep)).font(serif(18))
                if !forward { Text("Wake \(Plan.time(o.wake))").foregroundStyle(ice) }
            }.frame(width:90)
        }.font(serif(13)).frame(height:74)
    }
    var body: some View {
        TimelineView(.everyMinute) { tick in
            let now = c.isPreview ? sample : tick.date
            VStack(spacing:0) {
                HStack {
                    Image(systemName:"moon.stars.fill").foregroundStyle(gold)
                    Text("Sleep Cycles").font(serif(23))
                    Spacer()
                    Text("Doze off").foregroundStyle(ice)
                    step(-1,"One minute less",delay:true)
                    Text("\(plan.delay) min").frame(width:45)
                    step(1,"One minute more",delay:true)
                }.frame(height:38)
                HStack(spacing:2) { tab("Wake at",false); tab("Bed now",true) }
                    .padding(3).background(.black.opacity(0.25),in:Capsule()).padding(.vertical,9)
                HStack {
                    Text(forward ? "Going to bed now" : "Usual alarm").foregroundStyle(ice)
                    Spacer()
                    if forward { Text(Plan.time(now)).font(serif(23)) }
                    else {
                        step(-60,"Earlier by one hour")
                        Text("Hour").font(serif(12))
                        step(60,"Later by one hour")
                        Text(Plan.clock(plan.alarm)).font(serif(23)).monospacedDigit()
                        step(-1,"Earlier by one minute")
                        Text("Minute").font(serif(12))
                        step(1,"Later by one minute")
                    }
                }.frame(height:38)
                HStack {
                    Text(forward ? "Wake times" : "Next bedtimes").foregroundStyle(gold)
                    Spacer()
                    Text("Estimated 90-minute cycles").foregroundStyle(ice)
                }.frame(height:34)
                ForEach(Array(plan.options(now,forward:forward).enumerated()),id:\.element.count) { index, option in
                    Rectangle().fill(ice.opacity(0.18)).frame(height:1)
                    row(option,now,index == 0)
                }
                Spacer(minLength:0)
                Text((c.previewState == .loading || (!c.isPreview && !model.ready && !model.problem)) ? "Restoring your settings" : model.problem ? "Settings unavailable" : "Cycle lengths vary. No alarm is set.").foregroundStyle(ice).font(serif(12))
            }.disabled(!c.isPreview && !model.ready)
            .buttonStyle(.plain).font(serif(14)).foregroundStyle(.white)
            .padding(18).frame(width:c.size.width,height:c.size.height).background(sky)
        }.task { if !c.isPreview { await model.load() } }
    }
}
