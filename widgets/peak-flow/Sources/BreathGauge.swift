import DockMagicKit
import SwiftUI
import Combine

struct BreathGauge: DockWidget {
    let id = "breath-gauge"
    let name = "Breath Gauge"
    let symbol = "wind"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 580,height: 514)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Yellow","Red","Older"] }
    func tile(_ c:TileContext)->some View {
        GaugeTile(c:c,m:c.isPreview ? FlowModel(c.previewState,c.previewExample) : .shared)
    }
    func popup(_ c:PopupContext)->some View {
        Journal(m:c.isPreview ? FlowModel(c.previewState,c.previewExample) : .shared)
    }
}

let ink = Color(red:0.035,green:0.20,blue:0.24)
let pine = Color(red:0.02,green:0.38,blue:0.31)
let plum = Color(red:0.35,green:0.2,blue:0.62)
let coral = Color(red:0.79,green:0.18,blue:0.07)
let cream = Color(red:1,green:0.986,blue:0.89)
func rounded(_ n:CGFloat)->Font { .system(size:n,weight:.bold,design:.rounded) }

struct Score {
    let value:Int
    let best:Int
    var ratio:Double { Double(value)/Double(best) }
    var zone:String { value*10 >= best*8 ? "Green" : value*2 >= best ? "Yellow":"Red" }
    var alert:Bool { zone != "Green" }
    var color:Color { alert ? (zone == "Red" ? Color(red:0.72,green:0.03,blue:0.11) : Color.yellow) : pine }
    var percent:String {
        let p = (value*100 + best/2)/best
        if p == 0 { return "<1%" }
        if (p == 50 || p == 80) && value*100 < best*p { return "<\(p)%" }
        return "\(p)%"
    }
    var degrees: Double { min(1080,max(120,720*ratio)) }
}

struct ReadingAge {
    let label:String
    let old:Bool
    init(_ key:String?,today:Date) {
        guard let key, let date=Days.date(String(key.prefix(8))) else {
            label="Peak flow"; old=false; return
        }
        let cal=Days.calendar
        old = cal.startOfDay(for:date) < cal.startOfDay(for:Days.move(today,-1))
        label = cal.isDate(date,inSameDayAs:today) ? (key.last=="A" ? "Today AM":"Today PM") : Days.label(date,cal.component(.year,from:date)==cal.component(.year,from:today) ? "MMM d":"MMM d ’yy")
    }
}

struct FlowScale {
    let levels:[Double]
    let high:Double
    let low:Double
    init(_ values:[Int],best:Int?) {
        levels=best.map { [Double($0)*0.8,Double($0)*0.5] } ?? []
        let all=values.map(Double.init)+levels
        high=(all.max() ?? 1).rounded(.up)
        low=(all.min() ?? 0).rounded(.down)
    }
    func y(_ value:Double,height:CGFloat)->CGFloat {
        high==low ? height/2 : 8+(height-16)*(high-value)/(high-low)
    }
}

enum Days {
    static var calendar:Calendar { Calendar(identifier:.gregorian) }
    static func move(_ d:Date,_ n:Int)->Date { calendar.date(byAdding:.day,value:n,to:d) ?? d }
    static func key(_ d:Date)->String {
        let c = calendar.dateComponents([.year,.month,.day],from:d)
        return String(format:"%04d%02d%02d",c.year ?? 0,c.month ?? 0,c.day ?? 0)
    }
    static func date(_ s:String)->Date? {
        guard s.count == 8,let y = Int(s.prefix(4)), let m = Int(s.dropFirst(4).prefix(2)),let d = Int(s.suffix(2)),
              let date = calendar.date(from:DateComponents(year:y,month:m,day:d)),key(date)==s else { return nil }
        return date
    }
    static func label(_ d:Date,_ format:String = "MMM d, yyyy")->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = format
        return f.string(from:d)
    }
}

