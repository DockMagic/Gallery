import DockMagicKit
import SwiftUI

struct MobilePoise: DockWidget {
    let id = "mobile-poise"
    let name = "Mobile Poise"
    let symbol = "scalemass"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:720,height:700)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Balanced", "Final mobile"] }
    func tile(_ c:TileContext) -> some View { PoiseTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Gallery(c:c) }
}

func previewBook(_ state: PreviewState?,_ example:String?) -> ProgressBook {
    if state == .empty || state == .failed || state == .loading { return ProgressBook() }
    let level = example == "Final mobile" ? 16 : example == "Balanced" ? 1 : 10
    let solved = Mobile(level:level,places:Puzzle.make(level).solution)
    var board = solved
    if example == nil { board.move(0,to:-1); board.move(2,to:-1) }
    return ProgressBook(board:board,last:solved)
}
func previewPhase(_ state:PreviewState?) -> Studio.Phase {
    state == .failed ? .failed : state == .loading ? .loading : .ready
}

struct PoiseTile: View {
    let c: TileContext
    @ObservedObject var studio = Studio.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let last = c.isPreview ? previewBook(c.previewState,c.previewExample).last : studio.book.last
        let phase = c.isPreview ? previewPhase(c.previewState) : studio.phase
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.8
        let full = c.tier == .full
        let active = c.isHovered || c.isPopupOpen
        let swing = reduce ? 0.0 : c.isPressed ? -0.074 : c.isHovered && !c.isPopupOpen ? 0.074 : 0
        let status = phase == .loading ? "Wait" : phase != .ready ? "Retry" : last == nil ? "Play" : "Solved"
        let tiny = !wide && h < 36
        let label = tiny && status == "Retry" ? "Help" : status == "Solved" ? (full ? "Mobile \(last?.level ?? 1)" : "Solved") : status
        let art = Sculpture(mobile:phase == .ready ? last ?? Mobile() : Mobile(),miniature:true,angles:[swing,1.5*swing,-1.5*swing,1.5*swing])
            .animation(reduce ? nil : .interpolatingSpring(stiffness:110,damping:14),value:swing)
        let title = Text(label).font(.system(size:tiny ? 10 : full ? min(25,max(14,w*(wide ? 0.105 : 0.19))) : wide ? (w < 96 ? 11 : 13) : 12,weight:.bold,design:.rounded)).fontWidth(tiny ? .condensed : .standard).lineLimit(1).minimumScaleFactor(full ? 0.78 : 0.92)
        ZStack {
            RoundedRectangle(cornerRadius:min(13,h*0.23)).fill(c.isPressed ? Color(red:0.92,green:0.86,blue:0.73) : paper)
            if wide {
                HStack(spacing:2) {
                    art.frame(width:w*(full ? 0.47 : 0.46),height:h*0.82)
                    VStack(alignment:.leading,spacing:1) {
                        if full { Text(status == "Solved" ? "Last solved" : "Mobile Poise").font(.system(size:11,weight:.medium)).lineLimit(1).minimumScaleFactor(0.9) }
                        title
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0) {
                    art.frame(width:w-6,height:h-(tiny ? 14 : full ? 24 : 18))
                    title
                }
            }
            RoundedRectangle(cornerRadius:min(13,h*0.23)).strokeBorder(c.isPopupOpen ? pigments[1] : active ? brass : ink.opacity(0.13),lineWidth:active ? 2 : 1)
        }.foregroundStyle(ink).frame(width:w,height:h)
        .tileValue(status == "Solved" ? "Last solved mobile \(last?.level ?? 1)" : status)
    }
}

struct GalleryButton: ButtonStyle {
    var strong = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold)).padding(.horizontal,14).frame(height:32)
            .foregroundStyle(strong ? paper : ink)
            .background(Capsule().fill(strong ? ink : paper).shadow(color:ink.opacity(0.18),radius:1,y:2))
            .overlay(Capsule().strokeBorder(ink.opacity(0.23)))
            .opacity(enabled ? configuration.isPressed ? 0.65 : 1 : 0.38)
    }
}

