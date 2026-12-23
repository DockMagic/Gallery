import DockMagicKit
import SwiftUI

struct TubularModernSkin: DockSkin {
    let id = "tubular-modern"
    let name = "Tubular Modern"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .black.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Furniture(c: c) }
}

private func grey(_ v: Double) -> Color { Color(white: v) }
private let steel = [Color(red:0.13,green:0.14,blue:0.16), grey(0.77), .white, .white,
                     Color(red:0.52,green:0.58,blue:0.65),grey(0.08),grey(0.25),grey(0.84),grey(0.23)]
private func wash(_ g: inout GraphicsContext, _ path: Path, _ colors: [Color], _ a: CGPoint, _ b: CGPoint) {
    g.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:a,endPoint:b))
}

struct Flex {
    let lift: CGFloat
    let travel: CGFloat
    init(_ t: Double, pressed: Bool) {
        travel = 0.5 - 0.5 * cos(t * .pi / 1.9)
        // A single load step with a decaying rebound, independent of the sweep.
        lift = pressed ? -0.8 : 1.25 * (1 - exp(-5.2*t) * (cos(20*t) - 0.52*sin(20*t)))
    }
    init(preview: Bool) {
        travel = 0.5
        lift = preview ? 1.92 : 1.25
    }
}

private struct Hover: View {
    let furniture: Furniture
    let index: Int
    @State private var entered = Date()
    var body: some View {
        DMAnimation(furniture.c, fps: 30) { _ in
            furniture.active(index, Flex(max(0, Date().timeIntervalSince(entered)), pressed: false))
        }
    }
}

