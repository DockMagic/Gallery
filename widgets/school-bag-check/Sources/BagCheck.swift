import SwiftUI
import DockMagicKit
import Combine

struct BagCheck: DockWidget {
    let id = "bag-check"
    let name = "Bag Check"
    let symbol = "backpack.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Packed","Day off","Offline"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:430,height:510)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Desk(c:c) }
}
let pine = Color(red:0.055,green:0.18,blue:0.18)
let linen = Color(red:1,green:0.942,blue:0.79)
let mango = Color(red:1,green:0.67,blue:0.31)
let mint = Color(red:0.56,green:0.88,blue:0.74)
let leather = Color(red:0.49,green:0.21,blue:0.105)

extension Store {
    func display(_ preview: Bool,_ state: PreviewState?,_ example: String?,_ day: Date) -> (Plan,String) {
        guard preview else { return (plan,phase) }
        if state == .failed { return (Plan(),"Retry") }
        if state == .loading { return (Plan(),"Loading") }
        if state == .empty { return (Plan(),"") }
        if example == "Day off" { return (Plan(bags:[Bag(name:"Rowan")]),"") }
        return (.example(day,packed:example == "Packed"),"")
    }
}
struct SchoolClock: ViewModifier {
    @Binding var day: Date
    @State var anchor = Date()
    func body(content: Content) -> some View {
        content.onAppear { reset() }
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in reset() }
            .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in reset() }
            .onReceive(NotificationCenter.default.publisher(for:.NSSystemClockDidChange)) { _ in reset() }
            .task(id:anchor) {
                let now = Date()
                if let next = School.cal.nextDate(after:now,matching:DateComponents(hour:15,minute:0),matchingPolicy:.nextTime) {
                    do { try await Task.sleep(for:.seconds(next.timeIntervalSince(now))); reset() } catch {}
                }
            }
    }
    func reset() { anchor = Date(); day = School.target(anchor) }
}