struct Gallery: View {
    let c:PopupContext
    @ObservedObject var studio = Studio.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var drag:Int?
    @State private var point = CGPoint.zero
    var book: ProgressBook { c.isPreview ? previewBook(c.previewState,c.previewExample) : studio.book }
    var phase: Studio.Phase { c.isPreview ? previewPhase(c.previewState) : studio.phase }
    var board: Mobile { book.board }
    var rig: Rig { Rig(board,board.angles) }
    func nearest(_ pt:CGPoint,_ locations:[CGPoint],_ radius:CGFloat) -> Int? {
        func distance(_ i:Int) -> CGFloat { hypot(pt.x-locations[i].x,pt.y-locations[i].y) }
        guard let i = locations.indices.min(by:{ distance($0)<distance($1) }), distance(i) <= radius else { return nil }
        return i
    }
    var gesture: some Gesture {
        DragGesture(minimumDistance:1).onChanged { v in
            guard phase == .ready else { return }
            if drag == nil {
                let positions = rig.pieces
                drag = nearest(v.startLocation,positions,43)
            }
            point = CGPoint(x:max(8,min(712,v.location.x)),y:max(8,min(470,v.location.y)))
        }.onEnded { v in
            defer { drag = nil }
            guard let id = drag, phase == .ready else { return }
            var next = book
            if let h = rig.target(v.location) { next.place(id,h) }
            else if let other = nearest(v.location,rig.pieces,36),board.places[other] >= 0 {
                next.place(id,board.places[other])
            }
            else if v.location.y >= 472 { next.place(id,-1) }
            studio.commit(next)
        }
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                VStack(alignment:.leading,spacing:2) {
                    Text("Mobile Poise").font(.system(size:26,weight:.bold,design:.serif))
                    if phase == .ready {
                        Text("Mobile \(board.level) of \(Puzzle.designs.count)    ·    \(board.balancedCount) of \(board.puzzle.rods) rods balanced")
                            .font(.system(size:12,weight:.medium))
                    }
                }
                Spacer()
                if phase == .ready {
                    Button("Undo") { if let old = studio.previous { studio.commit(old,undo:true) } }
                        .disabled(studio.previous == nil)
                    Button("Clear") { var next = book; next.board = Mobile(level:board.level,legacy:board.legacy); studio.commit(next) }
                        .disabled(board.places.allSatisfy { $0 < 0 })
                }
            }.buttonStyle(GalleryButton()).padding(.horizontal,24).frame(height:66)
            Rectangle().fill(ink.opacity(0.19)).frame(height:1)
            ZStack(alignment:.top) {
                Sculpture(mobile:board,miniature:false,angles:board.angles,drag:drag,pointer:point,target:drag == nil ? nil : rig.target(point))
                    .animation(reduce || c.isPreview ? nil : .interpolatingSpring(stiffness:102,damping:12),value:board.angles)
                    .contentShape(Rectangle()).gesture(gesture).allowsHitTesting(phase == .ready)
            }.frame(width:720,height:584)
            .background(alignment:.bottom) {
                Rectangle().fill(LinearGradient(colors:[ink.opacity(0.12),ink.opacity(0.04)],startPoint:.top,endPoint:.bottom)).frame(height:112).overlay(alignment:.top) { Rectangle().fill(ink.opacity(0.30)).frame(height:2) }
            }
            .background(RadialGradient(colors:[.white,paper,Color(red:0.86,green:0.82,blue:0.74)],center:.top,startRadius:35,endRadius:690))
            HStack {
                if phase == .loading { Text("Opening your mobile…") }
                else if phase != .ready {
                    Text(phase == .failed ? "Couldn’t read your progress." : "Changes haven’t saved yet.")
                    Spacer()
                    Button("Retry") { if phase == .failed { studio.reload() } else { studio.save() } }
                } else if board.solved {
                    Text("Perfect balance").font(.system(size:22,weight:.bold,design:.serif))
                    Spacer()
                    Button(board.level == Puzzle.designs.count ? "Play again" : "Next mobile") { var next = book; next.advance(); studio.commit(next) }
                } else {
                    VStack(spacing:5) {
                        Text("Match weight × distance on both sides. A lower rod carries its total.").fontWeight(.semibold)
                        Text("Drag to a brass hook to hang or swap. Drag back to the shelf to remove.")
                    }.frame(maxWidth:.infinity)
                }
            }.font(.system(size:14)).buttonStyle(GalleryButton(strong:true)).padding(.horizontal,24)
                .frame(maxWidth:.infinity).frame(height:49).background(ink.opacity(0.04))
        }.foregroundStyle(ink).background(LinearGradient(colors:[paper,.white,paper],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}