struct Furniture: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g, s in
                let rect = CGRect(origin:.zero,size:s)
                let radius = min(s.width,s.height)/2
                let bar = Path(roundedRect:rect,cornerRadius:radius)
                g.clip(to:bar)
                g.fill(bar,with:.color(Color(red:0.84,green:0.825,blue:0.795)))
                weave(&g, s)
                g.stroke(bar,with:.color(.black.opacity(0.23)),lineWidth:1.1)
                for (i,r) in c.tiles.enumerated() where i != (c.pressedIndex ?? c.hoveredIndex) {
                    draw(&g,r,i,nil)
                }
                if let r = c.addButton { button(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { button(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
                if let r = c.pinButton { button(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                if c.isPreview || reduced || c.pressedIndex != nil {
                    active(i, c.pressedIndex == i ? Flex(0.95,pressed:true) : Flex(preview:c.isPreview))
                } else {
                    Hover(furniture:self,index:i).id(i)
                }
            }
        }
    }

    func active(_ i: Int,_ flex: Flex) -> some View {
        let bounds = c.tiles[i].insetBy(dx:-4,dy:-4).intersection(CGRect(origin:.zero,size:c.size))
        return Canvas { g,_ in
            g.translateBy(x:-bounds.minX,y:-bounds.minY)
            g.clip(to:Path(roundedRect:CGRect(origin:.zero,size:c.size),cornerRadius:min(c.size.width,c.size.height)/2))
            draw(&g,c.tiles[i],i,flex)
        }
        .frame(width:bounds.width,height:bounds.height)
        .offset(x:bounds.minX,y:bounds.minY)
    }

    func weave(_ g: inout GraphicsContext,_ size: CGSize) {
        var dark = Path(), light = Path()
        let nx = Int(size.width/2)+1, ny = Int(size.height/2)+1
        for j in 0...ny {
            for i in 0...nx {
                let seed = (i*73+j*31+i*j*13)%37
                let x = Double(2*i) + Double(seed)/100
                let y = Double(2*j) + Double(seed%5)/13
                let d = 1.25 + Double(seed)/45
                let a = (i+j)%2 == 0
                dark.addRect(CGRect(x:x,y:y,width:a ? d : 0.7,height:a ? 0.7 : d))
                light.addRect(CGRect(x:x+0.65,y:y+0.65,width:a ? d : 0.7,height:a ? 0.7 : d))
            }
        }
        g.fill(dark,with:.color(.black.opacity(0.22)))
        g.fill(light,with:.color(.white.opacity(0.58)))
    }

    func button(_ g: inout GraphicsContext,_ r: CGRect,_ hot: Bool,_ down: Bool) {
        let d = min(r.width,r.height) + (side ? 1 : 2)
        let rim = CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d)
        wash(&g,Path(ellipseIn:rim),steel,CGPoint(x:r.minX,y:r.minY),CGPoint(x:r.maxX,y:r.maxY))
        let b: CGFloat = hot ? 2.45 : (d < 15 ? 1.2 : 1.8)
        g.fill(Path(ellipseIn:rim.insetBy(dx:b,dy:b)),with:.color(grey(down ? 0 : hot ? 0.22 : 0.08)))
    }

    func draw(_ context: inout GraphicsContext,_ tile: CGRect,_ i:Int,_ flex: Flex?) {
        var g = context
        g.translateBy(x:tile.midX,y:tile.midY)
        if side { g.rotate(by:.degrees(c.edge == .left ? 90 : -90)) }
        let w = side ? tile.height : tile.width
        let h = side ? tile.width : tile.height
        let frame = Sling(w:w,h:h,side:side,flex:flex)
        let r = frame.rect
        let radius = frame.radius
        let tube = frame.tube
        let width = r.width
        // Concentric profiles carry the cylindrical reflection continuously around each bend.
        func contour(_ f: CGFloat) -> Path {
            Path(roundedRect:r.insetBy(dx:f*tube,dy:f*tube),cornerRadius:radius-tube*f)
        }
        g.fill(contour(0).offsetBy(dx:0,dy:0.85),with:.color(.black.opacity(0.37)))
        for (j,color) in steel.enumerated() {
            g.fill(contour(CGFloat(j)/CGFloat(steel.count)),with:.color(color))
        }
        var metal = g
        var ring = contour(0)
        ring.addPath(contour(1))
        metal.clip(to:ring,style:FillStyle(eoFill:true))
        let offset = Double((i*17)%11)/40
        let angle = CGFloat(0.22+offset)
        wash(&metal,Path(r),[.black.opacity(0.4),.white.opacity(0.67),.clear,.black.opacity(0.38),
                             .clear,.white.opacity(0.75),.black.opacity(0.44),.clear,.white.opacity(0.5)],
             CGPoint(x:r.minX,y:0),CGPoint(x:r.maxX,y:angle*width))
        if let f = flex {
            if f.lift < 0 {
                metal.fill(Path(r),with:.color(.black.opacity(0.48)))
            }
            let x = width * (f.travel-0.5)
            let d = min(51,width*0.57) * (f.lift < 0 ? 0.4 : 1)
            let reflection: [Color] = [.clear,.black.opacity(0.84),grey(0.16).opacity(0.69),
                .white.opacity(0.94),.white,.white,.white.opacity(0.87),.black.opacity(0.84),.clear]
            wash(&metal,Path(r),reflection,CGPoint(x:x-d,y:-d*0.32),CGPoint(x:x+d,y:d*0.32))
        }

        let face = contour(1)
        var cloth = g
        cloth.clip(to:face)
        wash(&cloth,face,[grey(0.04),grey(0.17),grey(0.104),grey(0.085),grey(0.13),grey(0.025)],
             CGPoint(x:0,y:r.minY+tube),CGPoint(x:0,y:r.maxY-tube))
        // Alternating warp and weft floats. Keep the thread pitch in points.
        var yarn = Path()
        for j in 0...Int(r.height/2) {
            let y = r.minY + CGFloat(j*2)
            yarn.move(to:CGPoint(x:r.minX+CGFloat(j%2)*2,y:y))
            yarn.addLine(to:CGPoint(x:r.maxX+3,y:y))
        }
        let stitch = StrokeStyle(lineWidth:1,dash:[2.2,1.8])
        cloth.stroke(yarn,with:.color(.white.opacity(0.112)),style:stitch)
        cloth.stroke(yarn.offsetBy(dx:0,dy:0.95),with:.color(.black.opacity(0.46)),style:stitch)
        let hem = contour(1+1.35/tube)
        cloth.stroke(hem,with:.color(.black.opacity(0.55)),lineWidth:1.4)
        cloth.stroke(hem,with:.color(.white.opacity(0.39)),style:StrokeStyle(lineWidth:0.82,dash:[2.5,1.75]))

        for x in frame.centres {
            var band = g
            band.clip(to:contour(-0.35/tube))
            let tilt = frame.tilt
            let drop = radius*(1-cos(tilt))
            band.translateBy(x:x,y:r.maxY-drop)
            band.rotate(by:.radians(x < 0 ? tilt : -tilt))
            let b = frame.cuff
            let strap = CGRect(x:-b/2,y:-tube-1.5,width:b,height:tube+2.25)
            let path = Path(roundedRect:strap,cornerRadius:1.1)
            band.fill(path,with:.color(.black))
            let foil = Path(roundedRect:strap.insetBy(dx:0.75,dy:0.35),cornerRadius:0.65)
            wash(&band,foil,[grey(0.25),grey(0.67),grey(0.84),.white,grey(0.48),grey(0.12)],
                 CGPoint(x:0,y:strap.minY),CGPoint(x:0,y:strap.maxY))
            wash(&band,foil,[.black.opacity(0.55),.white.opacity(0.44),.clear,.black.opacity(0.38)],
                 CGPoint(x:strap.minX,y:0),CGPoint(x:strap.maxX,y:0))
        }
    }
}

// Work in rail coordinates. Positive y always points out towards the screen edge.
struct Sling {
    let rect: CGRect
    let radius, tube, cuff, tilt: CGFloat
    let centres: [CGFloat]

    init(w: CGFloat, h: CGFloat, side: Bool, flex: Flex?) {
        let scale = min(1.6,h/40,w/34)
        let bend = (flex?.lift ?? 0) * min(scale,1)
        let width = w + (side ? 0.3 : 5.1)
        let height = h + (side ? 1.0 : 3.4)
        rect = CGRect(x:-width/2,y:-height/2,width:width,height:height-bend)
        radius = min(10.5*scale,width*0.245,height*0.28)
        tube = min(side ? 4.95 : (w >= 90 ? 3.25 : 3.85), 3.95*scale)
        let pair = width >= 34
        cuff = pair ? min(8.8*scale,width*0.18) : width*0.32
        tilt = pair ? 0.17 : 0
        let x = width/2-radius+radius*sin(tilt)-0.9
        centres = pair ? [-x,x] : [0]
    }
}
