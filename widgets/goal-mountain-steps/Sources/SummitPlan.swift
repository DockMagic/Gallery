import DockMagicKit
import SwiftUI

struct SummitPlan: DockWidget {
    let id = "summit-plan"
    let name = "Summit Plan"
    let symbol = "mountain.2.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Summit","New trail","Long trail"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:456,height:592)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { SummitPlanTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SummitPopup(c:c) }
}

struct DisplayPlan {
    let plan: Plan
    let phase: ClimbStore.Phase
    init(_ preview: Bool, _ state: PreviewState?, _ example: String?, _ store: ClimbStore, _ today: Day) {
        if preview {
            plan = state == .empty ? Plan() : Plan.sample(today,example:example)
            phase = state == .loading ? .loading : state == .failed ? .failed : .ready
        } else {
            plan = store.plan
            phase = store.phase
        }
    }
}

struct SummitPlanTile: View {
    let c: TileContext
    @ObservedObject private var store = ClimbStore.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let day = Day(tick.date)
            let data = DisplayPlan(c.isPreview,c.previewState,c.previewExample,store,day)
            face(data, day)
        }
    }

    func face(_ data: DisplayPlan, _ day: Day) -> some View {
        let goal = data.phase == .ready ? data.plan.current : nil
        let schedule = goal?.schedule(day)
        let w = c.size.width, h = c.size.height
        let wide = w >= h * 2
        let tiny = h < 31 || c.tier == .glyph
        let art = wide ? min(h*1.34,w*0.46) : 0
        let narrow = w-art < 62
        let caption = data.phase == .failed ? "Retry" : data.phase == .loading ? "Loading" : narrow ? "Start" : "New goal"
        let main = goal.map { "\($0.percent)%" } ?? caption
        let sub = schedule.map { goal?.percent == 100 ? "Complete" : $0.days } ?? "Summit Plan"
        let available = w-art-8
        let captionWidth: CGFloat = caption == "New goal" ? 4.7 : caption == "Loading" ? 3.95 : 2.8
        let titleSize = min(h * (tiny ? 0.52 : 0.42), available / (goal == nil ? captionWidth : main.count == 4 ? 2.85 : 2.15))
        let showSub = !tiny && (!narrow || goal != nil)
        let subSize = max(10,min(h*0.20,available/5.9,titleSize*0.77))
        let corner = RoundedRectangle(cornerRadius:min(h,w)*0.23,style:.continuous)
        return ZStack {
            LinearGradient(colors:[Color(paper:0xffedc9),Color(paper:0xffd2ab),Color(paper:0xf79a98)],startPoint:.leading,endPoint:.trailing)
            if wide {
                Ridge().frame(width:art,height:h).frame(maxWidth:.infinity,alignment:.trailing)
            }
            if goal == nil && !wide && (tiny || w < 48) {
                Ridge().frame(width:w-15,height:h-4).frame(width:w-3,alignment:.trailing)
                Image(systemName:data.phase == .failed ? "exclamationmark.circle.fill" : data.phase == .loading ? "clock.fill" : "plus.circle.fill")
                    .font(.system(size:11,weight:.bold)).foregroundStyle(Color.ink)
                    .frame(width:w-9,height:h-8,alignment:.topLeading)
            } else {
                VStack(spacing:0) {
                    Text(main)
                        .font(.system(size:max(10,titleSize),weight:.heavy,design:.rounded))
                        .monospacedDigit()
                        .tracking(-0.35)
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    if showSub {
                        ViewThatFits(in:.horizontal) {
                            Text(sub).fixedSize()
                            Text(goal?.percent == 100 ? "Done" : schedule?.compact ?? "Summit").fixedSize()
                            Text(schedule?.small ?? "Summit").font(.system(size:10,weight:.semibold).width(.compressed)).tracking(-0.25).fixedSize()
                        }
                        .font(.system(size:subSize,weight:.semibold,design:.rounded))
                        .foregroundStyle(Color(paper:0x56364a))
                    }
                }
                .padding(.horizontal,4)
                .frame(width:w-art,height:h)
                .frame(maxWidth:.infinity,alignment:.leading)
            }
        }
        .frame(width:w,height:h)
        .clipShape(corner)
        .overlay(corner.strokeBorder(c.isPopupOpen ? Color.ink : Color.white.opacity(c.isHovered ? 1 : 0.45),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 0.8))
        .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.055 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(main + ", " + sub)
    }
}
