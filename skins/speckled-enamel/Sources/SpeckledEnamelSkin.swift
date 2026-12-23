import DockMagicKit
import SwiftUI

private func paint(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct SpeckledEnamelSkin: DockSkin {
    let id = "speckled-enamel"
    let name = "Speckled Enamel"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: paint(0x25568a).opacity(0.08), text: paint(0x081f3c),
                   secondaryText: paint(0x233f5b), separator: paint(0x506982))
    }
    func background(_ c: SkinContext) -> some View { Enamel(c: c) }
}

struct Lip {
    let box: CGRect
    let bar: Bool
    var dish = false
    var short: CGFloat { min(box.width,box.height) }
    var width: CGFloat {
        if bar { return 2 }
        if dish { return min(1.65,short*0.105) }
        return min(3.1,max(2.15,short*0.059))
    }
    var radius: CGFloat { dish ? short/2 : min(bar ? 19 : 11,short*(bar ? 0.29 : 0.193)) }

    static func trayBox(_ tile: CGRect, bottom: Bool) -> CGRect {
        tile.insetBy(dx:bottom ? -1.35 : min(3.7,tile.width*0.074),
                     dy:bottom ? 1.85 : 2.1)
    }

    // Map uneven fracture edges onto an arc inside the roll.
    func chip(_ seed: Int) -> Path {
        let corner = (seed*3)%4
        let cx = corner == 0 || corner == 3 ? box.maxX-radius : box.minX+radius
        let cy = corner < 2 ? box.maxY-radius : box.minY+radius
        let angle = (CGFloat(corner)+0.48)*CGFloat.pi/2
        let half = min(2.9, radius*0.45) * (0.88+CGFloat(seed%5)*0.03)
        var shape = Path()
        for j in 0..<14 {
            let k = j < 7 ? j : 13-j
            let noise = CGFloat((seed*37+j*13+seed*j*7)%23)/23
            let offset = (CGFloat(k)-3+(noise-0.5)*0.68)*half/3
            let theta = angle + offset/(radius-width/2)
            let depth = (k == 0 || k == 6 ? 0.1 : 0.28)+noise*0.13
            let r = radius-width*(0.5+(j < 7 ? depth : -depth))
            let point = CGPoint(x:cx+cos(theta)*r,y:cy+sin(theta)*r)
            if j == 0 { shape.move(to:point) } else { shape.addLine(to:point) }
        }
        shape.closeSubpath()
        return shape
    }
    func contour(_ d: CGFloat) -> Path {
        Path(roundedRect: box.insetBy(dx: d, dy: d), cornerRadius: max(0,radius-d), style: .circular)
    }
    var length: CGFloat {
        2 * (box.width + box.height - 4 * radius) + 2 * .pi * (radius - width/2)
    }
    // Start on the upper straight run, clear of the corner.
    var track: Path {
        let r = radius-width/2
        let b = box.insetBy(dx:width/2,dy:width/2)
        let start = CGPoint(x:b.minX+r+(b.width-2*r)*0.24,y:b.minY)
        let corners = [CGPoint(x:b.maxX,y:b.minY),CGPoint(x:b.maxX,y:b.maxY),
                       CGPoint(x:b.minX,y:b.maxY),CGPoint(x:b.minX,y:b.minY)]
        var path = Path()
        path.move(to:start)
        for i in corners.indices {
            path.addArc(tangent1End:corners[i],tangent2End:corners[(i+1)%4],radius:r)
        }
        path.addLine(to:start)
        return path
    }
    var duration: Double { max(2.6, Double(length)/114) }
    func phase(_ seconds: Double) -> CGFloat { min(1,max(0,seconds/duration)) }

