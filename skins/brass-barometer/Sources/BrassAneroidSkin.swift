import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct BrassAneroidSkin: DockSkin {
    let id = "brass-aneroid"
    let name = "Brass Aneroid"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: ink(0x291307),
                   secondaryText: ink(0x57301a), separator: ink(0xffd485))
    }
    func background(_ c: SkinContext) -> some View {
        Cabinet(c: c)
    }
}

// Coordinates are relative to the dial centre. The angle is measured
// clockwise from the upward normal. Each half ends at the opposite midpoint.
struct Traverse {
    let width, height, radius: CGFloat
    var straight: CGFloat { width/2-radius }
    var end: CGFloat { height/2-radius }
    var quarter: CGFloat { radius * .pi/2 }
    var length: CGFloat { 4*(straight+end+quarter) }

    func position(_ p: CGFloat) -> CGFloat {
        // Ease only at takeoff and landing to keep wide dials legible in motion.
        let t = min(p,1-p)
        let d = (t < 0.12 ? t*t/0.24 : t-0.06)/0.88
        return length * (p < 0.5 ? d : 1-d)
    }

    func station(_ distance: CGFloat) -> (CGFloat,CGFloat,CGFloat) {
        let d = distance.truncatingRemainder(dividingBy:length)
        let opposite = d >= length/2
        let sign: CGFloat = opposite ? -1 : 1
        let offset: CGFloat = opposite ? .pi : 0
        let u = d - (opposite ? length/2 : 0)
        if u <= straight { return (sign*u,-sign*height/2,offset) }
        let v = u-straight
        if v <= quarter {
            let a = v/radius
            return (sign*(straight+radius*sin(a)), -sign*(end+radius*cos(a)),offset+a)
        }
        if v <= quarter+2*end {
            return (sign*width/2,sign*(v-quarter-end),offset + .pi/2)
        }
        let w = v-quarter-2*end
        if w <= quarter {
            let a = CGFloat.pi/2+w/radius
            return (sign*(straight+radius*sin(a)),sign*(end-radius*cos(a)),offset+a)
        }
        return (sign*(straight+quarter-w),sign*height/2,offset + .pi)
    }
}

private struct Cabinet: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Canvas { g,size in
                wood(&g, size, side)
                for (i,r) in c.tiles.enumerated() {
                    dial(&g,r,side,i,nil,false)
                }
                for (r,on,down) in [(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin),
                                    (c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                                    (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)] {
                    if let r {
                        let d = min(r.width,r.height)+2
                        let b = CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
                        wash(&g,b,d/2,[0x341406,0xffe496,0x613006,0xf4c571])
                        wash(&g,b.insetBy(dx:2,dy:2),d/2,down ? [0xc18d47,0xffdb87] : on ? [0xffffff,0xffdc78] : [0xffedb8,0xe5aa54,0xffdf93])
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                Sweep(c:c,r:r,i:i,side:side,active:c.hoveredIndex == i || c.pressedIndex == i)
                    .frame(width:r.width+8,height:r.height+8)
                    .offset(x:r.minX-4,y:r.minY-4)
            }
        }
    }
}

private struct Sweep: View {
    let c: SkinContext
    let r: CGRect
    let i: Int
    let side: Bool
    let active: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start = Date()
    @State private var origin: CGFloat = 0
    @State private var moving = false
    @State private var forward = false
    private func progress() -> CGFloat {
        let elapsed = max(0,Date().timeIntervalSince(start))
        return forward ? min(1,origin+elapsed/4.0) : max(0,origin-elapsed/3.2)
    }
    var body: some View {
        ZStack {
            Color.clear
            if active && (reduce || c.isPreview) {
                face(0.5)
            } else if moving && !reduce {
                DMAnimation(c, fps: 24) { _ in face(progress()) }
            } else if active {
                face(forward ? 1 : 0)
            }
        }
        .task(id:active) {
            guard !reduce, !c.isPreview, active != forward else { return }
            origin = progress()
            start = Date()
            forward = active
            moving = true
            let duration = active ? (1-origin)*4.0 : origin*3.2
            try? await Task.sleep(nanoseconds: UInt64(duration*1_000_000_000))
            if !Task.isCancelled { moving = false }
        }
    }
    func face(_ p: CGFloat) -> some View {
        Canvas { g,_ in
            dial(&g,CGRect(origin:CGPoint(x:4,y:4),size:r.size),side,i,p,c.pressedIndex == i)
        }
    }
}

