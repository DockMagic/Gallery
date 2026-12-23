import SwiftUI
import DockMagicKit

private func courses(_ g: inout GraphicsContext, _ size: CGSize, _ bottom: Bool, _ s: CGFloat) {
    let cap = (bottom ? 4.85 : 4.2)*s
    let wall = CGRect(origin:.zero,size:size)
    wash(&g, wall, [0xf7e5bc,0xffefca,0xeed3a7])
    let count = bottom ? 4 : max(2,Int((size.height-cap)/(27*s)))
    let h = (size.height-cap)/CGFloat(count)
    let stones = [0xd5964b,0xe9b55e,0xdba353,0xedc374,0xd2994a,0xe4ab58,0xc6883d]
    var rng = Quarry(452)
    for row in 0..<count {
        let heights: [CGFloat] = [0,0.16,0.5,0.83,1]
        let y = bottom ? cap+(size.height-cap)*heights[row] : cap+h*CGFloat(row)
        let rowHeight = bottom ? (size.height-cap)*(heights[row+1]-heights[row]) : h
        var x: CGFloat = 0
        while x < size.width {
            let span = bottom ? rng.pick(36,76)*s : size.width*rng.pick(0.53,0.73)
            var w = x == 0 && !row.isMultiple(of:2) ? span*0.52 : span
            if size.width-x-w < 14*s { w = size.width-x }
            let r = CGRect(x:x+0.8,y:y+1,width:w-1.6,height:rowHeight-1.8)
            wash(&g,r,[0x8c5425,0x70411f],0.85)
            let face = r.insetBy(dx:0.65,dy:0.85).offsetBy(dx:-0.36,dy:-0.52)
            let tone = stones[Int(rng.pick(0,CGFloat(stones.count)))]
            wash(&g,face,[0xffdb8f,tone,tone,0xa36b2c],0.65)
            g.fill(Path(CGRect(x:r.minX+1,y:r.minY+0.45,width:max(0,r.width-2),height:0.9)),
                   with:.color(sand(0xffecb0)))
            x += w
        }
    }
    texture(g,wall,0.68)
    // Long oversailing stones, with a dark soffit and a narrow sunlit crown.
    wash(&g,CGRect(x:0,y:cap,width:size.width,height:cap*0.48),[0x653313,0xaf6b2b])
    var x: CGFloat = 0
    while x < size.width {
        var w = min(size.width-x, rng.pick(88,156)*s)
        if size.width-x-w < 24*s { w = size.width-x }
        let top = CGRect(x:x,y:0,width:w-1.2,height:cap)
        wash(&g,top,[0xffefb1,0xffdd8f,0xe9b35b,0xc57e2e],0.65)
        texture(g,top,0.38)
        x += w
    }
}

func wall(_ g: inout GraphicsContext, _ size: CGSize, _ c: SkinContext) {
    let bottom = c.edge == .bottom
    let s = max(0.25,min(1.65,(bottom ? size.height : size.width)/77))
    courses(&g,size,bottom,s)
    if let line = c.separator {
        let joint = bottom ? CGRect(x:line.midX-1.7,y:6*s,width:3.4,height:size.height-6*s) :
            CGRect(x:0,y:line.midY-1.65,width:size.width,height:3.3)
        wash(&g,joint,[0x874d23,0xffebba,0xffefcd],across:bottom)
    }

    let buttons = [c.addButton,c.settingsButton,c.pinButton]
    for (i,frame) in buttons.enumerated() {
        guard let f = frame else { continue }
        let hot = i == 0 ? c.hoveredControl == .add : (i == 1 ? c.hoveredControl == .settings : c.hoveredControl == .pin)
        let down = i == 0 ? c.pressedControl == .add : (i == 1 ? c.pressedControl == .settings : c.pressedControl == .pin)
        let pin = i == 2
        // Stretch each control's stone out into the course, leaving a level seat.
        let xPad = pin ? 9*s : (bottom ? min(13*s,size.width-f.maxX-1) : 2.0)
        let yPad = pin ? 1.0 : (bottom ? 2 : min(8*s,size.height-f.maxY-1))
        let r = f.insetBy(dx:-xPad,dy:-yPad)
        let k = min(f.height,f.width)*0.13
        g.fill(cut(r.insetBy(dx:-0.85,dy:-0.85),k),with:.color(sand(0xffebbd)))
        wash(&g,r,[0x71401b,0xac6925,0x784019],k)
        let edge = r.insetBy(dx:0.45,dy:1).offsetBy(dx:0,dy:down ? 0.8 : (hot ? -1.25 : -0.55))
        wash(&g,edge,[0xffedb0,0xf2bd5e,0xd7963f],k)
        let plate = f.insetBy(dx:0.5,dy:0.75)
        wash(&g,plate,down ? [0xe2ad60,0xffdf95] : [0xffe6a2,0xf3c473],k)
        if xPad > 5 {
            toolBand(g,from:.init(x:edge.minX+1,y:r.maxY-1),to:.init(x:edge.minX+1,y:r.minY+1),
                     width:xPad-2,seed:71+i,scale:s,light:true)
            toolBand(g,from:.init(x:edge.maxX-1,y:r.minY+1),to:.init(x:edge.maxX-1,y:r.maxY-1),
                     width:xPad-2,seed:34+i,scale:s,light:false)
        } else if yPad > 5 {
            toolBand(g,from:.init(x:r.minX+1,y:edge.minY+0.4),to:.init(x:r.maxX-1,y:edge.minY+0.4),
                     width:yPad-2,seed:53+i,scale:s,light:true)
            toolBand(g,from:.init(x:r.maxX-1,y:edge.maxY-0.3),to:.init(x:r.minX+1,y:edge.maxY-0.3),
                     width:yPad-2,seed:12+i,scale:s,light:false)
        }
        texture(g,edge,0.32,i)
    }
}
