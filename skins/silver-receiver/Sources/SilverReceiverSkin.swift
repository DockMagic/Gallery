import DockMagicKit
import SwiftUI

struct SilverReceiverSkin: DockSkin {
    let id = "silver-receiver"
    let name = "Silver Receiver"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .black,
                   secondaryText: Color(white: 0.19), separator: Color(white: 0.17))
    }
    func background(_ c: SkinContext) -> some View { Receiver(c: c) }
}

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}
private func box(_ r: CGRect, _ radius: CGFloat = 0) -> Path {
    Path(roundedRect: r, cornerRadius: radius)
}
private func shade(_ g: inout GraphicsContext, _ r: CGRect, _ radius: CGFloat, _ values: [Int], across: Bool = false) {
    g.fill(box(r,radius), with: .linearGradient(Gradient(colors: values.map(ink)),
        startPoint: r.origin, endPoint: across ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)))
}
private func rim(_ g: inout GraphicsContext, _ r: CGRect, _ radius: CGFloat, _ color: Color, _ width: CGFloat) {
    g.stroke(box(r.insetBy(dx:width/2,dy:width/2),radius),with:.color(color),lineWidth:width)
}

// Work along the chassis from the first end to the last on every edge.
struct Chassis {
    let side: Bool
    let length: CGFloat
    let depth: CGFloat
    init(_ size: CGSize, side: Bool) {
        self.side = side
        length = side ? size.height : size.width
        depth = side ? size.width : size.height
    }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    func orient(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
    }
    func plates(_ frames: [CGRect]) -> [CGRect] {
        let tiles = frames.map(local)
        var result = tiles.map { $0.insetBy(dx:side ? 3.6 : 2.6,dy:side ? 0.65 : 3.3) }
        // Split the required channel between the two plates, favouring short gauges.
        for i in tiles.indices.dropFirst() {
            let a = tiles[i-1], b = tiles[i]
            let inset = max(0,(2*reach + 3.2 - (b.minX-a.maxX))/2)
            let bias = side ? min(1.65,max(-1.65,(a.width-b.width)*0.12)) : 0
            let left = a.maxX-inset-bias
            let right = b.minX+inset-bias
            result[i-1].size.width = left-result[i-1].minX
            result[i].size.width = result[i].maxX-right
            result[i].origin.x = right
        }
        return result
    }
    var reach: CGFloat { 6.1 }
    func engraving(_ p: CGRect) -> CGRect {
        p.insetBy(dx:side ? 0.16 : 0.52,dy:side ? 0.65 : 1.8)
    }
    func radius(_ p: CGRect, _ index: Int) -> CGFloat {
        min(p.height*0.40,8.35-CGFloat(index%3)*0.18)
    }
    func intensity(_ u: CGFloat, locking: Bool) -> CGFloat {
        let surge = max(0,1-abs(u-0.69)/0.24)
        return 0.82*sqrt(max(0,u)) + (locking ? 0.30*surge*surge : 0)
    }
    // Compensate for the foreshortened knob so the visible pointer turns 90°.
    func projected(_ degrees: Double, radius: CGFloat) -> Double {
        let a = degrees * .pi / 180
        return atan2(sin(a)*reach/radius,cos(a))*180 / .pi
    }
    func angle(_ index: Int, _ end: CGFloat, _ turn: CGFloat) -> Double {
        let start = -45.0 + Double((index*13)%25)-12
        return start + 90*turn
    }
}

private struct Receiver: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let body = Chassis(c.size,side:c.edge != .bottom)
        let plates = body.plates(c.tiles)
        ZStack {
            Canvas { g,_ in
                body.orient(&g)
                body.cabinet(&g,c)
                for plate in plates { body.panel(&g,plate) }
            }
            DMAnimation(c,fps: 12) { t in
                Canvas { g,_ in
                    body.orient(&g)
                    let drift = 6*sin(t*0.34)
                    for plate in plates {
                        let p = plate.insetBy(dx:2,dy:2)
                        let x = p.midX + drift
                        g.fill(box(p,2),with:.linearGradient(Gradient(colors:[.clear,.white.opacity(0.16),.clear]),
                            startPoint:CGPoint(x:x-18,y:p.minY),endPoint:CGPoint(x:x+13,y:p.maxY)))
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let down = c.pressedIndex == i
                let hot = c.hoveredIndex == i || down
                Dial(bodyFrame:body, p:plates[i], index:i, locking:hot,
                     turn:hot ? (c.isPreview ? 0.62 : 1) : 0, push:down ? 1 : 0)
                    .animation(reduced || c.isPreview ? nil : .easeInOut(duration:hot ? 0.86 : 0.64),value:hot)
                    .animation(reduced || c.isPreview ? nil : .easeOut(duration:0.14),value:down)
            }
        }
    }
}

