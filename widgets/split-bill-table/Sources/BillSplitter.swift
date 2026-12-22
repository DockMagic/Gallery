import DockMagicKit
import SwiftUI

struct BillSplitter: DockWidget {
    let id = "bill-splitter"
    let name = "Bill Splitter"
    let symbol = "fork.knife"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Full table"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 712, height: 570)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { BillSplitterTile(c: c) }
    func popup(_ c: PopupContext) -> some View { BillSplitterPopup(c: c) }
}

extension Dinner {
    static func preview(_ state: PreviewState?, _ full: Bool) -> Dinner {
        if state == .empty { return Dinner(currency: .usd) }
        var check = Dinner.sample
        if full {
            check.guests += ["Lee","Chris","Blair","Drew"].map { Guest(name: $0) }
            check.dishes[0].seats = Set(check.guests.map(\.id))
            check.dishes.append(Dish(name: "Garlic bread", price: 800))
        }
        return check
    }
}

struct BillSplitterTile: View {
    let c: TileContext
    @ObservedObject var book = DinnerBook.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let dinner = c.isPreview ? Dinner.preview(c.previewState,c.previewExample == "Full table") : book.dinner
        let split = Split(dinner)
        let failed = c.isPreview ? c.previewState == .failed : book.failed
        let loading = c.isPreview ? c.previewState == .loading : !book.ready && !failed
        let message = failed ? "Retry" : loading ? "Loading" : !split.validRates ? "Check rates" : "New bill"
        let amount = !failed && !loading && split.validRates && split.total > 0
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.65
        let tiny = w < 46
        let edge: CGFloat = min(6, max(2,h*0.08))
        let radius = min(15, h*0.22)
        let art = wide && (w > 102 || !amount) || (!wide && tiny)
        let icon = wide ? min(h-2*edge-4,w*0.29) : min(w,h)-2*edge-2
        let textWidth = w-2*edge-6-(art ? icon+3 : 0)
        let total = dinner.currency.money(split.total)
        let equal = split.complete && Set(split.owed.values).count == 1
        ZStack {
            Checks(step:max(4,h*0.12)).clipShape(RoundedRectangle(cornerRadius:radius))
            RoundedRectangle(cornerRadius:radius-edge*0.6).fill(c.isPressed ? Color.honey : .paper).padding(edge)
            HStack(spacing:3) {
                if art {
                    Pie().frame(width:icon,height:icon)
                        .rotationEffect(.degrees(c.isHovered && !reduce ? 12 : -5))
                }
                if textWidth >= 28 && (wide || !art) {
                    VStack(spacing:0) {
                        if amount {
                            value(split.total, currency:dinner.currency,width:textWidth, height:h)
                            if !dinner.guests.isEmpty && h >= 36 {
                                let average = dinner.currency.money(split.average)
                                ViewThatFits(in:.horizontal) {
                                    Text(average + (equal ? " each" : " average")).fixedSize()
                                    Text(average + (equal ? " each" : " average")).font(.system(size:10.5,weight:.semibold).width(.condensed)).fixedSize()
                                    Text(average + (equal ? " each" : " average")).font(.system(size:10.5,weight:.semibold).width(.compressed)).fixedSize()
                                    Text((equal ? "" : "≈") + average).fixedSize()
                                    Text("≈" + shortMoney(split.average, dinner.currency)).font(.system(size:10.5,weight:.semibold)).fixedSize()
                                    Text("\(dinner.guests.count) people").fixedSize()
                                    Image(systemName:"person.2.fill")
                                }.font(.system(size:max(10.5,min(16,h*0.19)),weight:.semibold,design:.rounded))
                                    .foregroundStyle(Color.pine)
                            }
                        } else {
                            if h >= 55 && !art {
                                Image(systemName:failed ? "arrow.clockwise" : loading ? "hourglass" : "fork.knife")
                                    .font(.system(size:min(24,h*0.28),weight:.bold)).foregroundStyle(Color.tomato).padding(.bottom,2)
                            }
                            ViewThatFits(in:.horizontal) {
                                Text(message).font(.system(size:max(11,min(24,h*0.31)),weight:.bold,design:.rounded)).fixedSize()
                                Text(message).font(.system(size:10.5,weight:.bold).width(.condensed)).fixedSize()
                                Image(systemName:failed ? "arrow.clockwise" : loading ? "hourglass" : "fork.knife")
                            }
                        }
                    }.frame(width:textWidth)
                }
            }.foregroundStyle(Color.ink)
            RoundedRectangle(cornerRadius:radius)
                .strokeBorder(c.isPopupOpen ? Color.pine : c.isHovered ? .honey : Color.tomato.opacity(0.4),
                              lineWidth:c.isPopupOpen || c.isHovered ? 2.5 : 0.8)
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.93 : c.isHovered ? 1 : 0.97)
        .animation(reduce ? nil : .easeOut(duration:0.19),value:c.isHovered)
        .animation(reduce ? nil : .easeOut(duration:0.12),value:c.isPressed)
        .tileValue(amount ? total + (dinner.guests.isEmpty ? "" : ", average \(dinner.currency.money(split.average))") : message)
    }
    func shortMoney(_ units:Int, _ currency:Tender) -> String {
        let number = Double(units) / (currency.places == 0 ? 1 : 100)
        let short = number >= 1e9 ? String(format:"%.1fB",number/1e9) :
                    number >= 1e6 ? String(format:"%.1fM",number/1e6) :
                    number >= 1000 ? String(format:"%.1fK",number/1000) : String(format:"%.0f",number)
        return currency.symbol + short.replacingOccurrences(of:".0",with:"")
    }
    func value(_ units:Int, currency:Tender,width:CGFloat,height:CGFloat) -> some View {
        let short = shortMoney(units,currency)
        let size = min(40, height * (height >= 36 ? 0.39 : 0.49))
        return ViewThatFits(in:.horizontal) {
            Text(currency.money(units)).font(.system(size:size,weight:.heavy,design:.rounded)).fixedSize()
            Text(currency.money(units)).font(.system(size:max(12,size*0.8),weight:.heavy,design:.rounded)).fixedSize()
            Text(currency.money(units)).font(.system(size:max(12,size*0.76),weight:.bold).width(.condensed)).fixedSize()
            Text(currency.money(units)).font(.system(size:max(12.5,size*0.66),weight:.bold).width(.compressed)).fixedSize()
            Text(short).font(.system(size:size,weight:.heavy,design:.rounded)).fixedSize()
            Text(short).font(.system(size:max(12,size*0.76),weight:.bold).width(.condensed)).fixedSize()
            Text(short).font(.system(size:11,weight:.bold).width(.compressed)).fixedSize()
        }.monospacedDigit().frame(width:width)
    }
}
