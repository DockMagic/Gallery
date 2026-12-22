import DockMagicKit
import SwiftUI

struct RateScales: DockWidget {
    let id = "rate-scales"
    let name = "Rate Scales"
    let symbol = "scalemass"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 28800 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Large conversion","Small rate"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:490)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Shop(c:c) }
}

func price(_ n: Double, digits:Int = 5) -> String {
    n.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never).precision(.significantDigits(1...digits)))
}
func compact(_ n: Double, limit:Int) -> String {
    for d in (2...6).reversed() {
        let s = price(n,digits:d)
        if s.count <= limit { return s }
    }
    if n >= 1000 { return price(n/1000,digits:2)+"k" }
    if n < 1 { return String(price(n,digits:2).dropFirst()) }
    return String(format:"%.0e",n).replacingOccurrences(of:"e-0",with:"e-")
}
struct Face: View {
    let c: TileContext
    @ObservedObject var model = Ledger.shared
    var body: some View {
        let b = c.isPreview ? Book.preview(c.previewState,example:c.previewExample) : model.book
        let rate = b.points.last?.rate
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let busy = c.isPreview ? c.previewState == .loading : model.loading
        let w = c.size.width, h = c.size.height
        let horizontal = c.edge == .bottom
        let glyph = !horizontal && c.tier == .glyph
        let compactSide = !horizontal && !glyph && h < 54
        let label = failed ? "Retry" : busy ? "Loading" : "Rates"
        let shape = RoundedRectangle(cornerRadius:min(12,h*0.22))
        let layout = horizontal ? AnyLayout(HStackLayout(spacing:2)) : AnyLayout(VStackLayout(spacing:0))
        let fontSize = horizontal ? max(13,min(33,h*0.36)) : min(w*0.25,h*0.42)
        let available = horizontal ? w*0.64-12 : w-8
        layout {
            if !compactSide {
                Weigh(amount:Book.amount(b.input) ?? 1,rate:rate ?? 1,pair:b.from+b.to,small:true)
                    .frame(width:horizontal ? w*0.36 : nil,height:horizontal || glyph ? h-9 : h*0.36)
                    .scaleEffect(c.isPressed ? 0.83 : 1)
            }
            if !glyph {
                VStack(spacing:0) {
                    if let rate {
                        if !horizontal || h >= 35 {
                            Text(failed ? "Saved" : b.from+"/"+b.to)
                                .font(.system(size:max(10,min(13,h*0.2)),weight:.semibold).width(.condensed))
                                .foregroundStyle(brass).frame(height:compactSide ? 10:nil)
                        }
                        let value = compact(rate,limit:max(horizontal && w >= 135 ? 8:5,Int(available/(fontSize*0.64))))
                        Text(value)
                            .font(.system(size:max(10.7,min(fontSize,available / (0.56*Double(value.count)))),weight:.bold,design:.serif)).monospacedDigit()
                            .frame(height:compactSide ? fontSize:nil)
                    } else {
                        Text(label).font(.system(size:max(11,min(21,h*0.29)),weight:.bold,design:.serif))
                    }
                }.frame(maxWidth:.infinity)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.83).foregroundStyle(cream)
        .padding(.horizontal,4).frame(width:w,height:h)
        .background { Walnut().overlay(brass.opacity(c.isPressed ? 0.28:c.isHovered ? 0.15:0)).clipShape(shape) }
        .overlay(shape.strokeBorder(c.isPopupOpen ? cream:brass.opacity(c.isHovered ? 1:0.61),lineWidth:c.isPopupOpen ? 2.5:1))
        .tileValue(rate.map { "1 "+b.from+" equals "+price($0)+" "+b.to } ?? label)
        .dmRefresh { if !c.isPreview { await model.load() } }
    }
}

struct Shop: View {
    let c: PopupContext
    @ObservedObject var model = Ledger.shared
    var b: Book { c.isPreview ? Book.preview(c.previewState,example:c.previewExample) : model.book }
    func currency(_ code:String, left:Bool) -> some View {
        Menu {
            ForEach(Book.codes,id:\.self) { item in
                Button(item+" · "+(Locale(identifier:"en").localizedString(forCurrencyCode:item) ?? item)) {
                    if item == (left ? b.to:b.from) { model.book.reverse() }
                    else if left { model.book.from = item } else { model.book.to = item }
                    model.save()
                }
            }
        } label: {
            HStack {
                Text(code).font(.system(size:15,weight:.bold)).tracking(1)
                Image(systemName:"chevron.down").font(.system(size:11,weight:.bold))
            }.foregroundStyle(patina).frame(width:94,height:25)
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    }
    var body: some View {
        let points = b.points
        let latest = points.last
        let amount = Book.amount(b.input)
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let busy = c.isPreview ? c.previewState == .loading : model.loading
        let status = busy ? "Checking rates" : failed ? "Retry" : "Check rates"
        VStack(spacing:0) {
            HStack {
                Text("Rate Scales").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Button { Task { await model.load(force:true) } } label: {
                    HStack { Text(status); Image(systemName:"arrow.clockwise") }.frame(height:28)
                }.buttonStyle(.plain).disabled(busy).foregroundStyle(brass)
            }.frame(height:34)
            Weigh(amount:latest == nil ? 0:amount ?? 0,rate:latest?.rate ?? 1,pair:b.from+b.to)
                .frame(height:162)
            controls(amount,latest)
            details(points,failed,busy)
        }.font(.system(size:14)).foregroundStyle(cream).padding(18)
            .frame(width:420,height:490).background(Walnut())
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(brass.opacity(0.55)).padding(6))
            .environment(\.locale,Locale(identifier:"en_US"))
    }
    @ViewBuilder func details(_ points:[Point],_ failed:Bool,_ busy:Bool) -> some View {
        let latest = points.last
            if let latest {
                HStack {
                    Text("1 \(b.from) = \(price(latest.rate,digits:6)) \(b.to)").fontWeight(.semibold)
                    Spacer()
                    Text((failed ? "Saved · ":"")+Book.label(latest.day)).foregroundStyle(brass)
                }.frame(height:40)
                History(points:points)
            } else {
                VStack(spacing:10) {
                    Image(systemName:failed ? "wifi.exclamationmark":"chart.xyaxis.line").font(.title)
                    Text(failed ? "Rates unavailable" : busy ? "Fetching 30 days of rates" : "Choose your currencies")
                        .font(.system(size:19,weight:.bold,design:.serif))
                    Text(failed ? "Check your connection and network permission, then retry." : "Your conversion and best day will appear here.")
                }.multilineTextAlignment(.center).padding().frame(maxWidth:.infinity,maxHeight:.infinity)
                    .foregroundStyle(ink).background(cream,in:RoundedRectangle(cornerRadius:10)).padding(.top,14)
            }
    }
    func controls(_ amount: Double?,_ latest: Point?) -> some View {
            HStack(spacing:8) {
                VStack(spacing:3) {
                    currency(b.from,left:true)
                    TextField("Amount",text:Binding(get:{b.input},set:{ model.book.input = String($0.prefix(64)); model.save() }))
                        .font(.system(size:b.input.count > 11 ? 13 : b.input.count > 9 ? 17 : 22,weight:.bold,design:.serif)).textFieldStyle(.plain).multilineTextAlignment(.center)
                        .foregroundStyle(ink).frame(height:30)
                        .background(.white.opacity(0.5),in:RoundedRectangle(cornerRadius:5))
                        .padding(.horizontal,8)
                }.frame(maxWidth:.infinity).frame(height:76).background(cream,in:RoundedRectangle(cornerRadius:9))
                Button { model.book.reverse(); model.save() } label: {
                    Image(systemName:"arrow.left.arrow.right").font(.system(size:18,weight:.bold)).frame(width:40,height:40)
                        .background(LinearGradient(colors:[cream,brass],startPoint:.top,endPoint:.bottom),in:Circle())
                }.buttonStyle(.plain).accessibilityLabel("Swap currencies").keyboardShortcut("s",modifiers:[.command])
                VStack(spacing:3) {
                    currency(b.to,left:false)
                    Text(result(amount,latest?.rate)).frame(height:30).padding(.horizontal,6).minimumScaleFactor(0.55)
                }.frame(maxWidth:.infinity).frame(height:76).background(cream,in:RoundedRectangle(cornerRadius:9))
            }.font(.system(size:22,weight:.bold,design:.serif)).monospacedDigit().foregroundStyle(ink).lineLimit(1)
                .environment(\.colorScheme,.light).disabled(!c.isPreview && !model.ready)
    }
    func result(_ n:Double?,_ rate:Double?) -> String {
        guard let n else { return b.input.isEmpty ? "Enter amount":"Invalid amount" }
        guard let rate else { return "No rate" }
        let v = n*rate
        if v > 0 && v < 0.01 { return price(v,digits:3) }
        return v.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(2)).grouping(v > 999999999 ? .never:.automatic))
    }
}