private extension Chassis {
    func cabinet(_ g: inout GraphicsContext,_ c: SkinContext) {
        let all = CGRect(x:0,y:0,width:length,height:depth)
        shade(&g,all,4,[0x39211c,0x89563b,0x42241c,0x301916,0x633b2c,0x945e43,0x301914])
        var seed: UInt32 = 731
        func noise() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 16)/65536
        }
        var wood = g
        wood.clip(to:box(all,4))
        // Nested curves follow each other around the figure of the veneer.
        for row in 0..<Int(depth*2) {
            let y = CGFloat(row)/2
            var vein = Path()
            var x: CGFloat = 0
            while x < length+3 {
                let wave = sin(x/28+y/7)*1.7 + sin(x/11-y/8)*0.68
                let pt = CGPoint(x:x,y:y+wave+0.28*noise())
                if x == 0 { vein.move(to:pt) } else { vein.addLine(to:pt) }
                x += 3
            }
            let hue = row%7 < 3 ? ink(0x200d0b) : ink(0xe6b480)
            wood.stroke(vein,with:.color(hue.opacity(0.12+noise()*0.35)),lineWidth:0.4+noise()*0.6)
        }
        let cheek: CGFloat = side ? 11 : 12
        for x in [0,length-cheek] {
            let block = CGRect(x:x,y:0,width:cheek,height:depth)
            var end = wood
            end.opacity = 0.78
            shade(&end,block,3,[0x211210,0xa36d4e,0x6b402e,0x45231b,0x26100e],across:true)
            for k in 1..<11 {
                var pore = Path()
                let a = x+CGFloat(k)
                pore.move(to:CGPoint(x:a,y:0))
                pore.addCurve(to:CGPoint(x:a,y:depth),control1:CGPoint(x:a-2,y:depth*0.3),control2:CGPoint(x:a+2,y:depth*0.6))
                end.stroke(pore,with:.color(.black.opacity(noise()*0.55)),lineWidth:0.7)
            }
        }
        rim(&g,all,3,.black.opacity(0.72),1)
        rim(&g,all.insetBy(dx:1,dy:1),2,.white.opacity(0.32),0.7)
        let fascia = all.insetBy(dx:cheek,dy:side ? 3.2 : 8.5)
        rim(&g,fascia.insetBy(dx:-1.5,dy:-1.5),2,ink(0x311911),1.7)
        shade(&g,fascia,1,[0xffffff,0x787774,0xbcbcb6,0x858481,0xd6d5ce,0x525352])
        for j in 0..<Int(fascia.height*2) {
            let y = fascia.minY+CGFloat(j)/2
            g.fill(Path(CGRect(x:cheek+1,y:y,width:fascia.width-2,height:0.4)),with:.color(noise()>0.5 ? .white.opacity(0.2) : .black.opacity(0.15)))
        }
        func key(_ rect: CGRect?,_ hovered: Bool,_ down: Bool) {
            guard let rect else { return }
            let r = local(rect)
            let d = min(r.width,r.height)
            let seat = CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
            let recess = seat.insetBy(dx:-1,dy:-1)
            shade(&g,recess,3,[0x161719,0x373635,0xe5e4dc])
            let cap = seat.insetBy(dx:1,dy:1)
            shade(&g,cap,2,[0xfafaf6,0x878986,0x4a4c4e,0x242627])
            let keyFace = cap.insetBy(dx:1,dy:1.4).offsetBy(dx:0,dy:down ? 0.8 : -0.65)
            shade(&g,keyFace,1.4,down ? [0x48c6cf,0x9efbff] : [0xf7f7f3,0xc7c8c6,0x9d9f9f,0xe2e2df],across:true)
            if hovered { rim(&g,recess,3,ink(0x00acbf),1.6) }
        }
        key(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        key(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
        key(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
    }

    func panel(_ g: inout GraphicsContext,_ p: CGRect) {
        // The machined return on each end folds into the two case rails.
        for edge in [p.minX,p.maxX] {
            let joint = p.insetBy(dx:0,dy:side ? -1.8 : -3.1)
            let fold = CGRect(x:edge-1.1,y:joint.minY,width:2.2,height:joint.height)
            shade(&g,fold,0.7,[0x311b0b,0xa9a39a,0x3c3530],across:true)
        }
        let lip = p.insetBy(dx:-0.8,dy:side ? -0.55 : -1.2)
        shade(&g,lip,3,[0x474642,0x252525,0x111315])
        shade(&g,p,2.6,[0xffffff,0xb5b7b8,0x777976,0x444544])
        let face = p.insetBy(dx:1,dy:1.5)
        shade(&g,face,2,[0xb7b9b9,0xf5f4ee,0xdededa,0xc4c6c6,0xeeeeeb],across:true)
        for k in 0..<Int(face.height*2) {
            let y = face.minY+CGFloat(k)*0.5
            let a = sin(CGFloat(k)*23.15+p.minX)
            g.fill(Path(CGRect(x:face.minX+1,y:y,width:face.width-2,height:0.38)),with:.color(a>0 ? .white.opacity(a*0.38) : .black.opacity(-a*0.19)))
        }
        let cut = engraving(p)
        rim(&g,cut.offsetBy(dx:0.45,dy:0.75),1.6,.white.opacity(0.9),1.3)
        rim(&g,cut,1.6,ink(0x090909),side ? 1.05 : 1.22)
    }
}

private struct Dial: View, Animatable {
    let bodyFrame: Chassis
    let p: CGRect
    let index: Int
    let locking: Bool
    var turn: CGFloat
    var push: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(turn,push) }
        set { turn = newValue.first; push = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            bodyFrame.orient(&g)
            let level = bodyFrame.intensity(turn,locking:locking)
            let radius = bodyFrame.radius(p,index)
            if level > 0 {
                for sign: CGFloat in [-1,1] {
                    let y = p.midY+sign*(p.height/2+(bodyFrame.side ? 0 : 1))
                    bloom(g,p.midX,y,p.width*0.65,bodyFrame.side ? 4.1 : 7.4,level)
                    bloom(g,p.midX+sign*p.width*0.34,y,p.width*0.29,bodyFrame.side ? 4 : 6,level*0.85)
                    bloom(g,p.midX-sign*p.width*0.38,y,p.width*0.21,bodyFrame.side ? 4 : 6,level*0.7)
                }
            }
            for end: CGFloat in [-1,1] {
                let x = end < 0 ? p.minX : p.maxX
                var dial = g
                dial.translateBy(x:x,y:p.midY)
                dial.scaleBy(x:end,y:1)
                if level > 0 {
                    bloom(dial,2,0,bodyFrame.side ? 3.4 : 5,p.height*0.7,level)
                    bloom(dial,3.5,0,bodyFrame.side ? 4.8 : 6,radius*2.25,level)
                    for sign: CGFloat in [-1,1] {
                        bloom(dial,3,sign*radius,bodyFrame.side ? 4.3 : 5.8,radius*0.98,level)
                    }
                }
                knob(&dial,radius,bodyFrame.angle(index,end,turn),level)
            }
        }
    }

    func bloom(_ base: GraphicsContext,_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ power: CGFloat) {
        var g = base
        g.translateBy(x:x,y:y)
        g.scaleBy(x:w,y:h)
        g.opacity = min(1,power)
        let colors = [ink(0x77fff1),ink(0x00d2d5),ink(0x007a99).opacity(0.88),
                      ink(0x00516b).opacity(0.46),ink(0x00394f).opacity(0)]
        g.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),
               with:.radialGradient(Gradient(colors:colors),center:.zero,startRadius:0,endRadius:1))
    }

    func knob(_ g: inout GraphicsContext,_ r: CGFloat,_ angle: Double,_ level: CGFloat) {
        func disc(_ radius: CGFloat) -> CGRect {
            CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)
        }
        let width = bodyFrame.reach
        let seat = CGRect(x:-0.35,y:-r-0.8,width:1.2,height:2*r+1.6)
        shade(&g,seat,0.5,[0x545553,0x101112,0x626461])
        g.clip(to:Path(CGRect(x:0,y:-r-1,width:width+1,height:2*r+3)))
        g.scaleBy(x:1-0.2*push,y:1-0.2*push)
        var metal = g
        metal.scaleBy(x:width/r,y:1)
        for spread: CGFloat in [0.25,0.65,1] {
            metal.fill(Path(ellipseIn:disc(r+spread).offsetBy(dx:-spread,dy:1)),with:.color(.black.opacity(0.23)))
        }
        shade(&metal,disc(r),r,[0xf4f5ef,0x979b9c,0x616668,0x272b30])
        var knurl = metal
        knurl.clip(to:Path(ellipseIn:disc(r-0.15)))
        knurl.rotate(by:.degrees(angle))
        for _ in 0..<24 {
            knurl.fill(Path(CGRect(x:r*0.66,y:-0.24,width:r*0.34,height:0.48)),with:.color(.black.opacity(0.38)))
            knurl.fill(Path(CGRect(x:r*0.66,y:0.24,width:r*0.34,height:0.38)),with:.color(.white.opacity(0.44)))
            knurl.rotate(by:.degrees(15))
        }
        rim(&metal,disc(r),r,ink(0x393d42),0.65)
        let cap = r*0.76
        let tones = [ink(0xffffff),ink(0xe8e9e7),ink(0xc3c7ca),ink(0x72777c),ink(0x3f4449)]
        metal.fill(Path(ellipseIn:disc(cap)),with:.radialGradient(Gradient(colors:tones),
               center:CGPoint(x:r*0.22,y:-r*0.29),startRadius:0,endRadius:r*1.08))
        rim(&metal,disc(cap),cap,ink(0xe4e6e7),0.55)
        if level > 0 { bloom(metal,cap,0,cap,cap*1.6,level*0.72) }
        // Draw in screen points to preserve the index thickness on shallow seats.
        let a = bodyFrame.projected(angle,radius:r)*Double.pi/180
        var pointer = Path()
        pointer.move(to:.zero)
        pointer.addLine(to:CGPoint(x:width*0.83*cos(a),y:r*0.83*sin(a)))
        g.stroke(pointer,with:.color(.black),style:StrokeStyle(lineWidth:2.05,lineCap:.round))
    }
}
