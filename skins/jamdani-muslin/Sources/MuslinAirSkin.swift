import DockMagicKit
import SwiftUI

struct MuslinAirSkin: DockSkin {
    let id = "muslin-air"
    let name = "Muslin Air"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.10, green: 0.18, blue: 0.23),
                   secondaryText: Color(red: 0.22, green: 0.29, blue: 0.33),
                   separator: Color(red: 0.50, green: 0.36, blue: 0.19))
    }
    func background(_ c: SkinContext) -> some View { Muslin(c: c) }
}

// In loom coordinates x runs from the pin to the controls, y runs across the cloth.
struct Loom {
    var side: Bool
    var mirror: Bool
    var length, breadth: CGFloat
    init(_ size: CGSize, side: Bool, mirror: Bool = false) {
        self.mirror = mirror
        self.side = side
        length = side ? size.height : size.width
        breadth = side ? size.width : size.height
    }
    func rect(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY, y:mirror ? breadth-r.maxX : r.minX, width:r.height, height:r.width) : r
    }
    func screen(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        side ? point(mirror ? breadth-y : y,x) : point(x,y)
    }
    func orient(_ g: inout GraphicsContext) {
        if side {
            if mirror {
                g.translateBy(x:breadth,y:0)
                g.scaleBy(x:-1,y:1)
            }
            g.concatenate(CGAffineTransform(a:0, b:1, c:1, d:0, tx:0, ty:0))
        }
    }
}

let ivory = Color(red:0.998, green:0.986, blue:0.943)
let silk = Color(red:1.0,green:0.845,blue:0.47)
let gold = Color(red:0.89,green:0.735,blue:0.42)
let threadGold = Color(red:0.73,green:0.54,blue:0.225)
func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
func clamp(_ a: CGFloat) -> CGFloat { min(1,max(0,a)) }
func rule(_ g:inout GraphicsContext,_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:CGFloat) {
    var p = Path()
    p.move(to:a)
    p.addLine(to:b)
    g.stroke(p,with:.color(color),lineWidth:width)
}

struct Muslin: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let loom = Loom(c.size,side:c.edge != .bottom,mirror:c.edge == .left)
        let moving = !reduced && !c.isPreview
        ZStack(alignment:.topLeading) {
            DMAnimation(c,fps:8) { t in
                Canvas { g,_ in
                    loom.orient(&g)
                    loom.fabric(&g, time:moving ? CGFloat(t) : 1.8)
                }
            }
            let folds = Canvas { g,_ in
                loom.orient(&g)
                loom.grain(&g)
                for r in c.tiles { loom.panel(&g,loom.rect(r)) }
                func seat(_ frame: CGRect?, _ hot:Bool, _ down:Bool) {
                    if let frame { loom.seat(&g,loom.rect(frame),hot,down) }
                }
                seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            let panels = ZStack(alignment:.topLeading) {
              folds
              Canvas { g,_ in loom.trim(&g,c) }
              ForEach(c.tiles.indices,id:\.self) { i in
                let tile = loom.rect(c.tiles[i])
                let down = c.pressedIndex == i
                let hot = c.hoveredIndex == i || down
                Border(loom:loom, tile:tile, index:i, preview:c.isPreview,
                       progress:hot ? (c.isPreview ? 0.64 : 1) : 0,
                       pressure:down ? 1 : 0)
                    .frame(width:loom.side ? loom.breadth : tile.width+8,
                           height:loom.side ? tile.width+8 : loom.breadth)
                    .offset(x:loom.side ? 0 : tile.minX-4,y:loom.side ? tile.minX-4 : 0)
                    .animation(moving ? .linear(duration:hot ? 0.9 : 0.4) : nil,value:hot)
                    .animation(moving ? .easeInOut(duration:0.2) : nil,value:down)
              }
            }
            DMAnimation(c,fps:8) { time in
                let drift = moving ? sin(CGFloat(time)*CGFloat.pi/4) : 0
                panels.offset(x:loom.side ? 0 : drift,y:loom.side ? 0.72*drift : 0)
            }
        }
    }
}