struct LogBook:Codable {
    var best:Int?
    var entries:[String:Int] = [:]
    var draftKey:String?
    var drafts:[String:String]?
    var bestDraft:String?
    var version:Int?
    static func parse(_ raw:String)->Int? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !s.isEmpty,s.allSatisfy({ $0.isASCII && $0.isNumber }),let v = Int(s),(1...9999).contains(v) else { return nil }
        return v
    }
    var latest:String? { entries.keys.max() }
    func score(_ key:String?)->Score? {
        guard let key,let value = entries[key],let best,best>0 else { return nil }
        return Score(value:value,best:best)
    }
    func swing(_ day:String)->Int? {
        guard let a = entries[day+"A"],let b = entries[day+"B"] else { return nil }
        return abs(a-b)
    }
    func encode()->String? {
        guard let data = try? JSONEncoder().encode(self),data.count < 500000 else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func decode(_ raw:String)->LogBook? {
        guard let book = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              (book.version ?? 1)==1,(1...9999).contains(book.best ?? 1),
              book.entries.allSatisfy({ Days.date(String($0.key.prefix(8))) != nil && $0.key.count==9 && ($0.key.last=="A" || $0.key.last=="B") && (1...9999).contains($0.value) }),
              book.draftKey.map({ Days.date(String($0.dropLast())) != nil && ($0.last=="A" || $0.last=="B") }) ?? true else { return nil }
        return book
    }
}

final class FlowModel:ObservableObject {
    static let shared = FlowModel()
    @Published var book = LogBook()
    @Published var problem:String?
    @Published var angle = 0.0
    @Published var full = false
    let key = "breath.journal"
    var preview = false
    init() {
        problem="Opening log"
        Task { @MainActor in await reload() }
    }
    @MainActor func reload() async {
        do {
            let raw = try await DM.storageGet(key)
            problem=nil
            if let raw {
            if let saved = LogBook.decode(raw) { book = saved }
            else { problem = "Log unavailable" }
        }
        } catch { problem="Log unavailable" }
    }
    var pending:Task<Void,Never>?
    @Published var failedWrite=false
    init(_ state:PreviewState?,_ example:String?) {
        preview = true
        if state == .failed { problem = "Log unavailable"; return }
        if state == .loading { problem = "Opening log"; return }
        if state == .empty { return }
        book.best = 500
        for (i,a) in [345,360,395,330,385,420,400,415,390,410,435,405,430,440].enumerated() {
            if example=="Older" && i>7 { break }
            let day = Days.key(Days.move(Date(),i-13))
            book.entries[day+"A"] = a
            book.entries[day+"B"] = a + [40,55,25,50][i%4]
        }
        if example=="Older" {
            book.draftKey=Days.key(Days.move(Date(),-6))+"B"
            return
        }
        book.entries[Days.key(Date())+"B"] = example=="Red" ? 215 : example=="Yellow" ? 350 : 460
    }
    func write(_ raw:String) {
        let prior=pending
        pending=Task { @MainActor in
            await prior?.value
            do { try await DM.storageSet(key,raw); failedWrite=false }
            catch { failedWrite=true }
        }
    }
    func change(_ edit:(inout LogBook)->Void) {
        guard problem == nil else { return }
        var next = book
        edit(&next)
        next.version = 1
        guard let raw = next.encode() else { full = true; return }
        if !preview { write(raw) }
        full = false
        book = next
    }
}

struct Meadow:View {
    var body:some View {
        Canvas { ctx,s in
            let w=s.width,h=s.height
            for i in 0..<3 {
                let y=h*[0.77,0.84,0.91][i]
                var p=Path()
                p.move(to:.init(x:0,y:y))
                p.addCurve(to:.init(x:w,y:y-0.04*h),control1:.init(x:w*0.34,y:y+(i==1 ? -0.29:0.25)*h),control2:.init(x:w*0.72,y:y+(i==1 ? 0.29 : -0.3)*h))
                p.addLine(to:.init(x:w,y:h));p.addLine(to:.init(x:0,y:h))
                ctx.fill(p,with:.color([Color(red:0.72,green:0.86,blue:0.28),Color(red:0.44,green:0.76,blue:0.19),Color(red:0.16,green:0.59,blue:0.29)][i]))
            }
            for i in 0..<Int(w/5) {
                let x=CGFloat(i)*5+2,y=h*(0.90+CGFloat(i*13%9)/100)
                let r=min(2,h/45)
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r*2,height:r*2)),with:.color(i%3==0 ? .yellow:.white))
            }
        }.background(LinearGradient(colors:[Color(red:0.34,green:0.82,blue:1),Color(red:0.92,green:1,blue:0.96)],startPoint:.top,endPoint:.bottom))
    }
}

