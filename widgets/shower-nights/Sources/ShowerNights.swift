import DockMagicKit
import SwiftUI

struct ShowerNights: DockWidget {
    let id = "shower-nights"
    let name = "Shower Nights"
    let symbol = "sparkles"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing: PopupSizing {
        let s = CGSize(width:538,height:674)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Chart(c:c) }
}
let demo = cal.date(from:DateComponents(year:2026,month:8,day:4)) ?? Date()
func chalk(_ size:Double)->Font { .custom("ChalkboardSE-Bold",size:size) }
struct Face:View {
    let c:TileContext
    @ObservedObject var journal = Journal.shared
    var body:some View {
        let now = c.isPreview ? demo : journal.now
        let w = c.size.width,h = c.size.height
        let fail = c.isPreview ? c.previewState == .failed : journal.book == nil && !journal.error.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : journal.book == nil
        ZStack {
            Paper()
            if fail || loading {
                VStack(spacing:0){
                    Dipper().frame(maxWidth:80,maxHeight:30)
                    Text(fail ? "Retry" : "Loading").font(.system(size:11,weight:.bold,design:.rounded))
                }.padding(3)
            } else if let p = Peak.next(now) {
                let sky = Sky(peak:p,fly:c.isHovered && !c.isPreview,label:h>=78 || (c.isHovered && h>=50))
                let value = p.countdown(now)
                let count = c.isPreview ? nil : journal.book?.notes[p.id]?.count
                let shortName = p.name.replacingOccurrences(of:"S. Delta Aquariids",with:"Delta").replacingOccurrences(of:"Eta Aquariids",with:"Eta")
                let title = Text(w<65 ? shortName : p.name.replacingOccurrences(of:"S. Delta",with:"Delta")).font(chalk(min(17,max(11,h*0.22)))).foregroundStyle(blue)
                let days = Text(value).font(.system(size:min(34,h*0.37),weight:.heavy,design:.rounded)).foregroundStyle(h<60 ? p.tint : cream)
                let rating = Text(p.rating).font(.system(size:min(14,max(10,h*0.18)),weight:.bold).width(.compressed)).foregroundStyle(p.tint)
                if h < 38 && w > h*1.9 {
                    HStack(spacing:2) {
                        sky.frame(width:w*0.24)
                        VStack(spacing:0){
                            Text(p.name.replacingOccurrences(of:"S. Delta",with:"Delta")).font(.system(size:10,weight:.bold).width(.compressed)).foregroundStyle(blue)
                            Text(value).foregroundStyle(p.tint).font(.system(size:13,weight:.heavy).width(.condensed))
                        }.frame(maxWidth:.infinity)
                        Moon(peak:p).frame(width:w*0.19)
                    }.padding(3)
                } else if h < 28 {
                    VStack(spacing:0) {
                        HStack(spacing:0){sky.frame(width:10,height:9);Text(shortName).foregroundStyle(blue)}
                        HStack(spacing:0){
                            Moon(peak:p).frame(width:10,height:10)
                            Text(value).foregroundStyle(p.tint).font(.system(size:11,weight:.heavy).width(.compressed))
                        }
                    }.font(.system(size:10,weight:.bold).width(.compressed)).padding(2)
                } else if h < 38 {
                    HStack(spacing:0) {
                        VStack(spacing:0){sky;Moon(peak:p)}.frame(width:13)
                        VStack(spacing:0){
                            Text(shortName).font(.system(size:10,weight:.bold).width(.compressed)).foregroundStyle(blue)
                            Text(value).font(.system(size:12,weight:.heavy).width(.compressed)).foregroundStyle(p.tint)
                        }
                    }.padding(2)
                } else if w > h*1.9 {
                    HStack(spacing:2) {
                        sky.frame(width:w*0.255)
                        VStack(spacing:0){
                            title
                            days
                            if h>=80,let count {Text("\(count) counted").font(chalk(12)).foregroundStyle(mint)}
                        }.frame(maxWidth:.infinity)
                        VStack(spacing:0){Moon(peak:p);rating.fontWidth(.compressed)}.frame(width:w*0.30)
                    }.padding(4)
                } else {
                    VStack(spacing:0){
                        title
                        if h>=60 {
                            HStack(spacing:1){
                                sky
                                VStack(spacing:0) {
                                    Moon(peak:p)
                                    rating.fontWidth(.compressed).fontDesign(.rounded)
                                }.frame(width:w*0.49)
                            }
                        } else {HStack(spacing:1){sky;Moon(peak:p).aspectRatio(1,contentMode:.fit)}}
                        days
                    }.padding(3)
                }
            }
        }.tileValue(Peak.next(now).map { fail || loading ? "Opening journal" : "\($0.name), \($0.countdown(now)), \($0.rating), radiant in \($0.radiant)"} ?? "Opening chart").lineLimit(1).minimumScaleFactor(0.32).foregroundStyle(cream)
        .clipShape(RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isPressed ? rose : c.isPopupOpen ? mint : c.isHovered ? butter : blue.opacity(0.36),lineWidth:c.isPressed ? 3 : 1.4))
    }
}
struct ChalkButton:ButtonStyle {
    var color:Color = butter
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.padding(.horizontal,9).frame(minHeight:27)
            .foregroundStyle(color).background(RoundedRectangle(cornerRadius:9).fill(color.opacity(configuration.isPressed ? 0.32 : 0.09)))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(color.opacity(0.7),lineWidth:1.3))
            .opacity(enabled ? 1 : 0.45)
    }
}
struct Chart:View {
    let c:PopupContext
    @ObservedObject var journal = Journal.shared
    @State private var year:Int?
    @State private var chosen:String?
    @State private var slot = 12
    @State private var confirm = ""
    @State private var launch = 0
    var now:Date {c.isPreview ? demo : journal.now}
    var next:Peak? {Peak.next(now)}
    var y:Int {year ?? next.map{yearOf($0.evening)} ?? yearOf(now)}
    var peaks:[Peak] {Peak.list(y)}
    var selected:Peak? {peaks.first{$0.name == (chosen ?? next?.name)} ?? peaks.first}
    func note(_ p:Peak)->Note {
        if c.isPreview {return c.previewState != .empty && p.name == "Lyrids" ? Note(count:17) : Note()}
        return journal.book?.notes[p.id] ?? Note()
    }
    func pick(_ p:Peak) {
        launch += 1
        year = yearOf(p.evening)
        chosen = p.name
        confirm = ""
        slot = 12
        if let alarm = note(p).alarm {
            slot = max(0,min(27,(cal.component(.hour,from:alarm)-17)*4+cal.component(.minute,from:alarm)/15))
        }
    }
    var body:some View {
        let failed = c.isPreview ? c.previewState == .failed : journal.book == nil && !journal.error.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : journal.book == nil
        VStack(spacing:7) {
            if failed || loading {
                Spacer()
                Text("Shower Nights").font(chalk(32)).foregroundStyle(butter)
                Dipper().frame(width:310,height:170)
                Text(failed ? "Couldn’t read your journal." : "Opening your star chart").font(chalk(20))
                if failed {
                    Text("Your saved nights are untouched.")
                    Button("Try again"){Task{await journal.load()}}
                }
                Spacer()
            } else if let p = selected {
                HStack {
                    Text("Shower Nights").font(chalk(26)).foregroundStyle(butter)
                    Spacer()
                    Button("‹"){if let a = Peak.list(y-1).first{pick(a)}}.disabled(y<=1900).accessibilityLabel("Previous year")
                    Text(String(y)).font(chalk(18))
                    Button("›"){if let a = Peak.list(y+1).first{pick(a)}}.disabled(y>=2100).accessibilityLabel("Next year")
                    Button("Next peak"){if let a = next {pick(a)}}
                }
                Wheel(items:peaks,selected:p,now:now,note:note,pick:pick)
                Text("Bigger stars mean more meteors per hour under dark skies").font(chalk(13)).foregroundStyle(blue)
                detail(p,note(p))
                Spacer(minLength:0)
                if !journal.error.isEmpty && !c.isPreview {
                    HStack {
                        Text(journal.error).foregroundStyle(rose)
                        if journal.error == "Changes aren’t saved." {Button("Retry"){Task{await journal.save()}}}
                    }
                } else {
                    Text("Great under 25%   ·   Fair under 60%   ·   Washed out from 60%").foregroundStyle(blue).font(.system(size:12,weight:.medium,design:.rounded))
                }
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(Paper())
        .font(.system(size:14,weight:.semibold,design:.rounded)).foregroundStyle(cream)
        .buttonStyle(ChalkButton()).lineLimit(1).minimumScaleFactor(0.75)
        .onAppear {if !c.isPreview {journal.now = Date(); if let p = selected {pick(p)}}}
    }
    func detail(_ p:Peak,_ n:Note)->some View {
        VStack(spacing:8) {
            HStack(spacing:10) {
                VStack(spacing:0){
                    Sky(peak:p,fly:!c.isPreview).frame(width:240,height:131).id(launch)
                    Text("Radiant · "+p.radiant).font(chalk(16)).foregroundStyle(butter)
                }
                VStack(alignment:.leading,spacing:4) {
                    Text(p.name).font(chalk(21)).foregroundStyle(butter)
                    Text("Peak ≈ "+p.label+" · "+(p.evening < cal.startOfDay(for:now) ? "Past peak" : p.countdown(now)))
                    Text("About \(p.rate) meteors per hour").foregroundStyle(blue)
                    HStack {
                        Moon(peak:p).frame(width:44,height:44)
                        VStack(alignment:.leading) {
                            Text("Midnight moon · "+p.percent)
                            Text(p.rating).foregroundStyle(p.tint).font(chalk(16))
                        }
                    }
                    HStack(spacing:4) {
                        Text(n.count.map{"\($0) counted"} ?? "No count yet").foregroundStyle(mint)
                        if let x=n.count {
                            Canvas {g,_ in
                                for i in 0..<min(x,8) {
                                    let a = Double(i)*10+3
                                    crayon(&g,CGPoint(x:a,y:11),CGPoint(x:a+5,y:3),mint,2)
                                }
                            }.frame(width:82,height:15)
                            if x>8 {Text("+\(x-8)").font(.system(size:11))}
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            if confirm != "" {
                HStack {
                    Text(confirm == "count" ? "Erase this count?" : "Cancel this reminder?")
                    Button("Keep"){confirm = ""}
                    Button("Yes, remove"){
                        if confirm == "count" {journal.change(p.id){$0.count=nil;$0.draft=nil}}
                        else {Task{await journal.remind(p,nil)}}
                        confirm = ""
                    }.buttonStyle(ChalkButton(color:rose))
                }
            } else {
                HStack {
                    let draft = n.draft ?? n.count.map(String.init) ?? ""
                    Text("We saw")
                    TextField("",text:Binding(get:{draft},set:{v in
                        guard v.utf8.count<=128 else {journal.error = "Count must be 0 to 999999999.";return}
                        if journal.error.hasPrefix("Count must") {journal.error=""}
                        journal.change(p.id){$0.draft=v}
                    }),prompt:Text("Meteors").foregroundColor(blue)).textFieldStyle(.plain).padding(6)
                        .overlay(RoundedRectangle(cornerRadius:8).stroke(mint,lineWidth:1.4))
                    Button(n.count == nil ? "Log count" : "Update"){
                        if let x = countValue(draft){journal.change(p.id){$0.count=x;$0.draft=nil}}
                    }.disabled(countValue(draft)==nil || n.draft==nil).buttonStyle(ChalkButton(color:mint))
                    if n.count != nil {Button("Erase"){confirm="count"}}
                    if n.draft != nil {Button("Discard"){journal.change(p.id){$0.draft=nil}}}
                }
                if n.draft != nil && countValue(n.draft ?? "") == nil {Text("Enter a whole number from 0 to 999999999.").foregroundStyle(rose)}
                if p.evening >= cal.startOfDay(for:now) || (n.alarm ?? .distantPast)>now {
                    HStack(spacing:6) {
                        Button("−"){slot=max(0,slot-1)}.disabled(slot==0).accessibilityLabel("15 minutes earlier")
                        Text(clock(p.time(slot))).frame(width:68)
                        Button("+"){slot=min(27,slot+1)}.disabled(slot==27).accessibilityLabel("15 minutes later")
                        Button(n.alarm == nil ? "Remind me" : "Change"){Task{await journal.remind(p,p.time(slot))}}.disabled(n.alarm == p.time(slot))
                        if let date = n.alarm {
                            Button("Cancel "+clock(date)){confirm="alarm"}.buttonStyle(ChalkButton(color:rose))
                        } else { Text("Local time").foregroundStyle(blue) }
                    }.disabled(journal.busy)
                } else {Text("This evening has passed. You can still log a count.").foregroundStyle(blue)}
            }
        }
    }
    func clock(_ date:Date)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "h:mm a"
        return f.string(from:date)
    }
}
