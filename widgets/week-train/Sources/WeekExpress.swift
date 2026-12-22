import SwiftUI
import Combine
import DockMagicKit

struct WeekExpress: DockWidget {
    let id = "week-express"
    let name = "Week Express"
    let symbol = "tram.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 464, height: 366)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewExamples: [String] { ["Seaside"] }
    func tile(_ c: TileContext) -> some View { ExpressTile(c: c) }
    func popup(_ c: PopupContext) -> some View { ExpressPanel(c: c) }
}

struct Hours: Equatable {
    var start = 540
    var end = 1020
    var encoded: String { "\(start),\(end)" }
    static func parse(_ string: String) -> Hours {
        let parts = string.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]),
              a >= 0, b < 1440, a < b else { return Hours() }
        return Hours(start: a, end: b)
    }
}

@MainActor final class Schedule: ObservableObject {
    static let shared = Schedule()
    @Published var hours = Hours()
    @Published var ready = false
    @Published var problem = false
    private var pending: Task<Void, Never>?
    private let key = "week-express.hours"
    func load() async {
        guard !ready else { return }
        do {
            let value = try await DM.storageGet(key)
            guard !ready else { return }
            hours = Hours.parse(value ?? "")
            ready = true
            problem = false
        } catch { if !ready { problem = true } }
    }
    func update(_ new: Hours) {
        hours = new
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                try await DM.storageSet(key, new.encoded)
                problem = false
            } catch { problem = true }
        }
    }
}

struct Trip {
    static let days = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    let index: Int
    let percent: Int
    let remaining: Int
    var day: String { Self.days[index] }
    var stop: Int { remaining == 0 ? 5 : index }
    var countdown: String {
        if remaining == 0 { return "At the seaside" }
        let d = remaining / 1440, h = remaining / 60 % 24, m = remaining % 60
        return (d > 0 ? "\(d)d " : "") + (h > 0 || d > 0 ? "\(h)h " : "") + "\(m)m"
    }
    init(_ date: Date, _ hours: Hours, calendar cal: Calendar = .current) {
        let weekday = (cal.component(.weekday, from: date) + 5) % 7
        index = weekday
        let friday = cal.date(byAdding: .day, value: 4 - weekday, to: date)!
        let finish = cal.date(bySettingHour: hours.end / 60, minute: hours.end % 60, second: 0, of: friday)!
        remaining = max(0, Int(ceil(finish.timeIntervalSince(date) / 60)))
        let span = hours.end - hours.start
        let now = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        let done = weekday * span + min(span, max(0, now - hours.start))
        percent = remaining == 0 ? 100 : min(99, done * 20 / span)
    }
    static func sample(_ sea: Bool) -> Trip {
        let cal = Calendar(identifier: .gregorian)
        return Trip(cal.date(from: DateComponents(year: 2026, month: 7, day: sea ? 11 : 8, hour: 13))!, Hours(), calendar: cal)
    }
}

let ink = Color(red: 0.14, green: 0.22, blue: 0.26)
let cream = Color(red: 1, green: 0.95, blue: 0.81)
let redPaint = Color(red: 0.88, green: 0.22, blue: 0.14)
let pine = Color(red: 0.02, green: 0.39, blue: 0.35)
let honey = Color(red: 1, green: 0.71, blue: 0.17)

struct Engine: View {
    let phase: Double
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x: s.width/60, y: s.height/60)
            func block(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double,_ color: Color) {
                g.fill(Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            if s.width < 13 {
                block(28-12*sin(phase),11,17,10,5,.white)
                block(4,21,25,27,1,redPaint)
                block(4,34,52,14,1,redPaint)
                block(39,21,10,15,1,ink)
                block(7,46,14,14,7,ink)
                block(36,46,14,14,7,ink)
                return
            }
            for i in 0..<3 {
                let t = (phase/4 + Double(i)/3).truncatingRemainder(dividingBy: 1)
                let r = 3 + t*4
                let x = 43 - 29*t, y = 21 - 14*t
                block(x-r*1.5,y-r,3*r,2*r,r,.white.opacity(1-t*t))
                block(x-r,y-r*1.45,2*r,2*r,r,.white.opacity(1-t*t))
            }
            block(40,26,8,12,1,ink)
            block(37,24,14,5,2,ink)
            block(22,33,32,15,6,redPaint)
            block(45,33,5,15,1,honey)
            block(5,22,23,25,2,redPaint)
            block(10,26,13,12,2,cream)
            block(2,18,29,6,3,ink)
            block(4,43,52,6,2,honey)
            block(3,47,54,4,2,Color.brown)
            for x: Double in [15.0,33,48] {
                let r = x == 15 ? 9.0 : 7.0
                block(x-r,60-2*r,2*r,2*r,r,ink)
                block(x-3,57-r,6,6,3,honey)
            }
        }
    }
}

