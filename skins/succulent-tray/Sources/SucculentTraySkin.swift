import SwiftUI
import DockMagicKit

func pigment(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct SucculentTraySkin: DockSkin {
    let id = "succulent-tray"
    let name = "Succulent Tray"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: pigment(0x376c61).opacity(0.09),
                   text: pigment(0x182e29), secondaryText: pigment(0x443632), separator: pigment(0x895039))
    }
    func background(_ c: SkinContext) -> some View { Garden(c: c) }
}

func plateRadius(_ rect: CGRect) -> CGFloat {
    min(26, min(rect.width,rect.height)*0.42)
}

struct Plant {
    let p: CGPoint
    let radius: CGFloat
    let kind: Int
    func distance(_ frame: CGRect) -> CGFloat {
        hypot(max(frame.minX-p.x, p.x-frame.maxX, 0), max(frame.minY-p.y, p.y-frame.maxY, 0))
    }
    static func layout(_ size: CGSize, _ side: Bool, _ tiles: [CGRect], _ avoid: [CGRect]) -> [Plant] {
        let width = side ? size.width : size.height
        let length = side ? size.height : size.width
        var result = [Plant]()
        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            CGPoint(x: side ? across : along, y: side ? along : across)
        }
        func start(_ rect: CGRect) -> CGFloat { side ? rect.minY : rect.minX }
        func end(_ rect: CGRect) -> CGFloat { side ? rect.maxY : rect.maxX }

        // Keep each centre in the seam. Only the tips can extend into
        // the padding at the rounded ends of neighbouring plates.
        for (i, pair) in zip(tiles, tiles.dropFirst()).enumerated() {
            let gap = start(pair.1) - end(pair.0)
            guard gap > 0 else { continue }
            let join = end(pair.0)+gap/2
            let wideNext = end(pair.1)-start(pair.1) > width*1.6
            let far = side ? i.isMultiple(of:2) : !wideNext && (i%3 != 0)
            let allowance = min(max(6,width * (side ? 0.124 : 0.098)), 10)
            let r = min(26, width/2-7, gap/2+allowance)
            guard r >= 8 else { continue }
            let inset = r+7
            let center = point(join, far ? width-inset : inset)
            let plant = Plant(p:center, radius:r, kind:i%3)
            guard join >= inset, join <= length-inset,
                  avoid.allSatisfy({ plant.distance($0) >= r+1 }),
                  result.allSatisfy({ hypot(center.x-$0.p.x,center.y-$0.p.y) >= r+$0.radius+2 }) else { continue }
            result.append(plant)
        }

        // Grow a single connected group in the control pocket. On a side
        // Dock the offsets follow the pin around the first rounded corner.
        let first = tiles.first.map(start) ?? length
        let last = tiles.last.map(end) ?? 0
        let lo = side ? 6 : max(last, length-width*1.5)
        let hi = side ? min(first+width*0.21,length-6) : length-6
        var group = [Plant]()
        for k in 0..<3 {
            var best: Plant?
            var score = -CGFloat.infinity
            for a in stride(from:lo+8,through:hi-8,by:1) {
                for b in stride(from:CGFloat(14),through:width-14,by:1) {
                    let p = point(a,b)
                    var r = min(23,a-lo,hi-a,b-6,width-b-6)
                    let candidate = Plant(p:p,radius:r,kind:(k+2)%3)
                    for rect in avoid { r = min(r,candidate.distance(rect)-1.5) }
                    guard r >= 8 else { continue }
                    if side && a+r > first {
                        guard abs(b-width/2) >= width*0.23 else { continue }
                    }
                    guard result.allSatisfy({ hypot(p.x-$0.p.x,p.y-$0.p.y) >= r+$0.radius+2 }) else { continue }
                    var merit = r
                    if let main = group.first {
                        let d = hypot(p.x-main.p.x,p.y-main.p.y)
                        r = min(r,main.radius*0.92)
                        guard d >= (main.radius+r)*0.49, d <= (main.radius+r)*0.78,
                              group.dropFirst().allSatisfy({ hypot(p.x-$0.p.x,p.y-$0.p.y) >= (r+$0.radius)*0.76 }) else { continue }
                        merit = r-abs(d-(main.radius+r)*0.54)*0.8 + min(3,abs(p.x-main.p.x))*0.42
                    } else {
                        merit -= abs(b-width/2)*0.04
                    }
                    if merit > score {
                        score = merit
                        best = Plant(p:p,radius:r,kind:candidate.kind)
                    }
                }
            }
            guard let best else { break }
            group.append(best)
        }
        result.append(contentsOf:group.reversed())
        return result
    }
}

