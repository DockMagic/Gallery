import DockMagicKit
import SwiftUI

struct StoveDoorSkin: DockSkin {
    let id = "stove-door"
    let name = "Stove Door"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 1, green: 0.925, blue: 0.77),
                   secondaryText: Color(red: 0.91, green: 0.81, blue: 0.67),
                   separator: .white.opacity(0.32))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, size in
                let side = c.edge != .bottom
                rangeBody(&g, size, side, c.edge == .left)
                for r in c.tiles { Door(r, side).cast(&g) }
                for (frame, hot) in [(c.addButton,c.hoveredControl == .add || c.pressedControl == .add),
                                     (c.settingsButton,c.hoveredControl == .settings || c.pressedControl == .settings),
                                     (c.pinButton,c.hoveredControl == .pin || c.pressedControl == .pin)] {
                    if let r = frame {
                        let p = Path(ellipseIn: r.insetBy(dx: -1, dy: -1))
                        shade(&g,p,hot ? [0x6b2811,0xff933c] : [0x060608,0x777674])
                        shade(&g,Path(ellipseIn: r.insetBy(dx: 0.6,dy: 0.6)),[0x3b3a39,0x121214])
                    }
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                let door = Door(c.tiles[i], c.edge != .bottom)
                if c.pressedIndex == i {
                    Canvas { g, _ in door.fire(&g, 1.35, true) }
                } else {
                    DMAnimation(c, fps: 30) { time in
                        Canvas { g, _ in
                            door.fire(&g, c.isPreview ? 1.35 : time, false)
                        }
                    }
                }
            }
        }
    }
}

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}
private func roundPath(_ r: CGRect,_ radius: CGFloat) -> Path {
    Path(roundedRect: r,cornerRadius: radius)
}
private func shade(_ g: inout GraphicsContext,_ p: Path,_ colors: [Int],_ across: Bool = false) {
    let r = p.boundingRect
    g.fill(p,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:r.origin,
        endPoint: CGPoint(x: across ? r.maxX : r.minX,y: across ? r.minY : r.maxY)))
}

private let grit: CGImage? = {
    var seed: UInt64 = 315
    var bytes = [UInt8]()
    for _ in 0..<(512*512) {
        seed = seed &* 6364136223846793005 &+ 1
        let value = UInt8(seed >> 56)
        let white = value > 168
        let alpha = white ? (value-168)/2 : (168-value)/2
        let shade: UInt8 = white ? alpha : 0
        bytes.append(contentsOf:[shade,shade,shade,alpha])
    }
    guard let data = CGDataProvider(data:Data(bytes) as CFData) else { return nil }
    return CGImage(width:512,height:512,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:2048,
        space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
        provider:data,decode:nil,shouldInterpolate:false,intent:.defaultIntent)
}()

private func sand(_ g: inout GraphicsContext,_ p: Path) {
    guard let grit else { return }
    var layer = g
    layer.clip(to:p)
    let r = p.boundingRect
    let grain = Image(decorative:grit,scale:1).interpolation(.none)
    for x in stride(from:r.minX-abs(sin(r.midX))*56,to:r.maxX,by:369) {
        layer.draw(grain,in:CGRect(x:x,y:r.minY,width:369,height:369))
    }
}