struct Railway<Train: View>: View {
    let stop: Int
    let large: Bool
    @ViewBuilder let train: () -> Train
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { geo in
            let w = Double(geo.size.width), h = Double(geo.size.height)
            let size = large ? 68 : min(max(10,h-6),w*0.39)
            let inset = large ? 38 : size/2+3
            let step = (w-2*inset)/5
            let rail = Double(h) - (large ? 13.0 : (h < 14 ? 1.8 : 6))
            Canvas { g,_ in
                func box(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ r:Double,_ color:Color) {
                    g.fill(Path(roundedRect:CGRect(x:x,y:y,width:a,height:b),cornerRadius:r),with:.color(color))
                }
                func triangle(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ color:Color) {
                    var p = Path()
                    p.move(to:CGPoint(x:x-a,y:y))
                    p.addLine(to:CGPoint(x:x,y:y-b))
                    p.addLine(to:CGPoint(x:x+a,y:y))
                    g.fill(p,with:.color(color))
                }
                if large {
                    box(321,14,43,43,22,honey)
                    for x: Double in [30.0, 190, 263] {
                        box(x,24,45,10,5,.white)
                        box(x+11,16,20,16,8,.white)
                    }
                    for (x,b) in [(61.0,65.0),(116.0,87.0),(225.0,62.0)] {
                        triangle(x,rail,76,b,Color(red:0.38,green:0.68,blue:0.64))
                        triangle(x,rail-b*0.72,76*0.28,b*0.28,cream)
                    }
                    box(0,rail-30,w,45,0,Color(red:0.64,green:0.79,blue:0.36))
                    box(330,rail-41,w-330,55,0,Color(red:0.11,green:0.68,blue:0.78))
                    for i in 0..<5 { box(344+Double(i)*24,rail-33+Double(i%2)*7,14,3,2,cream) }
                    for x: Double in [19.0,64,139,157,259,297,314] {
                        box(x-3,rail-32,6,21,1,.brown)
                        triangle(x,rail-23,13,34,pine)
                        triangle(x,rail-36,10,28,pine)
                    }
                    for x: Double in [94.0,205,237] {
                        box(x-13,rail-39,26,25,2,cream)
                        box(x-5,rail-31,10,17,1,pine)
                        triangle(x,rail-39,17,16,redPaint)
                    }
                    box(394,rail-78,19,43,2,cream)
                    box(394,rail-62,19,10,0,redPaint)
                    box(391,rail-80,25,5,2,ink)
                    box(395,rail-94,17,14,1,honey)
                    triangle(403.5,rail-94,14,12,redPaint)
                    box(380,rail-42,49,16,8,cream)
                } else {
                    if h > 16 {
                        for x in [0.12,0.22,0.68] {
                            triangle(w*x,rail-h*0.12,h*0.36,h*0.5,Color(red:0.39,green:0.69,blue:0.65))
                            triangle(w*x,rail-h*0.48,h*0.101,h*0.14,cream)
                        }
                        box(w*0.85-h*0.13,h*0.11,h*0.26,h*0.26,h*0.13,honey)
                    }
                    box(0,rail-h*0.21,w,h*0.21+5,0,Color(red:0.61,green:0.8,blue:0.4))
                    box(w*0.82,rail-h*0.21,w*0.18,h*0.21+5,0,.cyan)
                }
                let r = large ? 6.0 : (h < 14 ? 0.8 : 1.7)
                for x in stride(from: 3.0,to:Double(w),by:large ? 12 : 6) {
                    box(x,rail-1,large ? 6 : 3,large ? 10 : 5,1,.brown)
                }
                box(0,rail,w,large ? 5 : 2,0,ink)
                for i in 0...5 {
                    let x = inset+step*Double(i)
                    box(x-r,rail+(large ? 2 : 1)-r,2*r,2*r,r,i <= stop ? honey : cream)
                }
            }
            train().frame(width:size,height:size)
                .position(x: inset+step*Double(stop), y:rail-size/2)
                .animation(reduce ? nil : .easeInOut(duration: 1.6), value: stop)
        }
        .background(LinearGradient(colors:[Color(red:0.34,green:0.77,blue:0.94),Color(red:0.84,green:0.95,blue:0.92)],startPoint:.top,endPoint:.bottom))
        .clipped()
    }
}

