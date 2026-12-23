import DockMagicKit
import SwiftUI

private func shade(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct EmeraldSettingSkin: DockSkin {
    let id = "emerald-setting"
    let name = "Emerald Setting"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 11) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .white.opacity(0.045),
                   text: .white, secondaryText: .white, separator: shade(0x60441c))
    }
    func background(_ c: SkinContext) -> some View { Setting(c: c) }
}

struct Cut {
    let box: CGRect
    let dx, dy, corner, lift: CGFloat
    init(_ frame: CGRect, side: Bool, small: Bool = false) {
        let s = min(frame.width, frame.height)
        box = frame.insetBy(dx: small ? 0 : side ? 0.25 : -0.8, dy: small ? 0 : side ? 0.75 : -0.5)
        let depth = min(10, max(5, s * 0.115))
        dx = small ? s * 0.105 : side ? min(frame.width * 0.15, max(depth, frame.width * 0.12)) : min(5.25, depth)
        dy = small ? dx : min(frame.height * 0.112, side ? depth : depth + 0.6)
        corner = small ? s * 0.22 : min(s * 0.24, max(dx,dy) * 1.85)
        lift = small ? 0.4 : min(1.45, dy * 0.21)
    }
    func ring(_ f: CGFloat) -> [CGPoint] {
        let b = box.insetBy(dx: dx*f, dy: dy*f)
        let k = corner * (1 - 0.48*f)
        let l = b.minX, r = b.maxX, t = b.minY, u = b.maxY
        return [CGPoint(x:l+k,y:t), CGPoint(x:r-k,y:t), CGPoint(x:r,y:t+k), CGPoint(x:r,y:u-k),
                CGPoint(x:r-k,y:u), CGPoint(x:l+k,y:u), CGPoint(x:l,y:u-k), CGPoint(x:l,y:t+k)]
    }
    static func flash(_ p: Double, _ step: Int) -> Double {
        let distance = abs(p - 0.2 - 0.29 * Double(step))
        return pow(max(0, 1 - distance / 0.22), 1.45)
    }
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}

