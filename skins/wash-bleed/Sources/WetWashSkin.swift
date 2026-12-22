import DockMagicKit
import SwiftUI

struct WetWashSkin: DockSkin {
    let id = "wet-wash"
    let name = "Wet Wash"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear,
                   selected: Color(red: 0.10, green: 0.45, blue: 0.61).opacity(0.105),
                   text: Color(red: 0.032, green: 0.104, blue: 0.165),
                   secondaryText: Color(red: 0.075, green: 0.155, blue: 0.23),
                   separator: Color(red: 0.22, green: 0.31, blue: 0.37).opacity(0.72))
    }
    func background(_ c: SkinContext) -> some View { WetWashSkinBackground(c: c) }
}

struct Sheet {
    let size: CGSize
    let side: Bool
    let start: Double
    let end: Double
    var length: Double { side ? size.height : size.width }
    var breadth: Double { side ? size.width : size.height }
    var span: Double { end-start }

    init(size: CGSize, side: Bool, tiles: [CGRect], pin: CGRect?, divider: CGRect?) {
        self.size = size
        self.side = side
        let full = side ? size.height : size.width
        start = side ? (pin?.maxY ?? 0) : 0
        let last = tiles.last.map { side ? $0.maxY : $0.maxX }
        let boundary = divider.map { side ? $0.minY : $0.minX }
        end = max(start, min(full, boundary ?? last ?? full))
    }

    func point(_ along: Double, _ across: Double) -> CGPoint {
        side ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
    }

    // Long and short dimensions adapt independently. All marks are drawn in
    // the screen's coordinate system, including the grain and the drop.
    func frame(_ along: Double, _ across: Double, _ width: Double, _ height: Double) -> CGRect {
        let origin = point(along-width/2, across-height/2)
        return CGRect(origin: origin, size: side ? CGSize(width:height,height:width) : CGSize(width:width,height:height))
    }

    func edgeOffset(_ distance: Double, _ edge: Int) -> Double {
        let n = Double(edge)*17.1
        let torn = 1.23*Grain.noise(distance/21,n) + 0.94*Grain.noise(distance/5,n+4)
        let fringe = 0.71*Grain.noise(distance/1.78,n) + 0.55*Grain.hash(Int(distance*2),edge)
        return max(0.52, min(4.3,2.27+torn+fringe))*min(1,breadth/52)
    }

    func deckle() -> Path {
        var path = Path()
        let w = size.width, h = size.height
        for edge in 0..<4 {
            let length = edge%2 == 0 ? w : h
            let steps = max(1,Int(ceil((length-6)*1.35)))
            for i in 0...steps {
                let t = 3 + (length-6)*Double(i)/Double(steps)
                let offset = edgeOffset(t,edge)
                let p: CGPoint
                switch edge {
                case 0: p = CGPoint(x:t,y:offset)
                case 1: p = CGPoint(x:w-offset,y:t)
                case 2: p = CGPoint(x:w-t,y:h-offset)
                default: p = CGPoint(x:offset,y:h-t)
                }
                if edge == 0 && i == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
        }
        path.closeSubpath()
        return path
    }

    var count: Int { max(3,Int((span / max(1,breadth*1.18)).rounded())) }
    var step: Double { span/Double(count) }

    func wash(_ i: Int) -> CGRect {
        let offset = 0.48 + 0.11*sin(Double(i)*3.61)
        let across = 0.15 + 0.11*sin(Double(i)*2.59)
        let height = 1.61 + 0.17*cos(Double(i)*4.2)
        return frame(start+(Double(i)+offset)*step, breadth*(i%2 == 0 ? across : 1-across),
                     step*(2.74+0.28*sin(Double(i)*1.43)), height*breadth)
    }

    static func bloom(_ seconds: Double) -> Double {
        0.5 - 0.5*cos(seconds*(2 * .pi / 31))
    }

    func drawPaper(_ g: inout GraphicsContext) {
        let outline = deckle()
        g.clip(to:outline)
        let paper = Image(decorative:Grain.paper,scale:2)
        g.fill(Path(CGRect(origin:.zero,size:size)),with:.tiledImage(paper))
        guard span > 0 else { return }
        g.drawLayer { layer in
            layer.clip(to: Path(frame((start+end)*0.5,breadth/2,span,breadth)))
            for i in 0..<count {
                let index = [0,1,2,0,2,1][i%6]
                layer.stamp(index, in:wash(i), opacity:0.90)
            }
            // Lift colour out of the middle as if with clean water.
            layer.blendMode = .destinationIn
            let shoulder = min(0.21,(side ? 9 : 13)/breadth)
            let veil = Gradient(stops:[.init(color:.white,location:0),
                                       .init(color:.white.opacity(0.42),location:shoulder),
                                       .init(color:.white.opacity(0.30),location:0.5),
                                       .init(color:.white.opacity(0.42),location:1-shoulder),
                                       .init(color:.white,location:1)])
            let whole = Path(CGRect(origin:.zero,size:size))
            layer.fill(whole,with:.linearGradient(veil,startPoint:.zero,endPoint:point(0,breadth)))
            let fade = min(0.24,breadth*0.51/span)
            let ends = Gradient(stops:[.init(color: start>0 ? .clear : .white,location:0),
                                       .init(color:.white,location:fade),
                                       .init(color:.white,location:1-fade),
                                       .init(color:.clear,location:1)])
            layer.fill(whole,with:.linearGradient(ends,startPoint:point(start,0),endPoint:point(end,0)))
        }
        g.stroke(outline,with:.color(.white.opacity(0.76)),lineWidth:2.5)
    }

    func drift(_ g: inout GraphicsContext, time: Double) {
        guard span > 0 else { return }
        g.clip(to: Path(frame((start+end)*0.5,breadth/2,span,breadth)))
        let a = Self.bloom(time)
        let first = min(count-2,count/4)
        let second = min(count-1,(count*3)/4)
        for (i,p) in [(first,a),(second,1-a)] {
            let y = i%2 == 0 ? 0.89 : 0.11
            let rect = frame(start+(Double(i)+0.5)*step, y*breadth,
                             (1.05+0.28*p)*step,(0.91+0.23*p)*breadth)
            g.stamp(i == first ? 0 : 1,in:rect,opacity:0.06+0.255*p)
        }
    }
}

extension GraphicsContext {
    mutating func stamp(_ index: Int, in bounds: CGRect, opacity strength: Double) {
        var brush = self
        brush.opacity = strength
        brush.draw(Image(decorative:Pigment.washes[index],scale:2),in:bounds)
    }
}

struct PaintDrop {
    let spread: Double
    let dry: Double
    let fall: Double