private func wash(_ g: inout GraphicsContext,_ b:CGRect,_ radius: CGFloat,_ colors:[Int],_ across:Bool=false) {
    let path = Path(roundedRect:b,cornerRadius:min(radius,min(b.width,b.height)/2))
    let end = across ? CGPoint(x:b.maxX,y:b.minY) : CGPoint(x:b.minX,y:b.maxY)
    g.fill(path,with:.linearGradient(Gradient(colors:colors.map(ink)), startPoint:b.origin,endPoint:end))
}

private func wood(_ g: inout GraphicsContext,_ size:CGSize,_ side:Bool) {
    var ctx = g
    if side { ctx.translateBy(x:size.width,y:0); ctx.rotate(by:.degrees(90)) }
    let w = side ? size.height : size.width
    let h = side ? size.width : size.height
    let b = CGRect(x:0,y:0,width:w,height:h)
    let radius = min(h*0.32,24)
    wash(&ctx,b,radius,[0x321007,0x873e1e,0x250803])
    wash(&ctx,b.insetBy(dx:1,dy:1),radius-1,[0xf7af6d,0x9c431e,0x69240d,0x401003,0x8c3716])
    wash(&ctx,b.insetBy(dx:3,dy:3),radius-3,[0x531404,0x8a3016,0x300b04,0xe18546])
    wash(&ctx,b.insetBy(dx:4.6,dy:4.6),radius-4,[0xd6773f,0x913611,0x5b1809,0x73210b,0x390d03])
    ctx.clip(to:Path(roundedRect:b.insetBy(dx:1,dy:1),cornerRadius:radius-1))
    for j in -6...Int(h*1.4)+6 {
        let k = CGFloat(j)
        var line = Path()
        for x in stride(from: CGFloat(0),through:w+9,by:9) {
            let y = k*0.73 + 1.6*sin(x/39+k*0.21)+0.6*sin(x/14+k*0.44)+0.32*sin(k*41+x/8)
            if x == 0 { line.move(to:CGPoint(x:x,y:y)) }
            else { line.addLine(to:CGPoint(x:x,y:y)) }
        }
        ctx.stroke(line,with:.color((j%3 == 0 ? ink(0xffb363) : ink(0x220300)).opacity(0.19)),lineWidth:0.72+0.42*sin(k*31))
    }
}

