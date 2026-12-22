import DockMagicKit
import SwiftUI

struct Street {
    let size: CGSize
    let side: Bool
    let stalls: [Stall]
    let controls: [CGRect]
    let active: CGRect?
    let divider: CGRect?
    var endCanopy: CGRect?
    var mist: [Steam] = []
    var signs: [PaperSign] = []

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        let buttons = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
        let obstacles = buttons + [c.separator].compactMap { $0 }
        size = c.size
        side = vertical
        controls = buttons
        divider = c.separator
        switch c.pressedControl ?? c.hoveredControl {
        case .pin: active = c.pinButton
        case .add: active = c.addButton
        case .settings: active = c.settingsButton
        default: active = nil
        }

        var row: [Stall] = []
        for (i,r) in c.tiles.enumerated() where r.width > 0 && r.height > 0 {
            let previous = vertical ? row.last?.frame.maxY ?? 0 : 0
            let above = obstacles.filter { $0.maxY <= r.minY && $0.maxX > r.minX && $0.minX < r.maxX }
            let ceiling = max(previous, above.map(\.maxY).max() ?? 0)
            row.append(Stall(frame:r,side:vertical,index:i,hot:(c.pressedIndex ?? c.hoveredIndex) == i,
                             down:c.pressedIndex == i,clearance:max(0,r.minY-ceiling)))
        }
        stalls = row
        let bounds = CGRect(origin:.zero,size:size)
        let blocked = c.tiles + obstacles
        func canFit(_ r: CGRect) -> Bool {
            bounds.contains(r) && !blocked.contains { $0.intersects(r.insetBy(dx:0.1,dy:0.1)) }
        }
        if let first = c.addButton, let second = c.settingsButton {
            let booth = first.union(second)
            let roof = CGRect(x:booth.minX, y:booth.minY-5.8, width:booth.width,height:5.5)
            if canFit(roof) { endCanopy = roof }
        }
        for (i,stall) in row.enumerated() {
            let f = stall.frame
            if vertical {
                let left = (i % 2 == 0) == (c.edge == .right)
                let area = CGRect(x:left ? 0 : f.maxX,y:f.minY+8,
                                  width:left ? f.minX : size.width-f.maxX,height:f.height-12)
                if canFit(area) { mist.append(Steam(area:area)) }
            } else if i > 0 {
                let last = row[i-1].frame
                let area = CGRect(x:last.maxX,y:f.minY+5,width:f.minX-last.maxX,height:f.height-7)
                if area.width > 0 && canFit(area) { mist.append(Steam(area:area)) }
            }
        }
        if vertical {
            let end = [c.addButton,c.settingsButton].compactMap { $0 }.map(\.minY).min() ?? size.height
            let start = c.pinButton?.maxY ?? 0
            for (i,y) in [CGFloat.zero,end].enumerated() {
                let h = i == 0 ? start : size.height-y
                let onLeft = (c.edge == .left) == (i == 0)
                let x = onLeft ? 0 : (buttons.filter { $0.minY < y+h && $0.maxY > y }.map(\.maxX).max() ?? 0)
                let right = onLeft ? (buttons.filter { $0.minY < y+h && $0.maxY > y }.map(\.minX).min() ?? size.width) : size.width
                let space = CGRect(x:x,y:y,width:right-x,height:h)
                if h > 0 && canFit(space) { signs.append(PaperSign(space:space)) }
            }
        } else {
            let l = blocked.map(\.minX).min() ?? 0, r = blocked.map(\.maxX).max() ?? size.width
            for space in [CGRect(x:0,y:6,width:l,height:size.height-12),
                          CGRect(x:r,y:6,width:size.width-r,height:size.height-12)] where canFit(space) {
                signs.append(PaperSign(space:space))
            }
            if let d = c.separator, let b = buttons.map(\.minX).min(), b-d.maxX > 10 {
                let space = CGRect(x:d.maxX+1,y:9,width:b-d.maxX-2,height:size.height-16)
                if canFit(space) { mist.append(Steam(area:space)) }
            }
        }
    }

    func skyline(_ g: inout GraphicsContext, _ rect: CGRect) {
        let y = rect.maxY - 7
        g.wash(rect,[ink(0x070F2C),ink(0x18346B),ink(0x414480),ink(0x192E5A)])
        // Distant, overlapping houses and shutters, repeated up a vertical street.
        var x: CGFloat = 0
        var j = Int(rect.minY) % 7
        while x < rect.width {
            let w = CGFloat(18 + (j * 17) % 24)
            let h = (rect.height-7) * (0.22 + 0.042 * CGFloat((j*7)%10))
            let roof = y - h
            g.box(x,roof,w,h,ink(j%2 == 0 ? 0x101E45 : 0x172755))
            var p = Path()
            p.move(to:CGPoint(x:x-2,y:roof+1))
            p.addLine(to:CGPoint(x:x+5,y:roof-h*0.25))
            p.addLine(to:CGPoint(x:x+w-6,y:roof-h*0.25))
            p.addLine(to:CGPoint(x:x+w+2,y:roof+1))
            p.closeSubpath()
            g.fill(p,with:.color(ink(0x0C1837)))
            for k in 0..<Int((w-5)/6) {
                let color = (j+k)%4 == 1 ? gold : ink(0x6B91D4)
                g.box(x+4+CGFloat(k)*6,roof+4,3,min(7,h*0.34),color.opacity(0.32))
            }
            g.box(x,y-6,w,6,coal.opacity(0.65))
            x += w
            j += 1
        }
        g.wash(CGRect(x:0,y:y,width:rect.width,height:7),[ink(0x3C4C7B),ink(0x071633)])
        for i in 0..<Int(rect.width/15) {
            g.box(CGFloat(i*15),y+CGFloat((i*3)%5),10,1.4,(i%3 == 0 ? gold : ink(0x6DBBF6)).opacity(0.39))
        }
    }

    func drawStill(_ g: inout GraphicsContext) {
        if side {
            var start: CGFloat = 0
            for stall in stalls {
                let bottom = stall.frame.maxY
                skyline(&g,CGRect(x:0,y:start,width:size.width,height:bottom-start))
                start = bottom
            }
            if size.height > start {
                g.box(0,start,size.width,size.height-start,coal)
            }
            if size.height-start > 8 {
                skyline(&g,CGRect(x:0,y:start,width:size.width,height:size.height-start))
            }
        } else {
            skyline(&g,CGRect(origin:.zero,size:size))
        }
        for (i,s) in stalls.enumerated() {
            s.counter(&g)
            if !side { s.reflection(&g,limit:size.height) }
            else if i+1 == stalls.count { s.reflection(&g,limit:divider?.minY ?? size.height) }
            if !s.hot { s.awning(&g,0) }
            if !side && i > 0 {
                let last = stalls[i-1].cord(1,0)
                let first = s.cord(0,0)
                let link = CGRect(x:last.x,y:last.y-1,width:first.x-last.x,height:2)
                if !(divider?.intersects(link) ?? false) && !controls.contains(where: { $0.intersects(link) }) {
                    g.line(last,first,gold.opacity(0.85),1.25)
                }
            }
        }
        if let roof = endCanopy {
            let count = max(3,Int(roof.width / 16)*2+1)
            let width = roof.width / CGFloat(count)
            for i in 0..<count {
                let panel = CGRect(x:roof.minX+CGFloat(i)*width, y:roof.minY,width:width,height:roof.height)
                let color = i%2 == 0 ? ink(0xE44E56) : ink(0xFFD695)
                g.fill(Path(roundedRect:panel,cornerRadius:1.6),with:.color(color))
            }
        }
        for b in controls {
            let p = Path(roundedRect:b,cornerRadius:5)
            let lit = b == active
            g.fill(p, with:.color(lit ? ink(0x723821) : coal.opacity(0.62)))
            g.stroke(p,with:.color(gold.opacity(lit ? 1 : 0.46)),lineWidth:lit ? 2 : 1)
        }
    }

    func drawMoving(_ g: inout GraphicsContext,time:Double) {
        for steam in mist { steam.draw(&g,time) }
        for stall in stalls {
            if stall.hot { stall.awning(&g,time) }
            stall.garland(&g,time)
        }
        for sign in signs {
            var layer = g
            sign.draw(&layer,time)
        }
    }
}
