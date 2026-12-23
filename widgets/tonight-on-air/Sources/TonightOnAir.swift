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
        let size = CGSize(width:402,height:500)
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
    let channel: Int?
    var selection: Int? = nil
    @ViewBuilder let content: Content
    var body: some View {
        let h = size.height
        let trim = max(2,h*0.082)
        let controls = size.width >= 60 && size.width >= h*1.16
        let r = h*0.15
        let dial = h*0.19
        HStack(spacing:trim) {
            content.frame(maxWidth:.infinity,maxHeight:.infinity)
                .background { CRTGlass() }
                .modifier(ChannelChange(channel:channel,selection:selection))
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

struct CRTGlass: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            // Keep the scanlines beneath the opaque lettering.
            for y in stride(from: CGFloat(0), to: h, by: 3) {
                ctx.fill(Path(CGRect(x:0,y:y,width:w,height:0.7)),with:.color(.black.opacity(0.15)))
            }
            var arc = Path()
            arc.move(to:CGPoint(x:w*0.08,y:h*0.22))
            arc.addQuadCurve(to:CGPoint(x:w*0.18,y:h*0.10),control:CGPoint(x:w*0.09,y:h*0.12))
            arc.addQuadCurve(to:CGPoint(x:w*0.81,y:h*0.11),control:CGPoint(x:w*0.48,y:h*0.025))
            arc.addQuadCurve(to:CGPoint(x:w*0.08,y:h*0.22),control:CGPoint(x:w*0.20,y:h*0.09))
            ctx.fill(arc,with:.linearGradient(Gradient(colors:[.white.opacity(0.38),.white.opacity(0.03)]),startPoint:.zero,endPoint:CGPoint(x:w*0.81,y:0)))
        }
        .background {
            GeometryReader { geo in
                let h = geo.size.height
                RadialGradient(colors:[Color(red:0.21,green:0.39,blue:0.33),
                                       Color(red:0.10,green:0.22,blue:0.20),
                                       Color(red:0.012,green:0.041,blue:0.042)],
                               center:.center,startRadius:0,endRadius:h*0.64)
                    .frame(width:h,height:h)
                    .scaleEffect(x:geo.size.width/max(1,h),y:1)
                    .position(x:geo.size.width/2,y:h/2)
            }
        }
    }
}

struct ChannelChange: ViewModifier {
    let channel: Int?
    let selection: Int?
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var started = false
    @State private var frame = 0

    func body(content: Content) -> some View {
        let step = reduce ? 0 : frame
        let scale: [CGFloat] = [1,0.55,0.035,0.035,0.28,0.76,1.04,1,1]
        content
            .overlay {
                if step >= 4 {
                    Canvas { ctx,s in
                        var seed = UInt64(step)
                        for y in stride(from:0,to:Int(s.height),by:2) {
                            for x in stride(from:0,to:Int(s.width),by:4) {
                                seed = seed &* 6364136223846793005 &+ 1
                                let v = Double(seed >> 56)/255
                                ctx.fill(Path(CGRect(x:x,y:y,width:4,height:2)),with:.color(Color(white:v)))
                            }
                        }
                    }.opacity(Double(9-step)*0.15)
                }
            }
            .scaleEffect(x:1,y:scale[step])
            .brightness(step >= 4 ? Double(9-step)*0.065 : 0)
            .overlay {
                if (2...3).contains(step) {
                    Capsule().fill(.white).frame(height:1.5).padding(.horizontal,5)
                        .shadow(color:mint,radius:3)
                }
            }
            .background(Color.black)
            .task(id:[channel,selection,reduce ? 1 : 0]) {
                frame = 0
                guard started, !reduce else { started = !reduce; return }
                defer { frame = 0 }
                for i in 1..<scale.count {
                    guard !Task.isCancelled else { return }
                    frame = i
                    do { try await Task.sleep(for:.milliseconds(30)) } catch { return }
                }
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
            Face(w:w,h:h,days:days,loading:loading,failed:failed,empty:ch == nil,channel:ch?.id,selection:model.selected,title:ch?.show.name)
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
    let selection: Int?
    let title: String?
    var body: some View {
            let tiny = h < 34
            let wide = w >= h*1.68
            let word = failed ? "Retry" : loading ? "Tuning" : empty ? "Add" : "Wait"
            let value = days.map { $0 == 0 ? "Today" : "\($0)" } ?? word
            let unit = days == 1 ? "day" : "days"
            Cabinet(size:CGSize(width:w,height:h),channel:channel,selection:selection) {
                if wide, w >= 94, h >= 49, let days, let title {
                    VStack(spacing:0) {
                        HStack(alignment:.firstTextBaseline,spacing:3) {
                            Text(value).font(.system(size:h*0.34,weight:.black,design:.rounded))
                            if days > 0 {
                                Text(unit).font(.system(size:max(10,h*0.20),weight:.bold))
                            }
                        }.minimumScaleFactor(0.7)
                        ViewThatFits(in:.horizontal) {
                            Text(title).fixedSize()
                            Text(title.hasPrefix("The ") ? String(title.dropFirst(4)) : title)
                        }.font(.system(size:max(10,h*0.155),weight:.semibold).width(.condensed))
                            .minimumScaleFactor(min(1,10/(h*0.155))).truncationMode(.tail)
                    }.lineLimit(1).padding(.horizontal,6).foregroundStyle(failed ? gold : mint)
                } else {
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
                }
            }
    }
}