struct ExpressTile: View {
    let c: TileContext
    @ObservedObject var model = Schedule.shared
    var body: some View {
        TimelineView(.periodic(from: Calendar.current.dateInterval(of:.minute,for:.now)!.start, by: 60)) { tick in
            let t = c.isPreview ? Trip.sample(c.previewExample == "Seaside") : Trip(tick.date, model.hours)
            let w = c.size.width, h = c.size.height
            let font = max(h >= 30 ? 13 : 11,min(h*0.33,w*0.26))
            VStack(spacing: 0) {
                Text(w > font*6.25 ? t.day : String(t.day.prefix(3)))
                    .font(.system(size:font,weight:.heavy,design:.rounded))
                    .foregroundStyle(ink)
                    .frame(width:w-8,height:font*1.15+(h < 36 ? 1 : 4))
                Railway(stop:t.stop,large:false) {
                    DMAnimation(c,fps:6) { Engine(phase:$0) }
                }
            }
            .frame(width:w,height:h)
            .background(c.isPopupOpen ? honey : cream)
            .clipShape(RoundedRectangle(cornerRadius:h*0.18))
            .overlay(RoundedRectangle(cornerRadius:h*0.18).strokeBorder(c.isHovered ? honey : ink.opacity(0.15),lineWidth:c.isHovered ? 2 : 1))
            .scaleEffect(c.isPressed ? 0.93 : 0.98)
            .tileValue(t.day + ", " + t.countdown)
        }
        .task { if !c.isPreview { await model.load() } }
    }
}

struct ExpressPanel: View {
    let c: PopupContext
    @ObservedObject var model = Schedule.shared
    var hours: Hours { c.isPreview ? Hours() : model.hours }
    func picker(_ start: Bool) -> some View {
        let base = Calendar.current.date(from:DateComponents(year:2024,month:1,day:15))!
        func date(_ m:Int) -> Date { base.addingTimeInterval(Double(m)*60) }
        let range = start ? 0...(hours.end-1) : (hours.start+1)...1439
        let binding = Binding<Date>(get: { date(start ? hours.start : hours.end) }, set: { value in
            let m = Calendar.current.component(.hour,from:value)*60 + Calendar.current.component(.minute,from:value)
            guard range.contains(m) else { return }
            model.update(start ? Hours(start:m,end:hours.end) : Hours(start:hours.start,end:m))
        })
        return DatePicker(start ? "Start" : "Finish", selection:binding, in:date(range.lowerBound)...date(range.upperBound), displayedComponents:.hourAndMinute)
            .labelsHidden().fixedSize().environment(\.locale,Locale(identifier:"en_US"))
            .disabled(!model.ready && !c.isPreview)
    }
    var body: some View {
        TimelineView(.periodic(from: Calendar.current.dateInterval(of:.minute,for:.now)!.start, by:60)) { tick in
            let t = c.isPreview ? Trip.sample(c.previewExample == "Seaside") : Trip(tick.date,hours)
            VStack(spacing:12) {
                HStack {
                    Text("Week Express").font(.system(size:22,weight:.heavy,design:.rounded))
                    Spacer()
                    Text(t.day).foregroundStyle(pine)
                }
                VStack(spacing:0) {
                    Railway(stop:t.stop,large:true) {
                        DMAnimation(c,fps:8) { Engine(phase:$0) }
                    }.frame(height:124)
                    HStack(spacing:0) {
                        ForEach(0..<6) { i in
                            Text(i == 5 ? "Seaside" : String(Trip.days[i].prefix(3)))
                                .font(.system(size:13,weight:.heavy,design:.rounded))
                                .foregroundStyle(i == t.stop ? cream : ink)
                                .frame(width:64,height:23)
                                .background(i == t.stop ? pine : .clear,in:Capsule())
                                .frame(maxWidth:.infinity)
                        }
                    }.frame(height:34).padding(.horizontal,2)
                }.background(.white.opacity(0.6)).clipShape(RoundedRectangle(cornerRadius:14))
                HStack(spacing:16) {
                    VStack(alignment:.leading,spacing:2) {
                        Text("Workweek done").font(.system(size:13,weight:.bold))
                        Text("\(t.percent)%").font(.system(size:30,weight:.heavy,design:.rounded)).foregroundStyle(pine)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    VStack(alignment:.leading,spacing:2) {
                        Text(t.stop == 5 ? "Weekend" : "Until the weekend").font(.system(size:13,weight:.bold))
                        Text(t.countdown).font(.system(size:24,weight:.heavy,design:.rounded)).frame(height:36)
                    }.frame(width:210,alignment:.leading)
                }.padding(.horizontal,8)
                HStack {
                    Text("Mon–Fri").font(.system(size:14,weight:.bold))
                    Spacer()
                    picker(true)
                    Text("to")
                    picker(false)
                    if model.problem && !c.isPreview {
                        Button("Retry") { Task { if model.ready { model.update(hours) } else { await model.load() } } }
                    }
                }.padding(.horizontal,12).frame(height:44).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:12))
            }
            .font(.system(size:16,weight:.bold,design:.rounded)).foregroundStyle(ink)
            .padding(16).frame(width:c.size.width,height:c.size.height)
            .background(cream).environment(\.colorScheme,.light)
        }
        .task { if !c.isPreview { await model.load() } }
    }
}
