import DockMagicKit
import SwiftUI

struct LunarAlmanac: DockWidget {
    let id = "lunar-almanac"
    let name = "Lunar Almanac"
    let symbol = "moon.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:448,height:574)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    static var sample: Date { Sky.cal.date(from:DateComponents(year:2026,month:5,day:19))! }
    func tile(_ c: TileContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            Face(c:c,days:Sky.days(c.isPreview ? Self.sample : tick.date))
        }
    }
    func popup(_ c: PopupContext) -> some View { Book(preview:c.isPreview) }
}

struct Face: View {
    let c:TileContext
    let days:Int
    var body:some View {
        let w = c.size.width, h = c.size.height
        let tiny = h < 30
        let roomy = w >= 116 && h >= 48
        let diameter = roomy ? min(h*0.72,w-80) : min(h*0.70,w*0.39)
        let portrait = tiny ? min(w-23,h*0.7) : min(diameter,w-32)
        let unit = days == 1 ? "day" : "days"
        HStack(spacing:roomy ? 5 : 2) {
            Portrait().frame(width:portrait,height:portrait)
            VStack(spacing:-1) {
                Text(String(days)).font(.custom("Baskerville-Bold",size:tiny ? min(h*0.55,w*0.34) : min((h-17)*0.87,h*0.53,w*0.33)))
                if !tiny {
                    Text(roomy ? unit+" to full" : unit).font(.system(size:roomy ? 11:10,weight:.bold,design:.serif))
                }
            }.fixedSize()
        }
        .foregroundStyle(ink)
        .frame(width:w,height:h)
        .background(Paper().overlay(rust.opacity(c.isPressed ? 0.34 : c.isHovered ? 0.15:0)))
        .clipShape(RoundedRectangle(cornerRadius:h*0.19))
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(c.isPopupOpen ? rust:ink.opacity(0.45),lineWidth:c.isPopupOpen ? 3:1))
        .scaleEffect(c.isPressed ? 0.93:0.99)
        .tileValue("\(days) \(unit) until full moon")
    }
}

struct Leaf: ViewModifier {
    var degrees:Double
    let hinge:UnitPoint
    func body(content:Content) -> some View {
        content.rotation3DEffect(.degrees(degrees),axis:(x:0,y:1,z:0),anchor:hinge,perspective:0.32)
            .opacity(degrees == 0 ? 1:0)
    }
}