func sunlight(_ seconds: Double) -> Double { 0.06 + 0.045*sin(seconds * .pi/150) }

struct Garden: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let avoid = [c.separator,c.pinButton,c.settingsButton,c.addButton].compactMap{$0}
        let plants = Plant.layout(c.size,c.edge != .bottom,c.tiles,avoid)
        let focus = c.pressedIndex ?? c.hoveredIndex
        let frame = c.tiles.indices.first(where: {$0 == focus}).map { c.tiles[$0] }
        let active = frame.flatMap { f in
            plants.indices.min { a,b in
                func score(_ i:Int) -> CGFloat {
                    let p = plants[i]
                    return p.distance(f)*10 + hypot(p.p.x-f.midX,p.p.y-f.midY)
                }
                return score(a)<score(b)
            }
        }
        ZStack(alignment: .topLeading) {
            Canvas { g,size in
                let bounds = CGRect(origin:.zero,size:size)
                func layer(_ d:CGFloat, _ colors:[Int]) {
                    g.fill(Path(roundedRect:bounds.insetBy(dx:d,dy:d),cornerRadius:10-d),
                           with:.linearGradient(Gradient(colors:colors.map(pigment)), startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)))
                }
                layer(0,[0xc5704a,0x923f2a])
                layer(1,[0xffbc88,0xde8055,0xf29867])
                layer(5,[0x8e462c,0xc67c50])
                layer(6,[0xf1d7b6,0xffebcd,0xf3d9b9])
                g.clip(to:Path(roundedRect:bounds.insetBy(dx:6,dy:6),cornerRadius:4))
                var seed: UInt64 = 127
                func noise() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 40)/16777216
                }
                for i in 0..<Int(size.width*size.height/32) {
                    let x = noise()*size.width, y = noise()*size.height
                    let w = 1.6+noise()*4, h = w*(0.46+0.42*noise())
                    let stone = CGRect(x:x,y:y,width:w,height:h)
                    g.fill(Path(ellipseIn:stone.offsetBy(dx:0.3,dy:0.7)),with:.color(pigment(0x9a6248).opacity(0.28)))
                    g.fill(Path(ellipseIn:stone),with:.color(pigment([0xffefd3,0xdfbf99,0xf8e4c8,0xe1bb90,0xfff5de][i%5])))
                }
            }
            DMAnimation(c, fps: 1) { t in
                LinearGradient(colors:[Color.white.opacity(sunlight(t)),.clear,Color.yellow.opacity(sunlight(t)*0.5)],startPoint:.topLeading,endPoint:.bottomTrailing)
            }
            if let frame {
                RoundedRectangle(cornerRadius:plateRadius(frame), style:.circular)
                    .stroke(pigment(c.pressedIndex == nil ? 0x155946 : 0x9d422c),lineWidth:2.8)
                    .frame(width:max(1,frame.width-1.4),height:max(1,frame.height-1.4))
                    .position(x:frame.midX,y:frame.midY)
            }
            Canvas { g,_ in
                func plate(_ f:CGRect,_ hot:Bool, button:Bool = false) {
                    let shape = Path(roundedRect:f.insetBy(dx:0.7,dy:0.7),cornerRadius:button ? 7 : plateRadius(f))
                    g.fill(shape,with:.color(pigment(hot ? 0xffdf73 : 0xfff7e2).opacity(hot ? 0.42 : 0.47)))
                    if hot && button {
                        g.stroke(shape,with:.color(pigment(c.pressedIndex == nil ? 0x26705f : 0x9d422c)),lineWidth:2.3)
                    }
                }
                for (i,t) in c.tiles.enumerated() { plate(t,i == focus) }
                for (button,control) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let button { plate(button,c.hoveredControl == control || c.pressedControl == control,button:true) }
                }
            }
            ForEach(plants.indices,id:\.self) { i in
                let plant = plants[i]
                Rosette(kind:plant.kind, opening:active == i ? 1 : 0)
                    .frame(width:plant.radius*2,height:plant.radius*2)
                    .position(plant.p)
                    .zIndex(active == i ? 2 : 1)
                    .animation(reduced ? nil : .easeOut(duration:0.32),value:active)
            }
        }
    }
}

