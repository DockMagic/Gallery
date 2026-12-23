import DockMagicKit
import SwiftUI

struct FrameHang: DockWidget {
    let id = "frame-hang"
    let name = "Frame Hang"
    let symbol = "photo.artframe"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Too wide","Single","Six frames"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:580,height:550)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Studio(c:c) }
}
func demo(_ state:PreviewState?,_ example:String?) -> Plan {
    var p = Plan.example
    if example == "Too wide" { p.wall = "140" }
    if example == "Single" { p.frames = [p.frames[1]] }
    if example == "Six frames" { p.frames += p.frames; p.wall = "390" }
    return state == .empty || state == .failed || state == .loading ? Plan():p
}
func mode(_ state:PreviewState?) -> Phase {
    state == .failed ? .failed : state == .loading ? .loading:.ready
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model = Gallery.shared
    var body: some View {
        let plan = c.isPreview ? demo(c.previewState,c.previewExample):model.plan
        let phase = c.isPreview ? mode(c.previewState):model.phase
        let n = plan.frames.count
        let row = plan.layout
        let count = n == 1 ? "1 frame":"\(n) frames"
        let status = phase == .loading ? "Opening" : phase == .failed ? "Retry" : phase == .unsaved ? "Unsaved" : row.over ? "Too wide" : !row.issue.isEmpty ? "Check sizes" : "Add frames"
        let distance = row.marks.first.map { cm($0.x)+" cm" }
        let valid = distance != nil && !row.over && phase == .ready
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.9
        let full = c.tier == .full
        let pulse = n*4 + (c.isHovered ? 1:0) + (c.isPopupOpen ? 2:0)
        let art = Miniature(marks:row.marks,pulse:pulse,preview:c.isPreview)
        let radius = min(14,h*0.2)
        ZStack {
            Wall()
            if wide {
                HStack(spacing:1) {
                    art.frame(width:w*(full ? 0.53:0.34))
                    VStack(spacing:0) {
                        if full && phase == .ready && n > 0 { caption(count) }
                        if valid && h >= 36 { caption("First nail") }
                        value(valid ? (distance ?? ""):status, valid ? min(28,h*0.32):min(16,h*0.32))
                        if valid && h < 36 { caption("First nail") }
                    }.frame(maxWidth:.infinity).padding(.trailing,5)
                }
            } else if full {
                VStack(spacing:0) {
                    art.frame(height:h*0.34)
                    if phase == .ready && n > 0 { caption(count) }
                    value(valid ? (distance ?? ""):status,valid ? min(21,h*0.25):13)
                    if valid { caption("First nail") }
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0) {
                    if valid {
                        HStack(spacing:2) {
                            NailIcon().scaleEffect(h < 28 ? 0.8:1).frame(width:10,height:9).offset(y:0.8)
                            if h > 27 { art.frame(width:w*0.58,height:h-18) }
                        }
                        value((distance ?? "").replacingOccurrences(of:" ",with:w < 40 ? " ":" "),min(17,h*0.43))
                    } else {
                        art.frame(height:max(9,h-15))
                        caption(phase == .loading ? "Wait" : phase != .ready ? "Retry" : n == 0 ? "Add" : row.over ? "Wide":"Edit")
                    }
                }.padding(.horizontal,1)
            }
        }
        .frame(width:w,height:h)
        .overlay(Color.white.opacity(c.isHovered ? 0.09:0))
        .overlay(Color.black.opacity(c.isPressed ? 0.24:0))
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(brass.opacity(c.isPopupOpen ? 1:0.28),lineWidth:c.isPopupOpen ? 2:1))
        .tileValue(count + ", " + (valid ? "first nail " + (distance ?? "") + " from left":status))
    }
    func caption(_ s:String)->some View {
        Text(s).font(.system(size:10,weight:.medium)).foregroundStyle(cream).lineLimit(1).minimumScaleFactor(0.9)
    }
    func value(_ s:String,_ size:Double)->some View {
        ViewThatFits(in:.horizontal) {
            Text(s).fixedSize()
            Text(s).font(.system(size:10,weight:.bold)).fixedSize()
            Text("Open").font(.system(size:10))
        }.font(.system(size:max(11,size),weight:.bold).monospacedDigit()).foregroundStyle(brass)
    }
}
