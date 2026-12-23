import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct MemoryShardsSkin: DockSkin {
    let id = "memory-shards"
    let name = "Memory Shards"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x1e1859), secondaryText: ink(0x443978), separator: ink(0x918ab2))
    }
    func background(_ c: SkinContext) -> some View { Console(c: c) }
}

private typealias P = CGPoint
private func cut(_ r: CGRect, _ d: CGFloat) -> [P] {
    let x = r.minX, y = r.minY, a = r.maxX, b = r.maxY
    return [P(x:x+d,y:y),P(x:a-d,y:y),P(x:a,y:y+d),P(x:a,y:b-d),
            P(x:a-d,y:b),P(x:x+d,y:b),P(x:x,y:b-d),P(x:x,y:y+d)]
}
private func polygon(_ points: [P]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
private func mix(_ a:P,_ b:P,_ t:CGFloat) -> P {
    P(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)
}
private func wash(_ colors:[Int],_ a:P,_ b:P) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(ink)), startPoint:a,endPoint:b)
}
private func pearl(_ g: inout GraphicsContext, _ r:CGRect, _ radius:CGFloat, _ side:Bool, _ colors:[Int]) {
    let a = r.origin
    let b = side ? P(x:r.maxX,y:r.minY) : P(x:r.minX,y:r.maxY)
    g.fill(Path(roundedRect:r,cornerRadius:radius),with:wash(colors,a,b))
}

struct ShardGeometry {
    let body: CGRect
    let slot: CGRect
    let face: CGRect
    let depth: CGFloat
    let cutSize: CGFloat
    init(width w:CGFloat,height h:CGFloat,side:Bool,lift:CGFloat) {
        let k = min(1,min(w,h)/44)
        let travel = (side ? 5 : 5.6)*k
        let y = (side ? 2.6 : 1)*k - travel*lift
        let wide = !side && w > 1.45*h
        let end = (side ? 0.8 : wide ? -1.4 : 1.2)*k
        depth = (side ? 7.4 : 5.8)*k
        cutSize = (side ? 11 : 9)*k
        body = CGRect(x:end,y:y,width:w-2*end,height:h-(side ? 6 : 4)*k)
        let lip = (wide ? 3 : 1)*k
        slot = CGRect(x:-lip,y:h-12*k,width:w+2*lip,height:(side ? 13.6 : 15.8)*k)
        // Keep the frosted field steady while the outer cut moves.
        let inset = (side ? 4.2 : wide ? 2.1 : 3.6)*k
        let top = min(10*k,max(body.minY+depth,depth))
        let bottom = max(h-12*k,body.maxY-depth)
        face = CGRect(x:body.minX+inset,y:top,width:body.width-2*inset,height:bottom-top)
    }
}

private struct Console: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                let r = CGRect(origin:.zero,size:size)
                pearl(&g,r,12,side,[0xffffff,0xabb2ce,0xffffff,0xd7d5ed,0x8589a9])
                pearl(&g,r.insetBy(dx:3,dy:2.6),9,side,[0xffffff,0xf9f6ff,0xdce2f2,0xfffaff,0xced0e6])
                for (number,item) in [c.pinButton,c.addButton,c.settingsButton].enumerated() {
                    guard let button = item else { continue }
                    let active = c.hoveredControl == (number == 0 ? .pin : number == 1 ? .add : .settings)
                    let pushed = c.pressedControl == (number == 0 ? .pin : number == 1 ? .add : .settings)
                    let d = min(button.width,button.height)
                    let b = CGRect(x:button.midX-d/2,y:button.midY-d/2,width:d,height:d)
                    pearl(&g,b,d/2,false,active ? [0x6547d0,0x88ebff,0xa58aff] : [0x7c7ca6,0xc4c3de,0xffffff])
                    pearl(&g,b.insetBy(dx:2,dy:2),d/2-2,false,pushed ? [0xb2adf2,0xeaeaff] : [0xdedcf8,0xffffff,0xe2eaff])
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i
                let down = c.pressedIndex == i
                let instant = reduce || c.isPreview
                let lift:CGFloat = down ? -0.7 : hot ? 1 : 0
                Crystal(side:side,index:i,lift:lift,phase:down ? 0 : hot ? (instant ? 0.54 : 1) : 0)
                    .animation(instant ? nil : .easeInOut(duration:hot ? 1.15 : 0.28),value:hot)
                    .frame(width:side ? r.height:r.width,height:side ? r.width:r.height)
                    .rotationEffect(.degrees(side ? (c.edge == .left ? 90 : -90) : 0))
                    .position(x:r.midX,y:r.midY)
                    .animation(instant ? nil : .easeOut(duration:down ? 0.13 : 0.45),value:down)
            }
            if !c.isPreview && !reduce && !c.tiles.isEmpty {
                DMAnimation(c,fps:8) { t in
                    Canvas { g,_ in
                        let u = t.truncatingRemainder(dividingBy:9)/3
                        guard u < 1, !c.tiles.isEmpty else { return }
                        let i = Int(t/9) % c.tiles.count
                        guard c.tiles.indices.contains(i), i != c.hoveredIndex, i != c.pressedIndex else { return }
                        let r = c.tiles[i]
                        g.translateBy(x:r.midX,y:r.midY)
                        g.rotate(by:.degrees(side ? (c.edge == .left ? 90 : -90) : 0))
                        let w = side ? r.height:r.width, h = side ? r.width:r.height
                        g.translateBy(x:-w/2,y:-h/2)
                        let s = ShardGeometry(width:w,height:h,side:side,lift:0)
                        let p = P(x:w*(0.18+0.64*u),y:s.body.minY+s.depth*0.44)
                        g.clip(to:polygon(cut(s.body,s.cutSize)))
                        g.opacity = sin(u * .pi)
                        g.fill(Path(CGRect(x:0,y:s.body.minY,width:w,height:s.depth)),
                               with:.radialGradient(Gradient(colors:[.white,.white.opacity(0.8),.clear]),center:p,startRadius:1,endRadius:14))
                    }
                }
            }
        }
    }
}

