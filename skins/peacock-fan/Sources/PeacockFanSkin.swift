import DockMagicKit
import SwiftUI

enum PeacockInk {
    static let cream = 0xfff3d2
    static let gold = 0xffdfa2
    static let veil = 0x002b31
    static let plate = 0x000e1c
    static let hover = 0x006056
    static let shade = 0x00102a
    static let plateOpacity = 0.47
    static let fieldOpacity = 0.52
    static let fanOpacity = 0.66
}

struct PeacockFanSkin: DockSkin {
    let id = "peacock-fan"
    let name = "Peacock Fan"
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear,
                   selected: Color.plume(0x109184).opacity(0.08),
                   text: .plume(PeacockInk.cream), secondaryText: .plume(PeacockInk.gold), separator: .plume(0xf3c776))
    }
    func background(_ c: SkinContext) -> some View { PlumageView(c:c) }
}

struct PlumageView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let train = Train(c)
        let rect = CGRect(origin:.zero,size:c.size)
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                g.fill(Path(rect),with:.color(.plume(0x002f39)))
                for f in train.field { f.paint(&g) }
                g.fill(Path(rect),with:.color(.plume(PeacockInk.veil).opacity(PeacockInk.fieldOpacity)))
                for f in train.accents { f.paint(&g) }
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,_ in
                    for (i,f) in train.field.enumerated() {
                        f.shimmer(&g,phase:Train.phase(t,i))
                    }
                    for (i,f) in train.accents.enumerated() {
                        f.shimmer(&g,phase:Train.phase(t,i))
                    }
                }
            }
            Canvas { g,_ in
                for tile in c.tiles {
                    let plate = Path(roundedRect:tile,cornerRadius:min(tile.width,tile.height)*0.21)
                    g.fill(plate,with:.color(.plume(PeacockInk.plate).opacity(PeacockInk.plateOpacity)))
                    g.stroke(plate,with:.color(.plume(0x84eccb).opacity(0.27)),lineWidth:0.85)
                }
                for b in train.controls {
                    let over = (b == c.addButton && c.hoveredControl == .add)
                        || (b == c.settingsButton && c.hoveredControl == .settings)
                        || (b == c.pinButton && c.hoveredControl == .pin)
                    let path = Path(roundedRect:b,cornerRadius:min(b.width,b.height)*0.33)
                    g.fill(path,with:.color(.plume(over ? 0x006565 : 0x001221).opacity(0.87)))
                    g.stroke(path,with:.color(.plume(0xffdb86).opacity(over ? 1 : 0.53)),lineWidth:1)
                }
                if let b = c.separator {
                    let shadow = Path(roundedRect:b.insetBy(dx: -1.5,dy: -1.5),cornerRadius:2)
                    g.fill(shadow,with:.color(.plume(0x002129)))
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let active = (c.pressedIndex ?? c.hoveredIndex) == i
                Display(open: active ? 1 : 0, pressed:c.pressedIndex == i, tile:c.tiles[i], bar:rect)
                    .animation(reduced ? nil : .easeInOut(duration:active ? 0.36 : 0.46),value:active)
            }
            Canvas { g,s in
                let gold = GraphicsContext.Shading.linearGradient(
                    Gradient(colors:[.plume(0xb47729),.plume(0xffde88),.plume(0xfff1be),.plume(0xd1983e),.plume(0xffdf81)]),
                    startPoint:.zero,endPoint:train.bottom ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height))
                for d in [CGFloat(0), train.depth-1.55] {
                    let stripe = train.bottom ? CGRect(x:0,y:d,width:s.width,height:1.55)
                        : CGRect(x:d,y:0,width:1.55,height:s.height)
                    g.fill(Path(stripe),with:gold)
                }
            }
        }
    }
}

struct Display: View, Animatable {
    var open: CGFloat
    let pressed: Bool
    let tile: CGRect
    let bar: CGRect
    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    static func plumes(_ tile:CGRect, _ bar:CGRect, _ open:CGFloat) -> [Feather] {
        let rx = tile.width*0.5
        let h = max(1,tile.height)
        let pairs = max(1,Int((rx/(0.63*h)).rounded()))
        let width = min(h*0.67,tile.width/(CGFloat(2*pairs)+0.4)*1.47)
        let spread = (rx-width*0.31)*(0.13 + open*0.87)
        let base = min(bar.maxY-2,tile.maxY+1)
        return (-pairs...pairs).sorted { abs($0)>abs($1) }.map { j in
            let t = CGFloat(j)/CGFloat(pairs)
            let y = max(2,tile.minY-1.6)+h*(0.35*t*t+0.23*(1-open))
            return Feather(tip:CGPoint(x:tile.midX+spread*t,y:y),
                           root:CGPoint(x:tile.midX+spread*t*0.28,y:base),
                           width:width,jade:j%2 == 0)
        }
    }

    var body: some View {
        if open > 0 {
            Canvas { g,_ in
                let plumes = Self.plumes(tile,bar,open)
                let surround = Path(roundedRect:tile.insetBy(dx:-0.8,dy:-0.8),
                                    cornerRadius:min(tile.width,tile.height)*0.21)
                g.fill(surround,with:.radialGradient(Gradient(colors:[.plume(0x002238),.plume(PeacockInk.hover)]),
                       center:CGPoint(x:tile.midX,y:tile.midY),startRadius:1,endRadius:tile.width*0.61))
                g.stroke(surround,with:.color(.plume(0xf7d383)),lineWidth:1.6)
                g.drawLayer { layer in
                    for f in plumes { f.paint(&layer,display:true) }
                    layer.blendMode = .sourceAtop
                    let shadow = Color.plume(PeacockInk.shade).opacity(PeacockInk.fanOpacity)
                    let backing = GraphicsContext.Shading.linearGradient(
                        Gradient(stops:[.init(color:.clear,location:0),
                                        .init(color:shadow,location:0.22),
                                        .init(color:shadow,location:0.80),
                                        .init(color:.clear,location:1)]),
                        startPoint:CGPoint(x:0,y:tile.minY-2),endPoint:CGPoint(x:0,y:tile.maxY+1))
                    layer.fill(Path(bar),with:backing)
                }
            }.opacity(open*(pressed ? 0.79 : 1))
        }
    }
}
