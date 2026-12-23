import SwiftUI
import DockMagicKit

struct SolarWingsSkin: DockSkin {
    let id = "solar-wings"
    let name = "Solar Wings"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 3) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.05), text: .white,
                   secondaryText: rgb(0xcadff9), separator: rgb(0xd9eaff))
    }
    func background(_ c: SkinContext) -> some View { Wing(c: c) }
}

private func rgb(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

func wafer(_ r: CGRect, _ cut: CGFloat) -> Path {
    let d = min(cut, r.width/2, r.height/2)
    let x = r.minX, y = r.minY, u = r.maxX, v = r.maxY
    var p = Path()
    p.addLines([CGPoint(x:x+d,y:y), CGPoint(x:u-d,y:y), CGPoint(x:u,y:y+d),
                CGPoint(x:u,y:v-d), CGPoint(x:u-d,y:v), CGPoint(x:x+d,y:v),
                CGPoint(x:x,y:v-d), CGPoint(x:x,y:y+d)])
    p.closeSubpath()
    return p
}

func panelFace(_ r: CGRect, _ side: Bool) -> CGRect {
    let rail = min(side ? 6.8 : 5.25, (side ? r.width : r.height)*0.096)
    return r.insetBy(dx: side ? rail : -0.6, dy: side ? -0.3 : rail)
}

private let metal = [0x52637b,0xeef8ff,0x9bacc1,0x657891,0xfaffff,0xaabccd,0x415877].map(rgb)

private func wash(_ colors: [Color], _ r: CGRect, _ slope: CGFloat = 0.36) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors), startPoint:r.origin,
                    endPoint:CGPoint(x:r.maxX,y:r.minY+r.height*slope))
}

private func panel(_ g: inout GraphicsContext, _ pitch: CGFloat, _ r: CGRect, _ side: Bool, _ down: Bool, small: Bool = false, lit: Bool = false) {
    let face = small ? r.insetBy(dx:1,dy:1) : panelFace(r,side)
    let cut = small ? 4.0 : min(8, min(face.width,face.height)*0.2)
    let rim = small ? 1.25 : (side ? 2.35 : 2.6)
    func outline(_ spread: CGFloat) -> Path {
        wafer(face.insetBy(dx:-spread,dy:-spread),cut+spread*0.55)
    }
    g.fill(outline(rim+0.65),with:.color(rgb(0x030d21)))
    g.fill(outline(rim),with:wash(down ? [rgb(0xc86717),rgb(0xffdf88),rgb(0x81400c)] : (lit ? [rgb(0xffba49),.white,rgb(0xffba49)] : metal),face))
    g.stroke(outline(rim-0.32),with:.color(.white.opacity(down ? 0.25 : 0.75)),lineWidth:0.55)
    g.stroke(outline(0.7),with:.color(.black.opacity(0.5)),lineWidth:0.75)
    if !small {
        for j in 1...3 {
            g.stroke(outline(CGFloat(j)*0.39),with:.color(.white.opacity(0.24)),lineWidth:0.16)
        }
    }
    // Collector ribbons wrap over the lip where the cells meet the glass.
    if !small {
        let length = side ? face.height : face.width
        let n = max(1,Int((length/37).rounded()))
        for i in 0..<n {
            let start = side ? face.minY : face.minX
            let target = start + length*(CGFloat(i)+0.5)/CGFloat(n)
            let along = (floor(target/pitch)+0.5)*pitch-start
            guard along > cut+3, along < length-cut-3 else { continue }
            for far in [true,false] {
                let tab: CGRect
                if side {
                    tab = CGRect(x:far ? face.maxX : face.minX-rim-1,y:face.minY+along-3,width:rim+1,height:6)
                } else {
                    tab = CGRect(x:face.minX+along-3,y:far ? face.maxY : face.minY-rim-1,width:6,height:rim+1)
                }
                g.fill(Path(tab),with:.color(rgb(0x192f51)))
                let strip = tab.insetBy(dx:side ? 0 : 0.7,dy:side ? 0.7 : 0)
                g.fill(Path(strip),with:.linearGradient(Gradient(colors:metal),startPoint:strip.origin,endPoint:CGPoint(x:side ? strip.minX : strip.maxX,y:side ? strip.maxY : strip.minY)))
            }
        }
    }
    let colors = down ? [0x020816,0x102043] : [0x163668,0x081b41,0x061331]
    g.fill(outline(0),with:.linearGradient(Gradient(colors:colors.map(rgb)),startPoint:face.origin,endPoint:CGPoint(x:face.minX,y:face.maxY)))
    g.stroke(outline(-0.45),with:.color(rgb(0x00091a)),lineWidth:0.9)
}