private struct Crystal: View, Animatable {
    let side:Bool
    let index:Int
    var lift:CGFloat
    var phase:CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(lift,phase) }
        set { lift = newValue.first; phase = newValue.second }
    }
    var body: some View {
        Canvas { g,size in render(&g,CGSize(width:size.width-12,height:size.height-12)) }.padding(-6)
    }
    func render(_ context: inout GraphicsContext,_ size:CGSize) {
        var g = context
        g.translateBy(x:6,y:6)
        let w = size.width, h = size.height
        let s = ShardGeometry(width:w,height:h,side:side,lift:lift < 0 ? lift : 1-pow(1-lift,3))
        let r = s.body, a = cut(r,s.cutSize), b = cut(s.face,s.cutSize*0.54)
        let slot = s.slot
        func vertical(_ rect:CGRect,_ colors:[Int]) -> GraphicsContext.Shading {
            wash(colors,rect.origin,P(x:rect.minX,y:rect.maxY))
        }
        g.fill(polygon(cut(slot,slot.height*0.42)),with:vertical(slot,[0x9ba1c4,0x75799c,0xb5b8cf,0xffffff]))
        let well = slot.insetBy(dx:1.7,dy:1.9)
        g.fill(polygon(cut(well,well.height*0.45)),with:vertical(well,[0x888bb3,0x171638,0x444375]))
        if phase > 0 {
            let light = min(1,phase*4)
            let junction = P(x:w/2,y:well.maxY-2.6)
            g.fill(polygon(cut(well,well.height*0.45)),with:.radialGradient(Gradient(colors:[ink(0xa2ffff).opacity(light),ink(0x376cff).opacity(light),ink(0x6325ff).opacity(light*0.65),.clear]),center:junction,startRadius:0,endRadius:w*0.46))
            let contact = CGRect(x:w*0.25,y:well.maxY-3.3,width:w*0.5,height:2.1)
            g.fill(polygon(cut(contact,1)),with:wash([0x774bff,0x45eaff,0xffffff,0x45eaff,0x774bff],contact.origin,P(x:contact.maxX,y:contact.minY)))
        }
        let plate = polygon(a)
        g.fill(plate,with:vertical(r,[0xefecff,0xf8fcff,0xe6eeff]))
        for j in 0..<8 {
            let n = (j+1)%8
            let p = a[j], q = a[n], f = b[j], e = b[n]
            let facet = polygon([p,q,e,f])
            let dark = j == 4 || j == 3 || j == 6
            let colors = dark ? [0x574595,0xb79afb,0xf8fbff,0x9f94e3] : [0x9272de,0xf7ecff,0xc3cafa,0xffffff]
            g.fill(facet,with:wash(colors,mix(p,q,0.5),mix(f,e,0.5)))
            let length = hypot(p.x-q.x,p.y-q.y)
            let count = max(1,Int(length/49))
            for m in 0..<count {
                func stop(_ z:Int) -> CGFloat {
                    if z == 0 || z == count { return CGFloat(z)/CGFloat(count) }
                    return (CGFloat(z)+0.26*sin(CGFloat(z*17+j*5+index)))/CGFloat(count)
                }
                let start = stop(m), end = stop(m+1)
                let k = CGFloat((index*7+j*3+m*5)%11)/10
                let tip = mix(f,e,start+(end-start)*(0.16+0.68*k))
                let l = mix(p,q,start), right = mix(p,q,end)
                let gem = k > 0.55 ? [0x4524a4,0xbd93ff,0xffffff] : [0x5844b8,0x99d5ff,0xf9ffff]
                g.fill(polygon([l,right,tip]),with:wash(gem,l,right))
                g.fill(polygon([l,tip,mix(f,e,start)]),with:wash([0xffffff,0x8764d4],tip,l))
            }
        }
        g.stroke(plate,with:vertical(r,[0xafa3d9,0x7973af,0x554788]),lineWidth:0.8)
        g.stroke(polygon(b),with:.color(.white),lineWidth:1)
        if phase > 0 {
            g.clip(to:plate)
            g.opacity = min(1,phase*5)
            for left in [true,false] {
                let ids = left ? [5,6,7,0] : [4,3,2,1]
                for lane:CGFloat in [0.28,0.65] {
                    let pts = ids.map { mix(a[$0],b[$0],lane) }
                    var path = Path()
                    path.move(to:mix(a[4],a[5],0.5))
                    path.addLines([mix(mix(a[4],a[5],0.5),mix(b[4],b[5],0.5),lane)] + pts)
                    path.addLine(to:mix(mix(a[0],a[1],0.5),mix(b[0],b[1],0.5),lane))
                    let head = min(1,phase*1.14-(lane-0.28)*0.36)
                    let beam = path.trimmedPath(from:max(0,head-0.44),to:max(0,head))
                    g.stroke(path,with:.color(ink(0x5821eb).opacity(0.64)),lineWidth:2.6)
                    g.stroke(beam,with:.color(ink(0x20efff)),lineWidth:2.4)
                    g.stroke(beam,with:.color(.white),lineWidth:1.1)
                }
            }
        }
    }
}