private func rangeBody(_ g: inout GraphicsContext,_ size: CGSize,_ side: Bool,_ left: Bool) {
    if side {
        g.translateBy(x:left ? size.width : 0,y:0)
        g.scaleBy(x:left ? -1 : 1,y:1)
        g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
    }
    let w = side ? size.height : size.width
    let h = side ? size.width : size.height
    let body = roundPath(CGRect(x:1.6,y:0,width:w-3.2,height:h-1),5)
    shade(&g,body,[0x757575,0x393a3b,0x272729,0x434345,0x161618])
    sand(&g,body)
    let lip = roundPath(CGRect(x:0,y:h-3.4,width:w,height:3.4),1.5)
    shade(&g,lip,[0x111113,0x888683,0x454546,0x09090b])
    // Paired volutes cast into the rails
    for lower in [false,true] {
        let n = max(1,Int((w-10)/36))
        let pitch = (w-10)/CGFloat(n)
        var curls = Path()
        for i in 0..<n {
            let x = 5+(CGFloat(i)+0.5)*pitch
            for sign: CGFloat in [-1,1] {
                func point(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
                    CGPoint(x:x+sign*a*pitch/36,y:lower ? h-2.4-b*0.79 : b+0.75)
                }
                let height = 4.5+sin(CGFloat(i)*3.9)*0.55
                curls.move(to:point(0,1))
                curls.addCurve(to:point(16,2.6),control1:point(5,1),control2:point(14,height+3))
                curls.addCurve(to:point(11.6,3.25),control1:point(17,0),control2:point(9,0.1))
            }
        }
        emboss(&g,curls)
    }
    for end in [false,true] {
        let reach: CGFloat = side ? 10 : (end ? 7.5 : 5.5)
        var scroll = Path()
        for sign: CGFloat in [-1,1] {
            func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                let u = 2.7 + x*reach
                return CGPoint(x:end ? w-u : u,y:h/2+sign*y*h)
            }
            scroll.move(to:point(0.22,0))
            scroll.addCurve(to:point(0.46,0.33),control1:point(0.12,0.13),control2:point(1.32,0.27))
            scroll.addCurve(to:point(0.39,0.24),control1:point(-0.08,0.37),control2:point(-0.12,0.22))
        }
        emboss(&g,scroll)
    }
    if side {
        g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
        g.scaleBy(x:left ? -1 : 1,y:1)
        g.translateBy(x:left ? -size.width : 0,y:0)
    }
}
private func emboss(_ g: inout GraphicsContext,_ path: Path) {
    for (dy,color) in [(0.8,0x101012),(-0.45,0x838280),(0,0x484849)] {
        g.stroke(path.offsetBy(dx:0,dy:dy),with:.color(ink(color)),style:StrokeStyle(lineWidth:1.45,lineCap:.round))
    }
}

struct Door {
    let face: CGRect
    let side: Bool
    let rim: CGRect
    let slots: [CGRect]
    let hinges: [CGRect]
    init(_ r: CGRect,_ vertical: Bool) {
        face = r
        side = vertical
        let wide = !vertical && r.width > r.height*1.45
        let frame = r.insetBy(dx:vertical ? 0.5 : -2.2,dy:vertical ? -0.45 : (wide ? 2.55 : -0.85))
        rim = frame
        let a = min(1.28,min(r.height,r.width)/40)
        let compact = vertical && r.height < r.width*0.88
        let depth = vertical ? (compact ? 2.35 : 3.4*a) : (wide ? 3.55 : 2.65)*a
        let y = vertical ? (compact ? 1.82 : 2.7*a) : (wide ? min(3.04,2.75*a) : 2.08*a)
        let x = wide ? 1.55 : (vertical ? 4.05 : 2.95)*a
        var vents = [CGRect]()
        func row(_ start: CGFloat,_ length: CGFloat,_ cross: CGFloat,_ thickness: CGFloat,_ horizontal: Bool) {
            let n = max(1,Int((length/(12*a)).rounded()))
            let step = length/CGFloat(n)
            for i in 0..<n {
                let pos = start+step*(CGFloat(i)+0.5)
                let l = step*0.72
                vents.append(horizontal ?
                    CGRect(x:pos-l/2,y:cross-thickness/2,width:l,height:thickness) :
                    CGRect(x:cross-thickness/2,y:pos-l/2,width:thickness,height:l))
            }
        }
        for cy in [frame.minY+y,frame.maxY-y] {
            row(frame.minX+6*a,frame.width-12*a,cy,depth,true)
        }
        let t: CGFloat = wide ? 2.55 : 3.05*a
        row(frame.minY+6*a,frame.height-12*a,frame.maxX-x,t,false)
        let opening = max(6*a,frame.height-29*a)
        row(frame.midY-opening/2,opening,frame.minX+x,t,false)
        slots = vents
        let barrel = vertical ? 6*a : min(4.65,5.25*a)
        hinges = [frame.minY+5.3*a,frame.maxY-14.3*a].map {
            CGRect(x:frame.minX-(vertical ? 2.7 : 1.65),y:$0,width:barrel,height:9*a)
        }
    }

