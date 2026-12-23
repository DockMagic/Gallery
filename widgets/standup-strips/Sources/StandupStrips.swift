import SwiftUI
import DockMagicKit

let ink = Color(red:0.095,green:0.075,blue:0.17)
let paper = Color(red:1,green:0.976,blue:0.89)
let paints = [Color(red:0.29,green:0.84,blue:0.8),Color(red:1,green:0.79,blue:0.18),Color(red:1,green:0.39,blue:0.38)]
let red = Color(red:0.84,green:0.04,blue:0.16)
func type(_ size:CGFloat)->Font { .system(size:size,weight:.black,design:.rounded).italic() }
struct Dots:View {
    var body:some View {
        Canvas { g,s in
            for y in stride(from:3.0,to:s.height,by:6) {
                for x in stride(from:y.truncatingRemainder(dividingBy:12),to:s.width,by:6){
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2,height:2)),with:.color(ink.opacity(0.14)))
                }
            }
        }.clipped()
    }
}
struct Balloon:Shape {
    func path(in r:CGRect)->Path {
        var p = Path()
        p.move(to:.init(x:0.32,y:0.8))
        p.addCurve(to:.init(x:0.5,y:0),control1:.init(x:-0.17,y:0.7),control2:.init(x:-0.08,y:0))
        p.addCurve(to:.init(x:0.57,y:0.83),control1:.init(x:1.15,y:0),control2:.init(x:1.15,y:0.79))
        p.addLine(to:.init(x:0.21,y:1))
        p.closeSubpath()
        return p.applying(.init(scaleX:r.width,y:r.height))
    }
}
struct Buddy:View {
    var alert = false
    var body:some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Balloon().fill((alert ? red : Color.white).gradient).shadow(color:ink,radius:0,y:w*0.045)
                Balloon().stroke(ink,lineWidth:max(1,w*0.052))
                if alert {Text("!").font(type(w*0.62)).foregroundStyle(.white).offset(y:-w*0.09)}
                else {
                    HStack(spacing:w*0.19){
                        ForEach(0..<2){_ in Capsule().fill(ink).frame(width:w*0.086,height:w*0.18)}
                    }.offset(y:-w*0.18)
                    Capsule().trim(from:0.02,to:0.47).stroke(ink,style:StrokeStyle(lineWidth:w*0.054,lineCap:.round)).frame(width:w*0.27,height:w*0.17).offset(y:-w*0.013)
                }
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct StandupStrips:DockWidget {
    let id = "standup-strips"
    let name = "Standup Strips"
    let symbol = "bubble.left.fill"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Present","History"]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:690,height:440)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { StripTile(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}
struct StripTile:View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let page = c.isPreview ? (c.previewState == .empty ? Book().page : Book.demo.page) : store.book.page
        let state = c.isPreview ? (c.previewState == .failed ? "Retry" : c.previewState == .loading ? "Opening" : "") : store.status
        let blocked = !page.rows[2].isEmpty && (state.isEmpty || state == "Unsaved")
        let wide = c.size.width > c.size.height*1.95
        let full = c.tier == .full
        let h = c.size.height
        let w = c.size.width
        let active = c.isPreview ? c.previewExample == "Present" : store.book.end != nil
        let pic = wide ? min(h*0.64,w*0.22) : full ? w*0.36 : min(h*0.39,w*0.29)
        let face = Buddy(alert:blocked)
            .overlay(alignment:.topTrailing){
                if full && page.open > 0 && state.isEmpty {
                    Burst(count:page.open).frame(width:pic*0.38,height:pic*0.38).offset(x:pic*0.12,y:-pic*0.08)
                }
            }.frame(width:pic,height:pic)
            .rotationEffect(.degrees(c.isHovered != active ? 14 : -9))
            .id("\(page.day)-\(page.open)-\(blocked)-\(store.book.panel ?? 0)")
            .transition(.scale(scale:0.45).combined(with:.offset(x:-pic*0.32)))
            .animation(reduce ? nil : .easeOut(duration:0.28),value:page.open)
            .animation(reduce ? nil : .easeOut(duration:0.28),value:page.day)
            .animation(reduce ? nil : .easeOut(duration:0.28),value:blocked)
            .animation(reduce ? nil : .easeOut(duration:0.28),value:store.book.panel)
            .scaleEffect(c.isPressed ? 0.68 : 1)
            .animation(reduce ? nil : .easeOut(duration:0.23),value:c.isHovered != active)
        let caption = state.isEmpty ? "\(page.open)" : state == "Opening" ? "Loading" : state == "Unsaved" ? "Save?" : state
        let size = full ? h*0.42 : max(11,h*0.44)
        let value = Text(caption).font(type(state.isEmpty ? size : 11)).lineLimit(1).minimumScaleFactor(0.55)
            .id(caption).transition(.scale(scale:0.55)).animation(reduce ? nil : .easeOut(duration:0.24),value:caption)
        let today = Text("Today").font(type(full ? max(12,h*0.18) : 10)).minimumScaleFactor(0.88)
        Group {
            if wide && full {
                HStack(spacing:2){
                    Handoff(store:store,tile:true,visible:c.dockVisible && !c.isPreview,slots:2,gap:2) {
                        HStack(spacing:2){
                            face.frame(maxWidth:.infinity,maxHeight:.infinity).background(Dots()).background(paints[0])
                            VStack(spacing:-2){value;if state.isEmpty {today}}.frame(maxWidth:.infinity,maxHeight:.infinity).background(paints[1])
                        }
                    } cell: { snapshot,index in
                        RollCell(page:snapshot,index:index,small:false)
                    }
                    BlockerPanel(page:page, date:c.isPreview ? page.day : Date(), ready:state.isEmpty || state == "Unsaved")
                        .frame(width:w*0.36)
                }
            } else {
                Handoff(store:store,tile:true,visible:c.dockVisible && !c.isPreview,slots:1,gap:2) {
                    if wide {
                        HStack(spacing:0){
                            face.frame(width:w*0.31).frame(maxHeight:.infinity).background(Dots()).background(paints[0])
                            Rectangle().frame(width:2)
                            HStack(spacing:2){value;if state.isEmpty {today}}.frame(maxWidth:.infinity,maxHeight:.infinity).background(paints[1])
                        }
            } else if full {
                VStack(spacing:1){
                    HStack(spacing:3){face;value}
                    today
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(paints[1])
            } else {
                ZStack {
                    if state.isEmpty {
                        HStack(spacing:1){face;value}.offset(y:-h*0.18)
                        Text("Today").font(.system(size:10,weight:.bold,design:.rounded)).scaleEffect(x:0.87,y:0.93).offset(y:h*0.18)
                    } else {value}
                }.frame(width:w-2,height:h-2).background(paints[1])
            }
                } cell: { snapshot,index in
                    RollCell(page:snapshot,index:index,small:!full)
                }
            }
        }.foregroundStyle(ink).background(ink)
        .clipShape(RoundedRectangle(cornerRadius:h < 30 ? 3 : 6))
        .overlay(RoundedRectangle(cornerRadius:h < 30 ? 3 : 6).strokeBorder(c.isPressed ? red : c.isPopupOpen ? Color.white : c.isHovered ? paints[0] : ink,lineWidth:h < 30 ? 1 : 2))
        .padding(h < 30 ? 0 : 1).tileValue(state.isEmpty ? "\(page.open) tasks today" + (blocked ? ", blocked" : "") : state)
        .onAppear{if !c.isPreview {store.roll()}}
    }
}

struct Burst:View {
    let count:Int
    var body:some View {
        Canvas { g,s in
            let n = min(count,5)
            let w = s.width
            for j in 0..<n {
                let a = -1.5 + 1.4 * (Double(j)+0.5)/Double(n)
                var p = Path()
                p.move(to:CGPoint(x:w*0.43*cos(a),y:w+w*0.43*sin(a)))
                p.addLine(to:CGPoint(x:w*0.90*cos(a),y:w+w*0.90*sin(a)))
                g.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:1.6,lineCap:.round))
            }
        }
    }
}

