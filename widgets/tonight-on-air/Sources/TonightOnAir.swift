import DockMagicKit
import SwiftUI

struct TonightOnAir: DockWidget {
    let id = "tonight-on-air"
    let name = "Tonight On Air"
    let symbol = "tv"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var refreshInterval: TimeInterval? { 21600 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Today","Search"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:402,height:462)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { AirTile(c:c) }
    func popup(_ c: PopupContext) -> some View { AirPopup(c:c) }
}

let cream = Color(red:1,green:0.92,blue:0.74)
let gold = Color(red:1,green:0.65,blue:0.28)
let mint = Color(red:0.78,green:1,blue:0.83)
let ink = Color(red:0.105,green:0.075,blue:0.065)

func demo(_ state: PreviewState?, _ example: String?, _ now: Date) -> Guide {
    if state == .empty || state == .loading { return Guide() }
    var g = Guide()
    for (i,name) in ["The Last Signal","Juniper Lane","High Country","Night Shift"].enumerated() {
        let d = Calendar.current.date(byAdding:.day,value:[example == "Today" ? 0 : 3,5,12,20][i],to:now)!
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let e = Episode(season:i+1,number:7-i,airdate:f.string(from:d))
        g.channels.append(Channel(show:Series(id:i,name:name),episodes:i == 3 ? [] : [e],updated:now.addingTimeInterval(-7200),failed:state == .failed))
    }
    return g
}

struct Cabinet<Content: View>: View {
    let size: CGSize
    @ViewBuilder let content: Content
    var body: some View {
        let h = size.height
        let trim = max(2,h*0.082)
        let controls = size.width >= 60 && size.width >= h*1.16
        let r = h*0.15
        let dial = h*0.19
        HStack(spacing:trim) {
            content.frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(RadialGradient(colors:[Color(red:0.19,green:0.33,blue:0.29),Color(red:0.035,green:0.096,blue:0.095)],center:.center,startRadius:0,endRadius:size.width*0.48))
                .clipShape(RoundedRectangle(cornerRadius:h*0.25,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:h*0.25,style:.continuous).strokeBorder(ink,lineWidth:max(1,h*0.038)))
                .background(ink,in:RoundedRectangle(cornerRadius:r))
            if controls {
                VStack(spacing:h*0.055) {
                    ForEach([35,-55],id:\.self) { angle in
                        Circle().fill(LinearGradient(colors:[cream,.brown,cream],startPoint:.topLeading,endPoint:.bottomTrailing))
                            .overlay(Circle().fill(ink).padding(dial*0.12))
                            .overlay(Capsule().fill(cream).frame(width:dial*0.12,height:dial*0.62).rotationEffect(.degrees(Double(angle))))
                            .frame(width:dial,height:dial)
                    }
                    VStack(spacing:h*0.026) {
                        ForEach(0..<4) { _ in Capsule().fill(.black).frame(width:dial,height:h*0.023) }
                    }
                    Circle().fill(gold).frame(width:h*0.056,height:h*0.056).shadow(color:.orange,radius:2)
                }.frame(width:h*0.285,height:h-2*trim).background(ink,in:RoundedRectangle(cornerRadius:r*0.45))
            }
        }
        .padding(trim).frame(width:size.width,height:h)
        .background {
            Canvas { ctx,s in
                for i in 0..<Int(s.height*1.3) {
                    let y = CGFloat(i)*0.8
                    var p = Path()
                    p.move(to:CGPoint(x:0,y:y))
                    p.addCurve(to:CGPoint(x:s.width,y:y),control1:CGPoint(x:s.width*0.4,y:y+3*sin(y/5)),control2:CGPoint(x:s.width*0.75,y:y-4))
                    ctx.stroke(p,with:.color((i%3 == 0 ? cream : ink).opacity(0.18)),lineWidth:0.55)
                }
            }.background(LinearGradient(colors:[Color(red:0.84,green:0.49,blue:0.23),Color(red:0.48,green:0.22,blue:0.10),Color(red:0.69,green:0.35,blue:0.16)],startPoint:.top,endPoint:.bottom))
        }.clipShape(RoundedRectangle(cornerRadius:r))
        .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(cream.opacity(0.48),lineWidth:1))
    }
}

