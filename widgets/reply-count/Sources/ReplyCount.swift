import DockMagicKit
import SwiftUI

struct ReplyCount: DockWidget {
    let id = "reply-count", name = "Reply Count", symbol = "pin.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing:PopupSizing {
        let s = CGSize(width:618,height:512)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.failed,.loading] }
    var previewExamples:[String] { ["Late","Edit","Deadline"] }
    func tile(_ c:TileContext)->some View { ReplyTile(c:c) }
    func popup(_ c:PopupContext)->some View { Board(c:c) }
}
let ink = Color(red:0.19,green:0.13,blue:0.09)
let paper = Color(red:1,green:0.953,blue:0.82)
let pine = Color(red:0.025,green:0.31,blue:0.235)
let redInk = Color(red:0.68,green:0.14,blue:0.095)
extension Reply {
    var color:Color {
        switch self {
        case .yes: pine
        case .no: redInk
        case .maybe: Color(red:0.59,green:0.31,blue:0.01)
        case .waiting: Color(red:0.15,green:0.31,blue:0.53)
        }
    }
}
struct Cork:View {
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.89,green:0.64,blue:0.39),Color(red:0.66,green:0.38,blue:0.2)], startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { ctx,s in
                var seed:UInt64 = 73
                func rand()->CGFloat {
                    seed = seed &* 1664525 &+ 1013904223
                    return CGFloat(seed%10000)/10000
                }
                for i in 0..<Int(s.width*s.height/19) {
                    ctx.fill(Path(ellipseIn:CGRect(x:rand()*s.width,y:rand()*s.height,width:1+3*rand(),height:1+rand()*2)),with:.color((i%3 == 0 ? Color.white : ink).opacity(0.16)))
                }
            }
        }.overlay(RoundedRectangle(cornerRadius:7).strokeBorder(ink.opacity(0.48),lineWidth:2)).clipShape(RoundedRectangle(cornerRadius:7))
    }
}
struct Slip<Content:View>:View {
    let color:Color
    var pin:CGFloat = 10
    var corner = false
    @ViewBuilder var content:()->Content
    var body:some View {
        content().background {
            RoundedRectangle(cornerRadius:2).fill(LinearGradient(colors:[.white,paper,paper.opacity(0.92)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .shadow(color:ink.opacity(0.65),radius:1,y:2)
        }.overlay(alignment:corner ? .topLeading : .top) {
            Circle().fill(RadialGradient(colors:[.white,color,color,ink],center:UnitPoint(x:0.33,y:0.26),startRadius:0,endRadius:pin*0.78))
                .frame(width:pin,height:pin).shadow(color:ink.opacity(0.65),radius:1,x:1,y:2).offset(x:corner ? 2 : 0,y:-pin*0.36)
        }
    }
}
struct Stamp:View {
    let r:Reply
    var body:some View {
        Text(r == .waiting ? "OPEN" : r.rawValue.uppercased()).font(.system(size:11,weight:.black,design:.rounded))
            .padding(.horizontal,3).padding(.vertical,1).overlay(RoundedRectangle(cornerRadius:2).strokeBorder(r.color,lineWidth:1.5)).foregroundStyle(r.color).rotationEffect(.degrees(-5))
    }
}
@MainActor func face(_ preview:Bool,_ state:PreviewState?,_ book:Book)->String? {
    if preview ? state == .failed : book.failed { return "Retry" }
    if preview ? state == .loading : !book.ready { return "Wait" }
    if preview ? state == .empty : book.party.houses.isEmpty { return "Add" }
    return nil
}
struct ReplyTile:View {
    let c:TileContext
    @State private var swing = Swing()
    @ObservedObject var book = Book.shared
    var body:some View {
        let p = c.isPreview ? Party.sample : book.party
        let status = face(c.isPreview,c.previewState,book)
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let n = c.previewExample == "Late" ? -2 : p.date.map { days(Date(),$0) }
        let urgent = (n ?? 9) <= 1 && status == nil
        let label = status.map { ["Add":"Add guests","Wait":"Loading","Retry":"Retry"][$0] ?? $0 } ?? "\(p.guests) guest\(p.guests == 1 ? "" : "s")"
        let latest = status == nil ? p.houses.first : nil
        let r = latest?.reply ?? .waiting
        let compact = c.tier == .compact
        let countCards = full || (compact && !side)
        let cardWidth:CGFloat = side ? (w-18)/3 : full ? (w > 242 ? 46 : min(32,w*0.132)) : min(19,w*0.135)
        let gap:CGFloat = compact ? 1.5 : 3
        let due = book.unsaved ? "Unsaved" : n.map(deadline) ?? "Set deadline"
        let small = side && !full
        ZStack {
            Cork()
            if small {
                Slip(color:r.color,pin:5,corner:true) {
                    VStack(spacing:-1) {
                        if compact && status == nil && w >= 48 {
                            Text(label).font(.system(size:min(17,h*0.4),weight:.heavy,design:.serif)).fontWidth(.condensed)
                            Text("\(p.waiting) to reply").font(.system(size:10,weight:.bold)).fontWidth(.condensed)
                            if h >= 45 && (n != nil || book.unsaved) {
                                Text(due).font(.system(size:10,weight:.bold)).foregroundStyle(urgent ? redInk : ink).underline(urgent)
                            }
                        } else {
                            Text(status ?? String(p.guests)).font(.system(size:max(11,h*0.41),weight:.black))
                            Text(status == nil ? (p.guests == 1 ? "guest" : "guests") : status == "Add" ? "guests" : "party").font(.system(size:10,weight:.bold))
                        }
                    }.frame(width:w-6,height:h-6)
                }.swingCard(swing,active:true,pitch:0,anchor:.topLeading)
            } else {
                let layout = side ? AnyLayout(VStackLayout(spacing:3)) : AnyLayout(HStackLayout(spacing:compact ? 3 : 6))
                layout {
                    if countCards {
                        HStack(spacing:gap) {
                            ForEach(0..<3,id:\.self) { i in
                                MiniCard(index:i,count:status == nil ? p.columnCount(i) : nil,
                                         width:cardWidth,height:side ? h*0.30 : compact ? h-10 : h*0.68,
                                         side:side,compact:compact)
                                    .swingCard(swing,active:swing.move?.to == i,pitch:cardWidth+gap)
                            }
                        }.zIndex(1)
                    }
                    Slip(color:urgent ? redInk : r.color,pin:side || compact ? 5 : 8,corner:side || compact) {
                        VStack(spacing:side ? -2 : compact ? -1 : 0) {
                            Text(label).font(.system(size:status == nil ? (side ? 17 : max(13,min(26,h*0.32))) : 12,weight:.heavy,design:.serif))
                            if (full || compact) && status == nil {
                                Text("\(p.waiting) to reply")
                                if full || (h >= 48 && (n != nil || book.unsaved)) { Text(due).foregroundStyle(urgent ? redInk : ink).underline(urgent) }
                            } else if full || h >= 36 { Text("Garden party") }
                        }.font(.system(size:side || compact ? 10 : min(14,h*0.19),weight:.bold))
                        .fontWidth(compact ? .condensed : .standard).padding(.horizontal,compact ? 1 : 2).padding(.top,side || compact ? 0 : 3).frame(maxWidth:.infinity,maxHeight:.infinity)
                    }.swingCard(swing,active:!countCards,pitch:0)
                }.padding(.horizontal,side || compact ? 4 : 5).padding(.top,6).padding(.bottom,side ? 3 : 4)
            }
        }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.55)
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPressed ? redInk : c.isPopupOpen ? pine : c.isHovered ? .white : .clear,lineWidth:2))
        .task { if !c.isPreview { await book.load() } }
        .modifier(ReplyChanges(houses:c.isPreview ? [] : book.party.houses,swing:$swing))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in book.objectWillChange.send() }
    }
}

