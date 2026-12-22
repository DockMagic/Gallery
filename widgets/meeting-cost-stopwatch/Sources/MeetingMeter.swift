import SwiftUI
import DockMagicKit

let amber = Color(red:1,green:0.69,blue:0.17)
let ivory = Color(red:1,green:0.94,blue:0.81)
let shell = LinearGradient(colors:[Color(white:0.24),Color(white:0.105),Color(white:0.065),Color(white:0.14)],startPoint:.top,endPoint:.bottom)

struct MeetingMeter: DockWidget {
    let id = "meeting-meter"
    let name = "Meeting Meter"
    let symbol = "stopwatch.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Paused"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:372,height:476)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        MeterFace(preview:c.isPreview,empty:c.previewState == .empty,paused:c.previewExample == "Paused") { l,t in
            Box(c:c,l:l,t:t)
        }
    }
    func popup(_ c: PopupContext) -> some View {
        MeterFace(preview:c.isPreview,empty:c.previewState == .empty,paused:c.previewExample == "Paused") { l,t in
            Panel(l:l,t:t,preview:c.isPreview)
        }
    }
}

struct MeterSchedule: TimelineSchedule {
    let live:Bool
    func entries(from startDate: Date, mode: Mode) -> AnySequence<Date> {
        if !live { return AnySequence([startDate]) }
        return AnySequence(sequence(first:startDate) { $0.addingTimeInterval(1) })
    }
}

struct MeterFace<Content: View>: View {
    let preview: Bool
    let empty: Bool
    let paused: Bool
    @ViewBuilder let content: (Ledger,Trip)->Content
    @ObservedObject private var store = MeterStore.shared
    var body: some View {
        let l = preview ? (empty ? Ledger() : Ledger.sample(paused)) : store.book
        let zero = Trip(date:.distantPast)
        let live = !preview && l.tick != nil
        TimelineView(MeterSchedule(live:live)) { context in
            let now = uptime()
            let current = live ? calculated(l,now) : (l.active ?? zero)
            content(l,current)
                .onChange(of:context.date) { _,_ in
                    if live, let start = l.tick, now-start >= 15, store.book.tick == start {
                        store.edit { $0.settle(now) }
                    }
                }
        }
    }
    func calculated(_ l:Ledger,_ now:Double)->Trip {
        var copy = l
        copy.settle(now)
        return copy.active ?? Trip(date:.distantPast)
    }
}

struct Segment: View {
    let ch: Character
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            if ch == "." || ch == ":" {
                for y in (ch == "." ? [0.91] : [0.32,0.68]) {
                    ctx.fill(Path(ellipseIn:CGRect(x:0,y:h*y-w/2,width:w,height:w)),with:.color(amber))
                }
                return
            }
            let mask = [63,6,91,79,102,109,125,7,127,111][ch.wholeNumberValue ?? 0]
            let d = h*0.066
            let points = [CGPoint(x:d,y:d),CGPoint(x:w-d,y:d),CGPoint(x:w-d,y:h/2),CGPoint(x:w-d,y:h-d),CGPoint(x:d,y:h-d),CGPoint(x:d,y:h/2)]
            for (i,pair) in [(0,1),(1,2),(2,3),(3,4),(4,5),(5,0),(5,2)].enumerated() {
                let a = points[pair.0], b = points[pair.1]
                var c = ctx
                c.translateBy(x:a.x,y:a.y)
                c.rotate(by:.radians(atan2(b.y-a.y,b.x-a.x)))
                let length = hypot(b.x-a.x,b.y-a.y)
                var path = Path()
                path.addLines([CGPoint(x:d*0.16,y:0),CGPoint(x:d*1.15,y:-d),CGPoint(x:length-d*1.15,y:-d),CGPoint(x:length-d*0.16,y:0),CGPoint(x:length-d*1.15,y:d),CGPoint(x:d*1.15,y:d)])
                c.fill(path,with:.color(amber.opacity(mask & (1<<i) == 0 ? 0.09 : 1)))
            }
        }
    }
}

