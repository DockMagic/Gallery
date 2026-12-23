import DockMagicKit
import SwiftUI

extension Color {
    init(glass n: Int, _ a: Double = 1) {
        self.init(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255,
                  blue: Double(n & 255)/255, opacity: a)
    }
}

struct PressedGlassSkin: DockSkin {
    let id = "pressed-glass"
    let name = "Pressed Glass"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(glass: 0x491f2a), secondaryText: Color(glass: 0x69313e),
                   separator: Color(glass: 0x763545, 0.78))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let bar = Press.bar(c.size,unit:(side ? c.size.width : c.size.height)/76)
        return ZStack(alignment:.topLeading) {
            Canvas { g,size in
                g.bar(size,side:side)
            }
            Glimmer(c:c)
            // The shadow falls on the patterned glass, underneath every tray.
            ZStack(alignment:.topLeading) {
                ForEach(c.tiles.indices,id: \.self) { index in
                    let tray = Tray(c.tiles[index],bar:c.size,side:side,seed:index*137)
                    let hover = c.hoveredIndex == index && (c.dockVisible || c.isPreview)
                    let down = c.pressedIndex == index && c.dockVisible
                    RoseShadow(tray:tray,height:down ? 0.18 : hover ? 1 : 0,
                               moving:c.dockVisible && !c.isPreview)
                }
            }
            .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
            .clipShape(bar.lip)
            Canvas { g,_ in
                if let r = c.addButton {
                    g.socket(r,active:c.hoveredControl == .add,down:c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    g.socket(r,active:c.hoveredControl == .settings,down:c.pressedControl == .settings)
                }
                if let r = c.pinButton {
                    g.socket(r,active:c.hoveredControl == .pin,down:c.pressedControl == .pin)
                }
            }
            ForEach(c.tiles.indices,id: \.self) { index in
                let rect = c.tiles[index]
                let inset = min(c.size.width,c.size.height)*0.15
                let area = side
                    ? CGRect(x:0,y:rect.minY-inset,width:c.size.width,height:rect.height+2*inset)
                    : CGRect(x:rect.minX-inset,y:0,width:rect.width+2*inset,height:c.size.height)
                let local = rect.offsetBy(dx:-area.minX,dy:-area.minY)
                let tray = Tray(local,bar:area.size,side:side,seed:index*137)
                let active = c.hoveredIndex == index && (c.dockVisible || c.isPreview)
                let press = c.pressedIndex == index && c.dockVisible
                DishView(tray:tray, seed:index*137, hover:active, pressed:press,
                         preview:c.isPreview, visible:c.dockVisible)
                    .frame(width:area.width,height:area.height)
                    .offset(x:area.minX,y:area.minY)
            }
        }
    }
}

struct RoseShadow: View {
    let tray: Tray
    let height: CGFloat
    let moving: Bool
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let drop = 0.65 + (tray.shadowDrop-0.65)*height
        return Canvas { g,_ in
            // Soft penumbra even in snapshots where the system blur is reduced.
            let lip = tray.mold.lip
            for i in -4...4 {
                let t = CGFloat(i)/4
                var penumbra = g
                penumbra.translateBy(x:sin(CGFloat(i)*2.4)*1.45,y:t*3.85)
                penumbra.fill(lip,with:.color(Color(glass:0xb3285b,0.21-0.12*t*t)))
            }
        }
            .opacity(0.16+0.84*height)
            .blur(radius:0.6+height*2.6)
            .offset(y:drop-height*tray.travel)
            .animation(moving && !reduceMotion ? .easeInOut(duration:height == 0.18 ? 0.15 : 0.3) : nil,
                       value:height)
    }
}

struct DishView: View {
    let tray: Tray
    let seed: Int
    let hover, pressed, preview, visible: Bool
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var lap: CGFloat = 0

    var body: some View {
        let moving = visible && !reduceMotion && !preview
        let height = pressed ? 0.18 : hover ? 1.0 : 0
        let offset = -height*tray.travel
        let lit = hover || pressed
        let mold = tray.mold
        let count = CGFloat(mold.lobes.count)
        let previewPhase = ((tray.upright ? 0.58 : 0.64)*count).rounded()/count - 0.25
        ZStack(alignment:.topLeading) {
            GlassWall(tray:tray,seed:seed,lift:-offset)
            if lit {
                Reflections(tray:tray,phase:moving ? lap : previewPhase,lift:-offset,pressed:pressed)
                    .transition(.opacity)
            }
            tray.clearance.fill(Color(glass:0xfff1f1))
        }
        .animation(moving ? .easeInOut(duration:pressed ? 0.15 : 0.30) : nil,value:height)
        .task(id:hover && moving) {
            lap = 0
            guard hover && moving else { return }
            // Let the newly inserted light land on its first scallop.
            try? await Task.sleep(for:.milliseconds(55))
            guard !Task.isCancelled else { return }
            withAnimation(.linear(duration:mold.lapSeconds)) { lap = 1 }
        }
    }
}

