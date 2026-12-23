import SwiftUI
import DockMagicKit

struct GutDiary: DockWidget {
    let id = "gut-diary"
    let name = "Gut Diary"
    let symbol = "circle.grid.2x2.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:668,height:646)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Full day", "Edit entry", "Choose time", "One stone", "Earlier weeks"] }
    func tile(_ c: TileContext) -> some View { GutDiaryTile(c:c) }
    func popup(_ c: PopupContext) -> some View { GutDiaryPopup(c:c) }
}

enum Sample {
    static let today = Date(timeIntervalSince1970: 1772323200)
    static func records(_ example: String?) -> [Record] {
        var result = [Record]()
        let types = [[4],[3,4],[],[1,2],[5],[3],[4],[],[6,4],[3],[4,5],[2],[],[5],[4],[7,5],[],[3],[1],[4,4],[2],[3,2],[6],[],[3],[5,3],[4],[3,4,5]]
        for (i,row) in types.enumerated() {
            let list = i == 27 && example == "One stone" ? [3] : i == 27 && example == "Full day" ? [1,3,5,6,7,3,4,2,5,4,3,2,4,3,3,5,7,6,3,4] : row
            for (j,t) in list.enumerated() {
                let date = Days.time(Days.adding(i-27,to:today), minute:420+j*min(211,900/list.count)+i)
                result.append(Record(date:date,type:t,urgency:t>4 ? .medium : .low,blood:false,pain:t==2))
            }
        }
        return result
    }
}

struct DotPlan {
    let points: [CGPoint]
    let diameter: CGFloat
    let extra: Int
    let labelY: CGFloat
    func originOffset(for pt: CGPoint, size: CGSize) -> CGSize {
        // Start above the landing point, near the opposite corner of the rim.
        let margin = min(0.75, diameter * 0.04)
        let dx = pt.x >= size.width/2 ? -margin - pt.x : size.width + margin - pt.x
        let dy = -pt.y - margin
        let fraction = min(1,36 / max(1,hypot(dx,dy)))
        return CGSize(width:dx*fraction,height:dy*fraction)
    }
    init(count: Int, size: CGSize) {
        let w = max(1,size.width)
        let h = max(1,size.height)
        let cols = max(2,Int(w/9))
        let rows = max(2,Int(h/8.4))
        let overflow = count > cols*rows
        let field = overflow ? max(5.4,h-10.5) : h
        let capacity = overflow ? (field < 7 ? 1 : cols * max(1,Int(field/8.4))) : cols*rows
        let amount = min(max(0,count),capacity)
        extra = max(0,count-amount)
        labelY = (h + field)/2
        var across = 1
        var best: CGFloat = 0
        for n in 1...max(1,amount) {
            let lines = max(1,(amount+n-1)/n)
            let step = min(w/CGFloat(n),field/CGFloat(lines)*1.14)
            if step > best { best = step; across = n }
        }
        let lines = max(1,(amount+across-1)/across)
        let step = best * (amount == 1 ? 0.78 : 0.99)
        diameter = step * 0.90
        var positions: [CGPoint] = []
        for i in 0..<amount {
            let row = i/across
            let n = min(across,amount-row*across)
            let x = w/2 + (CGFloat(i % across) - CGFloat(n-1)/2)*step
            let y = field/2 + (CGFloat(row) - CGFloat(lines-1)/2)*step/1.14
            positions.append(CGPoint(x:x,y:y))
        }
        points = positions
    }
}

struct GutDiaryTile: View {
    let c: TileContext
    @ObservedObject var model = DiaryModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    var phase: Phase {
        if !c.isPreview { return model.ledger.phase }
        return c.previewState == .failed ? .failed : c.previewState == .loading ? .loading : .ready
    }
    var count: Int {
        if c.isPreview { return c.previewState == .empty || c.previewExample == "Earlier weeks" ? 0 : c.previewExample == "Full day" ? 20 : c.previewExample == "One stone" ? 1 : 3 }
        let end = Days.adding(1,to:model.today)
        return model.ledger.records.filter { $0.date >= model.today && $0.date < end }.count
    }
    var body: some View {
        let side = min(c.size.width,c.size.height)
        let r = side * 0.26
        let rim = max(2.6,side * 0.10)
        let padding = rim + max(1.6,side*0.047)
        let size = CGSize(width:c.size.width-2*padding,height:c.size.height-2*padding)
        let total = count
        let plan = DotPlan(count:total,size:size)
        let value = phase == .loading ? "Loading" : phase == .failed ? "Couldn’t open" : Report.entryCount(total) + " today"
        ZStack {
            Teak(radius:r)
            Well(radius:r*0.76).padding(rim)
            if phase != .ready {
                if size.width >= 43 {
                    Text(phase == .loading ? "Loading" : "Retry").font(roundFont(11,.bold)).foregroundStyle(Color.cream)
                } else {
                    Image(systemName:phase == .loading ? "hourglass" : "arrow.clockwise")
                        .font(.system(size:max(10,min(16,side*0.32)),weight:.semibold)).foregroundStyle(Color.cream)
                }
            } else if total == 0 {
                Star().fill(Color.brass.opacity(0.75)).frame(width:side*0.41,height:side*0.41)
            } else {
                ZStack(alignment:.topLeading) {
                    Color.clear
                    ForEach(Array(plan.points.enumerated()),id:\.offset) { i,pt in
                        let w = plan.diameter
                        let angle = [-14.0,12.0,-8.0,18.0][i%4]
                        Group {
                            if !c.isPreview, i == plan.points.count-1, let land = model.landing,
                               Days.day(land.entry.date) == model.today, StoneDrop.tile.isRecent(Date().timeIntervalSince(land.start)) {
                                let start = plan.originOffset(for:pt,size:size)
                                FallingStone(group:-1,tilt:angle,distance:-start.height,horizontal:start.width,variation:i,drop:.tile).id(land.token)
                            } else {
                                Stone(tilt:angle,variation:i)
                            }
                        }.frame(width:w,height:w*0.81).position(pt)
                    }
                    if plan.extra > 0 {
                        Text("+\(plan.extra)").font(.system(size:10,weight:.semibold).width(.condensed)).foregroundStyle(Color.cream)
                            .minimumScaleFactor(0.8).frame(width:max(1,c.size.width-6),height:12)
                            .position(x:size.width/2,y:plan.labelY)
                    }
                }.frame(width:max(1,size.width),height:max(1,size.height))
            }
            RoundedRectangle(cornerRadius:r,style:.continuous)
                .strokeBorder(Color.cream.opacity(c.isPressed ? 1 : c.isPopupOpen ? 0.95 : c.isHovered ? 0.68 : 0),lineWidth:c.isPopupOpen ? 2 : 1.2)
        }
        .brightness(c.isPressed ? -0.08 : c.isHovered ? 0.09 : 0)
        .scaleEffect(c.isPressed ? 0.9 : c.isHovered ? 0.995 : 0.955)
        .animation(reduce ? nil : .easeOut(duration:0.16),value:c.isHovered)
        .animation(reduce ? nil : .easeOut(duration:0.12),value:c.isPressed)
        .tileValue(value)
        .task { if !c.isPreview { await model.start() } }
        .onChange(of:c.dockVisible) { _,visible in if visible { model.syncDay() } }
    }
}