struct Wheel:View {
    let angle:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let d=min(g.size.width,g.size.height*0.84)
            let rod=max(2,d*0.063)
            ZStack(alignment:.top) {
                Capsule().fill(LinearGradient(colors:[.brown,cream,.brown],startPoint:.leading,endPoint:.trailing))
                    .frame(width:rod,height:g.size.height-d/2).offset(y:d/2)
                Canvas { ctx,_ in
                    ctx.translateBy(x:d/2,y:d/2)
                    ctx.scaleBy(x:d/100,y:d/100)
                    for color in [Color(red:1,green:0.18,blue:0.27),Color.orange,Color(red:0.02,green:0.49,blue:0.87),Color(red:0.66,green:0.16,blue:0.83)] {
                        var blade=Path()
                        blade.move(to:.zero)
                        blade.addLine(to:.init(x:-33,y:-33))
                        blade.addQuadCurve(to:.init(x:10,y:-29),control:.init(x:3,y:-39))
                        blade.addQuadCurve(to:.zero,control:.init(x:21,y:-15))
                        ctx.fill(blade,with:.linearGradient(Gradient(colors:[color,.black]),startPoint:.init(x:0,y:-35),endPoint:.init(x:0,y:12)))
                        var fold=Path()
                        fold.move(to:.zero);fold.addLine(to:.init(x:-33,y:-33))
                        fold.addQuadCurve(to:.init(x:9,y:-30),control:.init(x:-9,y:-38))
                        fold.addQuadCurve(to:.zero,control:.init(x:-7,y:-31))
                        ctx.fill(fold,with:.linearGradient(Gradient(colors:[.white,color,color]),startPoint:.init(x:12,y:-35),endPoint:.init(x:-24,y:-14)))
                        ctx.rotate(by:.degrees(90))
                    }
                }.frame(width:d,height:d).rotationEffect(.degrees(angle+14))
                    .animation(reduce ? nil : .timingCurve(0.18,0.42,0.42,1,duration:1.4),value:angle)
                    .shadow(color:ink.opacity(0.25),radius:d*0.012,y:d*0.02)
                Circle().fill(RadialGradient(colors:[.white,.yellow,.orange,.brown],center:.init(x:0.35,y:0.32),startRadius:0,endRadius:d*0.11))
                    .frame(width:d*0.19,height:d*0.19).offset(y:d*0.405)
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        }
    }
}

struct GaugeTile:View {
    let c:TileContext
    @ObservedObject var m:FlowModel
    @State private var now=Date()
    var body:some View {
        let s=c.size
        let side=c.edge != .bottom
        let stack=side && c.tier == .full
        let age=ReadingAge(m.book.latest,today:now)
        let full=c.tier == .full
        let score=m.book.score(m.book.latest)
        let prompt=m.failedWrite ? "Save failed" : m.problem ?? (m.book.best==nil ? "Set best":"Add flow")
        let h=s.height
        let tiny=h<39
        let art=stack ? s.width*0.51 : min(h*0.96,s.width*(side ? 0.32:0.36))
        let shape=RoundedRectangle(cornerRadius:min(14,h*0.19))
        ZStack {
            Meadow()
            let dated = score != nil && !m.failedWrite
            let wheelHeight = stack && dated ? h*0.74:h*0.94
            Wheel(angle:m.angle).frame(width:art,height:wheelHeight)
                .position(x:art/2+1,y:wheelHeight/2+h*0.03)
            if stack && dated {
                Text(age.label).font(rounded(max(10,h*0.16))).foregroundStyle(ink)
                    .padding(.horizontal,5).background(cream,in:Capsule())
                    .position(x:s.width/2,y:h*0.84)
            } else if !full && dated && age.old {
                if side && tiny {
                    Image(systemName:"clock.fill").font(.system(size:min(12,art-1)))
                        .foregroundStyle(ink).background(cream,in:Circle())
                        .position(x:art/2+1,y:h*0.70)
                } else {
                    Text("Old").font(rounded(10)).foregroundStyle(ink)
                        .padding(.horizontal,1).background(cream,in:Capsule())
                        .position(x:art/2+1,y:h*0.76)
                }
            }
            VStack(spacing:0) {
                if !side && full { Text(dated ? age.label:"Peak flow").font(rounded(max(10,h*0.17))) }
                if let score, !m.failedWrite {
                    Text(score.percent).font(rounded(max(12,h*(stack ? 0.25:0.37))))
                    Text((score.alert && !(tiny && side) ? "! ":"")+score.zone).font(rounded(max(10,h*(stack ? 0.17:0.19))))
                        .padding(.horizontal,tiny || side ? 0:5)
                        .foregroundStyle(score.zone=="Yellow" ? ink:.white)
                        .background(score.color,in:RoundedRectangle(cornerRadius:4))
                } else {
                    Text(side && tiny ? (m.failedWrite ? "Unsaved" : m.problem == "Opening log" ? "Loading" : m.problem != nil ? "Log error":prompt) : prompt).font(rounded(max(10,h*0.20))).lineLimit(2).multilineTextAlignment(.center)
                }
            }.foregroundStyle(ink).minimumScaleFactor(0.55)
            .frame(width:s.width-art-3)
            .position(x:(s.width+art)/2,y:h*(stack && dated ? 0.39:0.48))
        }.frame(width:s.width,height:h).clipShape(shape)
        .overlay(shape.strokeBorder(c.isPressed ? ink:c.isPopupOpen ? pine:c.isHovered ? .white:.clear,lineWidth:2))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){ _ in now=Date() }
        .onAppear {now=Date()}
        .tileValue(score.map{"Peak flow \(age.label), \($0.percent) of personal best, \($0.zone) zone"+($0.alert ? ". Follow your written action plan":"")} ?? prompt)
    }
}