struct RollCell: View {
    let page: Page
    let index: Int
    let small: Bool
    var body: some View {
        let done = page.rows[index].filter(\.done).count
        VStack(spacing:0) {
            HStack(spacing:1) {
                if done > 0 { Image(systemName:"checkmark.square.fill").font(.system(size:small ? 10 : 13)) }
                Text("\(index == 1 ? page.open : page.rows[index].count)").font(type(small ? 11 : 18))
            }
            Text(titles[index]).font(type(10)).minimumScaleFactor(0.8)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(paints[index])
    }
}

struct BlockerPanel: View {
    let page: Page
    let date: Date
    let ready: Bool
    var body: some View {
        GeometryReader { geo in
            let size = max(10,geo.size.height*0.16)
            VStack(spacing:1) {
                if !ready {
                    Text("Standup").font(type(size))
                } else if let oldest = page.rows[2].min(by:{$0.start < $1.start}) {
                    let days = oldest.days(date)
                    Text("Blocked").font(type(size)).foregroundStyle(.white).padding(.horizontal,2).background(red)
                    Text(days == 0 ? "Today" : days == 1 ? "1 day" : "\(days) days")
                        .font(type(size*1.18)).minimumScaleFactor(0.75)
                    if geo.size.height > 85 && oldest.text.count <= 23 {
                        Text(oldest.text).font(.system(size:11,weight:.bold,design:.rounded)).lineLimit(2).multilineTextAlignment(.center)
                    }
                } else {
                    Image(systemName:"checkmark.circle.fill").font(.system(size:size*1.6))
                    Text("All clear").font(type(size))
                }
            }.padding(.horizontal,3).frame(width:geo.size.width,height:geo.size.height)
                .background(ready && page.rows[2].isEmpty ? paints[0] : paper)
        }
    }
}
