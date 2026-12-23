import DockMagicKit
import SwiftUI

struct TubeLines: DockWidget {
    let id = "tube-lines"
    let name = "Tube Lines"
    let symbol = "tram.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 120 }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 390,height: 478)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Offline", "All lines", "Choose", "Good service"] }
    func tile(_ c: TileContext) -> some View { TubeTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TubePopup(c:c) }
}

extension Board {
    static func example(_ state: PreviewState?, _ kind: String?) -> Board {
        var b = Board()
        b.ready = true
        if state == .empty { return b }
        b.trip.order = ["victoria","central","district","circle"]
        if state == .loading { b.busy = true; return b }
        if state == .failed { b.issue = .failed; return b }
        if kind == "All lines" { b.trip.order = Route.all.map(\.id) }
        b.picking = kind == "Choose"
        let date = Date(timeIntervalSince1970: 1767254820)
        b.now = date
        if kind == "Offline" { b.issue = .offline; b.now = date.addingTimeInterval(780) }
        var lines = [String:[Notice]]()
        for id in b.trip.order { lines[id] = [Notice(status:"Good Service")] }
        if kind != "Good service" {
            lines["central"] = [Notice(status:"Severe Delays",reason:"Severe delays between Leytonstone and Epping due to a signal failure at Woodford.")]
        }
        b.trip.report = Report(received:date, lines:lines)
        return b
    }
}

enum SideStrip {
    static let topInset: CGFloat = 3
    static let bottomInset: CGFloat = 0.5
    static func availableHeight(_ stripHeight: CGFloat) -> CGFloat {
        max(0, stripHeight - topInset - bottomInset)
    }
}

struct Bars: View {
    let board: Board
    var shortSide = false
    var showCount = true
    static func rowCapacity(_ height: CGFloat) -> Int {
        max(1,Int((height+1)/(height > 30 ? 6 : 4.5)))
    }
    var body: some View {
        GeometryReader { g in
            let routes = board.trip.routes
            let h = shortSide ? SideStrip.availableHeight(g.size.height) : g.size.height
            let rows = min(routes.count, Self.rowCapacity(h))
            let overflow = routes.count - rows
            let worst = board.trip.worst?.0
            let shown = Array(routes.prefix(rows))
            let keepWorst = worst.map { !shown.contains($0) } ?? false
            let visible = keepWorst ? Array(shown.dropLast()) + [worst].compactMap { $0 } : shown
            let spacing: CGFloat = h > 28 ? 2 : 1
            let barHeight = min(19,(h+spacing)/CGFloat(max(1,rows))-spacing)
            HStack(spacing:1) {
                VStack(spacing:spacing) {
                    ForEach(visible) { line in
                        Stripe(line:line,broken:board.trip.report?.lines[line.id]?.first?.broken == true,
                               event: board.breaks[line.id])
                            .frame(height:max(2,barHeight))
                    }
                }
                .padding(.top,shortSide ? SideStrip.topInset : 0)
                .padding(.bottom,shortSide ? SideStrip.bottomInset : 0)
                if showCount && overflow > 0 {
                    Text("+\(overflow)").font(.system(size:10,weight:.bold).width(.condensed)).fixedSize().foregroundStyle(.white).padding(.horizontal,1).background(Color.ink,in:RoundedRectangle(cornerRadius:2))
                }
            }.frame(width:g.size.width,height:g.size.height)
        }
    }
}

