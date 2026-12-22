import SwiftUI
import DockMagicKit

struct SubOrbit: DockWidget {
    let id = "sub-orbit"
    let name = "Sub Orbit"
    let symbol = "wallet.pass.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:548,height:588)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["List","Yearly","What if","Add","Large totals","Same day"] }
    func tile(_ c: TileContext) -> some View { OrbitTile(c:c) }
    func popup(_ c: PopupContext) -> some View { OrbitPopup(c:c) }
}

enum Face { case loading, failed, empty, filled }
func display(_ state: PreviewState?, _ example: String?, _ today: Day) -> (Face,Ledger) {
    if state == .loading { return (.loading,Ledger()) }
    if state == .failed { return (.failed,Ledger()) }
    if state == .empty { return (.empty,Ledger()) }
    var book = Ledger.example(today)
    if example == "Add" { return (.empty,Ledger()) }
    if example == "Same day" {
        book.plans = (1...9).map { i in
            Plan(name:"Plan \(i)",price:1000,cycle:.monthly,start:today,group:.media)
        }
    }
    if example == "Large totals" {
        book.currency = .VND
        book.plans[0].price = 15999000
        book.plans[0].name = "A very long subscription name that needs space"
    }
    return (.filled,book)
}
extension OrbitState {
    var face: Face { failed ? .failed : !ready ? .loading : book.plans.isEmpty ? .empty : .filled }
}

