import DockMagicKit
import SwiftUI

struct CableKnitSkin: DockSkin {
    let id = "cable-knit"
    let name = "Cable Knit"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: Berry.red.opacity(0.09), text: Berry.cocoa,
                   secondaryText: Berry.chestnut, separator: Berry.chestnut.opacity(0.75))
    }

    func background(_ c: SkinContext) -> some View {
        Sweater(c: c)
    }
}

enum Berry {
    static let cocoa = Color(red:0.205,green:0.099,blue:0.054)
    static let chestnut = Color(red:0.345,green:0.177,blue:0.10)
    static let cream = Color(red:1,green:0.97,blue:0.888)
    static let red = Color(red:0.76,green:0.052,blue:0.105)
}

struct Pattern {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let buttons: [CGRect]
    let pin: CGRect?
    let divider: CGRect?

    var hem: CGFloat {
        let bottom = (tiles + buttons + [pin,divider].compactMap{$0}).map(\.maxY).max() ?? 0
        return max(0,min(side ? 12 : 10, size.height-bottom))
    }

    // Horizontal rows between stacked tiles are small plaits. The ends
    // have space for taller, upright cables on either side of the buttons.
    func braids() -> [CGRect] {
        var result = [CGRect]()
        let w = size.width, h = size.height-hem
        func add(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            let r = CGRect(x:x,y:y,width:width,height:height)
            guard min(width,height) >= 3.5, max(width,height) >= 12,
                  r.minX >= 0, r.maxX <= w, r.minY >= 0, r.maxY <= h else { return }
            let occupied = tiles + buttons + [pin,divider].compactMap{$0}
            if !occupied.contains(where: { $0.intersection(r).width > 0 && $0.intersection(r).height > 0 }) {
                result.append(r)
            }
        }
        for (a,b) in zip(tiles,tiles.dropFirst()) {
            if side {
                let gap = b.minY-a.maxY
                let width = min(10,gap)
                add(3,a.maxY+(gap-width)/2,w-6,width)
            } else {
                let gap = b.minX-a.maxX
                let width = min(18,gap)
                add(a.maxX+(gap-width)/2,0,width,h)
            }
        }
        if side {
            if let start = buttons.map(\.minX).min(), let end = buttons.map(\.maxX).max() {
                let top = divider?.maxY ?? buttons.map(\.minY).min() ?? h
                let a = min(15,start-1), b = min(15,w-end-1)
                add(0,top,a,h-top)
                add(w-b,top,b,h-top)
            }
        } else {
            let first = tiles.first?.minX ?? divider?.minX ?? buttons.map(\.minX).min() ?? 0
            let end = buttons.map(\.maxX).max() ?? divider?.maxX ?? tiles.last?.maxX ?? w
            let tail = min(21,w-end-1)
            add(0,0,min(16,first),h)
            add(w-tail,0,tail,h)
            if let last = tiles.last, let line = divider {
                let width = min(12,line.minX-last.maxX-3)
                add(last.maxX,0,width,h)
            }
        }
        return result
    }
}

