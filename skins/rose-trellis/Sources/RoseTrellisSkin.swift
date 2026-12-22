import DockMagicKit
import SwiftUI

struct RoseTrellisSkin: DockSkin {
    let id = "rose-trellis"
    let name = "Rose Trellis"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: ink(0xEC896F, 0.13), text: ink(0x092B1D),
                   secondaryText: ink(0x133521), separator: ink(0x507257))
    }

    func background(_ c: SkinContext) -> some View {
        let garden = Garden(c)
        let focus = c.pressedIndex ?? c.hoveredIndex
        return Canvas { g,_ in
            garden.lattice(&g)
            for (i,r) in c.tiles.enumerated() {
                garden.plate(&g,rect:r,active:focus == i,pressed:c.pressedIndex == i,small:false)
            }
            for (button,r) in [(SkinControl.pin,c.pinButton),(.add,c.addButton),(.settings,c.settingsButton)] {
                if let r {
                    let pressed = c.pressedControl == button
                    garden.plate(&g,rect:r,active:c.hoveredControl == button || pressed,pressed:pressed,small:true)
                }
            }
        }
    }

    func foreground(_ c: SkinContext) -> some View {
        RoseGarden(context:c, garden:Garden(c))
    }
}

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255,
          blue: Double(rgb & 255)/255, opacity: alpha)
}

struct Shoot: Identifiable {
    let id: Int
    let bounds: CGRect
    let tilt: CGFloat
    let blush: Bool
    let owners: [Int]
    var base: Point { pt(bounds.midX,bounds.midY) }
    func active(_ index: Int?) -> Bool { index.map(owners.contains) ?? false }
}

struct Garden {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    let divider: CGRect?
    let obstacles: [CGRect]
    var shoots = [Shoot]()
    var routes = [Route]()
    var bed: CGRect { CGRect(origin: .zero, size: size) }
    var breadth: CGFloat { side ? size.width : size.height }