struct TileArt: View {
    let c: TileContext
    let size: CGFloat
    let filled: Bool
    var body: some View {
        DMAnimation(c,fps:10) { time in
            Canvas { ctx,s in
                let r = s.width*0.5
                ctx.translateBy(x:r,y:r)
                let a: CGFloat = CGFloat(sin(time*0.55))*0.11
                if filled && r >= 17 {
                    ctx.rotate(by:.degrees(-32))
                    ctx.stroke(oval(0,0,r*0.81,r*0.55),with:.color(.foam.opacity(0.6)),lineWidth:1)
                    let dots: [(CGFloat,CGFloat,Group)] = [(0.1,0.24,Group.media),(2.72,0.18,.tools),(4.1,0.12,.learning)]
                    for (t,d,g) in dots {
                        planet(ctx,.init(x:cos(t+a)*r*0.81,y:sin(t+a)*r*0.55),r*d,g)
                    }
                    ctx.rotate(by:.degrees(32))
                    wallet(ctx,.zero,r*0.83)
                } else {
                    planet(ctx,.init(x:0,y:r*a*0.5),r*0.62,.media,ring:true)
                    if r > 13 {
                        planet(ctx,.init(x:r*0.59,y:r*0.59),r*0.15,.storage)
                        planet(ctx,.init(x:-r*0.6,y:-r*0.6),r*0.11,.tools)
                    }
                }
            }
        }.frame(width:size,height:size)
    }
}
struct OrbitTile: View {
    let c: TileContext
    @ObservedObject private var state = OrbitState.shared
    var body: some View {
        let (face,b) = c.isPreview ? display(c.previewState,c.previewExample,state.today) : (state.face,state.book)
        let w = c.size.width, h = c.size.height
        let wide = w > 2*h
        let tiny = h < 31 || w < 48
        let tall = h >= 54 && (wide || w >= 66)
        let extra = wide && tall
        let next = b.sorted(state.today,by:.date).first
        let shape = RoundedRectangle(cornerRadius:min(h,w)*0.23,style:.continuous)
        let label = face == .failed ? "Retry" : face == .loading ? "Loading" : "Add"
        let message = face == .failed ? "Open to retry" : face == .loading ? "Loading plans" : "Add a plan"
        let primary = min(38,max(13,h*(tall ? 0.36 : 0.38)))
        let caption = min(17,max(10,h*0.205))
        let amount = b.currency.money(b.monthly)
        let due = next.map { $0.next(state.today) }
        let date = due.map { $0 == state.today ? "Today" : $0.label } ?? ""
        let showArt = wide && (h >= 46 || face != .filled)
        let desc = next.map { "\(amount) per month. Next charge \($0.name), \(b.currency.money($0.price)) on \($0.next(state.today).when(state.today))" } ?? message
        HStack(spacing:showArt ? max(3,h*0.07) : 0) {
            if showArt {
                TileArt(c:c,size:h-9,filled:face == .filled)
            }
            if !wide && w < 48 && next != nil {
                let short = b.currency.short(b.monthly,digits:3)
                Text(short).font(.system(size:short.count > 3 ? 10.5 : 12,weight:.bold))
                    .fontWidth(short.count > 3 ? .compressed : .condensed).fixedSize()
            } else if let next {
                VStack(alignment:showArt ? .leading : .center,spacing:h < 35 ? -1 : 0) {
                    if tall && !wide { Text("Monthly").font(.system(size:caption,weight:.medium)).foregroundStyle(Color.foam) }
                    ViewThatFits(in:.horizontal) {
                        if wide && h >= 36 {
                            monthly(amount,caption).fixedSize()
                            if tall {
                                monthly(amount,caption)
                                    .font(.system(size:max(17,primary*0.85),weight:.bold,design:.rounded))
                                    .fontWidth(.condensed).fixedSize()
                            }
                            monthly(b.currency.short(b.monthly),caption).fixedSize()
                        }
                        Text(amount).fixedSize()
                        if !wide && tall {
                            Text(amount).font(.system(size:primary*0.83,weight:.bold,design:.rounded))
                                .fontWidth(.condensed).fixedSize()
                        }
                        Text(b.currency.short(b.monthly)).fixedSize()
                        Text(b.currency.short(b.monthly,digits:3))
                            .fontWidth(.condensed).minimumScaleFactor(max(10/primary,0.58))
                    }.font(.system(size:primary,weight:.bold,design:.rounded)).monospacedDigit()
                    if !tiny || wide {
                        ViewThatFits(in:.horizontal) {
                            if extra { Text("\(b.currency.money(next.price)) · \(date)").fixedSize() }
                            Text("Next \(date)").fixedSize()
                            Text(date).fontWidth(.condensed).minimumScaleFactor(10/caption)
                        }.font(.system(size:caption,weight:.semibold)).foregroundStyle(Color.tide)
                    }
                }.frame(maxWidth:.infinity,alignment:showArt ? .leading : .center)
            } else if !wide && (w < 48 || h < 30 || (w < 54 && face == .loading)) {
                TileArt(c:c,size:min(w,h)-8,filled:false)
                    .overlay(alignment:.bottomTrailing) {
                        if face == .failed { Image(systemName:"exclamationmark.circle.fill").foregroundStyle(Color.gold,Color.deep).font(.system(size:10)).offset(x:4) }
                    }
            } else {
                VStack(alignment:wide ? .leading : .center,spacing:tall ? 1 : 0) {
                    if !wide && tall { TileArt(c:c,size:h*0.42,filled:false) }
                    if wide && h >= 36 || !wide && !tall && h >= 36 && w >= 58 {
                        Text("Sub Orbit").font(.system(size:max(10,min(16,h*0.22)),weight:.semibold)).foregroundStyle(Color.tide)
                    }
                    Text((wide && (w >= 145 || (w >= 96 && face == .empty))) || (tall && face == .empty) ? message : label)
                        .font(.system(size:max(11,min(28,h*(wide ? 0.31 : 0.25))),weight:.bold,design:.rounded))
                        .minimumScaleFactor(max(0.72,10/max(11,min(28,h*(wide ? 0.31 : 0.25)))))
                }.frame(maxWidth:.infinity,alignment:wide ? .leading : .center)
            }
        }
        .lineLimit(1).foregroundStyle(Color.ice)
        .padding(.horizontal,wide ? max(5,h*0.11) : 4)
        .frame(width:w,height:h)
        .background(shape.fill(c.isPressed ? Color.rim : c.isHovered ? Color.pool : Color.ocean))
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color.tide : c.isHovered ? Color.ice : Color.rim,lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .tileValue(desc)
        .task { if !c.isPreview { await state.load() } }
    }
    func monthly(_ amount:String,_ caption:CGFloat) -> some View {
        HStack(alignment:.firstTextBaseline,spacing:3) {
            Text(amount)
            Text("/ month").font(.system(size:caption,weight:.medium)).foregroundStyle(Color.foam)
        }
    }
}