struct Sweater: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let buttons = [c.addButton,c.settingsButton].compactMap{$0}
        let layout = Pattern(size:c.size,side:c.edge != .bottom,tiles:c.tiles,
                             buttons:buttons,pin:c.pinButton,divider:c.separator)
        let slots = c.tiles + buttons + [c.pinButton].compactMap{$0}
        ZStack(alignment:.topLeading) {
            Canvas { g, size in
                let bounds = CGRect(origin:.zero,size:size)
                g.swatch(Wool.knit,in:bounds,unit:14)
                g.fill(Path(bounds),with:.color(Berry.cream.opacity(0.18)))
                for r in layout.braids() { g.braid(r) }
                if layout.hem >= 3 {
                    let band = CGRect(x:0,y:size.height-layout.hem,width:size.width,height:layout.hem)
                    g.cuff(band)
                }
                for r in slots { g.plain(r) }
                g.stroke(Path(roundedRect:bounds,cornerRadius:7),with:.color(Berry.chestnut.opacity(0.26)),lineWidth:2)
            }
            ForEach(Array(slots.enumerated()), id: \.offset) { i, r in
                let down = i < c.tiles.count ? c.pressedIndex == i :
                    (r == c.addButton ? c.pressedControl == .add :
                     r == c.settingsButton ? c.pressedControl == .settings : c.pressedControl == .pin)
                let over = i < c.tiles.count ? c.hoveredIndex == i :
                    (r == c.addButton ? c.hoveredControl == .add :
                     r == c.settingsButton ? c.hoveredControl == .settings : c.hoveredControl == .pin)
                let amount: CGFloat = down ? 1.35 : over ? 1 : 0
                Puff(amount:amount)
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
                    .animation(reduce ? nil : .spring(response:0.38,dampingFraction:0.68), value:amount)
            }
            DMAnimation(c, fps:8) { time in
                Canvas { g, size in
                    let path = Strand.path(layout,time:time)
                    g.thread(path)
                }
                .frame(width:c.size.width,height:layout.side ? min(24,c.size.height) : min(26,c.size.height))
            }
        }
        .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
        .clipped()
    }
}

extension GraphicsContext {
    mutating func swatch(_ image: CGImage, in r: CGRect, unit: CGFloat) {
        let block = Image(decorative:image,scale:1)
        let dx = unit*4, dy = unit*3
        var piece = self
        piece.clip(to:Path(r))
        for y in stride(from:r.minY,to:r.maxY,by:dy) {
            for x in stride(from:r.minX,to:r.maxX,by:dx) {
                piece.draw(block,in:CGRect(x:x,y:y,width:dx,height:dy))
            }
        }
    }

    mutating func braid(_ r: CGRect) {
        var g = self
        let sideways = r.width > r.height
        let w = min(r.width,r.height), h = max(r.width,r.height)
        g.translateBy(x:r.midX,y:r.midY)
        if sideways { g.rotate(by:.degrees(90)) }
        let turns = max(1,Int((h/w/2.62).rounded()))
        let pieces = (turns+3)/4
        let count = max(1,Int((CGFloat(turns)/CGFloat(pieces)).rounded()))
        let dy = h/CGFloat(pieces)
        let block = Image(decorative:Wool.cables[count-1],scale:1)
        let box = CGRect(x:-w/2,y:-h/2,width:w,height:h)
        g.clip(to:Path(roundedRect:box,cornerRadius:min(3,w/3)))
        for j in 0..<pieces {
            g.draw(block,in:CGRect(x:-w/2,y:-h/2+CGFloat(j)*dy,width:w,height:dy+0.1))
        }
    }

    mutating func cuff(_ r: CGRect) {
        let n = max(1,Int((r.width/(r.height*8.5)).rounded()))
        let width = r.width/CGFloat(n)
        for i in 0..<n {
            draw(Image(decorative:Wool.rib,scale:1),
                 in:CGRect(x:r.minX+CGFloat(i)*width,y:r.minY,width:width+0.1,height:r.height))
        }
        fill(Path(r),with:.linearGradient(Gradient(colors:[Berry.chestnut.opacity(0.35),.clear,.clear,
                                                          Berry.chestnut.opacity(0.35)]),
                 startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
    }

    mutating func plain(_ r: CGRect) {
        let radius = min(9,min(r.width,r.height)*0.23)
        let plate = Path(roundedRect:r,cornerRadius:radius)
        fill(plate,with:.linearGradient(Gradient(colors:[.white.opacity(0.58),Berry.cream.opacity(0.56),
                                                        Berry.cream.opacity(0.46)]),
                    startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
        stroke(plate,with:.color(Berry.chestnut.opacity(0.16)),lineWidth:1.25)
        stroke(Path(roundedRect:r.insetBy(dx:1,dy:1),cornerRadius:radius-1),
               with:.color(.white.opacity(0.75)),lineWidth:1.6)
    }
}
