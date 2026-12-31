import DockMagicKit
import SwiftUI

struct OldTownPavingSkin: DockSkin {
    let id = "old-town-paving"
    let name = "Old Town Paving"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: sand(0x302518), secondaryText: sand(0x60482D), separator: sand(0x785839))
    }
    func background(_ c: SkinContext) -> some View {
        let street = Street(c)
        return ZStack(alignment:.topLeading) {
            Canvas { g, s in
                let bed = CGRect(origin:.zero,size:s).insetBy(dx:2.65,dy:2.65)
                g.fill(Path(roundedRect:bed,cornerRadius:6),with:.color(sand(0x71533B)))
                if let grain = LimestoneGrain.tile {
                    g.fill(Path(roundedRect:bed,cornerRadius:6),with:.tiledImage(grain,scale:0.74))
                }
                for stone in street.setts { stone.draw(in:&g) }
                for (control,stone) in street.buttons {
                    stone.draw(in:&g)
                    if c.hoveredControl == control || c.pressedControl == control {
                        var rim = polygon(stone.foot)
                        rim.addPath(polygon(stone.face))
                        let depth = c.pressedControl == control
                        g.fill(rim,with:.color(sand(depth ? 0x35474F : 0x58574C).opacity(0.54)),style:FillStyle(eoFill:true))
                    }
                }
                for slab in street.slabs { slab.draw(in:&g) }
            }
            let banks = street.setts + street.slabs + street.buttons.map { $0.1 }
            ForEach(street.slabs.indices, id: \.self) { i in
                Joint(c:c,stone:street.slabs[i],index:i,banks:banks)
                    .id(street.slabs[i].layoutID)
            }
        }
    }
}

struct Street {
    var setts = [Stone]()
    var slabs = [Stone]()
    var buttons = [(SkinControl, Stone)]()

    // The two stones share only the spare space outside their tile slots.
    // A shallow gauge gets first claim on the extra shoulder.
    static func shoulders(gap: CGFloat, before: CGFloat, after: CGFloat) -> (CGFloat,CGFloat) {
        let spare = max(0,gap-3.15)
        let ratio = min(1,max(0,0.5+(after-before)/17))
        let first = min(2.35,spare*ratio)
        return (first,min(2.35,spare-first))
    }

    init(_ c: SkinContext) {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let breadth = side ? c.size.width : c.size.height
        let band = min(14,max(6,breadth * (side ? 0.108 : 0.136)))
        func uv(_ rect: CGRect) -> CGRect {
            side ? CGRect(x:rect.minY,y:rect.minX,width:rect.height,height:rect.width) : rect
        }
        func rect(_ a: CGFloat,_ b: CGFloat,_ lo: CGFloat,_ hi: CGFloat) -> CGRect {
            uv(CGRect(x:a,y:lo,width:b-a,height:hi-lo))
        }
        var stones = [Stone]()
        var q = Quarry(seed: side ? 223 : 485)
        func block(_ a: CGFloat,_ b: CGFloat,_ lo: CGFloat,_ hi: CGFloat) {
            guard b-a > 3, hi-lo > 3 else { return }
            let box = rect(a+0.7,b-0.7,lo+0.64,hi-0.64)
            stones.append(Stone(box,seed:stones.count+326,courseSide:a < 2 || b > length-3 ? nil : side))
        }
        func course(_ start: CGFloat,_ end: CGFloat,_ lo: CGFloat,_ hi: CGFloat, _ across: Bool = false) {
            let n = max(1,Int(((end-start) / min(34,max(20,(hi-lo)*2.22))).rounded()))
            var a = start
            for i in 1...n {
                let t = CGFloat(i) + (i == n ? 0 : q.signed()*0.37)
                let b = start+(end-start)*t/CGFloat(n)
                let l = lo + (lo < 1 ? 0.74 + q.signed()*0.73 : 0)
                let h = hi - (hi >= breadth-1 ? 0.74 + q.signed()*0.73 : 0)
                if across { block(l,h,a,b) } else { block(a,b,l,h) }
                a = b
            }
        }
        let tiles = c.tiles.map(uv)
        let controls = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }.map(uv)
        let pinEnd = c.pinButton.map { uv($0).maxX+2 } ?? 0
        let start = side ? max(0,tiles.first.map { $0.minX-3.15 } ?? pinEnd) : 0
        let last = min(length,tiles.last.map { $0.maxX+(side ? 3.15 : 2) } ?? start)
        let cap = side ? (c.addButton == nil ? length : last) : max(last,controls.first.map { $0.minX-6 } ?? length)
        course(start,cap,0,band-0.36)
        course(start,cap,breadth-band+0.36,breadth)
        var x = start
        for (i,r) in tiles.enumerated() {
            var leading: CGFloat = side ? 0.65 : 1.05
            var trailing = leading
            if side && i > 0 {
                let prev = tiles[i-1]
                leading = Self.shoulders(gap:r.minX-prev.maxX,before:prev.width,after:r.width).1
            }
            if side && i+1 < tiles.count {
                let next = tiles[i+1]
                trailing = Self.shoulders(gap:next.minX-r.maxX,before:r.width,after:next.width).0
            }
            let a = r.minX-leading, b = r.maxX+trailing
            if a-x >= 5 {
                course(band-0.35,breadth-band+0.35,x,a,true)
            }
            let bounds = rect(a,b,band+0.4,breadth-band-0.4)
            slabs.append(Stone(bounds,seed:73+i*37,flag:true,narrowX:!side,narrowY:side))
            x = b
        }
        if tiles.isEmpty && cap > start {
            course(start,cap,band,breadth-band)
        } else if cap-x >= 5 {
            course(band,breadth-band,x,cap,true)
        }
        // Set the controls into the paving using their measured bounds.
        if side {
            if let pin = c.pinButton.map(uv) {
                let left = pin.minY-5, right = pin.maxY+5
                block(0.7,start,0.6,left)
                block(0.7,start,right,breadth-0.6)
                buttons.append((.pin,Stone(rect(1.4,start-0.65,left+0.65,right-0.65),seed:311,button:true)))
            }
            let pair = [c.addButton,c.settingsButton].compactMap { $0 }.map(uv).sorted { $0.midY < $1.midY }
            if let a = pair.first, let b = pair.last {
                let top = max(cap,a.minX-3)
                if top-cap > 4 {
                    let rows = max(1,Int((top-cap)/18))
                    let step = (top-cap)/CGFloat(rows)
                    for j in 0..<rows {
                        course(0.6,breadth-0.6,cap+CGFloat(j)*step,cap+CGFloat(j+1)*step,true)
                    }
                }
                let l = a.minY-4, h = b.maxY+4
                block(top,length-1,0.5,l)
                block(top,length-1,h,breadth-0.5)
                let split = (a.midY+b.midY)/2
                for p in pair {
                    let lo = p == a ? l : split
                    let hi = p == b ? h : split
                    buttons.append((p == uv(c.addButton ?? .zero) ? .add : .settings,Stone(rect(top+0.7,length-1.9,lo+0.7,hi-0.7),seed:153+buttons.count,button:true)))
                }
            }
        } else if let a = c.addButton, let b = c.settingsButton {
            let split = (a.midY+b.midY)/2
            let end = min(length,a.maxX+6)
            course(0.5,breadth-0.5,end,length-0.75,true)
            buttons.append((.add,Stone(rect(cap+0.7,end-0.7,1.6,split-0.8),seed:250,button:true)))
            buttons.append((.settings,Stone(rect(cap+0.7,end-0.7,split+0.8,breadth-1.9),seed:72,button:true)))
        }
        setts = stones
    }
}
