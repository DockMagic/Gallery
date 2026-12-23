import SwiftUI
import DockMagicKit

struct MachineTile: View {
    let c: TileContext
    @ObservedObject private var cabinet = Cabinet.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let (book,state) = cabinet.face(c.isPreview,c.previewState,c.previewExample)
        let drive = Drive(book.wheels)
        let speed = drive.speed(book.kit.output)
        let won = book.kit.solved(book.parts)
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let bottom = c.edge == .bottom
        let micro = tiny && !bottom
        let name = book.title
        let label = state == .loading ? (micro ? "Open" : "Opening") : state == .failed ? "Retry" : state == .unsaved ? (micro ? "Retry" : "Unsaved") : name
        let status = !drive.jam.isEmpty ? "Jammed" : won ? "Solved" : speed == 0 ? (book.parts.isEmpty ? "Start" : "Stopped") : (speed>0 ? "↻ " : "↺ ")+Drive.multiple(speed)
        let w = c.size.width, h = c.size.height
        let radius = min(13,h*0.19)
        let bright = c.isHovered || c.isPopupOpen
        let accent = !drive.jam.isEmpty ? rust : won ? mint : gold
        let main = full ? min(24,max(17,h*0.255)) : tiny ? (micro ? 10.0 : 12.0) : min(16,max(13,h*0.33))
        let small = min(14,max(10,h*0.18))
        // A single caption line below a long horizontal train frees the whole width for pegs.
        // Taller machines get the whole height beside the caption on the bottom Dock.
        let box = TrainLayout.bounds(book.wheels)
        let captionWidth = full ? max(62,w*0.37) : max(40,w*0.42)
        let rowHeight = (full && state == .ready ? main : min(main,16))*1.18
        let beside = min((w-9-captionWidth)/box.width,(h-6)/box.height)
        let above = min((w-6)/box.width,(h-rowHeight-5)/box.height)
        let wide = bottom && w >= 76 && beside > above
        let inline = bottom && !wide && full
        let moving = c.isHovered && !reduce && state == .ready && drive.hasMotion(book.kit.motor)
        let art = Group {
            if moving {
                DMAnimation(c,fps:20) { t in Miniature(book:book,drive:drive,time:t) }
            } else { Miniature(book:book,drive:drive,time:0) }
        }
        let arrangement = inline ? AnyLayout(HStackLayout(spacing:10)) : AnyLayout(VStackLayout(spacing:0))
        let caption = arrangement {
            if full && state == .ready {
                if bottom && w > 245 {
                    Text("GEAR TRAIN").font(.system(size:11,weight:.heavy)).tracking(1.6).foregroundStyle(pale).padding(.bottom,inline ? 0 : 6)
                }
                Text(label).font(.system(size:small,weight:.bold,design:.rounded)).foregroundStyle(cream)
                Text(status).font(.system(size:main,weight:.heavy).width(.condensed)).foregroundStyle(accent)
            } else {
                Text(label).font(.system(size:state == .ready ? main : min(13,main),weight:.bold).width(micro || (!full && label.count > 7) ? .compressed : .condensed)).foregroundStyle(state == .ready ? accent : cream)
            }
        }.lineLimit(1).minimumScaleFactor(0.78)
        return ZStack {
            RoundedRectangle(cornerRadius:radius).fill(LinearGradient(colors:[Color(bright ? 0x40656B : 0x2B4C52),Color(0x0F272E)],startPoint:.topLeading,endPoint:.bottomTrailing))
            if wide {
                HStack(spacing:0) {
                    art.background { holes }
                    caption.frame(width:captionWidth)
                }.padding(.horizontal,4).padding(.vertical,3)
            } else {
                VStack(spacing:0) {
                    art.background { holes }
                    caption
                }.padding(.horizontal,3).padding(.top,2).padding(.bottom,full ? 3 : 1)
            }
            RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPressed ? cream : c.isPopupOpen ? mint : c.isHovered ? gold : pale.opacity(0.45),lineWidth:c.isPressed || c.isPopupOpen ? 2.4 : 1.1)
        }
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .frame(width:w,height:h)
        .tileValue(label + ", " + status + ", output " + Drive.description(speed))
        .task { if !c.isPreview { await cabinet.load() } }
    }
    private var holes: some View {
        Canvas { g,s in
            let pitch = max(7,s.height/5)
            if s.height < 13 { return }
            if s.height < 22 { g.opacity = 0.48 }
            let columns = Int(max(0,s.width/pitch))
            let rows = Int(max(0,s.height/pitch))
            let insetX = (s.width - CGFloat(columns)*pitch) / 2
            let insetY = (s.height - CGFloat(rows)*pitch) / 2
            for i in 0..<columns {
                for j in 0..<rows {
                    let p = CGPoint(x:(CGFloat(i)+0.5)*pitch+insetX,
                                    y:(CGFloat(j)+0.5)*pitch+insetY)
                    if s.width > 112 && (i == 0 || i == columns-1) && (j == 0 || j == rows-1) {
                        screw(&g,p,min(4,pitch/3))
                        continue
                    }
                    g.fill(circlePath(CGPoint(x:p.x,y:p.y+0.65),1.3),with:.color(pale.opacity(0.35)))
                    g.fill(circlePath(p,1.35),with:.color(ink))
                }
            }
        }
    }
}
