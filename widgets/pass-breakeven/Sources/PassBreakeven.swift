import DockMagicKit
import SwiftUI
import Combine

struct PassBreakeven:DockWidget {
 let id="pass-breakeven", name="Pass Breakeven", symbol="ticket"
 var handlesGlyphTier:Bool {true}
 var tileWidth:TileWidth {.extraWide}
 var tileChrome:TileChrome {.fullBleed}
 var previewStates:[PreviewState] {[.empty,.loading,.failed]}
 var previewExamples:[String] {["Planner","History","Bonus","45 rides"]}
 var popupSizing:PopupSizing {
    let s=CGSize(width:460,height:660)
    return PopupSizing(preferred:s,min:s,max:s)
 }
 func tile(_ c:TileContext)->some View { Face(c:c,store:c.isPreview ? Ledger(c.previewState,bonus:c.previewExample=="Bonus",long:c.previewExample=="45 rides"):.shared) }
 func popup(_ c:PopupContext)->some View { Desk(c:c,store:c.isPreview ? Ledger(c.previewState,bonus:c.previewExample=="Bonus",long:c.previewExample=="45 rides"):.shared) }
}
final class Ledger:ObservableObject {
 static let shared=Ledger(nil)
 @Published var book=Book()
 @Published var today=Day.key(Date())
 @Published var state="Loading"
 @Published var error=false
 @Published var punch=0
 var busy=false
 var revision=0
 let key="pass-ledger"
 init(_ preview:PreviewState?,bonus:Bool=false,long:Bool=false) {
    guard let preview else {load();return}
    if preview == .loading {return}
    if preview == .failed {state="Retry";return}
    state=""
    if preview == .empty {return}
    book.anchor=Day.month(today)
    book.length=Day.month(today,1)-book.anchor
    book.prices[book.anchor]=Rates(fare:275,price:long ? 12375:6500,daily:500,weekly:2200)
    for i in 0..<6 {book.rides[today-i]=2}
    if bonus {book.rides[today]=16}
    for i in 1...4 {for j in 0..<(8+i) {book.rides[book.anchor-i*book.length+j]=2}}
    for i in [1,3,4,7,8,11,17,18,21,25] {book.plans.insert(book.anchor+i)}
 }
 func load(){
    state="Loading"
    Task { @MainActor in
        do {
            if let s=try await DM.storageGet(key) {book=try Book.read(s)}
            state=""
        }catch{state="Retry"}
    }
 }
 func save(){
    revision+=1
    guard !busy else{return}
    busy=true
    Task { @MainActor in
        defer{busy=false}
        while true {
            let n=revision
            do {try await DM.storageSet(key,try book.encoded()); error=false}
            catch {self.error=true}
            if n==revision {return}
        }
    }
 }
}
let ink=Color(red:0.12,green:0.19,blue:0.21)
let rust=Color(red:0.68,green:0.19,blue:0.09)
let paper=Color(red:1,green:0.91,blue:0.68)
struct Ticket:Shape {
 func path(in r:CGRect)->Path {
    var p=Path(roundedRect:r,cornerRadius:min(9,r.height/7))
    let a=min(8,r.height/10)
    for x in [r.minX,r.maxX] {p.addEllipse(in:CGRect(x:x-a,y:r.midY-a,width:a*2,height:a*2))}
    return p
 }
}
struct Stock:View {
 var body:some View {
    ZStack {
        LinearGradient(colors:[paper,Color(red:0.94,green:0.77,blue:0.49)],startPoint:.topLeading,endPoint:.bottomTrailing)
        Canvas {g,s in
            for i in 0..<Int(s.width*s.height/14) {
                let x=(CGFloat(i)*73.781).truncatingRemainder(dividingBy:s.width)
                let y=(CGFloat(i*i)*0.0731).truncatingRemainder(dividingBy:s.height)
                g.fill(Path(CGRect(x:x,y:y,width:1.4,height:0.8)),with:.color(ink.opacity(0.09)))
            }
        }
        Ticket().strokeBorderLike
    }.clipShape(Ticket(),style:FillStyle(eoFill:true))
    .clipped().shadow(color:.black.opacity(0.55),radius:0.6,y:1)
 }
}
extension Ticket {var strokeBorderLike:some View {stroke(rust.opacity(0.63),lineWidth:2)}}
struct Engine:View {
 var body:some View {
    Canvas {g,s in
        g.scaleBy(x:s.width/38,y:s.height/24)
        func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color=ink){
            g.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
        }
        box(1,2,15,3);box(3,5,11,12);box(6,6,5,5,paper)
        box(13,9,19,8);box(17,6,5,4);box(26,4,4,6);box(24,2,8,3)
        box(0,16,35,2);box(34,18,3,3)
        for x in [7,17,27] {
            g.fill(Path(ellipseIn:CGRect(x:x-4,y:15,width:9,height:9)),with:.color(ink))
            g.fill(Path(ellipseIn:CGRect(x:x-1,y:18,width:3,height:3)),with:.color(paper))
        }
    }.aspectRatio(38/24,contentMode:.fit)
 }
}
struct Face:View {
 let c:TileContext
 @ObservedObject var store:Ledger
 var body:some View {
    let b=store.book,d=store.today,r=b.rate(d),t=b.total(d)
    let card=PunchCard(rides:t.rides,target:r?.target ?? 0)
    let left=max(0,(r?.target ?? 0)-t.rides)
    let w=c.size.width,h=c.size.height
    let wide=w>h*2
    let title=store.error ? "Unsaved":store.state != "" ? store.state:r==nil ? "Set fare":card.bonus>0 ? "\(card.bonus) bonus":left==0 ? "Target met":"\(left) left"
    let full=left>0 && r != nil && !store.error && store.state.isEmpty ? "\(left) ride\(left==1 ? "" : "s") left":title
    let cost="\(money(t.cost)) / \(money(r?.price ?? 0))"
    ZStack {
        Stock()
        let small = !wide && h<39
        let compact = w<46
        let hasPrice = h>=53 && r != nil
        let grid = c.tier == .full && r != nil
        let dense = grid && card.target > 30
        let stripHeight:CGFloat = !grid ? (small ? 8:10) : wide ? (w>=284 && card.target<=25 ? 18 : dense ? 24:20) : (dense ? 26:24)
        let size:CGFloat = !store.state.isEmpty ? 11:grid ? (wide ? min(32,h*(dense ? 0.226:0.26)):min(16,h*(dense ? 0.18:0.19))):small ? (compact ? 10:12):min(32,max(11,h*(wide ? 0.29:0.24)))
        let short = store.error ? "Save?":store.state=="Loading" ? "Wait":r==nil && store.state.isEmpty ? "Fare":left==0 && r != nil ? "Met":title
        VStack(spacing:0){
            if h>=62 && (!wide || h>=82) {
                HStack(spacing:3){
                    Engine().frame(width:grid && !wide ? 18:min(34,h*0.35))
                    Text(wide ? "RAIL  •  PASS BREAKEVEN":"RAIL PASS").font(.system(size:wide ? min(15,h*0.17):10,weight:.heavy,design:.serif))
                }.foregroundStyle(rust).frame(height:grid && !wide ? 11:h*0.20)
            }
            HStack(spacing:2){
                if h<82 && wide {Engine().frame(width:h*(grid ? 0.39:0.55))}
                ViewThatFits(in:.horizontal){
                    Text(full).fixedSize()
                    Text(title).fixedSize()
                    Text(short).fixedSize()
                    Text(r==nil ? (store.state=="Retry" ? "Retry":"Fare"):left>99 ? "99+ left":"\(left) left").font(.system(size:10,weight:.heavy)).fixedSize()
                }.font(.system(size:size,weight:.heavy,design:.serif)).fontWidth(.compressed).minimumScaleFactor(0.84)
            }
            if hasPrice {
                ViewThatFits(in:.horizontal){
                    Text("Spent \(cost) pass").fixedSize()
                    Text("Spent \(cost)").fixedSize()
                    Text(cost).fixedSize()
                    Text("Spent \(money(t.cost))").fixedSize()
                    Text("See fares")
                }.font(.system(size:max(10,min(16,h*0.14)),weight:.bold,design:.monospaced))
            }
            HStack(spacing:1){
                if !wide && !compact && h<62 {Engine().frame(width:small ? 13:17)}
                Strip(card:card,pulse:store.punch,compact:c.tier != .full)
                    .frame(height:stripHeight)
                    .padding(.horizontal,grid && !wide ? (dense ? -3:0):0)
            }
        }.padding(.horizontal,wide ? 9:small ? 3:6)
    }.foregroundStyle(ink).lineLimit(1)
    .brightness(c.isPressed ? -0.16:c.isHovered ? 0.09:c.isPopupOpen ? -0.08:0)
    .scaleEffect(c.isPressed ? 0.95:1).padding(1)
    .tileValue(full+" · Spent "+cost)
    .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in store.today=Day.key(Date())}
 }
}
