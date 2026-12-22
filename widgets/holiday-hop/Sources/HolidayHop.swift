import DockMagicKit
import SwiftUI

struct HolidayHop: DockWidget {
    let id = "holiday-hop"
    let name = "Holiday Hop"
    let symbol = "flag.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 86400 }
    var popupSizing: PopupSizing {
        let size = CGSize(width:394,height:486)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Holiday today","Comparison","Three digits"] }
    func tile(_ c:TileContext)->some View { HopTile(c:c) }
    func popup(_ c:PopupContext)->some View { HopPopup(c:c) }
}
let ink = Color(red:0.16,green:0.10,blue:0.25)
let sun = Color(red:1,green:0.83,blue:0.19)
let cream = Color(red:1,green:0.98,blue:0.91)
let teal = Color(red:0.01,green:0.41,blue:0.37)
let palette = [Color(red:1,green:0.23,blue:0.29),Color(red:0,green:0.66,blue:0.57),Color(red:0.45,green:0.26,blue:0.91)]
func chunky(_ size:CGFloat,_ weight:Font.Weight = .heavy)->Font { .system(size:size,weight:weight,design:.rounded) }

struct Garland:View {
    let time:Double
    var sprinkles = true
    var body:some View {
        Canvas { ctx,s in
            let w = s.width,h = s.height
            var cord = Path()
            cord.move(to:.init(x:0,y:1))
            cord.addQuadCurve(to:.init(x:w,y:1),control:.init(x:w/2,y:h*0.64))
            ctx.stroke(cord,with:.color(ink),lineWidth:max(1,h*0.05))
            if h >= 13 && w >= 50 && sprinkles {
                for i in 0..<4 {
                    var piece = ctx
                    let x = i < 2 ? 3.0 : w-3.0
                    piece.translateBy(x:x+(i%2 == 0 ? 0 : (i < 2 ? 3:-3)),y:h*(i%2 == 0 ? 0.40:0.82))
                    piece.rotate(by:.degrees(i%2 == 0 ? -35:43))
                    piece.fill(Path(roundedRect:CGRect(x:-1,y:-2,width:2,height:4),cornerRadius:1),with:.color(palette[(i+1)%3]))
                }
            }
            let count = w > 80 ? 5 : 3
            for i in 0..<count {
                let t = (CGFloat(i)+0.5)/CGFloat(count)
                let x = w*t,y = 1+1.28*h*t*(1-t)
                let r = min(w/CGFloat(count)*0.38,h*0.38)
                let drift = sin(time*1.8+Double(i)*0.85)*r*0.32
                let slope = (1-2*t)*h/w*r
                var flag = Path()
                flag.move(to:.init(x:x-r,y:y-slope))
                flag.addLine(to:.init(x:x+r,y:y+slope))
                flag.addLine(to:.init(x:x+drift-slope,y:y+h*0.56))
                flag.closeSubpath()
                ctx.fill(flag,with:.color(palette[i%3]))
            }
        }
    }
}
struct Face {
    var home:String
    var other:String
    var rows:[Entry]
    var status:String
    var next:Entry? { rows.first { $0.code == home } }
    @MainActor init(_ m:Planner,_ preview:Bool,_ state:PreviewState,_ example:String?) {
        home = m.book.home
        other = m.book.other
        rows = m.rows
        status = !m.ready || m.busy ? "Loading" : home.isEmpty ? "Choose" : m.failed.contains(home) ? "Offline" : m.book.cache[home] == nil ? "Refresh" : "None"
        if preview {
            home = state == .empty ? "" : "US"
            other = example == "Comparison" ? "CA" : ""
            rows = []
            if state == .empty { status = "Choose"; return }
            if state == .loading { status = "Loading"; return }
            if state == .failed { status = "Offline"; return }
            let today = cal.date(from:DateComponents(year:2026,month:11,day:example == "Holiday today" ? 26 : 18))!
            func sample(_ date:String,_ name:String)->Holiday { Holiday(date:date,name:name,global:true,types:["Public"]) }
            rows = Entry.list([sample("2026-11-26","Thanksgiving Day"),sample("2026-12-25","Christmas Day"),sample("2027-01-01","New Year's Day"),sample("2027-01-18","Martin Luther King, Jr. Day"),sample("2027-02-15","Washington's Birthday")],home,today)
            if example == "Three digits" { rows = Entry.list([sample("2027-03-21","Human Rights Day")],"ZA",today); home = "ZA" }
            if !other.isEmpty { rows.insert(contentsOf:Entry.list([sample("2026-12-25","Christmas Day")],other,today),at:2) }
        }
    }
}
struct HopTile:View {
    let c:TileContext
    @ObservedObject var m = Planner.shared
    @State private var start:Date?
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let f = Face(m,c.isPreview,c.previewState,c.previewExample)
        let n = f.next?.count
        let w = c.size.width,h = c.size.height
        let tiny = h < 35 || w < 58
        let digits = String(n ?? 0).count
        let unit = max(10,h*0.19)
        let showUnit = w >= 8 + unit*2.65 + CGFloat(digits)*9
        let room = w-8-(showUnit ? unit*2.65 : 0)
        let numberSize = min(h*0.51, room/(0.72*CGFloat(digits)))
        let title = n == 0 ? "Today" : n.map(String.init) ?? (tiny ? ["Loading":"Wait","Choose":"Pick","Offline":"Retry","Refresh":"Open"][f.status] ?? f.status : f.status)
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.24,style:.continuous)
        VStack(spacing:0){
            DMAnimation(c,fps:10) { t in Garland(time:t) }
                .frame(width:w*0.74,height:h*(tiny ? 0.29 : 0.31))
            if let n, n > 0 {
                HStack(alignment:.lastTextBaseline,spacing:2){
                    Text(title).font(chunky(numberSize,.black))
                    if showUnit { Text(n == 1 ? "day":"days").font(chunky(unit)) }
                }.lineLimit(1).minimumScaleFactor(0.94)
            } else {
                Text(title).font(chunky(max(10,min(h*0.4,w*0.26)),.black)).lineLimit(1).minimumScaleFactor(0.62)
            }
        }.padding(.horizontal,4).frame(width:w,height:h)
        .foregroundStyle(ink)
        .background(shape.fill(c.isPressed ? Color.orange : c.isHovered ? Color.yellow : sun))
        .overlay(shape.strokeBorder(ink.opacity(c.isPopupOpen ? 1 : 0.12),lineWidth:c.isPopupOpen ? 2:1))
        .overlay {
            if let start {
                DMAnimation(c,fps:20) { _ in
                    Canvas { ctx,s in
                        let t = Date().timeIntervalSince(start)/1.3
                        ctx.opacity = max(0,1-t*t)
                        for i in 0..<22 {
                            let u = Double(i)/21
                            let x = s.width*(0.5+(u-0.5)*t*2)
                            let y = s.height*(0.29-(0.4+abs(sin(Double(i))))*t+1.75*t*t)
                            if y < s.height*0.31 || abs(x-s.width/2)>s.width*0.43 {
                                ctx.fill(Path(ellipseIn:CGRect(x:x-1.5,y:y-1.5,width:3,height:3)),with:.color(palette[i%3]))
                            }
                        }
                    }
                }.clipShape(shape)
            }
        }
        .tileValue(n.map { $0 == 0 ? "Today" : "\($0) days" } ?? title)
        .task(id:n == 0 && c.dockVisible) {
            guard !c.isPreview,n == 0,c.dockVisible,!reduce else { return }
            let key = label(Date(),"yyyy-MM-dd")
            guard m.book.burst != key else { return }
            m.book.burst = key
            m.save()
            start = Date()
            try? await Task.sleep(for:.milliseconds(1350))
            start = nil
        }
        .dmRefresh { if !c.isPreview { await m.load() } }
    }
}
struct HopPopup:View {
    let c:PopupContext
    @ObservedObject var m = Planner.shared
    func picker(_ f:Face,_ second:Bool)->some View {
        let code = second ? f.other:f.home
        return Menu {
            if second { Button("Stop comparing"){ m.select("",true) } }
            ForEach(regions.filter { !second || $0 != f.home },id:\.self) { key in
                Button(country(key)){ m.select(key,second) }
            }
        } label:{
            HStack(spacing:5){
                Image(systemName:second ? "globe" : "house.fill")
                Text(code.isEmpty ? (second ? "Compare":"Country") : country(code)).lineLimit(1)
                Spacer(minLength:0)
                Image(systemName:"chevron.down").font(chunky(10))
            }.font(chunky(13,.bold)).padding(.horizontal,10).frame(height:32).background(cream,in:Capsule())
        }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize(horizontal:false,vertical:true)
        .padding(.horizontal,10).frame(height:32).background(cream,in:Capsule())
        .disabled(!c.isPreview && (!m.ready || m.busy || (second && f.home.isEmpty)))
    }
    func row(_ e:Entry,_ compare:Bool)->some View {
        HStack(spacing:12){
            VStack(spacing:-2){
                Text(label(e.date,"MMM").uppercased()).font(chunky(11))
                Text(label(e.date,"d")).font(chunky(23,.black))
            }.frame(width:48,height:48).background(e.count == 0 ? sun : Color.white,in:RoundedRectangle(cornerRadius:13))
            VStack(alignment:.leading,spacing:3){
                Text(label(e.date,"EEEE · yyyy") + (compare ? "  /  "+country(e.code) : "")).font(chunky(12,.bold)).foregroundStyle(ink.opacity(0.69))
                Text(e.name).font(chunky(16))
                if e.weekend > 0 {
                    Label("\(e.weekend)-day long weekend",systemImage:"sun.max.fill").foregroundStyle(teal)
                }
                if let day = e.leave {
                    Label("Take \(label(day,"EEE, MMM d")) off for 4 days",systemImage:"sparkles").foregroundStyle(Color(red:0.58,green:0.21,blue:0.04))
                }
            }.font(chunky(13,.bold)).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
        }.padding(.vertical,11)
    }
    var body:some View {
        let f = Face(m,c.isPreview,c.previewState,c.previewExample)
        let next = f.next
        let title = next.map { $0.count == 0 ? "Today!" : "\($0.count) " + ($0.count == 1 ? "day":"days") } ?? ["Loading":"Loading dates","Choose":"Pick a country","Offline":"Can't load dates","Refresh":"Get dates"][f.status] ?? "No dates listed"
        VStack(spacing:0){
            VStack(alignment:.leading,spacing:6){
                HStack {
                    Text("Holiday Hop").font(chunky(17,.black))
                    Spacer()
                    DMAnimation(c,fps:10) { t in Garland(time:t,sprinkles:false) }.frame(width:122,height:31)
                }
                HStack(spacing:12){
                    Text(title).font(chunky(next == nil ? 27:35,.black)).fixedSize()
                    if let next {
                        Text(next.name).font(chunky(16)).lineLimit(2).minimumScaleFactor(0.8)
                    }
                }.frame(height:46)
                HStack(spacing:8){ picker(f,false); picker(f,true) }
            }.padding(.horizontal,18).padding(.top,12).padding(.bottom,16).background(sun)
            if f.rows.isEmpty {
                VStack(spacing:12){
                    Image(systemName:f.status == "Offline" ? "cloud.slash.fill":"flag.2.crossed.fill").font(.system(size:36)).foregroundStyle(teal)
                    Text(["Loading":"Finding your next public holiday…","Choose":"Choose your home country above to start the countdown.","Offline":"Check your connection and network access.","Refresh":"Open the calendar to start your countdown."][f.status] ?? "No upcoming nationwide public holidays found. Try another country.")
                        .multilineTextAlignment(.center).frame(maxWidth:260).font(chunky(16))
                    if ["Offline","Refresh"].contains(f.status) { retry }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:0){
                        ForEach(f.rows){ e in
                            row(e,!f.other.isEmpty)
                            Rectangle().fill(ink.opacity(0.12)).frame(height:1)
                        }
                    }.padding(.horizontal,18)
                }
                if !f.other.isEmpty && !f.rows.contains(where:{ $0.code == f.other }) {
                    Text(m.busy ? "Loading comparison…" : "No dates for "+country(f.other)).font(chunky(12))
                }
                if next == nil && f.status == "Refresh" { retry }
            }
            if !c.isPreview && !f.rows.isEmpty {
                ForEach(m.book.codes.filter { m.failed.contains($0) },id:\.self){ key in
                    HStack {
                        Text(country(key)+(m.book.stamps[key].map { " · Saved "+label($0,"MMM d, yyyy") } ?? " · Offline"))
                        retry
                    }.font(chunky(12))
                }
            }
            Text("Nationwide holidays  ·  Saturday–Sunday weekends").font(chunky(12,.bold)).padding(.vertical,12).frame(maxWidth:.infinity).background(sun.opacity(0.28))
        }.foregroundStyle(ink).background(cream).environment(\.colorScheme,.light)
    }
    var retry:some View {
        Button("Load holidays"){ Task { await m.load() } }.buttonStyle(.plain).font(chunky(13)).padding(9).background(sun,in:Capsule())
    }
}
