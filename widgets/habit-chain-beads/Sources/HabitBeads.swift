import DockMagicKit
import SwiftUI

let ink = Color(red:0.22,green:0.15,blue:0.11)
let glaze: [Color] = [0xb64d29,0x24756e,0xcb8523,0x586b38,0x435984,0x944761].map { n in
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
struct Linen: View {
    var body: some View {
        ZStack {
            Color(red:0.92,green:0.87,blue:0.79)
            DMResources.image("flax.png")?.resizable(resizingMode:.tile)
            LinearGradient(colors:[.white.opacity(0.58),.white.opacity(0.14),.brown.opacity(0.12)],startPoint:.topLeading,endPoint:.bottomTrailing)
        }.clipped()
    }
}
struct Gem: View {
    let index: Int
    let size: CGFloat
    var body: some View {
        let color = glaze[index]
        Circle().fill(RadialGradient(colors:[.white,color.opacity(0.8),color,color,ink,color],center:UnitPoint(x:0.32,y:0.23),startRadius:0,endRadius:size*0.87))
            .overlay {
                Canvas { ctx,s in
                    for i in 1...25 {
                        let x = CGFloat(i*47%83)/100+0.08
                        let y = CGFloat(i*17%79)/100+0.1
                        let r = size * (i%3 == 0 ? 0.043 : 0.025)
                        ctx.fill(Path(ellipseIn:CGRect(x:size*x,y:size*y,width:r,height:r)),with:.color((i%2 == 0 ? ink : .white).opacity(0.48)))
                    }
                }.clipShape(Circle())
            }
            .overlay(Ellipse().fill(.white.opacity(0.8)).frame(width:size*0.21,height:size*0.11).rotationEffect(.degrees(-32)).offset(x:-size*0.17,y:-size*0.26))
            .frame(width:size,height:size)
            .shadow(color:ink.opacity(0.38),radius:size*0.07,x:size*0.06,y:size*0.12)
    }
}
struct ThreadButton: View {
    let cord: Cord
    let today: Int
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let done = cord.done.contains(today)
        ZStack {
            Capsule().fill(ink.opacity(0.65)).frame(width:size,height:1.6).offset(y:size*0.12)
            Gem(index:cord.color,size:size*0.73)
                .overlay {
                    if done {
                        Image(systemName:"checkmark").font(.system(size:max(10,size*0.36),weight:.heavy)).foregroundStyle(.white).shadow(radius:1)
                    }
                }
                .offset(y:done ? size*0.12 : -size*0.12)
        }.frame(width:size,height:size)
         .animation(reduce ? nil : .spring(duration:0.34,bounce:0.22),value:done)
    }
}
struct Strand: View {
    var cord: Cord?
    var today = 0
    var count = 14
    var diameter: CGFloat = 16
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height-diameter
            let dates = cord.map { c in Array((c.first...max(today,c.first)).reversed().lazy.filter{$0 <= today && c.due($0)}.prefix(count).reversed()) } ?? []
            ZStack {
                Path { p in
                    p.move(to:CGPoint(x:0,y:diameter/2))
                    p.addQuadCurve(to:CGPoint(x:w,y:diameter/2),control:CGPoint(x:w/2,y:diameter/2+2*h))
                }.stroke(ink.opacity(0.68),lineWidth:1.6)
                ForEach(0..<count,id:\.self) { i in
                    let f = (CGFloat(i)+0.5)/CGFloat(count)
                    let k = i-count+dates.count
                    Group {
                        if let c = cord {
                            if k >= 0 {
                                let d = dates[k]
                                if c.done.contains(d) { Gem(index:c.color,size:diameter).transition(.offset(x:12,y:-6).combined(with:.opacity)) }
                                else if d < today { Knot() }
                                else { Circle().strokeBorder(ink,style:StrokeStyle(lineWidth:1.3,dash:[3,2])).frame(width:diameter,height:diameter) }
                            }
                        } else { Gem(index:[3,2,0,1,2,0,3][i%7],size:diameter) }
                    }.position(x:w*f,y:diameter/2+h*4*f*(1-f))
                }
            }
        }
    }
}
struct Knot: View {
    var body: some View {
        HStack(spacing:-1) {
            ForEach(0..<3,id:\.self) { i in
                Capsule().fill(.brown).overlay(Capsule().stroke(ink,lineWidth:0.8)).frame(width:3,height:i == 1 ? 9 : 7)
            }
        }.rotationEffect(.degrees(24))
    }
}
struct HabitBeads: DockWidget {
    let id = "habit-beads"
    let name = "Habit Beads"
    let symbol = "circle.hexagongrid.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Edit","Rest"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:400,height:610)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View { BeadTile(c:c) }
    func popup(_ c:PopupContext) -> some View { BeadPopup(c:c) }
}
struct BeadTile: View {
    let c: TileContext
    @ObservedObject var store = BeadStore.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { _ in
            let t = Day.number()
            let all = c.isPreview ? (c.previewState == .empty ? [] : Journal.sample(t).cords) : store.journal.cords
            let list = all.filter{$0.due(t) && c.previewExample != "Rest"}
            let busy = c.isPreview ? c.previewState == .loading : !store.ready
            let title = busy ? (!c.isPreview && store.error ? "Retry" : "Beads") : all.isEmpty ? "Start" : "Rest"
            let w = c.size.width-8, h = c.size.height-8
            let tiny = c.tier == .glyph
            let ratio = "\(list.filter{$0.done.contains(t)}.count)/\(list.count)"
            let shape = RoundedRectangle(cornerRadius:min(14,h*0.34))
            ZStack {

                if busy || list.isEmpty {
                    if tiny && w < 36 {
                        Gem(index:busy ? 1 : 0,size:min(w,h)*0.88)
                    } else {
                        VStack(spacing:1) {
                            if h >= 30 { Strand(count:w > 74 ? 7 : 3,diameter:min(w/(w > 74 ? 7.7 : 3.6),h*0.36)).frame(width:w,height:h*0.48) }
                            Text(title).font(.system(size:min(max(11,h*0.41),w*0.31,24),weight:.bold,design:.serif))
                        }
                    }
                } else {
                    let font = min(max(tiny ? 11 : 14,h*0.48),w/(CGFloat(ratio.count)*0.55),48)
                    let wide = w > h*1.95
                    let limit = min(64,wide ? h : h*0.53)
                    let room = wide ? w-max(25,font*CGFloat(ratio.count)*0.59)-4 : w
                    let number = tiny || limit < 20 ? 0 : max(0,min(8,list.count,Int(room/20)))
                    let size = min(limit,room/CGFloat(max(1,number)))
                    let value = Text(ratio).font(.system(size:font,weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.7).layoutPriority(1)
                    let beads = HStack(spacing:0) {
                        ForEach(list.prefix(max(0,number))) { item in
                            ThreadButton(cord:item,today:t,size:size)
                                .tileAction(item.id.uuidString,label:(item.done.contains(t) ? "Undo " : "Thread ")+item.name)
                        }
                    }
                    if number <= 0 { value }
                    else if wide { HStack(spacing:4) { value; beads } }
                    else { VStack(spacing:0) { value.frame(height:h-size); beads } }
                }
            }.foregroundStyle(ink).frame(width:w,height:h).frame(width:c.size.width,height:c.size.height)
             .background(Linen()).clipShape(shape).overlay(shape.strokeBorder(c.isPopupOpen ? glaze[1] : ink.opacity(c.isHovered ? 0.65 : 0.2),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
             .brightness(c.isPressed ? -0.16 : 0)
             .tileValue(busy || list.isEmpty ? title : ratio+" today")
        }.task { if !c.isPreview { await store.load() } }
    }
}
