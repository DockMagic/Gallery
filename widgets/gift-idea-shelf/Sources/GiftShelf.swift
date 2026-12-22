import SwiftUI
import DockMagicKit

struct GiftShelf: DockWidget {
    let id = "gift-shelf", name = "Gift Shelf", symbol = "gift.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Untied","Birthday form"] }
    var popupSizing:PopupSizing { PopupSizing(preferred:CGSize(width:436,height:420), min:CGSize(width:436,height:420), max:CGSize(width:436,height:420)) }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { WindowShelf(c:c) }
}
let cream = Color(red:1,green:0.94,blue:0.81)
let gold = Color(red:1,green:0.78,blue:0.42)
let wine = Color(red:0.19,green:0.055,blue:0.10)
let cherry = Color(red:0.84,green:0.14,blue:0.24)
let papers = [cherry,Color(red:0.04,green:0.58,blue:0.53),Color(red:0.77,green:0.34,blue:0.58),Color(red:0.94,green:0.42,blue:0.13)]
struct Parcel:View {
    var color:Color = cherry
    var open = false
    var body:some View {
        GeometryReader { g in
            let w = min(g.size.width,g.size.height)
            let ribbon = LinearGradient(colors:[gold,cream,gold,.orange],startPoint:.leading,endPoint:.trailing)
            ZStack {
                RoundedRectangle(cornerRadius:w*0.07)
                    .fill(LinearGradient(colors:[color,color.opacity(0.66)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay {
                        Canvas { ctx,size in
                            for i in -4...6 {
                                let x = CGFloat(i)*w*0.19
                                var p = Path()
                                p.move(to:CGPoint(x:x,y:size.height))
                                p.addLine(to:CGPoint(x:x+w*0.39,y:0))
                                ctx.stroke(p,with:.color(cream.opacity(0.28)),lineWidth:w*0.075)
                            }
                        }.clipShape(RoundedRectangle(cornerRadius:w*0.07))
                    }.frame(width:w*0.86,height:w*0.57).offset(y:w*0.20)
                RoundedRectangle(cornerRadius:w*0.045)
                    .fill(LinearGradient(colors:[cream.opacity(0.88),color,color],startPoint:.top,endPoint:.bottom))
                    .frame(width:w*0.96,height:w*0.18)
                    .shadow(color:.black.opacity(0.36),radius:w*0.025,y:w*0.04)
                    .rotationEffect(.degrees(open ? -9:0)).offset(y:w*(open ? -0.26 : -0.09))
                Rectangle().fill(ribbon).frame(width:w*0.15,height:w*0.66)
                    .scaleEffect(x:open ? 0:1).offset(y:w*0.15)
                ForEach([-1,1],id:\.self) { n in
                    let side = CGFloat(n)
                    Capsule().stroke(ribbon,lineWidth:w*0.065)
                        .frame(width:w*0.33,height:w*0.16)
                        .rotationEffect(.degrees(Double(n)*(open ? 70 : -32)))
                        .scaleEffect(x:open ? 0.6:1,y:open ? 0.24:1)
                        .offset(x:side*w*(open ? 0.43:0.145),y:w*(open ? 0.29 : -0.29))
                }
                Circle().fill(ribbon).frame(width:w*0.17).offset(y: -w*0.21).opacity(open ? 0:1)
            }.frame(width:g.size.width,height:g.size.height)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model = Store.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = tick.date
            let sample = c.previewState == .empty || c.previewState == .loading
            let person = c.isPreview ? (sample ? nil : Shelf.sample(now,open:false).people.first) : model.shelf.sorted(now).first
            let loading = c.isPreview ? c.previewState == .loading : !model.ready && !model.failed
            let h = c.size.height, w = c.size.width
            let wide = w > h*1.85
            let small = h < 30
            let days = person?.days(now) ?? 0
            let value = small && !wide && person != nil && days == 0 ? "0" : person == nil ? (loading ? "Gifts" : model.failed ? "Retry" : "Add") : days == 0 ? "Today" : "\(days)"
            let label = person?.name ?? (loading ? "Loading" : "Birthday")
            HStack(spacing:wide ? 4:0) {
                if wide || (person == nil && h < 46) {
                    Parcel().frame(width:min(h*0.79,w*0.53))
                }
                if wide || h >= 46 || person != nil {
                    VStack(spacing:0) {
                        if !small || wide {
                            Text(person == nil && !loading && !model.failed ? "Add" : label).font(.system(size:max(10,h*0.23),weight:.bold,design:.rounded)).foregroundStyle(cream)
                                .minimumScaleFactor(min(1,10/max(10,h*0.23)))
                        }
                        HStack(alignment:.firstTextBaseline,spacing:2) {
                            Text(person == nil && !loading && !model.failed ? "Birthday" : value).font(.system(size:max(13,h * (person == nil && !loading ? (wide ? 0.33 : 0.21) : !wide && (days == 0 || days > 99) ? 0.33 : 0.42)),weight:.heavy,design:.rounded)).foregroundStyle(gold)
                                .minimumScaleFactor(0.76)
                            if days > 0 && (wide || (h >= 54 && days < 100)) {
                                Text(days == 1 ? "day":"days").font(.system(size:max(10,h*0.185),weight:.bold)).foregroundStyle(cream)
                            }
                        }
                    }.lineLimit(1).padding(.horizontal,0)
                }
            }.padding(.horizontal,4).frame(width:w,height:h)
            .background(LinearGradient(colors:[c.isHovered ? cherry : Color(red:0.56,green:0.08,blue:0.17),wine],startPoint:.top,endPoint:.bottom))
            .clipShape(RoundedRectangle(cornerRadius:h*0.23))
            .overlay(RoundedRectangle(cornerRadius:h*0.23).strokeBorder(gold.opacity(c.isPopupOpen ? 1:0.45),lineWidth:c.isPopupOpen ? 2:1))
            .scaleEffect(c.isPressed ? 0.91:0.97)
        }
    }
}