    func cast(_ g: inout GraphicsContext) {
        let p = roundPath(rim,6)
        g.stroke(p,with:.color(.black),lineWidth:1.55)
        shade(&g,p,[0x9b9994,0x49494a,0x353537,0x4b4b4d,0x141416])
        shade(&g,roundPath(rim.insetBy(dx:1,dy:1),5),[0x545455,0x28282a,0x39393a])
        sand(&g,p)
        let dx: CGFloat = side ? 7.7 : (face.width > face.height*1.45 ? 3 : 5)
        let dy: CGFloat = side ? (face.height < face.width*0.88 ? 3.15 : 6) : (face.width > face.height*1.45 ? 5.15 : 3.8)
        let inner = rim.insetBy(dx:dx,dy:dy)
        shade(&g,roundPath(inner,4),[0x050506,0x585758])
        g.fill(roundPath(inner.insetBy(dx:0.85,dy:0.85),3.4),with:.color(ink(0x101011)))
        for v in slots {
            let cut = roundPath(v,1.5)
            g.fill(cut.offsetBy(dx:0,dy:0.8),with:.color(ink(0x85817b)))
            g.fill(cut,with:.color(ink(0x040404)))
        }
        for b in hinges {
            let hinge = roundPath(b,1.35)
            g.stroke(hinge,with:.color(.black),lineWidth:1.65)
            shade(&g,hinge,[0x242424,0xd1c6b5,0x827f79,0x303032,0x0e0e0f],true)
            for f in [0.22,0.78] {
                let band = CGRect(x:b.minX,y:b.minY+f*b.height-0.65,width:b.width,height:1.3)
                shade(&g,Path(band),[0x060608,0x181818,0x979691])
            }
        }
    }

    func fire(_ g: inout GraphicsContext,_ time: Double,_ down: Bool) {
        var spill = g
        let safeX: CGFloat = side ? 8 : (face.width > face.height*1.45 ? 1.1 : 4)
        let safeY: CGFloat = side ? (face.height < face.width*0.88 ? 3.6 : 6.5) : (face.width > face.height*1.45 ? 8 : 4)
        spill.clip(to:roundPath(face.insetBy(dx:safeX,dy:safeY),3),options:.inverse)
        for v in slots {
            let d = hypot(v.midX-face.midX,v.midY-face.midY)
            let phase: Double = Double(d)*0.18 + Double(v.midY)*0.085
            let wave: Double = 0.5+0.32*sin(3*time-phase)+0.18*sin(5.1*time+phase*1.3)
            let heat = down ? 1.0 : wave
            let center = CGPoint(x:v.midX,y:v.midY)
            var glow = spill
            glow.translateBy(x:center.x,y:center.y)
            glow.scaleBy(x:v.width>v.height ? 1.55 : 0.94,y:v.height>v.width ? 1.55 : 0.94)
            let radius: CGFloat = 3.1+heat*3.4
            let box = CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)
            glow.fill(Path(box),with:.radialGradient(Gradient(colors:[ink(0xff7014).opacity(0.88),ink(0xff4400).opacity(0)]),center:.zero,startRadius:0,endRadius:radius))
            let shift = down ? 0 : 0.39*sin(time*3.4+phase)
            let peak = CGPoint(x:center.x+v.width*shift,y:center.y+v.height*shift)
            let hot = Color(red:1,green:0.37+heat*0.55,blue:0.07+heat*0.34)
            g.fill(roundPath(v,1.5),with:.radialGradient(Gradient(colors:[hot,ink(down ? 0xff9517 : 0xff6506),ink(0xc83103)]),center:peak,startRadius:down ? 1.8 : 0,endRadius:3.5+heat*4))
        }
    }
}