private struct Setting: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let b = CGRect(origin: .zero, size: size)
                let end = CGPoint(x:b.maxX,y:b.maxY)
                let rim = Path(roundedRect:b, cornerRadius:11)
                g.fill(rim, with:.linearGradient(Gradient(colors:[0x96602a,0xffecac,0xae7324,0xffe596,0x774316].map(shade)), startPoint:.zero,endPoint:end))
                let liner = Path(roundedRect:b.insetBy(dx:2,dy:2),cornerRadius:9)
                g.fill(liner,with:.linearGradient(Gradient(colors:[0x898584,0xd3d1cd,0xb9b8b8,0xe0deda,0x999599].map(shade)),startPoint:.zero,endPoint:CGPoint(x:side ? b.width : 0,y:side ? 0 : b.height)))
                g.stroke(liner,with:.color(.black.opacity(0.42)),lineWidth:1)
                g.clip(to:liner)
                var seed: UInt64 = 199
                func random() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 48)/65536
                }
                for ink in [Color.white, .black] {
                    var nap = Path()
                    for _ in 0..<Int(b.width*b.height*0.19) {
                        let x = random()*b.width, y = random()*b.height
                        nap.addRect(CGRect(x:x,y:y,width:0.65,height:1.15))
                    }
                    g.fill(nap,with:.color(ink.opacity(0.18)))
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                jewel(Cut(c.tiles[i],side:side), c.hoveredIndex == i, c.pressedIndex == i, false)
            }
            if let b = c.addButton { jewel(Cut(b,side:side,small:true),c.hoveredControl == .add,c.pressedControl == .add,true) }
            if let b = c.settingsButton { jewel(Cut(b,side:side,small:true),c.hoveredControl == .settings,c.pressedControl == .settings,true) }
            if let b = c.pinButton { jewel(Cut(b,side:side,small:true),c.hoveredControl == .pin,c.pressedControl == .pin,true) }
            if !reduced && !c.tiles.isEmpty {
                DMAnimation(c, fps: 8) { t in
                    Canvas { g, _ in
                        let time = abs(Double(t))
                        let phase = time.truncatingRemainder(dividingBy: 6.5)
                        guard phase < 1.5 else { return }
                        let turn = Int(time / 6.5)
                        let i = turn % c.tiles.count
                        guard i != c.hoveredIndex && i != c.pressedIndex else { return }
                        let cut = Cut(c.tiles[i],side:side)
                        let a = cut.ring(0), b = cut.ring(0.72)
                        let j = turn % 2 == 0 ? 0 : 4
                        let x = cut.box.midX + cut.box.width * (0.17 - phase*0.19)
                        let y = a[j].y
                        g.fill(polygon([a[j],a[j+1],b[j+1],b[j]]),with:.radialGradient(Gradient(colors:[.white.opacity(0.78*pow(sin(phase * .pi/1.5),2)),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:cut.dy*2.6))
                    }
                }
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
    func jewel(_ cut: Cut, _ hot: Bool, _ down: Bool, _ small: Bool) -> some View {
        Stone(cut:cut, small:small, down:down, hot:hot, progress:hot ? 1 : 0)
            .frame(width:cut.box.width+8,height:cut.box.height+8)
            .position(x:cut.box.midX,y:cut.box.midY)
            .animation(reduced ? nil : .easeInOut(duration:hot ? 0.92 : 0.24),value:hot)
    }
}

private struct Stone: View, Animatable {
    let cut: Cut
    let small, down, hot: Bool
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g, _ in
            let rise = down ? -0.55 : min(1,progress*2.8)
            let bright = down ? 0 : min(1,progress*3)
            g.translateBy(x:4-cut.box.minX,y:4-cut.box.minY-rise*cut.lift)
            let hull = polygon(cut.ring(0))
            var shadow = g
            shadow.translateBy(x:0,y:small ? 0.65 : 1.5+rise*cut.lift)
            shadow.addFilter(.shadow(color:.black.opacity(0.67),radius:small ? 0.5 : 1.4+rise))
            shadow.fill(hull,with:.color(shade(0x091911)))
            g.fill(hull,with:.color(shade(down ? 0x00261f : 0x003e30)))
            g.fill(hull,with:.color(shade(0x006444).opacity(bright)))
            g.stroke(hull,with:.color(shade(0x00251c)),lineWidth:1)
            let levels: [CGFloat] = [0,0.31,0.69,1]
            let tones = [
                [0x0f9369,0x98ffce,0x078960,0x004935,0x00875c],
                [0x001e19,0x006747,0x002d23,0x0cb476,0x003c29],
                [0x00a769,0x00412f,0x009d67,0x003828,0x45d992]
            ]
            for n in 0..<3 {
                let a = cut.ring(levels[n]), b = cut.ring(levels[n+1])
                let flash = hot && !down ? Cut.flash(progress,n) : 0
                for j in 0..<8 {
                    let k = (j+1)%8
                    let face = polygon([a[j],a[k],b[k],b[j]])
                    let offset = [0,2,3,0,2,1,4,1][j]
                    let colors = (0..<5).map { shade(tones[n][($0+offset)%5]) }
                    let stops: [CGFloat] = [0,0.27,0.32,0.72,1]
                    let facets = zip(colors,stops).map { Gradient.Stop(color:$0,location:$1) }
                    g.fill(face,with:.linearGradient(Gradient(stops:facets),startPoint:a[j],endPoint:a[k]))
                    g.fill(face,with:.color(shade(0x00ff91).opacity(bright*0.24)))
                    if flash > 0 { g.fill(face,with:.color(shade(0xe2fff1).opacity(flash*0.89))) }
                    if down { g.fill(face,with:.color(.black.opacity(0.32))) }
                }
            }
            guard !small else { return }
            let b = cut.box
            let w = cut.corner * 0.45
            for sx: CGFloat in [-1,1] {
                for sy: CGFloat in [-1,1] {
                    var h = g
                    h.translateBy(x:b.midX+sx*(b.width/2-cut.corner*0.46),
                                  y:b.midY+sy*(b.height/2-cut.corner*0.46))
                    h.rotate(by:.radians(Double(sx*sy) * Double.pi/4))
                    let tip = Path(roundedRect:CGRect(x:-w*0.92,y:-w/2,width:w*1.84,height:w),cornerRadius:w/2)
                    h.stroke(tip,with:.color(shade(0x59330d)),lineWidth:1.35)
                    h.fill(tip,with:.linearGradient(Gradient(colors:[0xffdc70,0xfff9c7,0xecad37,0x975019,0xffce58].map(shade)),startPoint:CGPoint(x:0,y:-w/2),endPoint:CGPoint(x:0,y:w/2)))
                }
            }
        }
    }
}