struct TubeTile: View {
    let c: TileContext
    @ObservedObject var service = Service.shared
    var b: Board { c.isPreview ? .example(c.previewState,c.previewExample) : service.board }
    var body: some View {
        let board = b
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let mini = h < 34
        let border = RoundedRectangle(cornerRadius: min(9,h*0.14))
        let active = c.isPopupOpen || c.isPressed
        let stale = board.issue != nil && board.hasData
        let alert = board.hasData && board.trip.worst?.1.broken == true
        let status = board.summary
        let compact = board.hasData ? (status == "Incomplete" ? "Check" : board.trip.worst?.1.short ?? status) :
            (board.empty ? "Pick" : board.issue == nil ? "Wait" : board.issue == .offline ? "Offline" : "Error")
        ZStack {
            Wall(height: max(12,h/3))
            if side && h < 39 {
                let barHeight = SideStrip.availableHeight(h * 0.49)
                let ageReplacesCount = stale && w < 47
                let extra = board.trip.order.count - Bars.rowCapacity(barHeight)
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        if stale, let report = board.trip.report {
                            Text(report.age(board.now, compact:true))
                                .font(.system(size:10,weight:.bold).width(.condensed))
                                .minimumScaleFactor(0.82)
                                .foregroundStyle(Color.amber)
                                .frame(width:min(21,w*0.52),height:h*0.49)
                                .background(Rail())
                        } else if w >= 43 || extra <= 0 || !board.hasData {
                            Train().frame(width:h*0.42,height:h*0.42)
                                .padding(1).background(Rail())
                        }
                        if board.hasData {
                            Bars(board:board,shortSide:true,showCount:!ageReplacesCount)
                                .padding(.horizontal,2)
                        } else {
                            Text("Tube").foregroundStyle(Color.ink).font(.system(size:10,weight:.bold).width(.condensed))
                        }
                    }.frame(height:h*0.49)
                    HStack(spacing:1) {
                        if w < 43 && extra > 0 && board.hasData && !stale && compact.count <= 6 {
                            Train().frame(width:9,height:10).background(Rail())
                        }
                        Text(compact)
                            .font(.system(size:min(13,h*0.45),weight:.bold).width(.condensed))
                            .minimumScaleFactor(0.73)
                            .foregroundStyle(alert ? Color.fault : Color.ink)
                    }.frame(width:w-2,height:h*0.51).background(Porcelain(radius:2))
                }
            } else if side {
                let top = max(12,h*0.265)
                let textHeight = min(h*0.36,22)
                VStack(spacing:0) {
                    HStack(spacing:2) {
                        if board.hasData && w >= 54 && (!stale || w >= 70) { Train().frame(width:top-4,height:top-4) }
                        Text(stale ? board.age : (w > 74 ? "Tube Lines" : "Tube"))
                            .font(.system(size:max(10,top*0.57),weight:.bold).width(.condensed)).minimumScaleFactor(0.8)
                    }.foregroundStyle(stale ? Color.amber : .white)
                        .frame(width:w,height:top).background(Rail())
                    if board.hasData {
                        Bars(board:board).padding(.horizontal,4).padding(.vertical,2)
                    } else {
                        Train().frame(width:h*0.24,height:h*0.24)
                            .padding(.horizontal,4).padding(.vertical,1)
                            .background(Rail().clipShape(RoundedRectangle(cornerRadius:3)))
                            .frame(maxHeight:.infinity)
                    }
                    let label = w < 67 && board.hasData ? compact : status
                    Text(label).font(.system(size:min(19,textHeight*0.85),weight:.bold).width(.condensed))
                        .minimumScaleFactor(0.59).foregroundStyle(alert ? Color.fault : .ink)
                        .frame(width:w-7,height:textHeight)
                        .background(Porcelain(radius:2))
                        .padding(.bottom,mini ? 1:3)
                }
            } else {
                let bay = w * (mini ? 0.34 : 0.35)
                HStack(spacing:0) {
                    VStack(spacing:1) {
                        if board.hasData {
                            Bars(board:board).padding(.horizontal,w < 100 ? 2:4).padding(.vertical,4)
                        } else {
                            Train().frame(height:h*0.5)
                                .padding(3).background(Rail().clipShape(RoundedRectangle(cornerRadius:4)))
                        }
                    }.frame(width:bay,height:h)
                    VStack(spacing:0) {
                        HStack(spacing:3) {
                            if h > 35 && (!stale || h > 49) { Train().frame(width:h*0.22,height:h*0.22) }
                            Text(stale ? board.age : "Tube Lines")
                                .font(.system(size:max(10,h*0.21),weight:.bold).width(stale ? .condensed : .standard))
                                .minimumScaleFactor(0.72)
                            if h >= 58 && !stale { Spacer(minLength:1); Stud() }
                        }.padding(.horizontal,5)
                            .frame(width:w-bay,height:h*0.41).foregroundStyle(stale ? Color.amber : .white)
                            .background(Rail())
                        VStack(spacing:0) {
                            if h >= 76, let line = board.trip.worst?.0, alert || board.trip.order.count == 1 {
                                Text(line.name).font(.system(size:h*0.16,weight:.semibold))
                                    .foregroundStyle(Color.steel).minimumScaleFactor(0.8)
                            }
                            Text(h < 42 && status.count > 13 ? compact : status)
                                .font(.system(size:board.hasData ? min(32,h*0.34) : min(17,h*0.31),weight:.bold).width(.condensed))
                                .minimumScaleFactor(0.64)
                                .foregroundStyle(alert ? Color.fault : .ink)
                        }
                        .frame(width:w-bay-8,height:h*0.59-3)
                        .padding(.bottom,3).frame(width:w-bay)
                        .background(Porcelain(radius:2))
                    }
                }
            }
        }.frame(width:w,height:h)
            .clipShape(border)
            .overlay(border.strokeBorder(active ? Color.amber : c.isHovered ? Color.cyan : Color.ink.opacity(0.62),lineWidth:active || c.isHovered ? 2:1))
            .brightness(c.isPressed ? -0.15 : 0)
            .tileValue([status, board.trip.worst?.0.name, board.issue?.rawValue,board.age].compactMap{$0}.joined(separator:", "))
            .task { if !c.isPreview { await service.start() } }
            .task(id: c.dockVisible && board.hasData ? board.now : nil) {
                if !c.isPreview && c.dockVisible { await service.waitForAgeChange() }
            }
            .dmRefresh { if !c.isPreview { await service.refresh() } }
    }
}
