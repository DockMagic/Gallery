import SwiftUI
import DockMagicKit

struct EarningsTicker: DockWidget {
    let id = "earnings-ticker"
    let name = "Earnings Ticker"
    let symbol = "dollarsign.circle"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:428,height:510)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["After hours"] }
    func tile(_ c: TileContext) -> some View { PayTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PayPopup(c:c) }
}
let ink = Color(red:0.24,green:0.13,blue:0.07)
let rust = Color(red:0.54,green:0.21,blue:0.09)
let paper = LinearGradient(colors:[Color(red:1,green:0.94,blue:0.79),Color(red:0.94,green:0.81,blue:0.59)],startPoint:.topLeading,endPoint:.bottomTrailing)
let example = Ledger(pay:"36",item:"Trail boots",price:"126",currency:"USD")
func sample(_ resting:Bool) -> Tally {
    Tally(today:resting ? 288 : 148.32,week:resting ? 864 : 724.32,month:resting ? 3168 : 3028.32,hourly:36,chunk:1,active:!resting)
}
struct Tick<Content:View>:View {
    let ledger:Ledger
    let visible:Bool
    @ViewBuilder var content:(Tally?)->Content
    var body: some View {
        TimelineView(.periodic(from:Date(timeIntervalSince1970:floor(Date.now.timeIntervalSince1970/60)*60),by:60)) { _ in
            let tally = ledger.tally(.now)
            let live = visible && tally?.active == true
            TimelineView(.periodic(from:.now,by:live ? 1 : 60)) { _ in
                content(live ? ledger.tally(.now) : tally)
            }
        }
    }
}

struct Gold: Shape {
    func path(in r:CGRect)->Path {
        Path { p in
            p.move(to:CGPoint(x:0,y:r.height*0.6))
            for (x,y) in [(0.19,0.17),(0.65,0.0),(1.0,0.42),(0.87,0.88),(0.36,1.0)] {
                p.addLine(to:CGPoint(x:r.width*x,y:r.height*y))
            }
            p.closeSubpath()
        }
    }
}
struct Pan: View {
    let count:Int
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let w = min(g.size.width,g.size.height*1.55)
            ZStack {
                Ellipse().fill(ink.opacity(0.18)).frame(width:w*0.72,height:w*0.1).offset(y:w*0.25)
                Ellipse().fill(LinearGradient(colors:[ink,rust,ink],startPoint:.leading,endPoint:.trailing))
                    .frame(width:w*0.84,height:w*0.36).offset(y:w*0.08)
                Ellipse().fill(RadialGradient(colors:[ink,Color(red:0.45,green:0.24,blue:0.12),ink],center:.center,startRadius:0,endRadius:w*0.49))
                    .overlay(Ellipse().strokeBorder(Color.orange.opacity(0.62),lineWidth:w*0.035))
                    .overlay(Ellipse().strokeBorder(ink,lineWidth:w*0.02))
                    .frame(width:w,height:w*0.42)
                Ellipse().stroke(Color.yellow.opacity(0.42),lineWidth:w*0.012).frame(width:w*0.7,height:w*0.25)
                ForEach(max(0,count-9)..<count,id:\.self) { i in
                    let pos = [(0.0,0.04),(-0.17,0.02),(0.17,0.01),(-0.08,-0.07),(0.09,-0.09),(-0.25,-0.07),(0.25,-0.06),(-0.03,-0.17),(0.14,-0.17)][i%9]
                    Gold().fill(LinearGradient(colors:[.white,.yellow,.orange,rust],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .overlay(Gold().stroke(ink,lineWidth:w*0.012))
                        .frame(width:w*0.175,height:w*0.15)
                        .rotationEffect(.degrees(Double(i%5)*31))
                        .offset(x:w*pos.0,y:w*pos.1)
                        .transition(.asymmetric(insertion:.offset(y:-w*0.42).combined(with:.opacity),removal:.identity))
                }
            }.position(x:g.size.width/2,y:g.size.height/2)
            .animation(reduce ? nil : .spring(duration:0.54,bounce:0.25),value:count)
        }.clipped().accessibilityHidden(true)
    }
}
struct PayTile:View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        Group {
            if c.isPreview {
                face(example,c.previewState == .empty || c.previewState == .failed || c.previewState == .loading ? nil : sample(c.previewExample == "After hours"),c.previewState == .loading,c.previewState == .failed)
            } else if book.ready {
                Tick(ledger:book.ledger,visible:c.dockVisible) { face(book.ledger,$0,false,false) }
            } else { face(book.ledger,nil,!book.failed,book.failed) }
        }
    }
    func face(_ l:Ledger,_ t:Tally?,_ loading:Bool,_ failed:Bool)->some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.8
        let large = h >= 58
        let title = failed ? "Retry" : loading ? (w < 65 ? "Wait" : "Opening") : "Set pay"
        let value = t.map{ l.money($0.today,compact: w < 65 || $0.today >= (w < 115 ? 1000 : 10000)) } ?? title
        let icon = Pan(count:t?.nuggets ?? 0)
        return HStack(spacing:3) {
            if wide && w >= 94 { icon.frame(width:min(w*0.36,h*1.4)) }
            VStack(spacing:0) {
                if !wide && large { icon.frame(height:h*0.44) }
                if wide && h >= 46 && w >= 138 {
                    Text(t == nil ? "Earnings Ticker" : "Today").font(.custom("Georgia-Italic",size:max(11,h*0.2))).foregroundStyle(rust)
                }
                if w < 45 || (w < 55 && t != nil && value.count > 5) {
                    if t == nil {
                        Image(systemName:loading ? "book" : failed ? "arrow.clockwise" : "banknote").font(.system(size:14))
                    } else {
                        let tiny = l.short(t!.today)
                        Text(tiny).font(.custom("Georgia-Bold",size:w < 40 ? 11 : 14))
                            .minimumScaleFactor(w < 40 ? 0.91 : 0.74)
                            .frame(width:w < 40 && tiny.count > 4 ? 37 : w-8)
                            .scaleEffect(x:w < 40 && tiny.count > 4 ? (w-8)/37 : 1,y:1)
                            .frame(width:w-8)
                            .contentTransition(.numericText(countsDown:false))
                            .animation(!reduce && t?.active == true ? .easeOut(duration:0.32) : nil,value:tiny)
                    }
                } else {
                    Text(value).font(.custom("Georgia-Bold",size:min(h*(large ? 0.4 : 0.54),w*0.32)))
                        .minimumScaleFactor(0.55)
                        .contentTransition(.numericText(countsDown:false))
                        .animation(!reduce && t?.active == true ? .easeOut(duration:0.32) : nil,value:value)
                }
            }.frame(maxWidth:.infinity)
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,4).padding(.vertical,3)
        .frame(width:w,height:h)
        .background(paper)
        .overlay(c.isPressed ? ink.opacity(0.24) : c.isHovered ? Color.white.opacity(0.22) : .clear)
        .clipShape(RoundedRectangle(cornerRadius:min(12,h*0.22)))
        .overlay(RoundedRectangle(cornerRadius:min(12,h*0.22)).strokeBorder(c.isPopupOpen ? rust : ink.opacity(0.45),lineWidth:c.isPopupOpen ? 3 : 1))
        .tileValue(t.map{l.money($0.today)+" today"} ?? title)
    }
}
