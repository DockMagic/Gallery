import DockMagicKit
import SwiftUI

struct MarbleWorks: DockWidget {
    let id = "marble-works"
    let name = "Marble Works"
    let symbol = "circle.hexagongrid"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:672,height:580)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Running","Challenge","Selected","Solved","Paused"] }
    func tile(_ c: TileContext) -> some View {
        DMAnimation(c,fps:20) { time in
            Canvas { g, size in
                let side = min(size.width,size.height) * (c.isPressed ? 0.83 : 0.93)
                g.translateBy(x:size.width/2,y:size.height/2)
                g.scaleBy(x:side/100,y:side/100)
                let plate = Path(roundedRect:CGRect(x:-48,y:-48,width:96,height:96),cornerRadius:23)
                g.gradient(plate,V(-12,-48),V(20,48),c.isHovered ? [0x2989e1,0x10479b] : [0x2567b9,0x092960])
                g.stroke(plate,with:.color(c.isPopupOpen ? .amber : .ice.opacity(c.isHovered ? 0.96 : 0.45)),lineWidth:c.isPopupOpen ? 4 : 2)
                if side>32 {
                    for j in -2...2 {
                        let p = Double(j)*15
                        g.line([V(-42,p),V(42,p)],.aqua.opacity(0.18),1)
                        g.line([V(p,-42),V(p,42)],.aqua.opacity(0.18),1)
                    }
                }
                let radius = min(23.5,max(16,500/side))
                let factor = (47-radius)/33.5
                g.rotate(by:.degrees(-39))
                g.scaleBy(x:factor,y:factor)
                let track = Path(roundedRect:CGRect(x:-37,y:-21,width:74,height:42),cornerRadius:21)
                g.stroke(track,with:.color(.navy),lineWidth:17)
                g.stroke(track,with:.color(.ice),lineWidth:13)
                g.stroke(track,with:.color(.ink(0x3981bf)),lineWidth:side>32 ? 5 : 3)
                let arc = 21*Double.pi
                let half = 32+arc
                let u = ((c.isPreview ? 0 : time)/5.5+0.045).truncatingRemainder(dividingBy:1)*half*2
                let d = u.truncatingRemainder(dividingBy:half)
                let p = d<32 ? V(d-16,-21) : V(16,0)+V(0,-21).rotated((d-32)/21)
                g.scaleBy(x:1/factor,y:1/factor)
                g.rotate(by:.degrees(39))
                g.ball(p.rotated(-39 * .pi / 180)*(u<half ? factor : -factor),radius,spin:u/16)
            }
        }.tileValue("Marble on a loop")
    }
    func popup(_ c: PopupContext) -> some View { MarbleWorksPopup(c:c) }
}