func grid(_ length: CGFloat, _ breadth: CGFloat, _ side: Bool) -> (Int,Int,CGFloat,CGFloat) {
    let rows = max(3,Int((breadth/(side ? 12 : 10)).rounded()))
    let h = breadth/CGFloat(rows)
    let cols = max(1,Int((length/(h*1.24)).rounded()))
    return (rows,cols,h,length/CGFloat(cols))
}

// Work along the wing's long axis, including on vertical Docks.
private func array(_ g: inout GraphicsContext, _ length: CGFloat, _ breadth: CGFloat, _ side: Bool) {
    if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
    let (rows,cols,h,w) = grid(length,breadth,side)
    g.fill(Path(CGRect(x:0,y:0,width:length,height:breadth)),with:.color(rgb(0xe0edfa)))
    var fingers = Path(), wires = Path()
    for i in 0..<cols {
        let x = CGFloat(i)*w
        for j in 0..<rows {
            let r = CGRect(x:x,y:CGFloat(j)*h,width:w,height:h).insetBy(dx:0.4,dy:0.38)
            let t = sin(Double(i)*1.71+Double(j)*3.4)
            let p = wafer(r,h*(0.25+0.035*t))
            let blue = t > 0 ? 0x326ce5 : 0x163c9e
            g.fill(p,with:wash([rgb(blue),rgb(0x071957),rgb(0x2555bf)],r,0.8+t))
            g.stroke(p,with:.color(rgb(0x06133e)),lineWidth:0.56)
            for k in 1...5 {
                let y = r.minY+r.height*CGFloat(k)/6
                fingers.move(to:CGPoint(x:x+1.6,y:y))
                fingers.addLine(to:CGPoint(x:x+w-1.6,y:y))
            }
        }
        for f in [0.5] {
            wires.addRect(CGRect(x:x+w*f-0.4,y:0,width:0.8,height:breadth))
        }
    }
    g.stroke(fingers,with:.color(rgb(0x95baff).opacity(0.5)),lineWidth:0.31)
    g.fill(wires,with:.color(rgb(0xc0dbfa)))
    for y in [0.0,breadth-1.1] {
        let rail = CGRect(x:0,y:y,width:length,height:1.1)
        g.fill(Path(rail),with:wash(metal,rail))
    }
    for end in [false,true] {
        let depth: CGFloat = side ? (end ? 8 : 4) : (end ? 11 : 8)
        let x = end ? length-depth : 0
        let span = breadth*0.76
        for k in 0..<3 {
            let r = CGRect(x:x+0.45,y:breadth*0.12+CGFloat(k)*span/3,width:depth-0.9,height:span/3-0.6)
            let joint = Path(roundedRect:r,cornerRadius:1.5)
            g.fill(joint,with:wash([0x27374d,0xbacfe4,0xffffff,0x9aaec5,0x374e69].map(rgb),r,0))
            g.stroke(joint,with:.color(rgb(0x071026)),lineWidth:0.8)
        }
    }
}

func sunlight(_ width: CGFloat, _ phase: Double) -> CGFloat {
    (phase-0.5)*width*2
}