struct FieldButton:ButtonStyle {
    var active=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(rounded(13)).padding(.horizontal,10).frame(height:31)
            .foregroundStyle(active ? cream:ink)
            .background(RoundedRectangle(cornerRadius:10).fill(active ? pine:Color.white.opacity(0.86))
                .shadow(color:ink.opacity(0.22),radius:0,y:configuration.isPressed ? 0:2))
            .opacity(configuration.isPressed ? 0.7:1)
    }
}

struct Journal:View {
    @ObservedObject var m:FlowModel
    @State private var today=Date()
    @State private var selected:String?
    @State private var offset=0
    @State private var editingBest=false
    @State private var deleting:String?
    var b:LogBook { m.book }
    var key:String { selected ?? b.draftKey ?? (Days.key(today)+(Days.calendar.component(.hour,from:today)<12 ? "A":"B")) }
    var morning:Bool { key.last=="A" }
    var day:String { String(key.prefix(8)) }
    var setting:Bool { editingBest || b.best==nil || b.bestDraft != nil }
    var raw:String {
        if setting { return b.bestDraft ?? b.best.map(String.init) ?? "" }
        return b.drafts?[key] ?? b.entries[key].map(String.init) ?? ""
    }
    var body:some View {
        VStack(spacing:0) {
            header
            VStack(spacing:12) {
                if let problem=m.problem {
                    Spacer()
                    Text(problem == "Opening log" ? "Peak flow journal" : "Couldn’t open your journal").font(rounded(22))
                    Text(problem=="Opening log" ? "Reading your local journal." : "Your saved journal could not be read. It has been left untouched.")
                    if problem != "Opening log" { Button("Try again"){ Task { await m.reload() } } }
                    Spacer()
                } else {
                    editor
                    chart
                }
            }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background { if m.problem == nil { cream } else { Meadow() } }
        }.font(rounded(13)).foregroundStyle(ink).buttonStyle(FieldButton())
        .environment(\.colorScheme,.light)
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){ _ in today=Date();selected=nil;offset=0;deleting=nil }
    }
    var header:some View {
        HStack(spacing:16) {
            Wheel(angle:m.angle).frame(width:126,height:143)
            VStack(alignment:.leading,spacing:3) {
                Text("Breath Gauge").font(rounded(19))
                if let k=b.latest,let score=b.score(k) {
                    HStack {
                        Text(score.percent).font(rounded(33))
                        Text((score.alert ? "! ":"")+score.zone+" zone").padding(6)
                            .foregroundStyle(score.zone=="Yellow" ? ink:.white).background(score.color,in:Capsule())
                        Text("\(score.value) L/min")
                    }
                    Text("Latest · "+Days.label(Days.date(String(k.prefix(8))) ?? today)+(k.last=="A" ? " · Morning":" · Evening"))
                    Text(score.alert ? "Follow your written action plan." : "Percentage of your personal best").font(rounded(14))
                } else {
                    Text(m.problem ?? (b.best==nil ? "Set your personal best":"Log your first peak flow")).font(rounded(23))
                    if m.problem==nil { Text("Record the best of three blows each morning and evening.") }
                }
            }.padding(.bottom,26)
            Spacer(minLength:0)
        }.padding(.horizontal,18).frame(height:150).background(Meadow())
    }
    func choose(_ newKey:String) {
        selected=newKey
        deleting=nil
    }
    var editor:some View {
        VStack(spacing:9) {
            HStack {
                if setting {
                    Text("Personal best").font(rounded(17))
                    Spacer()
                    if b.best != nil {
                        Button("Cancel"){ m.change{$0.bestDraft=nil}; editingBest=false; deleting=nil }
                    }
                } else {
                    Text(Days.label(Days.date(day) ?? today)).font(rounded(14))
                    if day != Days.key(today) {
                        Button("Today"){ offset=0; choose(Days.key(today)+String(key.suffix(1))) }
                    }
                    Button("Morning"){choose(day+"A")}.buttonStyle(FieldButton(active:morning))
                    Button("Evening"){choose(day+"B")}.buttonStyle(FieldButton(active:!morning))
                    Spacer()
                    Button("Best  \(b.best ?? 0) L/min  ✎"){editingBest=true;deleting=nil}
                }
            }
            HStack {
                Text(setting ? "Peak flow":"Best of three")
                TextField("L/min",text:Binding(get:{raw},set:{ value in
                    deleting=nil
                    let k=key
                    m.change { log in
                        if setting { log.bestDraft=value }
                        else { log.draftKey=k; if log.drafts==nil {log.drafts=[:]}; log.drafts?[k]=value }
                    }
                })).textFieldStyle(.plain).font(rounded(17)).padding(7).frame(width:100)
                    .background(.white,in:RoundedRectangle(cornerRadius:9))
                    .overlay(RoundedRectangle(cornerRadius:9).stroke(pine.opacity(0.5)))
                    .onSubmit(save)
                Text("L/min")
                Spacer()
                if deleting != nil {
                    Button("Cancel"){deleting=nil}
                    Button(setting ? "Delete best?":"Delete reading?"){
                        let k=key
                        m.change { log in
                            if setting { log.best=nil; log.bestDraft=nil }
                            else { log.entries[k]=nil; log.drafts?[k]=nil;log.draftKey=nil }
                        }
                        deleting=nil
                    }.foregroundStyle(.red)
                } else {
                    if setting ? b.best != nil : b.entries[key] != nil {
                        Button("Delete"){deleting=setting ? "best":key}
                    }
                    Button(setting ? "Save best":b.entries[key]==nil ? "Save reading":"Update reading",action:save)
                        .buttonStyle(FieldButton(active:true)).disabled(LogBook.parse(raw)==nil).opacity(LogBook.parse(raw)==nil ? 0.52:1)
                }
            }
            HStack {
                if m.failedWrite { Button("Save failed · Retry"){if let raw=b.encode(){m.write(raw)}}.buttonStyle(.plain) }
                else if m.full { Text("Storage full. Changes could not be saved.") }
                else if LogBook.parse(raw)==nil && !raw.isEmpty { Text("Enter a whole number from 1 to 9999 L/min.") }
                else if setting { Text("Changing or removing your best keeps all readings.") }
                else if let draft=b.drafts?.keys.sorted().first(where:{$0 != key}) {
                    Button("Return to unsaved reading"){choose(draft)}.buttonStyle(.plain)
                } else if b.drafts?[key] != nil {Text("Unsaved reading")}
                else if let score=b.score(key) {
                    Text("\(score.percent) · \(score.zone)"+(score.alert ? " · Follow your written action plan.":" zone"))
                } else { Text("Choose a day in the chart below.") }
                Spacer()
            }.font(rounded(12))
        }
    }
    func save() {
        guard let value=LogBook.parse(raw) else {return}
        let k=key
        let isBest=setting
        m.change { log in
            if isBest {log.best=value;log.bestDraft=nil}
            else {
                log.entries[k]=value
                log.drafts?[k]=nil;log.draftKey=nil
            }
        }
        editingBest=false; deleting=nil
        if !isBest { selected=k }
        if !isBest && !m.full,let score=m.book.score(k) { m.angle += score.degrees }
    }
    var chart:some View {
        let dates=(0..<14).map{Days.move(today,offset+$0-13)}
        let keys=dates.map(Days.key)
        let values=keys.flatMap{[b.entries[$0+"A"],b.entries[$0+"B"]].compactMap{$0}}
        let scale=FlowScale(values,best:b.best)
        let top=Int(scale.high), low=Int(scale.low)
        return VStack(spacing:5) {
            HStack {
                Button("‹"){offset-=14; choose(Days.key(Days.move(today,offset))+String(key.suffix(1)))}.disabled(offset <= -360000).accessibilityLabel("Previous two weeks")
                Text(Days.label(dates[0],"MMM d")+" – "+Days.label(dates[13]))
                Button("›"){offset+=14; choose(Days.key(Days.move(today,offset))+String(key.suffix(1)))}.disabled(offset==0).accessibilityLabel("Next two weeks")
                Spacer()
                Text("● Morning").foregroundStyle(coral)
                Text("◆ Evening").foregroundStyle(plum)
                Text("L/min")
            }
            HStack(spacing:0) {
                VStack(alignment:.trailing) {
                    if !values.isEmpty {Text(String(top));Spacer();if low != top {Text(String(low))}}
                }.frame(width:44,height:102)
                Canvas { ctx,s in
                    let step=s.width/14
                    for i in 0...14 {
                        ctx.fill(Path(CGRect(x:CGFloat(i)*step,y:0,width:1,height:s.height)),with:.color(ink.opacity(0.1)))
                    }
                    for (index,level) in scale.levels.enumerated() {
                        let y=scale.y(level,height:s.height)
                        var line=Path()
                        line.move(to:CGPoint(x:0,y:y))
                        line.addLine(to:CGPoint(x:s.width,y:y))
                        ctx.stroke(line,with:.color(index==0 ? pine:Color(red:0.92,green:0.66,blue:0.01)),style:StrokeStyle(lineWidth:1.5,dash:[5,3]))
                    }
                    for am in [true,false] {
                        var last:CGPoint?
                        let color=am ? coral:plum
                        for (i,k) in keys.enumerated() {
                            guard let v=b.entries[k+(am ? "A":"B")] else {last=nil;continue}
                            let x=(CGFloat(i)+(am ? 0.35:0.65))*step
                            let y=scale.y(Double(v),height:s.height)
                            let point=CGPoint(x:x,y:y)
                            if let last {
                                var p=Path();p.move(to:last);p.addLine(to:point)
                                ctx.stroke(p,with:.color(color.opacity(0.65)),lineWidth:2)
                            }
                            var dot=Path(ellipseIn:CGRect(x:x-4,y:y-4,width:8,height:8))
                            if !am {
                                dot=Path();dot.move(to:.init(x:x,y:y-5));dot.addLine(to:.init(x:x+5,y:y));dot.addLine(to:.init(x:x,y:y+5));dot.addLine(to:.init(x:x-5,y:y));dot.closeSubpath()
                            }
                            ctx.fill(dot,with:.color(color));last=point
                        }
                    }
                }.frame(height:102).overlay {
                    if values.isEmpty {Text("No readings in these two weeks").padding(8).background(cream,in:Capsule())}
                }
                Canvas { ctx,s in
                    guard scale.levels.count==2 else {return}
                    let upper=scale.y(scale.levels[0],height:s.height)
                    let lower=scale.y(scale.levels[1],height:s.height)
                    let middle=min(s.height-17,max(17,(upper+lower)/2))
                    for i in 0...1 {
                        let y=i==0 ? upper:lower
                        let target=i==0 ? min(y,middle-9):max(y,middle+9)
                        let color=i==0 ? pine:Color(red:0.63,green:0.4,blue:0)
                        var leader=Path()
                        leader.move(to:.init(x:0,y:y))
                        leader.addLine(to:.init(x:8,y:target))
                        ctx.stroke(leader,with:.color(color),lineWidth:1.2)
                        ctx.draw(Text(i==0 ? "80%":"50%").font(rounded(11)).foregroundColor(color),at:.init(x:10,y:target),anchor:.leading)
                    }
                }.frame(width:39,height:102)
            }
            HStack(spacing:0) {
                VStack(alignment:.trailing,spacing:6){Text("Day").frame(height:24);Text("Swing")}.frame(width:44)
                ForEach(keys,id:\.self){ k in
                    VStack(spacing:6) {
                        Button {
                            choose(k+(morning ? "A":"B"))
                            if b.best != nil {editingBest=false}
                        } label:{
                            Text(String(Int(k.suffix(2)) ?? 0)).frame(maxWidth:.infinity).frame(height:24)
                                .foregroundStyle(k==day ? cream:ink)
                                .background(k==day ? pine:pine.opacity(0.08),in:Capsule())
                        }.buttonStyle(.plain).help(Days.label(Days.date(k) ?? today))
                        Text(b.swing(k).map(String.init) ?? "–")
                    }
                }
            }.padding(.trailing,39).font(rounded(12))
            Text("Swing is the difference between both readings in L/min. A dash means the pair is incomplete.").font(rounded(11))
        }
    }
}