    func draw(_ g: inout GraphicsContext, seed: Int, hot: Bool = false, down: Bool = false) {
        let w = width
        let side = bar && box.height > box.width
        func wash(_ colors: [Int], across: Bool = false) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: colors.map(paint)),
                startPoint: box.origin, endPoint: across ? CGPoint(x:box.maxX,y:box.minY) : CGPoint(x:box.minX,y:box.maxY))
        }
        let outside = contour(0)
        if !bar {
            var shadow = g
            shadow.translateBy(x:0.15,y:down ? 0.25 : hot ? 2.6 : 0.75)
            shadow.fill(outside,with:.color(paint(0x112334).opacity(hot ? 0.55 : 0.2)))
            if hot { shadow.stroke(outside,with:.color(paint(0x112334).opacity(0.16)),lineWidth:1.6) }
        }
        // A single rounded navy bead fading into a pale shoulder.
        g.fill(outside,with:wash([0x14395f,0x0b294c,0x061d38]))
        g.fill(contour(w*0.22),with:wash(hot ? [0x5687b6,0x27537d,0x133461] : [0x426b93,0x1c4167,0x102c4c]))
        g.fill(contour(w*0.54),with:wash([0x183b62,0x102f50,0x1c4164]))
        g.stroke(contour(w*0.36),with:wash([0x5380a4,0xb7d4ea,0x315276,0x254869,0x749cbe,0x23415e],across:!side),lineWidth:w*0.23)
        let inside = contour(w)
        g.fill(inside,with:wash(bar ? [0xe2eaee,0xffffff,0xf7f8f5,0xe6edef,0xffffff,0xdbe4e9] :
            [0xe5edf1,0xfafbf9,0xfffef9,0xfafbf8,0xf3f7f8],across:side))
        if !bar {
            g.stroke(contour(w+0.35),with:wash([0xbacbd5,0xe5edf2,0xffffff]),lineWidth:0.72)
        }
        var glaze = g
        glaze.clip(to:inside)
        var state = UInt64(seed+73)
        func sample() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(state >> 40)/16777216
        }
        var spots = Path()
        var dust = Path()
        for _ in 0..<Int(box.width*box.height/(dish ? 1000 : bar ? 11 : 13)) {
            let x = box.minX + sample()*box.width
            let y = box.minY + sample()*box.height
            let d = min(x-box.minX,box.maxX-x,y-box.minY,box.maxY-y)
            let s = 0.48 + sample()*(bar ? 2.15 : 1.14)
            let dot = CGRect(x:x,y:y,width:s,height:s*(0.56+sample()*0.64))
            if (bar || d < w+0.45) && s > 1.16 { spots.addEllipse(in:dot) }
            else { dust.addEllipse(in:dot) }
        }
        glaze.fill(spots,with:.color(paint(0x294c70).opacity(bar ? 0.69 : 0.15)))
        glaze.fill(dust,with:.color(paint(0x416483).opacity(bar ? 0.48 : 0.035)))
        if down { glaze.fill(inside,with:.color(paint(0x224c76).opacity(0.14))) }
        if !bar && !dish {
            var iron = g
            iron.clip(to:outside)
            iron.clip(to:inside,style:FillStyle(),options:.inverse)
            let nick = chip(seed)
            iron.stroke(nick,with:.color(paint(0xab572c)),style:StrokeStyle(lineWidth:0.85,lineJoin:.round))
            for range in [0.04...0.34,0.39...0.46,0.62...0.88] {
                iron.stroke(nick.trimmedPath(from:range.lowerBound,to:range.upperBound),with:.color(.white),lineWidth:1.24)
            }
            iron.fill(nick,with:.color(paint(0x080504)))
        }
    }
}

struct Enamel: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    func tray(_ i: Int) -> Lip {
        let dy: CGFloat = reduce ? 0 : c.pressedIndex == i ? 0.65 : c.hoveredIndex == i ? -1.5 : 0
        let bottom = c.edge == .bottom
        let frame = Lip.trayBox(c.tiles[i],bottom:bottom)
        return Lip(box:frame.offsetBy(dx:0,dy:dy),bar:false)
    }
    var body: some View {
        ZStack {
            Canvas { g,size in
                Lip(box:CGRect(origin:.zero,size:size),bar:true).draw(&g,seed:1)
                for i in c.tiles.indices {
                    tray(i).draw(&g,seed:i+3,hot:c.hoveredIndex == i,down:c.pressedIndex == i)
                }
                let controls = [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)]
                for (frame,hover,press) in controls {
                    if let frame {
                        let d = min(frame.width,frame.height)
                        let dish = CGRect(x:frame.midX-d/2,y:frame.midY-d/2,width:d,height:d)
                        Lip(box:dish,bar:false,dish:true).draw(&g,seed:2,hot:hover,down:press)
                    }
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                Glint(c:c,lip:tray(i),reduce:reduce).id(i)
            }
        }
    }
}

struct Glint: View {
    let c: SkinContext
    let lip: Lip
    let reduce: Bool
    @State private var start: Date?
    @State private var finished = false
    var body: some View {
        Group {
            if let start, !reduce, !finished {
                DMAnimation(c,fps:24) { _ in
                    light(lip.phase(Date().timeIntervalSince(start)))
                }
            } else {
                light(0)
            }
        }
        .task {
            guard !reduce else { return }
            start = Date()
            do {
                try await Task.sleep(for:.seconds(lip.duration))
                finished = true
            } catch { return }
        }
    }
    func light(_ phase: CGFloat) -> some View {
        Canvas { g,_ in
            let path = lip.track
            for j in 1...9 {
                let f = CGFloat(j)/9
                let span = f*min(0.17,53/lip.length)
                for center in [phase-1,phase,phase+1] {
                    let a = max(0,center-span)
                    let b = min(1,center+span)
                    if b > a {
                        let line = path.trimmedPath(from:a,to:b)
                        g.stroke(line,with:.color(Color.white.opacity(0.78-0.73*f)),
                                 style:StrokeStyle(lineWidth:lip.width*(0.62+f*0.27),lineCap:.round))
                    }
                }
            }
        }
    }
}