private struct Glint: View, Animatable {
    var phase: Double
    let r: CGRect
    let side: Bool
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    func flashes(_ g: inout GraphicsContext,_ s: CGSize,_ r: CGRect,_ bounds: CGRect,_ face: CGRect,_ x: CGFloat,_ half: CGFloat,_ skew: CGFloat) {
            // A wire flashes only as the leading reflection crosses it.
            let pitch = grid(side ? s.height : s.width,side ? s.width : s.height,side).3
            if pitch > 0 {
                for i in Int(floor(bounds.minX/pitch))...Int(ceil(bounds.maxX/pitch)) {
                    let wire = (CGFloat(i)+0.5)*pitch
                    for y in [face.minY-3.8,face.maxY+3.8] {
                        let distance: CGFloat = wire - x + (y-r.midY)*skew - half*0.48
                        let strength: Double = max(0,1-Double(abs(distance))/8)
                        if strength > 0 {
                            let strip = CGRect(x:wire-0.85,y:y-3.7,width:1.7,height:7.4)
                            g.fill(Path(strip),with:.color(.white.opacity(strength)))
                        }
                    }
                }
            }
    }
    var body: some View {
        Canvas { g,s in
            let original = panelFace(r,side)
            let tile = self.r
            if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            func axis(_ box: CGRect) -> CGRect {
                side ? CGRect(x:box.minY,y:box.minX,width:box.height,height:box.width) : box
            }
            let face = axis(original)
            let r = axis(tile)
            let cut = min(8,min(face.width,face.height)*0.2)
            let bounds = r.insetBy(dx:side ? -1.9 : -3,dy:side ? -2.9 : -5)
            var mask = wafer(bounds,cut)
            mask.addPath(wafer(face,cut))
            g.clip(to:mask,style:FillStyle(eoFill:true))
            let x = r.midX+sunlight(r.width,phase)
            let half = r.width*0.43
            let skew = min(0.32,r.width/r.height*0.36)
            func light(_ radius: CGFloat, _ colors: [Color]) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x-radius,y:r.midY-radius*skew),
                                endPoint:CGPoint(x:x+radius,y:r.midY+radius*skew))
            }
            let gold = rgb(0xffaf27)
            g.fill(Path(bounds),with:light(half,[.clear,gold.opacity(0.53),rgb(0xfffbc6),gold.opacity(0.53),.clear]))
            g.stroke(wafer(face.insetBy(dx:-1.1,dy:-1.1),cut+0.6),with:light(half*1.4,[.clear,gold,.white,gold,.clear]),lineWidth:3.6)
            flashes(&g,s,r,bounds,face,x,half,skew)
            for y in [face.minY-1.4,face.maxY+1.4] {
                let cx = x-(y-r.midY)*skew
                var star = Path()
                for i in 0..<8 {
                    let a = Double(i)*Double.pi/4
                    let d: Double = i%2 == 0 ? 1 : 0.2
                    let pt = CGPoint(x:cx+10*d*cos(a),y:y+5*d*sin(a))
                    if i == 0 { star.move(to:pt) } else { star.addLine(to:pt) }
                }
                star.closeSubpath()
                g.fill(star,with:.color(.white))
            }
        }
    }
}

private struct Pass: View {
    let r: CGRect
    let side: Bool
    let still: Bool
    @State private var phase = 0.0
    var body: some View {
        Glint(phase:still ? 0.5 : phase,r:r,side:side)
            .onAppear {
                if !still { withAnimation(.linear(duration:1.45)) { phase = 1 } }
            }
    }
}

private struct Wing: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        ZStack {
            Canvas { g,s in
                guard s.width > 0, s.height > 0 else { return }
                let pitch = grid(side ? s.height : s.width,side ? s.width : s.height,side).3
                var base = g
                array(&base,side ? s.height : s.width,side ? s.width : s.height,side)
                for (i,r) in c.tiles.enumerated() {
                    panel(&g,pitch,r,side,c.pressedIndex == i)
                }
                if let r = c.addButton { panel(&g,pitch,r,side,c.pressedControl == .add,small:true,lit:c.hoveredControl == .add) }
                if let r = c.settingsButton { panel(&g,pitch,r,side,c.pressedControl == .settings,small:true,lit:c.hoveredControl == .settings) }
                if let r = c.pinButton { panel(&g,pitch,r,side,c.pressedControl == .pin,small:true,lit:c.hoveredControl == .pin) }
            }
            DMAnimation(c,fps:2) { t in
                let shift = 0.5+0.55*sin(t*Double.pi/32)
                LinearGradient(colors:[.clear,rgb(0x348eff).opacity(0.125),.clear],
                               startPoint:UnitPoint(x:side ? 0 : shift-0.5,y:side ? shift-0.5 : 0),
                               endPoint:UnitPoint(x:side ? 0 : shift+0.5,y:side ? shift+0.5 : 0))
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i), c.dockVisible || c.isPreview {
                Pass(r:c.tiles[i],side:side,still:c.isPreview || reduce).id(i).opacity(c.pressedIndex == nil ? 1 : 0)
            }
        }
    }
}
