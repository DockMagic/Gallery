import DockMagicKit
import SwiftUI
struct RainTally:DockWidget {
    let id = "rain-tally"
    let name = "Rain Tally"
    let symbol = "cloud.rain"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var tileWidth:TileWidth {.extraWide}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Dragging in inches"]}
    var popupSizing:PopupSizing {
        let s = CGSize(width:500,height:640)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Panel(c:c)}
}
struct Face:View {
    let c:TileContext
    @ObservedObject var journal = Journal.shared
    var body:some View {
        let d = journal.today
        let b = c.isPreview ? (c.previewState == .empty ? Book() : Book.example(d)) : journal.book
        let error = c.isPreview ? c.previewState == .failed : journal.error != nil
        let loading = c.isPreview ? c.previewState == .loading : !journal.ready
        let status = error ? "Check log" : loading ? "Loading" : b.entries.isEmpty ? "Log rain" : ""
        let h = c.size.height,w = c.size.width
        let wide = w>h*1.65
        let full = c.tier == .full
        let tiny = h<34
        let total = b.total(d)
        let val = b.show(total)
        let gap = b.short(d)>0.00001 ? b.show(b.short(d))+" left" : "Goal met"
        let glass = min(h*0.46,w*(wide ? 0.23:0.29))
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.2))
        HStack(spacing:wide ? 5:2){
            Tube(level:status.isEmpty ? total/b.goal : 0,preview:c.isPreview)
                .frame(width:glass,height:h*0.85)
            if !wide && status.isEmpty {
                VStack(spacing:h<27 ? -2:0){
                    if full {
                        Text("Rain").font(.system(size:10,weight:.bold)).foregroundStyle(ice)
                    }
                    let digits = number(total/b.factor)
                    let limit = full ? 5 : w<40 ? 3 : 4
                    Text(digits.count<=limit ? digits : total>=b.goal ? "Met":"Low")
                        .font(.system(size:full ? 18:h<27 ? 11:14,weight:.bold,design:.rounded))
                        .fixedSize(horizontal:false,vertical:true)
                    Text(full ? "of "+b.show(b.goal):digits.count<=limit ? b.unit:"Rain").font(.system(size:10,weight:.semibold))
                    if full {Text(gap).font(.system(size:10,weight:.bold)).foregroundStyle(gold)}
                }.lineLimit(1).minimumScaleFactor(0.85).frame(maxWidth:.infinity)
            } else {
            VStack(spacing:0){
                if status.isEmpty && (full || h>=37) {
                    Text(full && wide ? "Rain · 7 days" : "Rain").font(.system(size:full && wide ? 12:10,weight:.semibold)).foregroundStyle(ice)
                }
                if !status.isEmpty {
                    if wide {Text("Rain Tally").font(.system(size:10,weight:.medium)).foregroundStyle(ice)}
                    Text(w<60 ? (error ? "Fix" : loading ? "Wait" : "Log") : status).font(.system(size:full ? 13:10,weight:.bold))
                } else {
                    ViewThatFits(in:.horizontal){
                        Text(full && wide ? number(total/b.factor)+" / "+b.show(b.goal) : val)
                            .font(.system(size:full ? min(26,h*0.31):max(12,h*0.37),weight:.bold,design:.rounded))
                        Text(val).font(.system(size:full ? 16:11,weight:.bold))
                        Text(number(total/b.factor)).font(.system(size:full ? 17:12,weight:.bold))
                        Text(total>=b.goal ? "Met":"Low").font(.system(size:11,weight:.bold))
                    }
                    if full || wide && !tiny {
                        Text(gap).font(.system(size:full && wide ? 13:10,weight:.semibold)).foregroundStyle(gold)
                    }
                }
            }.lineLimit(1).minimumScaleFactor(0.78).frame(maxWidth:.infinity)
        }
        }.padding(.horizontal,w<40 ? 1:4).frame(width:w,height:h)
        .foregroundStyle(.white).monospacedDigit().shadow(color:deep,radius:1.5,y:1)
        .background{Fence().overlay(LinearGradient(colors:[.clear,deep.opacity(0.58)],startPoint:.leading,endPoint:UnitPoint(x:0.39,y:0.5)))}
        .overlay(alignment:.topLeading){
            if wide && h>=45 {
                Image(systemName:"drop.fill").resizable().scaledToFit()
                    .frame(width:h*0.105,height:h*0.15).foregroundStyle(ice)
                    .shadow(color:deep,radius:1).offset(x:glass+6,y:h*0.15)
            }
        }
        .clipShape(shape).overlay(shape.strokeBorder(ice.opacity(c.isPopupOpen ? 1:0.28),lineWidth:c.isPopupOpen ? 2:1))
        .brightness(c.isPressed ? -0.13:c.isHovered ? 0.1:0)
        .tileValue(status.isEmpty ? "Seven days, "+val+" of "+b.show(b.goal)+", "+gap:status)
        .task{if !c.isPreview {await journal.load()}}
    }
}
