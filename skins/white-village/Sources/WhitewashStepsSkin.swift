import DockMagicKit
import SwiftUI

func paint(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct WhitewashStepsSkin: DockSkin {
    let id = "whitewash-steps"
    let name = "Whitewash Steps"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: paint(0x337ac9).opacity(0.12),
                   text: paint(0x082450), secondaryText: paint(0x193964), separator: paint(0x4879a5))
    }
    func background(_ c: SkinContext) -> some View { Village(c: c) }
}

struct Village: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    static func sway(_ t: Double) -> CGFloat {
        0.8*sin(t*1.19) + 0.28*sin(t*2.32)
    }
    static func fit(_ box: CGRect, _ w: CGFloat, _ h: CGFloat) -> CGFloat {
        max(0,min(box.width/w,box.height/h))
    }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g,s in
                landscape(&g,s)
                for (r,key) in [(c.pinButton,SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
                    if let r, c.hoveredControl == key || c.pressedControl == key { plaster(&g,r,c.hoveredControl == key,c.pressedControl == key) }
                }
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    plaster(&g,c.tiles[i],true,c.pressedIndex == i)
                }
                details(&g,s)
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,s in
                    let drift = Self.sway(t)
                    let first = c.tiles.first ?? c.separator ?? .zero
                    let box = side
                        ? CGRect(x:1,y:1,width:(c.pinButton?.minX ?? c.size.width*0.4)-2,height:first.minY-2)
                        : CGRect(x:1.8,y:3,width:first.minX-2.2,height:c.size.height-6)
                    guard box.size.width > 0, box.size.height > 0 else { return }
                    if !side && first.minY >= 5 && first.width >= 32 {
                        for j in 0..<5 {
                            let d = min(7,first.minY-0.6)
                            let x = first.minX-3+CGFloat(j)*d*0.78+drift*0.45
                            let bud = CGRect(x:x,y:0.4,width:d,height:d)
                            g.fill(Path(ellipseIn:bud),with:.color(paint([0xbc0050,0xff3994,0xed006a,0xff6eb0,0x087351][j])))
                        }
                    }
                    let scale = min(1.45,Self.fit(box,side ? 21 : 9,side ? 16 : 54))
                    guard scale > 0.6 else { return }
                    g.translateBy(x:box.midX-scale*(side ? 10.5 : 4.5),y:box.minY)
                    g.scaleBy(x:scale,y:scale)
                    let blooms: [(CGFloat,CGFloat)] = side
                        ? [(5,5),(11,5),(17,6),(6,11),(13,11)]
                        : [(4.9,6),(4.1,11),(4.9,16),(4.1,21),(4.9,26),(4.1,31),(4.9,37),(4.1,44)]
                    for (i,p) in blooms.enumerated() {
                        var bud = g
                        bud.translateBy(x:p.0+drift*0.28,y:p.1+drift*0.68)
                        bud.rotate(by:.degrees((i%2 == 0 ? 24.0 : -24.0)+Double(drift)*9))
                        bud.fill(Path(ellipseIn:CGRect(x:-2.4,y:-4.6,width:4.8,height:9.2)),with:.color(paint(0x15785d)))
                        let pink = i%2 == 0 ? 0xff3188 : 0xe10064
                        for tone in [0xb80055,pink,0xff66a8] {
                            bud.fill(Path(ellipseIn:CGRect(x:-2.25,y:-3.6,width:4.5,height:5.4)),with:.color(paint(tone)))
                            bud.rotate(by:.degrees(120))
                        }
                    }
                }
            }.frame(width:min(c.size.width,54),height:min(c.size.height,86))
        }
    }

    func plaster(_ g: inout GraphicsContext,_ r:CGRect,_ hot:Bool,_ down:Bool) {
        let radius = min(10,min(r.width,r.height)*0.23)
        let path = Path(roundedRect:r,cornerRadius:radius)
        if hot || down {
            // Build a soft penumbra with nested silhouettes, strongest below the tile.
            for step in (0...9).reversed() {
                let d = CGFloat(step)*0.42
                let footprint = r.insetBy(dx:-d,dy:-d).offsetBy(dx:0,dy:down ? 0.4 : 1.25)
                let shadow = Path(roundedRect:footprint,cornerRadius:radius+d)
                g.fill(shadow,with:.color(paint(0x0045bb).opacity(0.26-Double(step)*0.024)))
            }
            g.fill(path,with:.color(paint(0x1760bc)))
        }
        let face = hot || down ? r.insetBy(dx:1,dy:1.3).offsetBy(dx:0,dy:down ? 0 : -1.25) : r
        let front = Path(roundedRect:face,cornerRadius:radius)
        g.fill(front,with:.linearGradient(Gradient(colors:[
            Color.white,
            paint(down ? 0xc5e1ff : 0xfffcf3)
        ]),startPoint:face.origin,endPoint:CGPoint(x:face.midX,y:face.maxY)))
        g.stroke(front,with:.color(.white.opacity(0.82)),lineWidth:0.85)
    }

    func landscape(_ g: inout GraphicsContext,_ s:CGSize) {
        let w = s.width, h = s.height
        guard w > 0, h > 0 else { return }
        func block(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ radius:CGFloat,_ light:Int,_ dark:Int) {
            guard a>0,b>0 else { return }
            let rect = CGRect(x:x,y:y,width:a,height:b)
            g.fill(Path(roundedRect:rect,cornerRadius:radius),with:.linearGradient(
                Gradient(colors:[paint(light),paint(dark)]),startPoint:rect.origin,endPoint:CGPoint(x:x+a,y:y+b*0.45)))
        }
        func sea(_ x:CGFloat,_ y:CGFloat) {
            let water = CGRect(x:x,y:y,width:w-x,height:h-y)
            guard water.width > 0, water.height > 0 else { return }
            g.fill(Path(water),with:.linearGradient(Gradient(colors:[paint(0x00469d),paint(0x0083ca),paint(0x003784)]),
                startPoint:water.origin,endPoint:CGPoint(x:x,y:h)))
            block(x,y-1,w-x,1,0,0xffffff,0xeaffff)
            for i in 0..<Int(water.width/12)+1 {
                let a = w-12*CGFloat(i)
                if a-11 < x { break }
                block(a-10,y+water.height*0.22,7,0.95,0.45,0x79daff,0xffffff)
                block(a-7,y+water.height*0.56,5,1,0.5,0x32b8ec,0x94ebff)
                if water.height > 12 { block(a-11,y+water.height*0.8,6,1,0.5,0xc4f1ff,0x46b9f8) }
            }
        }
        // The walls themselves form the reading surface.
        func sky(_ y:CGFloat,_ depth:CGFloat) {
            let rect = CGRect(x:0,y:y,width:w,height:depth)
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[paint(0x1487db),paint(0x56b8f3),paint(0xa6e3ff)]),
                startPoint:rect.origin,endPoint:CGPoint(x:0,y:y+depth)))
        }
        func wall(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat) {
            guard width > 0 && height > 0 else { return }
            let face = Path(roundedRect:CGRect(x:x,y:y,width:width,height:height),cornerRadius:4)
            let tones = Gradient(stops:[
                .init(color:paint(0xf5faff),location:0),
                .init(color:paint(0xfffefa),location:0.36),
                .init(color:paint(0xf7faff),location:0.80),
                .init(color:paint(0xc4ddf4),location:0.94),
                .init(color:paint(0x9abfe1),location:1)])
            g.fill(face,with:.linearGradient(tones,startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x+width,y:y)))
        }
        block(0,0,w,h,0,0x6fc6fb,0xabe6ff)
        sky(0,side ? w*0.35 : h*0.31)
        let tiles = c.tiles.sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
        let divider = c.separator
        if side {
            let top = tiles.first?.minY ?? divider?.minY ?? h*0.4
            let end = divider?.maxY ?? tiles.last?.maxY ?? h*0.6
            let pinLeft = c.pinButton?.minX ?? w*0.4
            block(pinLeft-2,2,w-pinLeft+3,top,4,0xffffff,0xe1edf5)
            block(-2,top*0.57,w+4,end-top*0.57+1,4,0xffffff,0xe1edf7)
            for (i,r) in tiles.enumerated() {
                let y = i == 0 ? r.minY : tiles[i-1].maxY
                let high = min(w*0.22,r.height*0.28)
                let a = [0.34,0.61,0.45][i%3]*w
                if i > 0 { sky(y,high) }
                let left = i%2 == 0 ? high*0.2 : high*0.76
                let right = i%2 == 0 ? high*0.84 : high*0.22
                wall(-3,y+left,a+4,high*1.35)
                wall(a,y+right,w-a+6,high*1.35)
                block(-4,y+high*1.16,w+8,r.maxY-y-high*1.16+4,5,0xffffff,0xe7f1fc)
            }
            let bottom = max(c.addButton?.maxY ?? end,c.settingsButton?.maxY ?? end)
            sea(0,max(end+2,bottom-5))
            let left = min(c.addButton?.minX ?? w,c.settingsButton?.minX ?? w)
            let right = max(c.addButton?.maxX ?? left,c.settingsButton?.maxX ?? left)
            block(left-1,end+1,right-left+2,bottom-end,4,0xfffefa,0xdbeaf8)
        } else {
            let start = divider?.maxX ?? tiles.last?.maxX ?? w*0.7
            sea(start,h*0.53)
            let coast = max(c.settingsButton?.maxX ?? start,c.addButton?.maxX ?? start)
            if w-coast > 10 {
                let y = h*0.53-1
                var land = Path()
                land.move(to:CGPoint(x:w,y:y-h*0.09))
                land.addLine(to:CGPoint(x:w-(w-coast)*0.32,y:y-h*0.078))
                land.addLine(to:CGPoint(x:w-(w-coast)*0.78,y:y))
                land.addLine(to:CGPoint(x:w,y:y))
                land.closeSubpath()
                g.fill(land,with:.color(paint(0x629cc9)))
            }
            var x:CGFloat = -4
            var i = 0
            while x < start {
                let a = max(12,h * [0.82,1.21,0.62,1.04,0.72][i%5])
                let y = h * [0.055,0.255,0.12,0.31,0.18,0.04][i%6]
                let width = min(start+1-x,a+0.8)
                wall(x,y,width,h)
                i += 1
                x += a
            }
            let button = min(c.settingsButton?.minX ?? w,c.addButton?.minX ?? w)
            let edge = max(c.settingsButton?.maxX ?? button,c.addButton?.maxX ?? button)
            block(button-1,2,edge-button+2,h+3,5,0xfffefa,0xd4e7f7)
            block(start-2,h*0.45,button-start+6,h,4,0xffffff,0xe2effa)
        }
    }

    func details(_ g: inout GraphicsContext,_ s:CGSize) {
        func door(_ x:CGFloat,_ base:CGFloat,_ width:CGFloat) {
            func arch(_ inset:CGFloat,_ top:Int,_ foot:Int) {
                let a = width-2*inset
                let y = base-width*1.48+inset
                var p = Path()
                p.move(to:CGPoint(x:x+inset,y:base))
                p.addLine(to:CGPoint(x:x+inset,y:y+a/2))
                p.addArc(center:CGPoint(x:x+width/2,y:y+a/2),radius:a/2,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
                p.addLine(to:CGPoint(x:x+width-inset,y:base))
                p.closeSubpath()
                g.fill(p,with:.linearGradient(Gradient(colors:[paint(top),paint(foot)]),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x+width,y:base)))
            }
            arch(0,0x759ece,0xbcd8f4)
            arch(width*0.13,0x002175,0x0064f8)
            g.fill(Path(CGRect(x:x,y:base,width:width,height:width*0.17)),with:.color(paint(0x759ac0)))
        }
        func dome(_ mid:CGFloat,_ base:CGFloat,_ radius:CGFloat) {
            guard radius >= 3 else { return }
            var p = Path()
            p.addArc(center:CGPoint(x:mid,y:base),radius:radius,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
            p.closeSubpath()
            g.fill(p,with:.linearGradient(Gradient(colors:[paint(0x238fff),paint(0x0047da),paint(0x00257e)]),startPoint:CGPoint(x:mid-radius,y:base-radius),endPoint:CGPoint(x:mid+radius,y:base)))
        }
        func domeInSideGap(_ roof:inout GraphicsContext,_ radius:CGFloat) {
            var p = Path()
            p.addArc(center:.zero,radius:radius,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
            p.closeSubpath()
            roof.fill(p,with:.linearGradient(Gradient(colors:[paint(0x0064f0),paint(0x001875)]),startPoint:CGPoint(x:-radius,y:0),endPoint:CGPoint(x:radius,y:0)))
            let foot = CGRect(x:-radius,y:0,width:2*radius,height:radius*1.75)
            roof.fill(Path(foot),with:.linearGradient(Gradient(colors:[.white,paint(0xdcebf9),paint(0x9dc1e8)]),startPoint:foot.origin,endPoint:CGPoint(x:radius,y:0)))
        }
        func chapel(_ box:CGRect) {
            guard box.size.width > 0, box.size.height > 0 else { return }
            let k = Self.fit(box,16,22)
            guard k >= 0.5 else { return }
            let x = box.midX-8*k, y = box.maxY-22*k
            let cap = CGRect(x:x+0.5*k,y:y,width:15*k,height:15*k)
            g.fill(Path(ellipseIn:cap),with:.linearGradient(Gradient(colors:[paint(0x2a9cff),paint(0x0046d7),paint(0x002c8e)]),startPoint:cap.origin,endPoint:CGPoint(x:cap.maxX,y:cap.midY)))
            let wall = CGRect(x:x,y:y+7.5*k,width:16*k,height:14.5*k)
            g.fill(Path(roundedRect:wall,cornerRadius:1.5*k),with:.linearGradient(Gradient(colors:[.white,paint(0xfafcff),paint(0xc1d9ec)]),startPoint:wall.origin,endPoint:CGPoint(x:wall.maxX,y:wall.minY)))
            door(x+4.5*k,wall.maxY-1.4*k,7*k)
        }
        let w = s.width, h = s.height
        if side {
            for i in c.tiles.indices where i > 0 {
                let upper = c.tiles[i-1].maxY
                let lower = c.tiles[i].minY
                let mid = w*(i%2 == 0 ? 0.79 : 0.18)
                let radius = min(lower-upper-0.3,w*0.12)
                if radius >= 3 {
                    var roof = g
                    roof.translateBy(x:mid,y:lower-0.15)
                    roof.scaleBy(x:1.48,y:1)
                    domeInSideGap(&roof,radius)
                }
            }
            let pin = c.pinButton?.maxX ?? w*0.6
            let top = c.tiles.first?.minY ?? c.separator?.minY ?? 0
            chapel(CGRect(x:pin+1,y:1,width:w-pin-3,height:top-2))
            let end = c.separator?.maxY ?? c.tiles.last?.maxY ?? h
            let left = min(c.addButton?.minX ?? w,c.settingsButton?.minX ?? w)
            chapel(CGRect(x:1,y:end+1,width:left-1.5,height:h-end-8))
        } else {
            let end = c.separator?.minX ?? c.tiles.last?.maxX ?? 0
            let start = c.separator?.maxX ?? end
            let button = min(c.settingsButton?.minX ?? w,c.addButton?.minX ?? w)
            chapel(CGRect(x:start+0.5,y:2,width:button-start-1,height:min(32,h-5)))
            for (i,r) in c.tiles.enumerated() {
                let next = i+1 < c.tiles.count ? c.tiles[i+1].minX : end
                let gap = next-r.maxX
                if gap >= 6 && gap < max(12,h*0.23) && (i%2 == 1 || i == 2) {
                    let rad = min(gap*0.49,h*0.13)
                    let mid = r.maxX+gap/2
                    let base = rad+h*0.085
                    dome(mid,base,rad)
                    g.fill(Path(CGRect(x:mid-rad,y:base,width:rad*2,height:h*0.32)),with:.linearGradient(Gradient(colors:[.white,paint(0xc2def6)]),startPoint:CGPoint(x:mid,y:base),endPoint:CGPoint(x:mid+rad,y:base)))
                }
                if gap >= max(12,h*0.23) {
                    chapel(CGRect(x:r.maxX+0.3,y:2,width:gap-0.6,height:min(gap*1.38,h*0.7)))
                } else if gap >= 5.5 && (i%2 == 0 || next == end) {
                    let a = min(gap-0.3,h*0.21)
                    door(r.maxX+(gap-a)/2,h*0.9,a)
                }
            }
        }
    }
}