struct GlassWall: View, Animatable {
    let tray: Tray
    let seed: Int
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var body: some View {
        let wall = tray.raised(lift)
        return Canvas { g,_ in
            var depth = g
            depth.translateBy(x:0,y:0.85*tray.unit)
            depth.fill(wall.lip,with:.color(Color(glass:0xbf6686)))
            g.dish(wall,unit:tray.unit,seed:seed)
        }
    }
}

struct Reflections: View, Animatable {
    let tray: Tray
    var phase: CGFloat
    var lift: CGFloat
    let pressed: Bool
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(phase,lift) }
        set { phase = newValue.first; lift = newValue.second }
    }

    var body: some View {
        let unit = tray.unit
        let mold = tray.raised(lift)
        return Canvas { g,_ in
            g.clip(to:tray.clearance,options:.inverse)
            let count = mold.lobes.count
            // Two catches, half a lap apart. Only the outgoing and incoming
            // scallop share light during the brief crossing of a groove.
            for k in 0..<2 {
                let position = phase + 0.25 + CGFloat(k)*0.5
                let step = position*CGFloat(count)
                let first = Int(floor(step))
                for index in first...first+1 {
                    let amount = mold.catchWeight(CGFloat(index)-step)
                    guard amount > 0 else { continue }
                    let lobe = mold.lobes[(index%count+count)%count]
                    var flash = g
                    flash.opacity = amount*(pressed ? 0.60 : 0.98)
                    flash.pane(lobe.flute,[0xffdbed,0xfffafd,0xffddec],lobe.crest,lobe.foot)
                    flash.line(lobe.outline,0xffffff,0.95,1.35*unit)
                }
                let (pt,angle,room) = tray.glint(from:mold.catchLight(position))
                let beat = cos(step*2 * .pi)
                let scale = unit*(pressed ? 0.66 : 1)
                let (reach,out,inner) = tray.flareSize(pt,angle:angle,scale:scale,beat:beat,room:room)
                var glow = g
                glow.translateBy(x:pt.x,y:pt.y)
                glow.rotate(by:.radians(angle))
                var star = Path()
                star.move(to:.init(x:0,y:-out))
                for p in [CGPoint(x:reach,y:0),CGPoint(x:0,y:inner),
                          CGPoint(x:-reach,y:0),CGPoint(x:0,y:-out)] {
                    star.addQuadCurve(to:p,control:.zero)
                }
                var reflection = glow
                reflection.translateBy(x:0,y:0.38*unit)
                reflection.line(star,0xaa537b,0.48,1.5*min(scale,tray.flashStroke))
                glow.fill(star,with:.color(.white))
            }
        }
    }
}

// Only a few exposed planes change at idle. The glass itself stays cached.
struct Glimmer: View {
    let c: SkinContext
    let cuts: [Diamond]
    init(c: SkinContext) {
        self.c = c
        let size = c.size
        let s = (c.edge == .bottom ? size.height : size.width)/76
        var samples: [Diamond] = []
        if s > 0 {
            let field = CGRect(origin:.zero,size:size).insetBy(dx:5.7*s,dy:5.7*s)
            let buttons = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
            for j in 1...max(1,Int(size.height/(6.7*s))) {
                for i in 0...max(0,Int(size.width/(16.2*s))) where variation(i+719*j) > 0.59 {
                    let d = Diamond(i,j,s)
                    let triangle = [d.right,d.peak,d.bottom]
                    if triangle.allSatisfy({ field.contains($0) }),
                       !buttons.contains(where: { $0.insetBy(dx:-9*s,dy:-9*s).contains(d.peak) }),
                       !c.tiles.contains(where: { $0.insetBy(dx:5*s,dy:5*s).contains(d.peak) }) {
                        samples.append(d)
                    }
                }
            }
        }
        cuts = samples
    }
    var body: some View {
        DMAnimation(c,fps:6) { seconds in
            Canvas { g,_ in
                for (i,d) in cuts.enumerated() {
                    let phase = seconds/(5.4+2.6*d.f)+variation(i+60)
                    let t = phase-floor(phase)
                    if t < 0.32 {
                        let light = sin(t * .pi / 0.32)
                        g.facet(0xfff7fc,0.83*light*light,d.right,d.bottom,d.peak)
                    }
                }
            }
        }
    }
}