struct MiniCard:View {
    let index:Int
    let count:Int?
    let width:CGFloat
    let height:CGFloat
    let side:Bool
    let compact:Bool
    var body:some View {
        let big = width >= 40
        let color = [pine,redInk,Reply.waiting.color][index]
        let layout = side ? AnyLayout(HStackLayout(spacing:1)) : AnyLayout(VStackLayout(spacing:big ? 5 : -1))
        Slip(color:color,pin:big ? 11 : compact || side ? 5 : 7) {
            layout {
                if let count {
                    Text((big ? ["YES","NO","?"] : ["✓","×","?"])[index])
                        .font(.system(size:big ? 12 : compact || side ? 10 : 13,weight:.black))
                        .foregroundStyle(color).padding(big ? 3 : 0)
                        .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(color,lineWidth:big ? 1.5 : 0))
                        .rotationEffect(.degrees(big ? -5 : 0))
                    Text(String(count)).font(.system(size:big ? 20 : compact || side ? 11 : 13,weight:.heavy)).monospacedDigit()
                } else { Capsule().fill(ink.opacity(0.3)).frame(height:2).padding(3) }
            }.padding(.top,big ? 7 : compact || side ? 3 : 4)
            .frame(width:width,height:height + (big ? CGFloat(min(5,count ?? 0))*2 : 0))
        }.rotationEffect(.degrees(index == 1 ? 2 : -2),anchor:.top)
    }
}