    init(_ c: SkinContext) {
        self.init(size:c.size, side:c.edge != .bottom, tiles:c.tiles,
                  controls:[c.pinButton,c.addButton,c.settingsButton].compactMap { $0 },
                  divider:c.separator)
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect], divider: CGRect?) {
        self.size = size
        self.side = side
        self.tiles = tiles
        self.controls = controls
        self.divider = divider
        obstacles = tiles + controls + [divider].compactMap { $0 }
        let w = size.width, h = size.height
        let all = Array(tiles.indices)
        // The pin and tools leave room for taller, upright roses at the ends.
        if side {
            let top = tiles.first?.minY ?? divider?.minY ?? h
            let bottom = divider?.maxY ?? tiles.last?.maxY ?? top
            for head in [false,true] {
                let band = CGRect(x:0,y:head ? 0 : bottom,width:w,height:head ? top : h-bottom)
                let buttons = controls.filter { $0.intersects(band) }
                let left = buttons.map(\.minX).min() ?? w/2
                let right = buttons.map(\.maxX).max() ?? w/2
                for flip in [false,true] {
                    let slot = CGRect(x:flip ? right : 0,y:band.minY,width:flip ? w-right : left,height:band.height)
                    // Leave a fall lane beside the tools. When the tools
                    // fill the width, use one of the pockets beside the pin.
                    if head && flip && routes.isEmpty && !tiles.isEmpty {
                        drop(in:slot,below:slot.minY+1)
                        if !routes.isEmpty { continue }
                    }
                    let d = min(23,slot.width-1,head ? slot.height-1 : slot.height-24)
                    let y = head ? slot.midY : slot.minY+2+d/2
                    let x = slot.midX + (flip ? -1 : 1)*min(1.5,max(0,(slot.width-d)/2-0.5))
                    plant(pt(x,y),d,d,flip,head ? all : Array(all.suffix(1)))
                    if !head { drop(in:slot,below:slot.minY+2+max(0,d)) }
                }
            }
        } else if let divider {
            let end = controls.map(\.minX).filter { $0 > divider.maxX }.min() ?? w
            let gap = end-divider.maxX
            let d = min(26,gap-2,h*0.6)
            plant(pt(divider.maxX+gap/2,h*0.34),d,d,false,all)
            if h > 49 {
                let second = min(d*0.78,h*0.29)
                plant(pt(divider.maxX+gap*0.55,h*0.76),second,second,true,all)
            }
        }

        // Bracket each tile with the actual empty strips beside it. A shared
        // shoot responds to either neighbour, including during a quick sweep.
        guard !tiles.isEmpty else { return }
        for i in (side ? 1 : 0)...tiles.count {
            let before = i == 0 ? nil : tiles[i-1]
            let after = i == tiles.count ? nil : tiles[i]
            let owners = [i-1,i].filter(tiles.indices.contains)
            let flip = i % 2 == 1
            if side {
                let lo = before?.maxY ?? 0
                let hi = after?.minY ?? divider?.minY ?? controls.last?.minY ?? h
                let height = min(hi-lo-0.5,20,w*0.36)
                let width = min(height*1.72, max(10,height),w*0.42)
                let x = max(width/2+1,w*(flip ? 0.28 : 0.21))
                plant(pt(flip ? w-x : x,(lo+hi)/2),width,height,flip,owners)
                if w >= 58 {
                    let opposite = flip ? w*0.19 : w*0.73
                    plant(pt(opposite,(lo+hi)/2),width,height,!flip,owners)
                }
            } else {
                let lo = before?.maxX ?? 0
                let hi = after?.minX ?? divider?.minX ?? controls.first?.minX ?? w
                let width = min(hi-lo-0.7,22,h*0.41)
                let height = min(1.22*width,h*0.38)
                let y = max(height/2+2,min(h*0.28,flip ? 18 : 13))
                plant(pt((lo+hi)/2,y),width,height,flip,owners)
                let slot = CGRect(x:lo,y:0,width:hi-lo,height:h)
                drop(in:slot,below:y+height/2)
                if let after {
                    let n = Int(after.width/106)
                    let depth = min(12,after.minY-0.5)
                    for j in 0..<n {
                        let x = after.minX + after.width*CGFloat(j+1)/CGFloat(n+1)
                        plant(pt(x,after.minY/2),depth*1.5,depth,(i+j)%2 == 0,[i])
                    }
                }
            }
        }
    }

    func clear(_ rect: CGRect) -> Bool {
        bed.contains(rect) && !obstacles.contains { $0.intersects(rect) }
    }

    private mutating func plant(_ p: Point,_ width: CGFloat,_ height: CGFloat,
                                _ blush: Bool,_ owners: [Int]) {
        guard width >= 6, height >= 4.45 else { return }
        let box = CGRect(x:p.x-width/2,y:p.y-height/2,width:width,height:height)
        guard clear(box), !shoots.contains(where:{ $0.bounds.intersects(box) }) else { return }
        shoots.append(Shoot(id:shoots.count,bounds:box,tilt:blush ? 0.4 : -0.4,
                            blush:blush,owners:owners))
    }
}

struct RoseGarden: View {
    let context: SkinContext
    let garden: Garden
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        let focus = context.pressedIndex ?? context.hoveredIndex
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in garden.frame(&g) }
            ForEach(garden.shoots) { shoot in
                let open = shoot.active(focus)
                RoseFace(shoot:shoot, progress:open ? 1 : 0)
                    .frame(width:shoot.bounds.width,height:shoot.bounds.height)
                    .animation(reduceMotion ? nil : .easeInOut(duration: open ? Bloom.open : Bloom.close), value:open)
                    .position(shoot.base)
            }
            if !reduceMotion && !garden.routes.isEmpty {
                DMAnimation(context,fps:8) { t in
                    Canvas { g,_ in garden.petals(&g,time:t,routes:garden.routes) }
                }
            }
        }.frame(width:garden.size.width,height:garden.size.height)
    }
}
