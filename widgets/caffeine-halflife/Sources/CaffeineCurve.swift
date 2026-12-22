import DockMagicKit
import SwiftUI

let ink = Color(red:0.20,green:0.105,blue:0.06)
let paper = Color(red:0.905,green:0.764,blue:0.56)
let rust = Color(red:0.59,green:0.176,blue:0.065)
let cream = Color(red:1,green:0.937,blue:0.79)
let pine = Color(red:0.105,green:0.30,blue:0.25)
func pen(_ size: CGFloat) -> Font { .custom("Noteworthy-Bold",size:size) }

struct CaffeineCurve: DockWidget {
    let id = "caffeine-curve"
    let name = "Caffeine Curve"
    let symbol = "cup.and.saucer.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Settings"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:516)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { CurveTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Page(c:c) }
}

struct Mug: View {
    let amount: Double
    var body: some View {
        Canvas { g,s in
            let u = min(s.width,s.height)/100
            g.translateBy(x:(s.width-100*u)/2,y:(s.height-100*u)/2)
            g.scaleBy(x:u,y:u)
            let handle = Path(ellipseIn:CGRect(x:55,y:38,width:36,height:32))
            g.stroke(handle,with:.color(ink),lineWidth:12)
            g.stroke(handle,with:.color(cream),lineWidth:4)
            var bowl = Path()
            bowl.move(to:CGPoint(x:8,y:30))
            bowl.addLine(to:CGPoint(x:73,y:30))
            bowl.addQuadCurve(to:CGPoint(x:59,y:83),control:CGPoint(x:74,y:75))
            bowl.addQuadCurve(to:CGPoint(x:22,y:83),control:CGPoint(x:41,y:87))
            bowl.addQuadCurve(to:CGPoint(x:8,y:30),control:CGPoint(x:7,y:76))
            g.fill(bowl,with:.color(cream))
            g.drawLayer { layer in
                layer.clip(to:bowl)
                let y = 85 - (amount < 0.5 ? 0 : min(53,10+amount*0.25))
                var liquid = Path()
                liquid.move(to:CGPoint(x:4,y:y))
                liquid.addCurve(to:CGPoint(x:80,y:y),control1:CGPoint(x:34,y:y-10),control2:CGPoint(x:49,y:y+10))
                liquid.addLine(to:CGPoint(x:80,y:90))
                liquid.addLine(to:CGPoint(x:4,y:90))
                layer.fill(liquid,with:.color(Color(red:0.59,green:0.27,blue:0.11)))
            }
            g.stroke(bowl,with:.color(ink),style:StrokeStyle(lineWidth:6,lineJoin:.round))
            var line = Path()
            line.move(to:CGPoint(x:6,y:94))
            line.addQuadCurve(to:CGPoint(x:79,y:93),control:CGPoint(x:43,y:99))
            g.stroke(line,with:.color(ink),style:StrokeStyle(lineWidth:5,lineCap:.round))
        }
    }
}
struct Steam: View {
    let seconds: Double
    var body: some View {
        Canvas { g,s in
            let u = min(s.width,s.height)/100
            for i in 0..<3 {
                var curl = Path()
                for k in 0...16 {
                    let t = Double(k)/16
                    let x = 22 + Double(i)*18 + 5*sin(t*5.8-seconds*1.55+Double(i))
                    let p = CGPoint(x:x*u,y:(21-t*(i == 1 ? 18:14))*u)
                    if k == 0 { curl.move(to:p) } else { curl.addLine(to:p) }
                }
                g.stroke(curl,with:.color(ink.opacity(0.7)),style:StrokeStyle(lineWidth:max(1,4*u),lineCap:.round))
            }
        }
    }
}
struct CurveTile: View {
    let c: TileContext
    @ObservedObject var book = Book.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let j = c.isPreview ? Journal.sample(c.previewState == .empty) : book.journal
            let ready = c.isPreview ? c.previewState != .loading && c.previewState != .failed : book.ready
            let bad = c.isPreview ? c.previewState == .failed : book.failed
            let now = c.isPreview ? Journal.noon : max(tick.date,Date())
            let mg = ready ? Int(j.amount(now).rounded()) : 0
            let risk = ready && j.forecast(now,adding:j.quick) > Double(j.target)
            let w = c.size.width, h = c.size.height
            let glyph = c.tier == .glyph
            let add = !glyph && ready && w >= 76
            let button = min(32,max(20,h*0.42))
            let room = w-9-(add ? button+3 : 0)
            let cup = min(h-7,room*0.43)
            let showCup = room >= 60 || (!add && room >= 56 && ready)
            let tiny = w < 45 || (w < 56 && mg >= 1000)
            let stacked = (room < 78 || mg >= 1000) && h >= 35
            let size = min(h*0.42,(room-(showCup ? cup+2:0))/(CGFloat(String(mg).count)*0.62+(stacked ? 0:1.35)))
            HStack(spacing:2) {
                if showCup {
                    Mug(amount:Double(mg)).overlay {
                        if mg > 0 { DMAnimation(c,fps:8) { t in Steam(seconds:t) } }
                    }.frame(width:cup,height:cup)
                }
                Group {
                    if ready {
                        let value = Text("\(mg)").font(.system(size:max(11,size),weight:.heavy,design:.rounded))
                        let unit = Text("mg").font(.system(size:max(10,size*0.54),weight:.bold))
                        if tiny { Text("\(mg)").font(.system(size:13,weight:.heavy,design:.rounded)) }
                        else if stacked { VStack(spacing:-2) { value; unit } }
                        else { HStack(alignment:.firstTextBaseline,spacing:1) { value; unit } }
                    } else {
                        if w < 96 { Image(systemName:bad ? "arrow.clockwise":"hourglass").font(.system(size:15,weight:.bold)) }
                        else { Text(bad ? "Retry":"Loading").font(.system(size:min(15,h*0.32),weight:.bold)) }
                    }
                }.lineLimit(1).minimumScaleFactor(0.72).frame(maxWidth:.infinity)
                if add {
                    VStack(spacing:2) {
                    if !showCup && h >= 55 {
                        Mug(amount:Double(mg)).overlay {
                            if mg > 0 { DMAnimation(c,fps:8) { t in Steam(seconds:t) } }
                        }.frame(width:button,height:button)
                    }
                    Image(systemName:"plus").font(.system(size:button*0.56,weight:.bold))
                        .frame(width:button,height:button).foregroundStyle(cream)
                        .background(risk ? rust : pine,in:Circle()).tileAction("add",label:"Add "+Journal.names[j.quick]+(risk ? ", may exceed bedtime target" : ""))
                    }
                }
            }.foregroundStyle(ink).padding(.horizontal,4)
            .frame(width:w,height:h)
            .background(c.isPressed ? paper.opacity(0.78) : c.isHovered ? cream : paper,in:RoundedRectangle(cornerRadius:h*0.2))
            .overlay(RoundedRectangle(cornerRadius:h*0.2).strokeBorder(c.isPopupOpen ? pine:ink.opacity(0.45),lineWidth:c.isPopupOpen ? 2:1))
            .tileValue(ready ? "\(mg) milligrams estimated" : bad ? "Open to retry" : "Loading")
        }
    }
}
