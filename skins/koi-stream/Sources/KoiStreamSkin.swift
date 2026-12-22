import DockMagicKit
import SwiftUI

struct KoiStreamSkin: DockSkin {
    let id = "koi-stream"
    let name = "Koi Stream"
    static let ink = 0x010f19
    static let secondary = 0x031821
    static let plateOpacity = 0.46
    static let plateColor = 0xf8fffa
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: pigment(0x97f4e2,0.19),
                   text: pigment(Self.ink), secondaryText: pigment(Self.secondary), separator: pigment(0x285964,0.72))
    }
    func background(_ c: SkinContext) -> some View { StreamView(c:c) }
}

struct StreamView: View {
    let c: SkinContext
    @State private var school = School()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let side = c.edge != .bottom
        let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
        let w = Channel(size:c.size,side:side,controls:controls)
        let pond = Pond(w:w,size:c.size,controls:controls)
        let active = c.pressedIndex ?? c.hoveredIndex
        let focus = active.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let goal = focus.map { side ? $0.midY : $0.midX }

        ZStack {
            Canvas { g,_ in pond.bed(&g) }
            DMAnimation(c, fps: 9) { t in
                let poses = school.sample(w,time:t,focus:goal,still:still)
                Canvas { g,_ in
                    for (i,pose) in poses.enumerated() {
                        Koi(pose:pose,variety:i%4).draw(in:g)
                    }
                    var surface = g
                    let region = side ? CGRect(x:0,y:w.start,width:w.width,height:w.span)
                                      : CGRect(x:w.start,y:0,width:w.span,height:w.width)
                    surface.clip(to:Path(region))
                    if let r = focus {
                        let center = CGPoint(x:r.midX,y:r.midY)
                        let pulse = t.truncatingRemainder(dividingBy:3.6) / 3.6
                        for fraction in [pulse,(pulse+0.5).truncatingRemainder(dividingBy:1)] {
                            let radius = (0.19 + fraction * 0.68) * min(r.width,r.height)
                            ripple(surface,center:center,radius:radius,strength:0.92*sin(.pi*fraction))
                        }
                    }
                    for (i,pose) in poses.enumerated() {
                        for delay in [0.0,0.48] {
                            let progress = (pose.age-delay)/1.95
                            if progress >= 0 && progress < 1 {
                                ripple(surface,center:pose.ring,radius:w.width*(0.1+progress*0.56),strength:1-progress)
                            }
                        }
                        let period = 5.2 + Double(i)*0.45
                        let phase = (t + 1.8*Double(i)).truncatingRemainder(dividingBy:period) / 2.5
                        if phase < 1 {
                            ripple(surface,center:pose.nose,radius:(9+phase*20)*pose.scale,
                                   strength:0.8*sin(.pi*phase))
                        }
                    }
                    pond.leaves(g,time:t)
                }
            }
            Canvas { g,_ in
                for (i,tile) in c.tiles.enumerated() {
                    plate(&g,tile,active:active == i,pressed:c.pressedIndex == i)
                }
                if let add = c.addButton { plate(&g,add,active:c.hoveredControl == .add,pressed:c.pressedControl == .add) }
                if let gear = c.settingsButton { plate(&g,gear,active:c.hoveredControl == .settings,pressed:c.pressedControl == .settings) }
                if let pin = c.pinButton { plate(&g,pin,active:c.hoveredControl == .pin,pressed:c.pressedControl == .pin) }
            }
        }
    }

    func plate(_ g: inout GraphicsContext, _ r: CGRect, active: Bool, pressed: Bool) {
        let d = min(r.width,r.height)
        let radius = min(17,d*0.26)
        let panel = Path(roundedRect:r,cornerRadius:radius)
        g.fill(panel,with:.color(pigment(KoiStreamSkin.plateColor,KoiStreamSkin.plateOpacity)))
        g.stroke(panel,with:.color(.white.opacity(0.59)),lineWidth:1.2)
        guard active || pressed else { return }
        let line = min(4,d*0.09)
        // A water lens with two crests, shaped to the full footprint even on wide tiles.
        let rim = pigment(pressed ? 0xc0410c : 0x006f76)
        let pool = Path(roundedRect:r.insetBy(dx:-1,dy:-1),cornerRadius:d*0.37,style:.continuous)
        g.stroke(pool,with:.color(rim),lineWidth:line)
        g.stroke(pool,with:.color(.white),lineWidth:line*0.4)
        guard d > 34 else { return }
        for flip in [false,true] {
            var layer = g
            layer.translateBy(x:flip ? r.maxX : r.minX,y:flip ? r.maxY : r.minY)
            if flip { layer.rotate(by:.degrees(180)) }
            layer.scaleBy(x:d/64,y:d/64)
            var curl = Path()
            curl.move(to:CGPoint(x:2,y:41))
            curl.addCurve(to:CGPoint(x:43,y:2),control1:CGPoint(x:-1,y:3),control2:CGPoint(x:11,y:-1))
            curl.addCurve(to:CGPoint(x:2,y:41),control1:CGPoint(x:14,y:6),control2:CGPoint(x:7,y:14))
            layer.fill(curl,with:.color(pigment(0x00828b)))
            layer.stroke(curl,with:.color(.white),lineWidth:1.5)
            let bead = Path(ellipseIn:CGRect(x:5,y:5,width:7,height:7))
            layer.fill(bead,with:.color(.white))
            layer.stroke(bead,with:.color(rim),lineWidth:1.4)
        }
    }
}
