import Combine
import DockMagicKit
import SwiftUI

private let ink = Color(red:0.115,green:0.085,blue:0.062)
private let ruby = Color(red:0.67,green:0.086,blue:0.055)
private let paper = Color(red:1,green:0.952,blue:0.825)
private func type(_ n:CGFloat,_ bold:Bool = false)->Font { .custom(bold ? "Baskerville-Bold":"Baskerville",size:n) }
private let pageSize = CGSize(width:416,height:636)
struct LostDays: DockWidget {
    let id = "lost-days"
    let name = "Lost Days"
    let symbol = "calendar"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing { PopupSizing(preferred:pageSize,min:pageSize,max:pageSize) }
    var previewExamples:[String] { ["Skipped date","Dual year","Modern"] }
    func tile(_ c: TileContext) -> some View { LostDaysTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Almanac(c:c) }
}

struct SunPrint:View {
    var body:some View {
        Canvas { g,s in
            let r = min(s.width,s.height)/2
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:r,y:r)
            for i in 0..<32 {
                var p = Path()
                p.move(to:.init(x:-0.044,y:-0.5))
                p.addLine(to:.init(x:0,y:i%2 == 0 ? -1 : -0.78))
                p.addLine(to:.init(x:0.044,y:-0.5))
                g.fill(p,with:.color(ruby))
                g.rotate(by:.degrees(11.25))
            }
            g.stroke(Path(ellipseIn:CGRect(x:-0.46,y:-0.46,width:0.92,height:0.92)),with:.color(ink),lineWidth:0.055)
            for x in [-0.19,0.19] {
                g.fill(Path(ellipseIn:CGRect(x:x-0.05,y:-0.13,width:0.10,height:0.14)),with:.color(ink))
            }
            var p = Path()
            p.move(to:.init(x:-0.17,y:0.16))
            p.addQuadCurve(to:.init(x:0.17,y:0.16),control:.init(x:0,y:0.28))
            g.stroke(p,with:.color(ink),lineWidth:0.05)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct Rule:View {
    var body:some View { VStack(spacing:2){ Rectangle().frame(height:1.5);Rectangle().frame(height:0.5) } }
}
struct LostDaysTile:View {
    let c:TileContext
    @State private var today = RecordDate.today()
    private func refreshDate() {
        let local = RecordDate.today()
        if !c.isPreview && today != local { today = local }
    }
    var body:some View {
        let d = c.isPreview ? RecordDate(year:2026,month:9,day:23,julian:true) : today.other
        let h = c.size.height
        let w = c.size.width
        let wide = w > h*1.65
        let full = c.tier == .full
        let short = "\(d.day) \(RecordDate.months[d.month-1].prefix(3))"
        Group {
            if wide {
                HStack(spacing:3){
                    SunPrint().frame(width:h*0.73)
                    VStack(spacing:0){
                        Text("JULIAN").tracking(full ? 2:0).font(type(max(10,h*0.22),true)).foregroundStyle(ruby)
                        if full { Rule() }
                        Text(short).font(type(max(13,h*0.45),true))
                    }
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0){
                    if full || h >= 44 {
                        HStack(spacing:1){ Rule();SunPrint().frame(width:h*0.32);Rule() }.padding(.horizontal,6)
                    }
                    Text("Julian").font(type(max(10,h*0.24),true)).foregroundStyle(paper).frame(maxWidth:.infinity).background(ruby)
                    Text(short).font(type(max(12,h*0.34),true)).padding(.horizontal,2)
                }
            }
        }
        .lineLimit(1).minimumScaleFactor(0.76).foregroundStyle(ink)
        .frame(width:w,height:h)
        .background(c.isHovered ? Color.white:paper)
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(c.isPopupOpen ? ruby:ink,lineWidth:c.isPopupOpen ? 2:0.8))
        .clipShape(RoundedRectangle(cornerRadius:4))
        .scaleEffect(c.isPressed ? 0.91:1)
        .tileValue("Julian, "+d.label)
        .onAppear { refreshDate() }
        .onChange(of:c.dockVisible) { _,visible in if visible { refreshDate() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in refreshDate() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in refreshDate() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemClockDidChange)) { _ in refreshDate() }

    }
}

struct Almanac:View {
    let c:PopupContext
    init(c:PopupContext) {
        self.c=c
        var initial = RecordDate.today()
        if c.isPreview {
            switch c.previewExample {
            case "Modern": initial = RecordDate(year:2026,month:9,day:23,julian:true)
            case "Dual year": initial = RecordDate(year:1700,month:3,day:24,julian:true)
            default: initial = RecordDate(year:1752,month:9,day:c.previewExample == nil ? 2:9,julian:true)
            }
        }
        _date=State(initialValue:initial)
        _year=State(initialValue:String(initial.year))
        _ready=State(initialValue:c.isPreview)
    }
    @State private var date:RecordDate
    @State private var restored:String?
    @State private var year = ""
    @State private var ready = false
    @State private var issue = ""
    @State private var reveal = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @FocusState private var editing:Bool
    private var good:Bool { Int(year) == date.year }
    private var region:String { date.britain ? "Britain":"Catholic Europe" }
    private var cut:String { date.britain ? "2 → 14 September 1752":"4 → 15 October 1582" }
    private func choose(_ value:RecordDate) {
        var next = value
        next.day = min(next.length,next.day)
        guard next.valid else { return }
        pickingMonth=nil
        editing = false
        year = String(next.year)
        date = next
    }
    private func tab(_ title:String,_ selected:Bool,_ action:@escaping ()->Void)->some View {
        Button(action:action){
            Text(title).font(type(15,true)).frame(maxWidth:.infinity).frame(height:29)
                .foregroundStyle(selected ? paper:ink).background(selected ? ruby:Color.clear)
                .contentShape(Rectangle())
        }
    }
    @State private var pickingMonth:Bool?
    private func pick(_ title:String,month:Bool)->some View {
        Button {
            editing=false
            pickingMonth = pickingMonth == month ? nil:month
        } label:{
            HStack(spacing:6){ Text(title);Text(pickingMonth == month ? "▴":"▾").font(.system(size:12)).foregroundStyle(ruby) }
                .frame(width:month ? 136:56,height:32).contentShape(Rectangle())
                .overlay(Rectangle().stroke(pickingMonth == month ? ruby:ink))
        }
    }
    private func choices(_ month:Bool)->some View {
        VStack(spacing:0){
            Text(month ? "Choose a month":"Choose a day · including skipped dates")
                .foregroundStyle(paper).frame(maxWidth:.infinity).frame(height:22).background(ink)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:month ? 3:7),spacing:0){
                ForEach(1..<(month ? 13:date.length+1),id:\.self){ i in
                    Button {
                        var n=date
                        if month { n.month=i } else { n.day=i }
                        choose(n)
                    } label:{
                        Text(month ? RecordDate.months[i-1]:String(i)).font(type(month ? 16:18,true))
                            .foregroundStyle((month ? date.month:date.day) == i ? ruby:ink)
                            .frame(maxWidth:.infinity).frame(height:month ? 40:32).contentShape(Rectangle())
                    }
                }
            }.frame(height:162,alignment:.top)
        }
    }
    private func step(_ delta:Int)->some View {
        Button {
            var n = date
            n.year += delta
            choose(n)
        } label:{ Text(delta < 0 ? "−":"+").foregroundStyle(ruby).frame(width:29,height:32).contentShape(Rectangle()) }
        .disabled(!(1...9999).contains(date.year+delta))
        .accessibilityLabel(delta < 0 ? "Previous year":"Next year")
    }
    @ViewBuilder private var picker:some View {
        HStack(spacing:0){
            tab("Julian",date.julian){ var n=date; n.julian=true; choose(n) }
            tab("Gregorian",!date.julian){ var n=date; n.julian=false; choose(n) }
        }.overlay(Rectangle().stroke(ruby))
        HStack {
            pick(String(date.day),month:false)
            Spacer()
            pick(RecordDate.months[date.month-1],month:true)
            Spacer()
            HStack(spacing:0){
                step(-1)
                TextField("Year",text:$year).textFieldStyle(.plain).focused($editing)
                    .multilineTextAlignment(.center).frame(width:66).onSubmit { choose(date) }
                    .onChange(of:year){ _,v in
                        guard let y=Int(v),(1...9999).contains(y) else { return }
                        date.year=y
                        date.day=min(date.day,date.length)
                    }
                step(1)
            }.overlay(Rectangle().stroke(ink))
        }.font(type(19,true))
    }
    @State private var dropStart:Date?
    @State private var replay = 0
    private var local:RecordDate { date.localDate }
    private var notice:String {
        if date.skipped { return "\(date.label) never existed in \(region)." }
        if date.day > date.localMonth.length { return "This leap day did not exist in \(region)." }
        if local.reform { return "Julian through \(local.omitted.lowerBound-1) · Gregorian from \(local.omitted.upperBound+1)" }
        return "Local calendar · \(local.julian ? "Julian":"Gregorian")"
    }

    private func monthGrid(elapsed:Double)->some View {
        let page = local
        let start = page.localMonth.number % 7
        let count = page.localMonth.length
        let rows = (start+count+6)/7
        let height = 162.0 / Double(rows)
        let drop = min(1,max(0,elapsed/0.32))
        let t = min(1,max(0,(elapsed-0.32)/0.35))
        let slide = t*t*(3-2*t)
        let finalRows = (start+page.civilDays.count+6)/7
        let ruledHeight = height * (Double(rows)-Double(rows-finalRows)*slide)
        return VStack(spacing:0){
            HStack(spacing:0){
                ForEach(RecordDate.weekdays,id:\.self){ v in
                    Text(String(v.prefix(3))).font(type(14,true)).frame(maxWidth:.infinity)
                        .frame(height:22).background(v == "Sunday" ? ruby:ink)
                }
            }.foregroundStyle(paper)
            GeometryReader { geo in
                let width = geo.size.width/7
                ZStack(alignment:.topLeading){
                    Path { p in
                        for x in 0...7 {
                            p.move(to:CGPoint(x:Double(x)*width,y:0))
                            p.addLine(to:CGPoint(x:Double(x)*width,y:ruledHeight))
                        }
                        for y in 1...rows {
                            let edge = min(ruledHeight,Double(y)*height)
                            p.move(to:CGPoint(x:0,y:edge))
                            p.addLine(to:CGPoint(x:geo.size.width,y:edge))
                        }
                    }.stroke(ink.opacity(0.58),lineWidth:0.65)
                    ForEach(1...count,id:\.self){ day in
                        let lost = page.reform && page.omitted.contains(day)
                        let from = start+day-1
                        let to = from - (page.reform && day > page.omitted.upperBound ? page.omitted.count:0)
                        let x = Double(from%7)+Double(to%7-from%7)*slide
                        let y = Double(from/7)+Double(to/7-from/7)*slide
                        let selected = day == page.day && good
                        let red = lost || to%7 == 6
                        Button {
                            if let entry = page.cell(day) { choose(entry) }
                        } label:{
                            Text(String(day)).font(type(18,true))
                                .foregroundStyle(selected ? paper:(red ? ruby:ink))
                                .frame(width:31,height:24)
                                .background(selected ? ruby:Color.clear,in:Ellipse())
                                .frame(width:width,height:height).contentShape(Rectangle())
                        }
                        .position(x:(x+0.5)*width,y:(y+0.5)*height+(lost ? 40*drop*drop:0))
                        .opacity(lost ? 1-drop:1)
                        .allowsHitTesting(!lost && elapsed >= 0.67 && page.valid)
                        .accessibilityHidden(lost)
                    }
                    if page.reform {
                        VStack(spacing:3){
                            Text(page.britain ? "3–13 SEPTEMBER OMITTED":"5–14 OCTOBER OMITTED")
                                .tracking(1.4).font(type(14,true)).foregroundStyle(ruby)
                            Text(page.britain ? "Wednesday 2 was followed by Thursday 14." : "Thursday 4 was followed by Friday 15.")
                                .font(type(14))
                        }.frame(width:geo.size.width,height:162-height*Double(finalRows))
                        .offset(y:height*Double(finalRows)).opacity(slide*slide)
                    }
                }
            }.frame(height:162)
        }.clipped()
    }

    private var grid:some View {
        Group {
            if let start = dropStart, local.reform, !reduce {
                DMAnimation(c, fps:30) { _ in
                    monthGrid(elapsed:Date().timeIntervalSince(start))
                }
            } else {
                monthGrid(elapsed:reveal && local.reform && !reduce ? 0:1)
            }
        }
        .task(id:local.reform && !reduce ? region+String(replay):""){
            dropStart = nil
            reveal = local.reform && !reduce && !c.isPreview
            guard reveal else { return }
            do {
                try await Task.sleep(for:.milliseconds(240))
                dropStart = Date()
                try await Task.sleep(for:.milliseconds(670))
                dropStart = nil
                reveal = false
            } catch { return }
        }
    }
    var body:some View {
        VStack(spacing:9){
            HStack{
                SunPrint().frame(width:49,height:49)
                Spacer()
                Text("Lost Days").font(type(37,true))
                Spacer()
                Button("Today"){ var n=RecordDate.today(); n.britain=date.britain; choose(n) }
                    .font(type(15,true)).foregroundStyle(ruby).frame(width:54,height:32).overlay(Rectangle().stroke(ruby))
            }
            Rule()
            picker
            VStack(spacing:3){
                HStack { Text(good ? (date.julian ? "GREGORIAN":"JULIAN") : "YEAR").tracking(2).font(type(13,true)).foregroundStyle(ruby)
                    if good { Text("·  "+String(date.gap)+(date.gap == 1 ? " day apart":" days apart")).font(type(15,true)) }
                }
                Text(good ? RecordDate.weekdays[date.number%7]+", "+date.other.label : "Enter a year from 1 to 9999")
                    .font(type(25,true)).lineLimit(1).minimumScaleFactor(0.82)
                if good, let dual=date.englishDual {
                    Text("English date · "+dual).font(type(15,true)).foregroundStyle(ruby)
                }
            }.frame(height:74)
            Rule()
            HStack(spacing:0){
                tab("Britain · 1752",date.britain){ pickingMonth=nil; date.britain=true }
                tab("Catholic Europe · 1582",!date.britain){ pickingMonth=nil; date.britain=false }
            }.overlay(Rectangle().stroke(ruby))
            HStack{
                Text(RecordDate.months[local.month-1].uppercased()+" "+String(local.year))
                    .tracking(1).font(type(16,true))
                Spacer()
                if local.reform && pickingMonth == nil {
                    if !reduce {
                        Button("↻ Replay"){ replay += 1 }.foregroundStyle(ruby).frame(height:22)
                    }
                } else {
                    Button(cut){ choose(RecordDate(year:date.britain ? 1752:1582,month:date.britain ? 9:10,day:date.britain ? 2:4,julian:true,britain:date.britain)) }
                        .font(type(14)).foregroundStyle(ruby).underline().frame(height:22)
                }
            }.lineLimit(1).minimumScaleFactor(0.86)
            if let month=pickingMonth { choices(month) } else { grid }
            Text(notice)
                .font(type(15,true)).foregroundStyle(ruby).lineLimit(1).minimumScaleFactor(0.85)
            Rule()
            if !issue.isEmpty { Text(issue).font(type(13,true)).foregroundStyle(ruby) }
            Text("Before 1752, England’s legal year began on 25 March. For 1 January through 24 March, add one to the old year here. Both calendars use a January start.")
                .font(type(14)).lineSpacing(1).fixedSize(horizontal:false,vertical:true)
        }.padding(.horizontal,21).frame(width:pageSize.width,height:pageSize.height)
        .overlay(Rectangle().strokeBorder(ink).padding(8).allowsHitTesting(false))
        .foregroundStyle(ink).font(type(15)).buttonStyle(.plain).background(paper).environment(\.colorScheme,.light)
        .disabled(!ready)
        .onChange(of:editing){ _,active in if active { pickingMonth=nil } }
        .task {
            guard !ready else { return }
            if c.isPreview {
                date=RecordDate(year:1752,month:9,day:c.previewExample == nil ? 2:9,julian:true)
            } else {
                do {
                    if let saved = try await DM.storageGet("lost-days.date") {
                        if let r=RecordDate.read(saved){ restored=r.encoded; date=r }
                        else { issue="Couldn’t read the saved date. Showing today." }
                    }
                } catch { issue="Saved date unavailable. Showing today." }
            }
            year=String(date.year)
            ready=true
        }
        .onChange(of:date){ _,n in
            guard ready,!c.isPreview else { return }
            if restored == n.encoded { restored=nil; return }
            restored=nil
            Task {
                do { try await DM.storageSet("lost-days.date",n.encoded); issue="" }
                catch { issue="Couldn’t save this date." }
            }
        }
    }
}