struct History: View {
    let points:[Point]
    var body: some View {
        if let first = points.first, let last = points.last, let best = points.max(by:{$0.rate < $1.rate}) {
            VStack(spacing:5) {
                HStack {
                    Text("30 days").font(.system(size:17,weight:.bold,design:.serif))
                    Spacer()
                    Text("Best day · "+Book.label(best.day)+"  ·  "+price(best.rate,digits:6)).fontWeight(.semibold).foregroundStyle(patina)
                }
                Canvas { g,s in
                    let low = points.map(\.rate).min() ?? 0
                    let f = Book.formatter("yyyy-MM-dd")
                    let start = f.date(from:first.day) ?? Date()
                    let duration = max(1,(f.date(from:last.day) ?? start).timeIntervalSince(start))
                    var p = Path()
                    for pt in points {
                        let x: CGFloat = (f.date(from:pt.day) ?? start).timeIntervalSince(start)/duration*s.width
                        let y: CGFloat = best.rate == low ? s.height/2:s.height*(best.rate-pt.rate)/(best.rate-low)
                        let pos = CGPoint(x:6+x*(s.width-12)/s.width,y:6+y*(s.height-12)/s.height)
                        if pt == first { p.move(to:pos) } else { p.addLine(to:pos) }
                        if pt == best || pt == last {
                            g.fill(Path(ellipseIn:CGRect(x:pos.x-5,y:pos.y-5,width:10,height:10)),with:.color(pt == best ? ink:patina))
                        }
                    }
                    g.stroke(p,with:.color(patina),style:StrokeStyle(lineWidth:2.5,lineJoin:.round))
                }.padding(2)
                HStack { Text(Book.label(first.day)); Spacer(); Text(Book.label(last.day)) }.font(.system(size:12,weight:.medium))
            }.padding(14).foregroundStyle(ink).background(cream,in:RoundedRectangle(cornerRadius:10))
        }
    }
}
