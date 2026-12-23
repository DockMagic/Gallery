import SwiftUI
import DockMagicKit

struct PriceTimeMachine: DockWidget {
    let id = "price-time-machine"
    let name = "Price Time Machine"
    let symbol = "basket.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var previewExamples:[String] { ["Neutral","Sparse","Heaped"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:516,height:604)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Console(c:c) }
}

let sea = Color(red:0.07,green:0.31,blue:0.32)
let deep = Color(red:0.016,green:0.09,blue:0.12)
let cream = Color(red:1,green:0.95,blue:0.8)
let gold = Color(red:1,green:0.73,blue:0.27)
let mint = Color(red:0.58,green:0.94,blue:0.83)

struct Housing:View {
    var radius:CGFloat = 14
    var body:some View {
        RoundedRectangle(cornerRadius:radius)
            .fill(LinearGradient(colors:[sea,deep],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(cream.opacity(0.32),lineWidth:1))
    }
}

struct Basket:View {
    let size:CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var shown:CGFloat?
    @State private var previous:CGFloat?
    var body:some View {
        Canvas { ctx,s in
            let k = min(s.width/100,s.height/85)
            ctx.translateBy(x:(s.width-100*k)/2,y:(s.height-85*k)/2)
            ctx.scaleBy(x:k,y:k)
            func bar(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ colors:[Color]) {
                let path = Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:min(w,h)/2)
                ctx.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+h)))
            }
            let bronze = Color(red:0.56,green:0.22,blue:0.04)
            let brass = [cream,gold,.orange,bronze]
            bar(10,75,80,8,[deep,deep.opacity(0.1)])
            bar(6,30,88,18,[gold,bronze,deep])
            var shell = Path()
            shell.move(to:CGPoint(x:8,y:39))
            shell.addLine(to:CGPoint(x:92,y:39))
            shell.addLine(to:CGPoint(x:83,y:73))
            shell.addQuadCurve(to:CGPoint(x:76,y:78),control:CGPoint(x:82,y:78))
            shell.addLine(to:CGPoint(x:24,y:78))
            shell.addQuadCurve(to:CGPoint(x:17,y:73),control:CGPoint(x:18,y:78))
            shell.closeSubpath()
            ctx.fill(shell,with:.linearGradient(Gradient(colors:[bronze,.orange,gold,.orange,bronze]),startPoint:CGPoint(x:0,y:41),endPoint:CGPoint(x:0,y:79)))
            let slots = k < 0.36 ? 3 : 5
            for i in 0..<slots {
                let x = 50 + CGFloat(i-slots/2)*(slots == 3 ? 19 : 12)
                let w:CGFloat = slots == 3 ? 10 : 6
                bar(x-w/2,50,w,22,[bronze,deep,deep,cream])
            }
            bar(3,35,94,11,brass)
            for sign:CGFloat in [-1,1] {
                var handle = Path()
                handle.move(to:CGPoint(x:50+sign*29,y:40))
                handle.addLine(to:CGPoint(x:50+sign*6,y:9))
                for (width,color) in [(11.0,deep),(8.0,mint),(3.0,cream)] {
                    ctx.stroke(handle,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
                }
                bar(44+sign*29,34,12,12,brass)
            }
        }
        .scaleEffect(shown ?? size,anchor:.bottom)
        .task(id:size) {
            let last = previous
            previous = size
            guard let old = last, !reduce, old != size else { shown = size; return }
            let outward = size > old
            withAnimation(.easeInOut(duration:0.32)) { shown = outward ? 1 : 0.60 }
            do { try await Task.sleep(for:.milliseconds(320)) } catch { return }
            withAnimation(.easeOut(duration:0.18)) { shown = size }
        }
        .accessibilityHidden(true)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m = Machine.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let b = c.isPreview ? Ledger.preview(c.previewState,example:c.previewExample) : m.book
        let t = b.tileTrip ?? b.draft
        let r = t.result(b.cache[t.country] ?? [:])
        let loading = c.isPreview ? c.previewState == .loading : (!m.ready && m.warning.isEmpty || m.busy.contains(t.country))
        let error = c.isPreview ? c.previewState == .failed : m.failed.contains(t.country) || !m.warning.isEmpty
        let state = loading ? "Loading" : error ? "Retry" : t.country.isEmpty ? "Compare" : b.prices.isEmpty ? "No data" : !b.years.contains(t.from) || !b.years.contains(t.to) ? "Pick years" : "Amount?"
        let w = c.size.width, h = c.size.height
        let row = w > h*1.65
        let big = h >= 74 && w >= 185
        let power = r.map { IndexBook.percent($0.power) } ?? state
        let scale = r?.scale ?? 0.88
        let picture = Basket(size:scale)
        let amount = r.map { IndexBook.tileMoney($0.value) } ?? state
        let source = IndexBook.number(t.amount).map { IndexBook.tileMoney($0).replacingOccurrences(of:".00",with:"") } ?? ""
        let years = String(t.from)+" → "+String(t.to)
        let change = power+" buying power"
        let value = Text(amount).font(.system(size:r == nil ? 12 : min(34,max(12,h*0.36)),weight:.bold,design:.rounded))
            .monospacedDigit().minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(gold)
        Group {
            if row {
                HStack(spacing:big ? 8 : 2) {
                    if big { MarketBasket(count:r?.groceries ?? 0).frame(width:h-8,height:h-8) }
                    else if h >= 50 { MarketBasket(count:r?.groceries ?? 0).frame(width:w*0.29,height:w*0.29) }
                    else { picture.frame(width:min(h,w*0.29)) }
                    VStack(alignment:.leading,spacing:0) {
                        if r == nil {
                            Text("Prices")
                            value
                        } else if big {
                            if h >= 96 {
                                Text(t.title.isEmpty ? t.label : t.label+" · "+IndexBook.name(t.country)).font(.system(size:13,weight:.bold)).foregroundStyle(mint)
                            }
                            Text(source+" in "+String(t.from)+" =").font(.system(size:14,weight:.semibold))
                            HStack(alignment:.firstTextBaseline,spacing:4) {
                                value
                                Text("in "+String(t.to)).font(.system(size:13,weight:.bold))
                            }
                            Text(change).foregroundStyle(mint).font(.system(size:12,weight:.semibold))
                        } else if h >= 50 && w >= 136 {
                            Text(source+" in "+String(t.from)+" =")
                            HStack(alignment:.firstTextBaseline,spacing:3) {
                                value
                                Text("in "+String(t.to)).fixedSize()
                            }
                            Text(change).foregroundStyle(mint)
                        } else {
                            Text(years).fontWidth(.condensed)
                            value
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,big ? 7 : 3).padding(.vertical,2)
            } else if h < 42 && r != nil {
                VStack(spacing:0) {
                    value.fontWidth(.condensed).frame(height:h*0.48)
                    Text("in "+String(t.to)).fontWidth(.condensed).frame(height:h*0.44)
                }.padding(.horizontal,2)
            } else {
                VStack(spacing:0) {
                    picture
                    if r != nil && h >= 60 {
                        Text(source+" in "+String(t.from)+" =")
                        HStack(alignment:.firstTextBaseline,spacing:2) {
                            Text(amount).font(.system(size:w*0.17,weight:.bold,design:.rounded))
                                .fontWidth(.condensed).foregroundStyle(gold).minimumScaleFactor(0.7)
                            Text("in "+String(t.to)).fontWidth(.condensed).fixedSize()
                        }.frame(height:h*0.26)
                        Text(r?.buyingWords ?? "").foregroundStyle(mint)
                    } else {
                        if r != nil && h >= 42 { Text(years).fontWidth(.condensed) }
                        value.fontWidth(.condensed).frame(height:max(11,h*0.34))
                    }
                }.padding(w < 40 ? 1 : 2)
            }
        }.font(.system(size:10,weight:.semibold)).minimumScaleFactor(0.78).lineLimit(1)
        .frame(width:w,height:h).foregroundStyle(cream)
        .background(Housing(radius:min(14,h*0.24)))
        .overlay(RoundedRectangle(cornerRadius:min(14,h*0.24)).strokeBorder(c.isPressed ? .white : c.isPopupOpen ? gold : c.isHovered ? mint : .clear,lineWidth:2))
        .tileValue(r == nil ? "Prices, "+state : t.label+", "+source+" in "+String(t.from)+" equals "+amount+" in "+String(t.to)+", "+change)
        .task { if !c.isPreview { await m.load() } }
    }
}