struct Readout: View {
    let value: String
    @Environment(\.accessibilityReduceMotion) var reduce
    func width(_ ch:Character)->CGFloat { ch.isNumber ? 0.57 : 0.16 }
    var body: some View {
        GeometryReader { g in
            let chars = Array(value.reversed())
            let h = min(g.size.height,g.size.width/(chars.reduce(CGFloat(0)){$0+width($1)+0.104}-0.104))
            HStack(spacing:h*0.104) {
                ForEach(chars.indices.reversed(),id:\.self) { i in
                    ZStack {
                        Segment(ch:chars[i]).id(chars[i])
                            .transition(.push(from:.bottom))
                    }
                    .frame(width:h*width(chars[i]),height:h)
                    .clipped()
                    .animation(reduce ? nil : .easeOut(duration:0.19),value:chars[i])
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.trailing)
        }.accessibilityLabel(value)
    }
}

struct Flag: View {
    let l: Ledger
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let down = l.tick != nil
        GeometryReader { g in
            Text(down ? "HIRED" : l.active == nil ? "FOR HIRE" : "PAUSED")
                .font(.system(size:min(g.size.height*0.78,g.size.width*0.19),weight:.black,design:.rounded))
                .lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(.black).padding(.horizontal,2)
                .frame(width:g.size.width,height:g.size.height*0.78)
                .background(down ? amber : ivory,in:RoundedRectangle(cornerRadius:2))
                .offset(y:down ? g.size.height*0.22 : 0)
                .animation(reduce ? nil : .spring(duration:0.34,bounce:0.16),value:down)
        }
    }
}

struct Box: View {
    let c:TileContext
    let l:Ledger
    let t:Trip
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.65
        let tiny = c.tier == .glyph && !wide
        let r = h*0.14
        HStack(spacing:w*0.045) {
            if wide && !tiny {
                VStack(spacing:h*0.06) {
                    Flag(l:l).frame(height:h*0.36)
                    Checks().frame(height:h*0.14)
                }.frame(width:w*0.26)
            }
            VStack(spacing:h*0.08) {
                HStack(spacing:w*0.035) {
                    Text("$").font(.system(size:h*(tiny ? 0.40 : 0.34),weight:.heavy)).foregroundStyle(amber)
                    Readout(value:tiny && t.cost >= 10 ? String(format:"%.0f",t.cost) : t.money)
                }.frame(height:h*(tiny ? 0.56 : 0.36))
                if !tiny {
                    HStack(spacing:w*0.045) {
                        if !wide {
                            Image(systemName:l.tick != nil ? "play.fill" : l.active == nil ? "flag.fill" : "pause.fill").font(.system(size:h*0.18)).foregroundStyle(ivory)
                        } else {
                            Image(systemName:"stopwatch").font(.system(size:h*0.23)).foregroundStyle(ivory)
                        }
                        Readout(value:t.seconds < 3600 ? String(t.clock.suffix(5)) : t.clock)
                    }.frame(height:h*0.235)
                }
            }.padding(.horizontal,max(4,w*0.041)).frame(maxHeight:.infinity)
                .background(.black,in:RoundedRectangle(cornerRadius:r*0.64))
                .overlay(RoundedRectangle(cornerRadius:r*0.64).stroke(.white.opacity(0.21),lineWidth:0.7))
        }
        .padding(wide && !tiny ? h*0.09 : h*0.065)
        .frame(width:w,height:h)
        .background(shell,in:RoundedRectangle(cornerRadius:r))
        .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(c.isPopupOpen ? amber : .white.opacity(c.isHovered ? 0.85 : 0.22),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.065 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("$"+t.money+", "+t.clock)
    }
}

struct Checks: View {
    var body: some View {
        Canvas { ctx,s in
            let d = min(s.height/2,s.width/10)
            for i in 0..<10 {
                ctx.fill(Path(CGRect(x:(s.width-d*10)/2+CGFloat(i)*d,y:CGFloat(i%2)*d,width:d,height:d)),with:.color(ivory.opacity(0.8)))
            }
        }
    }
}