extension School {
    static func label(_ day:Date, at now:Date, short:Bool = false) -> String {
        if !short {
            if cal.isDate(day,inSameDayAs:now) { return "Today" }
            if let tomorrow = cal.date(byAdding:.day,value:1,to:now), cal.isDate(day,inSameDayAs:tomorrow),cal.component(.weekday,from:day) != 2 { return "Tomorrow" }
        }
        return ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][cal.component(.weekday,from:day)-1]
    }
}
extension Plan {
    func unpacked(_ d:Date) -> [Gear] {
        let key = School.key(d)
        return bags.flatMap { $0.due(d) }.filter { $0.tick != key }
    }
}
struct Face: View {
    let c: TileContext
    @ObservedObject var store = Store.shared
    @State var day = School.target(Date())
    @State var now = Date()
    var body: some View {
        let (p,status) = store.display(c.isPreview,c.previewState,c.previewExample,day)
        let pending = p.unpacked(day)
        let left = pending.count
        let empty = p.bags.isEmpty
        let full = c.tier == .full
        let wide = c.edge == .bottom && full
        let h = c.size.height
        let w = c.size.width
        let large = wide && w >= 196
        let packed = p.bags.flatMap { $0.due(day) }.filter { $0.tick == School.key(day) }
        let shut = left == 0 && !packed.isEmpty
        let title = !status.isEmpty ? status : empty ? "Set up" : shut ? "Ready" : left == 0 ? "Day off" : "\(left)"
        let when = School.label(day,at:now)
        let weekday = School.label(day,at:now,short:true)
        let badge = status == "Retry" ? "exclamationmark.triangle.fill" : status == "Loading" ? "clock.fill" : "plus.circle.fill"
        let inset: CGFloat = wide ? (large ? 10 : 6.5) : 4
        let height = h - inset*2
        let size = wide ? min(height, large ? w*0.265 : w*0.19) : full ? min(height-33,h*0.49) : min(height,w*(left >= 100 ? 0.24 : 0.4), c.edge == .bottom && w < 92 ? 17 : 40)
        let surface = RoundedRectangle(cornerRadius:min(15,h*0.25),style:.continuous)
        let art = Satchel(shut:shut,size:size,tiny:!full,contents:packed)
            .opacity(status == "Loading" ? 0.36 : status == "Retry" ? 0.5 : empty ? 0.78 : 1)
            .overlay {
                if empty && full {
                    Image(systemName:badge).font(.system(size:size*0.35,weight:.bold)).foregroundStyle(status == "Retry" ? mango : linen)
                }
            }
        Group {
            if wide && left > 0 {
                HStack(spacing:large ? 12 : 3) {
                    art
                    VStack(spacing:0) {
                        Text(when).font(.system(size:large ? 12 : 10,weight:.bold))
                        if height >= 49 {
                            Text(title).font(.system(size:large ? 30 : 18,weight:.heavy,design:.rounded)).minimumScaleFactor(0.65)
                            Text("to pack").font(.system(size:large ? 12 : 10,weight:.medium))
                        } else {
                            HStack(alignment:.firstTextBaseline,spacing:2) {
                                Text(title).font(.system(size:17,weight:.heavy,design:.rounded)).minimumScaleFactor(0.65)
                                if left < 100 { Text("to pack").font(.system(size:10,weight:.medium)) }
                            }
                        }
                    }.frame(width:large ? 68 : 52)
                    let rows = min(height >= 82 ? 4 : height >= 60 ? 3 : 2,left)
                    let gap: CGFloat = large ? 4 : 2
                    VStack(spacing:gap) {
                        ForEach(Array(pending.prefix(rows).enumerated()),id:\.offset) { _,item in
                            HStack(spacing:4) {
                                if large { Image(systemName:item.emblem) }
                                Text(item.name).fontWidth(large ? .standard : .condensed).tracking(large ? 0 : -0.2).minimumScaleFactor(large ? 0.85 : 0.96)
                            }.font(.system(size:large ? 12 : 10,weight:.bold,design:.rounded)).foregroundStyle(pine)
                                .padding(.horizontal,4)
                                .frame(maxWidth:.infinity).frame(height:min(large ? 27 : 19,(height-gap*CGFloat(rows-1))/CGFloat(rows)))
                                .background(Fabric(color:item.cloth,radius:5))
                        }
                    }.frame(maxWidth:large ? 116 : 52)
                }
            } else if full {
                let stack = wide ? AnyLayout(HStackLayout(spacing:6)) : AnyLayout(VStackLayout(spacing:0))
                stack {
                    art
                    VStack(spacing:0) {
                        Text(empty ? "Bag Check" : when).font(.system(size:large ? 14 : 10,weight:.semibold))
                        if left > 0 {
                            HStack(alignment:.firstTextBaseline,spacing:3) {
                                Text(title).font(.system(size:17,weight:.heavy))
                                Text("to pack").font(.system(size:10))
                            }
                        } else { Text(title).font(.system(size:large ? 17 : 13,weight:.bold)) }
                    }
                }
            } else {
                HStack(spacing:2) {
                    art
                    if empty {
                        if w >= 65 { Text(title).font(.system(size:11,weight:.bold)) }
                        else { Image(systemName:badge).font(.system(size:11)) }
                    } else {
                        let count = left == 0 ? (shut ? "✓" : "–") : title
                        VStack(spacing:height < 26 ? -2 : 0) {
                            if height >= 23 { Text(w >= 120 ? when : weekday).font(.system(size:10,weight:.medium)) }
                            Text(count).tracking(left >= 1000 ? -1 : 0).font(.system(size:height < 31 ? 12 : 15,weight:.heavy,design:.rounded)).minimumScaleFactor(0.82)
                        }
                        if c.edge == .bottom, w >= 75, let item = pending.first {
                            Text(item.name).tracking(-0.25).font(.system(size:10,weight:.bold,design:.rounded))
                                .foregroundStyle(pine).padding(.horizontal,3)
                                .frame(maxWidth:.infinity).frame(height:19)
                                .background(Fabric(color:item.cloth,radius:4)).padding(.leading,1)
                        }
                    }
                }
            }
        }.lineLimit(1).foregroundStyle(linen)
            .padding(inset)
            .frame(width:w,height:h)
            .background {
                surface.fill(LinearGradient(colors:[Color(red:0.14,green:0.34,blue:0.33),pine],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(Weave().opacity(0.2).clipShape(surface))
                    .overlay(surface.fill(c.isPressed ? .black.opacity(0.32) : c.isHovered ? .white.opacity(0.11) : .clear))
                    .overlay(surface.strokeBorder(c.isPopupOpen ? mango : linen.opacity(c.isHovered ? 0.65 : 0.23),lineWidth:c.isPopupOpen ? 2 : 1))
            }
            .scaleEffect(c.isPressed ? 0.96 : 1)
            .tileValue(empty ? title : "\(when), \(left) to pack")
            .modifier(SchoolClock(day:$day))
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in now = Date() }
            .onAppear { now = Date() }
            .onChange(of:day) { _,_ in now = Date() }
            .task { if !c.isPreview { await store.load() } }
    }
}