    init(age: Double) {
        let impact = Grain.clamp(age/0.15)
        fall = (1-impact*impact)
        let w = Grain.clamp((age-0.10)/0.90)
        spread = 1-pow(1-w,3)
        let d = Grain.clamp((age-0.70)/1.55)
        dry = d*d*(3-2*d)
    }

    func bounds(_ tile: CGRect, sheet: Sheet) -> CGRect {
        let unit = min(tile.width,tile.height)
        let pad = min(5,unit*0.09)
        let room = sheet.frame((sheet.start+sheet.end)/2, sheet.breadth/2, sheet.span, sheet.breadth)
            .intersection(CGRect(origin:.zero,size:sheet.size).insetBy(dx:3,dy:3))
        let w = min(tile.width+pad*2,2*min(tile.midX-room.minX,room.maxX-tile.midX))
        let h = min(tile.height+pad*2,2*min(tile.midY-room.minY,room.maxY-tile.midY))
        // A round bead falls in screen space even on a panoramic tile.
        let bead = unit*0.30
        let width = max(bead,w)*spread + bead*(1-spread)
        let height = max(bead,h)*spread + bead*(1-spread)
        return CGRect(x:tile.midX-width/2,y:tile.midY-height/2-unit*fall*0.26,
                      width:width,height:height)
    }

    func draw(_ g: inout GraphicsContext, tile: CGRect, sheet: Sheet, pressed: Bool) {
        let rect = bounds(tile,sheet:sheet)
        var layer = g
        let strength = pressed ? 1 : 0.89
        if dry < 1 {
            layer.opacity = strength*(1-dry)
            layer.draw(Image(decorative:Pigment.wet,scale:2),in:rect)
        }
        if dry > 0 {
            layer.opacity = strength*dry
            layer.draw(Image(decorative:Pigment.dried,scale:2),in:rect)
        }
    }
}

struct WetWashSkinBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var landed: Date?
    var focus: Int? { c.pressedIndex ?? c.hoveredIndex }

    var control: CGRect? {
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        let sheet = Sheet(size:c.size,side:c.edge != .bottom,tiles:c.tiles,pin:c.pinButton,divider:c.separator)
        ZStack {
            Canvas { g,_ in sheet.drawPaper(&g) }
            DMAnimation(c, fps: 4) { t in
                Canvas { g,_ in sheet.drift(&g,time:t) }
            }
            .blendMode(.sourceAtop)
            if let button = control {
                Canvas { g,_ in
                    g.opacity = c.pressedControl == nil ? 0.62 : 0.95
                    g.draw(Image(decorative:Pigment.dried,scale:2),in:button)
                }
                .blendMode(.sourceAtop)
            } else if let i = focus, c.tiles.indices.contains(i) {
                let tile = c.tiles[i]
                Group {
                    if let began = landed, !reduceMotion {
                        DMAnimation(c, fps: 15) { _ in
                            let age = -began.timeIntervalSinceNow
                            Canvas { g,_ in
                                PaintDrop(age:age).draw(&g,tile:tile,sheet:sheet,pressed:c.pressedIndex == i)
                            }
                            .onChange(of:age) { _, elapsed in
                                if elapsed >= 2.25 && landed == began { landed = nil }
                            }
                        }
                    } else {
                        Canvas { g,_ in
                            PaintDrop(age:3).draw(&g,tile:tile,sheet:sheet,pressed:c.pressedIndex == i)
                        }
                    }
                }
                .blendMode(.sourceAtop)
            }
        }
        .compositingGroup()
        .onChange(of:focus) { _,index in landed = index == nil ? nil : Date() }
    }
}