struct Rosette: View, Animatable {
    let kind:Int
    var opening:CGFloat
    var animatableData:CGFloat {
        get { opening }
        set { opening = newValue }
    }
    var body: some View {
        Canvas { g,size in draw(&g,size) }
    }
    func draw(_ g: inout GraphicsContext,_ size: CGSize) {
            let r = size.width/2
            g.translateBy(x:r,y:r)
            let palette = [[0x214849,0x649995,0xc3e5d8],[0x3f5934,0x91ae69,0xe3eda9],[0x753c53,0xca7988,0xffc6b2]][kind]
            let scale = r*(0.81+0.16*opening)
            g.fill(Path(ellipseIn:CGRect(x:-scale*0.88,y:-scale*0.78,width:scale*1.76,height:scale*1.76)),with:.color(pigment(0x583722).opacity(0.34)))
            for level in 0...1 {
                let count = level == 0 ? 7 : 5
                let l = scale*(level == 0 ? 1 : 0.61+opening*0.1)
                for j in 0..<count {
                    var leaf = g
                    let offset = CGFloat(level)*0.45 + CGFloat(kind)*0.7 + opening*0.17
                    leaf.rotate(by:.radians(CGFloat(j)*2 * .pi/CGFloat(count) + offset))
                    leaf.scaleBy(x:l,y:l)
                    let tip = CGPoint(x:0,y:-1)
                    var path = Path()
                    path.move(to:.zero)
                    path.addCurve(to:tip,control1:CGPoint(x:-0.68,y:-0.28),control2:CGPoint(x:-0.46,y:-0.81))
                    path.addCurve(to:.zero,control1:CGPoint(x:0.49,y:-0.8),control2:CGPoint(x:0.62,y:-0.28))
                    leaf.fill(path,with:.linearGradient(Gradient(colors:palette.map(pigment)),startPoint:CGPoint(x:0.14,y:-0.08),endPoint:CGPoint(x:-0.14,y:-0.97)))
                    leaf.stroke(path,with:.color(pigment(palette[0])),style:StrokeStyle(lineWidth:0.055,lineJoin:.round))
                    var fold = Path()
                    fold.move(to:tip)
                    fold.addQuadCurve(to:CGPoint(x:0,y:-0.26),control:CGPoint(x:-0.54,y:-0.64))
                    leaf.fill(fold,with:.color(.white.opacity(0.32)))
                }
            }
            if opening > 0 {
                let s = min(14,r*0.76)*min(1,opening*1.2)
                g.translateBy(x:0,y:-r*0.13*opening)
                for _ in 0..<5 {
                    let petal = Path(ellipseIn:CGRect(x:-s*0.39,y:-s,width:s*0.78,height:s*1.1))
                    g.fill(petal,with:.linearGradient(Gradient(colors:[pigment(0xffaf86),pigment(0xf32250)]),startPoint:CGPoint(x:0,y:-s),endPoint:.zero))
                    g.stroke(petal,with:.color(pigment(0x96243b)),lineWidth:0.7)
                    g.rotate(by:.degrees(72))
                }
                g.fill(Path(ellipseIn:CGRect(x:-s*0.34,y:-s*0.34,width:s*0.68,height:s*0.68)),with:.color(pigment(0xffef75)))
            }
        }
    }
