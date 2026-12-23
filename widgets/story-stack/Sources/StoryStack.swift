import DockMagicKit
import SwiftUI

struct StoryStack: DockWidget {
    let id = "story-stack"
    let name = "Story Stack"
    let symbol = "books.vertical.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 480, height: 642)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["First book", "Goal reached", "History", "Edit reading", "Calendar", "Goal"] }
    func tile(_ c: TileContext) -> some View { StoryTile(c:c) }
    func popup(_ c: PopupContext) -> some View { StoryPopup(c:c) }
}

struct StoryTile: View {
    let c: TileContext
    @ObservedObject private var model = Library.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    private var face: StoryFace { StoryFace(model,preview:c.isPreview,state:c.previewState,example:c.previewExample) }

    var body: some View {
        let f = face
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let small = side && h < 46
        let n = f.journal.entries.count
        let live = n > 0 && f.state == .ready
        let short = f.state == .failed ? "Error" : f.state == .loading ? "Wait" : "Books"
        let status = f.state == .failed ? "Can’t load" : f.state == .loading ? "Loading" : "Add a book"
        let completion = f.stats.reached.map { day in
            let when = StoryRules.relative(day,today:f.today)
            if when == "Today" { return "Met today" }
            if when == "Yesterday" { return "Met yesterday" }
            return "Met " + StoryRules.stamp(day, "MMM d")
        } ?? "Goal met"
        let next = f.issue != nil ? "Unsaved" : f.journal.left > 0 ? StoryRules.number(f.journal.left)+" to go" : completion
        let artH = side ? max(13,h - (full ? 34 : 20)) : h
        // Give the bindings more room as the full bottom tile grows.
        let extra = full && !side ? min(0.09, max(0, (h - 75) * 0.002)) : 0
        let artW = side ? w : w * (full ? 0.515 + extra : 0.46)
        let radius = min(w,h)*0.19
        let shape = RoundedRectangle(cornerRadius: radius,style:.continuous)
        ZStack {
            if small {
                mini(f, live:live, status:short)
            } else {
                Bedroom(readings:f.journal.entries,artWidth:artW,artHeight:artH,pulse:model.drop,stacked:side)
                VStack(alignment:side ? .center : .leading,spacing:side ? 0 : -1) {
                    if !side && h >= 75 {
                        Text("Story Stack").font(.system(size:h*0.126,weight:.semibold,design:.serif)).foregroundStyle(Color.brass)
                    }
                    if live {
                        let size: CGFloat = side ? (full ? 18 : 14) : min(h*0.31,w*(full ? 0.121 : 0.166))
                        if !full && !side {
                            VStack(spacing:-2) {
                                Text(StoryRules.number(n)).font(.system(size:max(13,h*0.45),weight:.bold,design:.rounded)).fontWidth(n >= 1000 ? .condensed : .standard)
                                Text(n == 1 ? "book" : "books").font(.system(size:max(10,h*0.27),weight:.medium))
                            }.frame(maxWidth:.infinity)
                        } else {
                            let long = n >= 1000
                            let room = side ? w-8 : w-artW-6
                            let capped = min(size,room/(n>9999 ? 4.9 : 4.35))
                            HStack(alignment:.firstTextBaseline,spacing:long ? 2 : 3) {
                                Text(StoryRules.number(n))
                                    .font(.system(size:long ? capped : size,weight:.bold,design:long ? .default : .rounded))
                                    .fontWidth(long ? .compressed : .standard)
                                Text(n == 1 ? "book" : "books")
                                    .font(.system(size:max(10,(long ? capped : size)*0.62),weight:.semibold))
                                    .fontWidth(long ? .condensed : .standard).fixedSize()
                            }
                        }
                        if full {
                            Text(next).font(.system(size:side ? 11 : max(10.5,h*0.141),weight:.semibold,design:.rounded))
                                .foregroundStyle(Color.brass)
                        }
                    } else {
                        Text(full || side ? status : short).font(.system(size:side ? 12 : min(17,max(10.5,h*0.22)),weight:.semibold,design:.rounded))
                        if !full && !side && f.state == .ready {
                            Text("Add one").font(.system(size:10)).foregroundColor(.brass)
                        }
                    }
                }
                .foregroundStyle(Color.cream)
                .lineLimit(1).minimumScaleFactor(0.64)
                .frame(width:side ? w-8 : w-artW-6,height:side ? h-artH : h*0.8,alignment:side ? .center : .leading)
                .position(x:side ? w/2 : (w-artW)/2+max(2,w*0.017),y:side ? (h-artH)/2+2 : h*(full ? 0.396 : 0.42))
            }
            shape.fill(c.isPressed ? .black.opacity(0.24) : c.isHovered ? Color.brass.opacity(0.11) : .clear)
            shape.strokeBorder(Color.brass.opacity(c.isPressed ? 1 : c.isPopupOpen ? 0.94 : c.isHovered ? 0.72 : 0.26),lineWidth:c.isPopupOpen ? 2.2 : c.isHovered ? 1.5 : 0.7)
        }
        .frame(width:w,height:h)
        .clipShape(shape)
        .tileValue(live ? StoryRules.books(n)+", "+next : status)
        .onAppear { model.updateDay() }
    }

    private func mini(_ f: StoryFace, live: Bool, status: String) -> some View {
        let w = c.size.width, h = c.size.height
        let n = f.journal.entries.count
        let count = StoryRules.number(n)
        let reduce = reduced
        let pulse = model.drop
        let height = min(17,max(11,h*0.43))
        return Color.clear.keyframeAnimator(initialValue:1.0,trigger:model.drop) { _,t in
            ZStack {
                LinearGradient(colors:[Color.dusk,Color(ink:0x43365c)],startPoint:.top,endPoint:.bottom)
                if live, let item = f.journal.entries.last {
                    let l = Landing(reduce ? 1 : t)
                    Text(count)
                        .font(.system(size:max(11,h*0.46),weight:.bold))
                        .fontWidth(count.count >= 5 ? .compressed : .standard)
                        .lineLimit(1).minimumScaleFactor(0.82).foregroundStyle(Color.cream)
                        .frame(width:w-4,height:h-height)
                        .position(x:w/2,y:(h-height)/2+0.45)
                    Canvas { g,s in
                        g.translateBy(x:s.width/2,y:s.height/2)
                        ClothBook(title:n == 1 ? "book" : "books").draw(g,width:s.width,height:s.height,unitColor:ClothBook(title:item.title).color)
                    }
                    .frame(width:w-2,height:height)
                    .scaleEffect(x:1-0.52*l.lift,y:1-0.28*l.lift-0.13*l.squash)
                    .rotationEffect(.degrees(l.tilt))
                    .position(x:w/2-w*0.21*l.lift,y:h-height/2-0.8-l.lift*1.2)
                } else {
                    Bedroom(readings:[],artWidth:w,artHeight:h,pulse:pulse)
                    Text(status == "Books" ? "Add" : status).font(.system(size:10,weight:.semibold)).fontWidth(.compressed).minimumScaleFactor(0.85).foregroundColor(.cream)
                        .frame(width:w*0.63).offset(x:-w*0.15,y:-2)
                }
            }
        } keyframes: { _ in
            MoveKeyframe(0)
            LinearKeyframe(1,duration:reduce ? 0 : 0.72)
        }
    }
}