private func dial(_ context: inout GraphicsContext,_ rect:CGRect,_ side:Bool,_ i:Int,_ progress:CGFloat?,_ down:Bool) {
    var g = context
    g.translateBy(x:rect.midX,y:rect.midY)
    if side { g.rotate(by:.degrees(90)) }
    let w = (side ? rect.height : rect.width) + (side ? 0 : 2)
    let h = (side ? rect.width : rect.height) - (side ? 2 : 1)
    let b = CGRect(x:-w/2,y:-h/2,width:w,height:h)
    let compact = w < h*1.15
    let radius = min(w*0.48,h*(compact ? 0.49 : 0.415))
    let lip:CGFloat = side ? 6.3 : (compact ? 4.4 : 6.1)
    let cap:CGFloat = side ? 4.4 : (compact ? 3.6 : 2.65)

    let gold = [0x84400c,0xd99631,0xffec9d,0x9f550d,0xe39b2b,0xffdc79,0x9b500c,0xf3bb4c,0x8a4409]
    // The mounting tongues meet the turned rails.
    for sign:CGFloat in [-1,1] {
        let span = min(16,w*0.24)
        let lug = CGRect(x:-span/2,y:sign*h/2-3,width:span,height:6)
        wash(&g,lug,1,[0x461906,0xe5a84c,0xffdd84,0xa45914,0x361407],true)
    }
    wash(&g,b.insetBy(dx:-0.8,dy:-1).offsetBy(dx:0,dy:0.6),radius+1,[0x361004,0x160603])
    wash(&g,b,radius,[0xffed9e,0xc48325,0x622604,0x9f5612,0xffc967])
    wash(&g,b.insetBy(dx:0.7,dy:1),radius-1,[0x753003,0xffcd65,0x532300])
    let outer = b.insetBy(dx:0.85,dy:1.15)
    wash(&g,outer,radius-1.5,i % 2 == 0 ? gold : Array(gold.reversed()),true)
    let face = b.insetBy(dx:cap,dy:lip)
    let curve = max(5,radius-lip-2)
    wash(&g,face.insetBy(dx:-0.65,dy:-0.85),curve+1,[0x562401,0x8f4d12,0xffed99])
    wash(&g,face,curve,down ? [0xc69a53,0xf4d59a,0xf9e9c4] : [0xe3c28a,0xfff3d5,0xfff6df,0xfff2d2,0xeace93])
    let track = Traverse(width:face.width,height:face.height,radius:curve)
    let count = max(12,4*Int((track.length/(side ? 16.4 : 14.2)).rounded()))
    for j in 0..<count {
        let (x,y,a) = track.station(track.length*CGFloat(j)/CGFloat(count))
        let major = j%4 == 0
        // The end scales sit farther out, on the narrow brass return.
        let taper = pow(abs(sin(a)),4)
        let depth:CGFloat = compact ? (major ? 2.6 : 1.55) : (major ? (side ? 3.2 : 3.6) : (side ? 2.2 : 2))
        let shift = taper * (side || compact ? 1.25 : 2.1)
        var line = Path()
        line.move(to:CGPoint(x:x+shift*sin(a),y:y-shift*cos(a)))
        line.addLine(to:CGPoint(x:x-(depth-shift)*sin(a),y:y+(depth-shift)*cos(a)))
        g.stroke(line,with:.color(ink(0x432310)),lineWidth:major ? 1.35 : 0.8)
    }
    if let p = progress {
        let distance = track.position(p) + track.length/2 + (down ? 9 : 0)
        let (x,y,a) = track.station(distance)
        var shine = g
        shine.clip(to:Path(roundedRect:b,cornerRadius:radius))
        shine.clip(to:Path(roundedRect:face,cornerRadius:curve),options:.inverse)
        let hot = CGPoint(x:x+2*sin(a),y:y-2*cos(a))
        let reflection = Gradient(colors:[.white,ink(0xffffdd),ink(0xffe576),ink(0xffba17).opacity(0.65),ink(0xffab06).opacity(0)])
        shine.fill(Path(b),with:.radialGradient(reflection,center:hot,startRadius:3,endRadius:compact ? 22 : 34))

        g.translateBy(x:x,y:y)
        g.rotate(by:.radians(a))
        // Local negative y is always outward. Reserve extra clearance where
        // the label reaches the end of a wide tile.
        let across = pow(abs(sin(a)),4)
        // The face and outer moulding have different corner centres.
        // Locate the rim along the normal, including through the bends.
        var low: CGFloat = 0
        var high: CGFloat = 12
        for _ in 0..<9 {
            let probe = (low+high)/2
            let dx = max(0,abs(x+probe*sin(a))-w/2+radius)
            let dy = max(0,abs(y-probe*cos(a))-h/2+radius)
            if hypot(dx,dy) < radius { low = probe } else { high = probe }
        }
        let tip = low + (side ? 2.45 : 2.3) - 0.55*across
        let room:CGFloat = side ? (compact ? 4.8 : 3.3) : (compact ? 4 : 4.5 - 3*y/face.height)
        let inside = room + ((side ? 5 : (compact ? 4 : 2))-room)*across
        let span = min(13.8,tip+inside)
        g.translateBy(x:0,y:-tip)
        g.scaleBy(x:1,y:span/13.8)
        var blade = Path()
        blade.move(to:.zero)
        blade.addLine(to:CGPoint(x:1.85,y:5.6))
        blade.addLine(to:CGPoint(x:0.95,y:4.8))
        blade.addLine(to:CGPoint(x:1.1,y:8.5))
        blade.addLine(to:CGPoint(x:0.52,y:11.1))
        blade.addLine(to:CGPoint(x:-0.52,y:11.1))
        blade.addLine(to:CGPoint(x:-1.1,y:8.5))
        blade.addLine(to:CGPoint(x:-0.95,y:4.8))
        blade.addLine(to:CGPoint(x:-1.85,y:5.6))
        blade.closeSubpath()
        let steel = Gradient(colors:[ink(0x061333),ink(0x177de1),ink(0x073d93),ink(0x020e24)])
        g.stroke(blade,with:.color(ink(0x041635)),style:StrokeStyle(lineWidth:0.45,lineJoin:.round))
        g.fill(blade,with:.linearGradient(steel,startPoint:CGPoint(x:-1.3,y:0),endPoint:CGPoint(x:1.3,y:0)))
        g.stroke(Path(ellipseIn:CGRect(x:-1.38,y:10.5,width:2.76,height:2.76)),with:.color(ink(0x092858)),lineWidth:1.05)
        wash(&g,CGRect(x:-2,y:6.4,width:4,height:4),2,[0x442204,0xf3af34,0xffed94,0x5b2c03])
        g.fill(Path(ellipseIn:CGRect(x:-0.92,y:7.48,width:1.84,height:1.84)),with:.color(ink(0x071b3b)))
    }
}