struct Snow: View {
    let channel: Int?
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var previous: Int?
    @State private var started = false
    @State private var frame = 0
    var body: some View {
        ZStack {
            if frame > 0 {
                Canvas { ctx,s in
                    var seed = UInt64(frame)
                    for y in stride(from:0,to:Int(s.height),by:2) {
                        for x in stride(from:0,to:Int(s.width),by:4) {
                            seed = seed &* 6364136223846793005 &+ 1
                            let v = Double(seed >> 56)/255
                            ctx.fill(Path(CGRect(x:x,y:y,width:4,height:2)),with:.color(Color(white:v)))
                        }
                    }
                }.opacity(Double(frame)*0.16)
            }
        }.allowsHitTesting(false).task(id:channel) {
            frame = 0
            let changed = started && previous != channel
            previous = channel
            started = true
            guard changed && !reduce else { return }
            for i in (1...5).reversed() {
                frame = i
                do { try await Task.sleep(for:.milliseconds(40)) } catch { return }
            }
            frame = 0
        }
    }
}

struct AirTile: View {
    let c: TileContext
    @ObservedObject var model = Receiver.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { t in
            let g = c.isPreview ? demo(c.previewState,c.previewExample,t.date) : model.guide
            let ch = g.lineup(t.date).first
            let days = ch?.next(t.date)?.days(t.date)
            let loading = c.isPreview ? c.previewState == .loading : (!model.ready || (ch?.updated == nil && model.busy))
            let failed = g.channels.contains(where: \.failed) || (!c.isPreview && !model.ready && !model.busy && !model.error.isEmpty)
            let w = c.size.width-2, h = c.size.height-2
            let unit = days == 1 ? "day" : "days"
            let word = failed ? "Retry" : loading ? "Tuning" : ch == nil ? "Add show" : "No date"
            Face(w:w,h:h,days:days,loading:loading,failed:failed,empty:ch == nil,channel:ch?.id)
            .overlay(RoundedRectangle(cornerRadius:h*0.15).strokeBorder(c.isPopupOpen ? gold : .clear,lineWidth:2))
            .brightness(c.isHovered ? 0.11 : 0).scaleEffect(c.isPressed ? 0.92 : 1)
            .tileValue(days.map { "\($0) " + unit } ?? word)
        }.dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}

struct Face: View {
    let w,h: CGFloat
    let days: Int?
    let loading,failed,empty: Bool
    let channel: Int?
    var body: some View {
            let tiny = h < 34
            let wide = w >= h*1.68
            let word = failed ? "Retry" : loading ? "Tuning" : empty ? "Add" : "Wait"
            let value = days.map { $0 == 0 ? "Today" : "\($0)" } ?? word
            let unit = days == 1 ? "day" : "days"
            Cabinet(size:CGSize(width:w,height:h)) {
                Group {
                    if let days, days > 0 || (tiny && w < 43) {
                        if tiny && w < 43 {
                            Text(String(days) + (days >= 100 ? "" : "d")).font(.system(size:days >= 100 ? 11 : 13,weight:.black,design:.rounded).width(.condensed)).minimumScaleFactor(0.78)
                        } else if days >= 100 && h < 42 {
                            VStack(spacing:-3) {
                                Text(value).font(.system(size:13,weight:.black,design:.rounded))
                                Text(unit).font(.system(size:10,weight:.bold))
                            }
                        } else if tiny || wide {
                            HStack(alignment:.firstTextBaseline,spacing:2) {
                                Text(value).font(.system(size:max(12,h*(days > 9 ? 0.39 : 0.46)),weight:.black,design:.rounded).width(days > 9 ? .condensed : .standard))
                                Text(unit).font(.system(size:max(10,h*0.23),weight:.bold).width(tiny ? .condensed : .standard)).fixedSize()
                            }.minimumScaleFactor(0.66)
                        } else {
                            VStack(spacing:-2) {
                                Text(value).font(.system(size:h*(days >= 100 ? 0.315 : 0.4),weight:.black,design:.rounded))
                                Text(unit).font(.system(size:max(10,h*0.2),weight:.bold))
                            }.minimumScaleFactor(0.74)
                        }
                    } else if tiny && w < 43 && days == nil {
                        Image(systemName:loading ? "hourglass" : failed ? "wifi.slash" : empty ? "magnifyingglass" : "calendar").font(.system(size:14))
                    } else {
                        VStack(spacing:0) {
                            if !tiny && days == nil {
                                Image(systemName:loading ? "hourglass" : failed ? "wifi.slash" : empty ? "magnifyingglass" : "calendar").font(.system(size:h*0.24,weight:.bold))
                            }
                            Text(word == "Add" && days == nil && wide && w > 75 ? "Add show" : value)
                                .font(.system(size:max(11,h*(wide || value == "Add" ? 0.285 : 0.18)),weight:.bold,design:.rounded).width(!wide || w < 80 ? .condensed : .standard)).minimumScaleFactor(0.7)
                        }
                    }
                }.lineLimit(1).foregroundStyle(failed ? gold : mint).padding(.horizontal,3)
                .overlay { Snow(channel:channel) }
            }
    }
}