struct Book:View {
    let preview:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @ObservedObject var bells = Bells.shared
    @State var selection:Date?
    @State var forward = true
    @State var spin = 0.0
    var cal:Calendar { Sky.cal }
    func pick(_ day:Date) {
        forward = day > (selection ?? .now)
        let a = Reading(day).angle
        let delta = atan2(sin(a-spin),cos(a-spin))
        withAnimation(reduce ? nil:.easeInOut(duration:0.48)) {
            spin += delta
            selection = day
        }
    }
    func arrow(_ n:Int,_ date:Date) -> some View {
        Button { pick(cal.date(byAdding:.month,value:n,to:date)!) } label:{
            Image(systemName:n<0 ? "chevron.left":"chevron.right").font(.system(size:15,weight:.bold)).frame(width:34,height:32).contentShape(Rectangle())
        }.accessibilityLabel(n<0 ? "Previous month":"Next month")
        .keyboardShortcut(n<0 ? .leftArrow:.rightArrow,modifiers:[])
    }
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = preview ? LunarAlmanac.sample:tick.date
            let day = selection ?? now
            let reading = Reading(day)
            let month = cal.dateInterval(of:.month,for:day)!
            let first = Sky.next(month.start)
            let second = Sky.next(first.addingTimeInterval(86400))
            let moon = second < month.end && !cal.isDate(first,inSameDayAs:day) && day>first ? second:first
            VStack(spacing:0) {
                HStack(spacing:10) {
                    Portrait().frame(width:44,height:44)
                    Text("Lunar Almanac").font(.custom("Baskerville-Bold",size:30))
                    Spacer()
                    Button("Today"){ pick(now) }.font(.custom("Baskerville-Bold",size:16))
                        .padding(.horizontal,13).frame(height:29).overlay(Capsule().stroke(rust,lineWidth:1.2)).foregroundStyle(rust)
                }.frame(height:52)
                rule
                HStack {
                    arrow(-1,day)
                    Spacer()
                    Text(Sky.label(day,"MMMM yyyy")).font(.custom("Baskerville-Bold",size:23))
                    Spacer()
                    arrow(1,day)
                }.frame(height:40)
                HStack(spacing:0) {
                    ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { word in
                        Text(word.uppercased()).tracking(1).font(.system(size:11,weight:.bold,design:.serif)).frame(maxWidth:.infinity)
                    }
                }.foregroundStyle(cream).frame(height:23).background(ink)
                ZStack {
                    grid(month.start,day,now).id(month.start)
                        .transition(.asymmetric(insertion:turn(forward ? 76:-76),removal:turn(forward ? -76:76)))
                }.frame(height:310).clipped()
                rule
                HStack(spacing:14) {
                    Phase(angle:selection == nil ? reading.angle:spin).frame(width:59,height:59)
                    VStack(alignment:.leading,spacing:4) {
                        Text(Sky.label(day,"MMM d")+"  ·  "+reading.title).font(.custom("Baskerville-Bold",size:20))
                        Text(String(format:"%d%% lit   ·   Age %.1f days   ·   Local noon",reading.light,reading.age)).font(.system(size:13,weight:.medium,design:.serif))
                    }
                    Spacer(minLength:0)
                }.frame(height:78)
                rule
                if first < month.end {
                    reminder(moon,now)
                } else {
                    Text("No full moon this month").frame(height:56)
                }
            }.padding(.horizontal,19).frame(maxWidth:.infinity,maxHeight:.infinity)
            .buttonStyle(.plain).foregroundStyle(ink).background(Paper())
            .onAppear { spin = reading.angle }
            .onChange(of:day) { _,_ in bells.problem = "" }
        }.task { if !preview { await bells.load() } }
    }
    var rule:some View {
        VStack(spacing:2) { Rectangle().frame(height:1.5); Rectangle().frame(height:0.6) }.foregroundStyle(ink)
    }
    func turn(_ d:Double)->AnyTransition {
        .modifier(active:Leaf(degrees:d,hinge:d<0 ? .leading:.trailing),identity:Leaf(degrees:0,hinge:d<0 ? .leading:.trailing))
    }
    func grid(_ start:Date,_ selected:Date,_ now:Date)->some View {
        let offset = cal.component(.weekday,from:start)-1
        let count = cal.range(of:.day,in:.month,for:start)!.count
        let rows = (offset+count+6)/7
        return VStack(spacing:0) {
            ForEach(0..<rows,id:\.self) { row in
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { col in
                        let i = row*7+col-offset
                        if i>=0 && i<count {
                            cell(cal.date(byAdding:.day,value:i,to:start)!,selected,now)
                        } else { Color.clear }
                    }
                }.frame(height:300/CGFloat(rows))
            }
        }
    }
    func cell(_ date:Date,_ selected:Date,_ now:Date)->some View {
        let r = Reading(date)
        let active = cal.isDate(date,inSameDayAs:selected)
        let today = cal.isDate(date,inSameDayAs:now)
        return Button { pick(date) } label:{
            VStack(spacing:1) {
                ZStack {
                    if r.full { Circle().stroke(rust,lineWidth:1.5).frame(width:29,height:29) }
                    Phase(angle:r.angle).frame(width:24,height:24)
                }.frame(height:29)
                Text(String(cal.component(.day,from:date))).font(.system(size:13,weight:.bold,design:.serif))
                    .foregroundStyle(active ? cream : today || r.full ? rust:ink)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(RoundedRectangle(cornerRadius:7).fill(active ? rust:today ? rust.opacity(0.15):Color.clear).padding(1))
            .contentShape(Rectangle())
        }.accessibilityLabel(Sky.label(date,"MMMM d")+", "+r.title)
    }
    func reminder(_ moon:Date,_ now:Date)->some View {
        let date = Sky.evening(moon)
        let set = bells.saved.contains(Int(date.timeIntervalSince1970))
        let wait = date.timeIntervalSince(now)
        let available = wait>0 && wait<=30*86400
        let title = Sky.name(moon)
        return HStack {
            VStack(alignment:.leading,spacing:3) {
                Text(title+"  ·  "+Sky.label(moon,"MMM d")).font(.custom("Baskerville-Bold",size:18))
                Text(bells.problem.isEmpty ? (wait<=0 ? "Reminder time has passed" : available ? "Evening reminder  ·  7 PM" : "Set from "+Sky.label(date.addingTimeInterval(-30*86400),"MMM d, h a")) : bells.problem)
                    .font(.system(size:12,weight:.medium,design:.serif))
            }
            Spacer(minLength:3)
            Button { if !preview { Task { await bells.toggle(date,name:title) } } } label:{
                Label(set ? "Cancel":"Remind me",systemImage:set ? "bell.slash":"bell")
                    .font(.system(size:13,weight:.semibold,design:.serif)).padding(.horizontal,12).frame(height:34)
                    .foregroundStyle(cream).background(rust,in:Capsule())
            }.disabled(!available || bells.busy).opacity(available ? 1:0.5)
        }.frame(height:56)
    }
}
