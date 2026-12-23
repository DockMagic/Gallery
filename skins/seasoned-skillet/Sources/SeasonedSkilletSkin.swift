import SwiftUI
import DockMagicKit

struct SeasonedSkilletSkin: DockSkin {
    let id = "seasoned-skillet"
    let name = "Seasoned Skillet"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: iron(0xe69443).opacity(0.08), text: iron(0xfff5df),
                   secondaryText: iron(0xe2cfb4), separator: iron(0x988978))
    }
    func background(_ c: SkinContext) -> some View { Griddle(c: c) }
}

private func iron(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct Casting {
    let side: Bool
    let size: CGSize
    let reach: CGFloat
    var breadth: CGFloat { side ? size.width : size.height }
    var unit: CGFloat { breadth / 60 }
    var pan: CGRect {
        CGRect(x: 0, y: 0, width: size.width - (side ? 0 : reach),
               height: size.height - (side ? reach : 0))
    }
    init(side: Bool, size: CGSize, occupied: [CGRect]) {
        self.side = side
        self.size = size
        let end = occupied.map { side ? $0.maxY : $0.maxX }.max() ?? 0
        reach = min((side ? size.width : size.height)*0.29,
                    max(0, (side ? size.height : size.width) - end))
    }
    var handle: CGRect {
        let span = 46*unit, depth = reach + 7*unit
        return side
            ? CGRect(x:pan.midX-span/2,y:pan.maxY-7*unit,width:span,height:depth)
            : CGRect(x:pan.maxX-7*unit,y:pan.midY-span/2,width:depth,height:span)
    }
    var hole: CGRect {
        let crossbar = min(7.5*unit,reach*0.47)
        return side
            ? CGRect(x:handle.minX+10*unit,y:pan.maxY-3*unit,width:26*unit,height:reach-crossbar+3*unit)
            : CGRect(x:pan.maxX-3*unit,y:handle.minY+10*unit,width:reach-crossbar+3*unit,height:26*unit)
    }
    func clearFloor(_ r: CGRect) -> CGRect {
        let w = wall(r)
        return r.insetBy(dx:min(1.65,w*0.44),dy:w*0.91)
    }
    func spread(_ r: CGRect) -> CGFloat {
        min(wall(r)*0.69,side ? 1.45 : 2.55)
    }
    func wall(_ r: CGRect) -> CGFloat {
        min(min(r.width,r.height)*0.10, unit*4.35)
    }
}

private func shape(_ r: CGRect, _ radius: CGFloat, _ inset: CGFloat = 0) -> Path {
    Path(roundedRect: r.insetBy(dx: inset, dy: inset), cornerRadius: max(0,radius-inset))
}

private func bevel(_ g: inout GraphicsContext, _ r: CGRect, _ radius: CGFloat,
                   _ depth: CGFloat, _ colors: [Int]) {
    g.fill(shape(r,radius,depth), with: .linearGradient(Gradient(colors: colors.map(iron)),
        startPoint: CGPoint(x:r.midX,y:r.minY),
        endPoint: CGPoint(x:r.midX,y:r.maxY)))
}

// One fixed patch of coarse sand casting, repeated underneath the wells.
private struct Sand {
    static let patch: Image = {
        let n = 256
        var seed: UInt32 = 913
        func random() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed >> 8)/16777216
        }
        var z = (0..<(n*n)).map { _ in random()*0.72 }
        for _ in 0..<380 {
            let x = Int(random()*256), y = Int(random()*256)
            let radius = 2 + random()*5
            for j in -7...7 {
                for i in -7...7 {
                    let k = ((y+j)&255)*n + ((x+i)&255)
                    let d = Double(i*i+j*j)/(radius*radius)
                    z[k] -= max(0,1-d)*0.91
                }
            }
        }
        var pixels = [UInt8]()
        for k in z.indices {
            let slope = z[k] - z[(k+257)&65535]
            let level = 45*slope + 17*(z[k]-0.29)
            let value: UInt8 = level > 0 ? 255 : 0
            pixels += [value,value,value,UInt8(min(220,abs(level)*(level > 0 ? 1.25 : 3.0)))]
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let cg = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,
                 bytesPerRow:n*4,space:CGColorSpaceCreateDeviceRGB(),
                 bitmapInfo:CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                 provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
        else { return Image(systemName:"square.fill").renderingMode(.template) }
        return Image(decorative:cg,scale:2)
    }()
}

private struct Griddle: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let cast = Casting(side:c.edge != .bottom,size:c.size,occupied:c.occupied)
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                let u = cast.unit, p = cast.pan, radius = 13*u
                if cast.reach > 3*u {
                    var loop = g
                    let opening = shape(cast.hole,min(5*u,cast.reach*0.35))
                    loop.clip(to:opening,options:.inverse)
                    let h = cast.handle
                    bevel(&loop,h,11*u,0,[0x171717,0x080808])
                    bevel(&loop,h,11*u,0.65*u,[0xccc3af,0x716f66,0xaba28f])
                    bevel(&loop,h,11*u,1.85*u,[0x6f6b61,0x383835,0x4f4c46])
                    loop.stroke(opening,with:.color(iron(0x151411)),lineWidth:3*u)
                    loop.fill(shape(h,11*u,0.9*u),with:.tiledImage(Sand.patch,scale:u))
                }
                bevel(&g,p,radius,0,[0x151515,0x050505])
                bevel(&g,p,radius,0.8*u,[0x99968d,0x494844,0x242422])
                bevel(&g,p,radius,2*u,[0x555451,0x292928,0x121212])
                bevel(&g,p,radius,4.4*u,[0x161615,0x30302f,0x64615c])
                bevel(&g,p,radius,5.6*u,[0x393937,0x252525,0x393937])
                for r in c.tiles {
                    let w = cast.wall(r)
                    bevel(&g,r,2.48*w,-0.34*w,[0x080808,0x141414,0x070707])
                    bevel(&g,r,2.48*w,-0.15*w,[0x716f68,0x474745,0x363634,0x575651])
                    bevel(&g,r,2.48*w,0.32*w,[0x262625,0x0a0a09,0x222221,0x84817b])
                    bevel(&g,r,2.48*w,0.76*w,[0x030303,0x080808,0x292927])
                }
                g.fill(shape(p,radius,1.6*u),with:.tiledImage(Sand.patch,scale:u))
                for r in c.tiles {
                    let w = cast.wall(r)
                    bevel(&g,r,2.48*w,w,[0x0b0b0a,0x161615,0x191918,0x131312])
                }
                for (button,key) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let button, c.hoveredControl == key || c.pressedControl == key {
                        g.fill(shape(button,5*u),with:.color(iron(0xff7024).opacity(c.pressedControl == key ? 0.48 : 0.24)))
                    }
                }
            }
            ForEach(Array(c.tiles.indices),id:\.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let lit = c.hoveredIndex == i || down
                if lit {
                    let pad = cast.spread(r)
                    ZStack {
                        Ember(cast:cast,tile:r,down:down)
                        DMAnimation(c,fps:9) { t in
                            Oil(cast:cast,tile:r,time:t)
                        }
                    }
                    .frame(width:r.width+2*pad,height:r.height+2*pad)
                    .position(x:r.midX,y:r.midY)
                    .transition(.modifier(active: HeatFront(level:0,vertical:cast.side), identity: HeatFront(level:1,vertical:cast.side)))
                }
            }
        }
        .animation(reduce ? nil : .easeInOut(duration:c.hoveredIndex == nil ? 1.25 : 0.85),value:c.hoveredIndex)
    }
}

private struct Ember: View {
    let cast: Casting
    let tile: CGRect
    let down: Bool
    var body: some View {
        Canvas { g,size in
            let w = cast.wall(tile), pad = cast.spread(tile)
            let r = CGRect(origin:.zero,size:size).insetBy(dx:pad,dy:pad)
            let floor = cast.clearFloor(r)
            g.clip(to:shape(floor,w*1.15),options:.inverse)
            let start = CGPoint(x:r.midX,y:r.minY)
            let end = CGPoint(x:r.midX,y:r.maxY)
            // Scatter a little light on the exposed iron beyond the lip.
            for i in 1...4 {
                let d = pad*CGFloat(i)/4
                g.opacity = 0.18
                g.fill(shape(r,w*2.48,-d),with:.linearGradient(
                    Gradient(colors:[iron(0x732108),iron(0xff540d)]),startPoint:start,endPoint:end))
            }
            g.opacity = down ? 1 : 0.89
            let wall = shape(r,w*2.48,-0.23*w)
            let light = down ? [0xb74b15,0xeb5410,0xff9421,0xffd47c] : [0x69240f,0x8e2909,0xdf4309,0xff8723]
            g.fill(wall,with:.linearGradient(Gradient(colors:light.map(iron)),startPoint:start,endPoint:end))
            g.opacity = 1
            g.blendMode = .multiply
            let origin = CGPoint(x:pad-tile.minX,y:pad-tile.minY)
            g.fill(wall,with:.tiledImage(Sand.patch,origin:origin,scale:cast.unit))
            g.stroke(wall,with:.color(iron(0x8e6648)),lineWidth:w*0.39)
            g.blendMode = .normal
            g.stroke(shape(floor,w*1.15),with:.color(iron(0x3e1003).opacity(0.76)),lineWidth:w*0.66)
        }
    }
}

private struct Oil: View {
    let cast: Casting
    let tile: CGRect
    let time: Double
    var body: some View {
        Canvas { g,size in
            let w = cast.wall(tile), pad = cast.spread(tile)
            let r = CGRect(origin:.zero,size:size).insetBy(dx:pad,dy:pad)
            let floor = cast.clearFloor(r)
            g.clip(to:shape(floor,w*1.15),options:.inverse)
            let length = floor.width - 3*w
            let left = floor.midX-length/2
            for row in [0,1] {
                let sign: CGFloat = row == 0 ? -1 : 1
                let y = row == 0 ? floor.minY : floor.maxY
                g.opacity = row == 0 ? 0.42 : 1
                var film = Path()
                let steps = max(8,Int(length/2))
                film.move(to:CGPoint(x:left,y:y))
                for i in 0...steps {
                    let x = length*CGFloat(i)/CGFloat(steps)
                    let wave = sin(Double(x)*0.26+time*1.35) + 0.48*sin(Double(x)*0.57-time)
                    let depth = w*(0.26+wave*0.11)
                    film.addLine(to:CGPoint(x:left+x,y:y+sign*depth))
                }
                film.addLine(to:CGPoint(x:left+length,y:y))
                film.closeSubpath()
                let glint = left + length*0.23*sin(time*1.12+Double(sign))
                let colors: [Color] = [.clear,iron(0xffdb87),.clear,.clear,iron(0xfff6da),iron(0xc46519),.clear]
                g.fill(film,with:.linearGradient(Gradient(colors:colors),
                    startPoint:CGPoint(x:glint,y:y),endPoint:CGPoint(x:glint+length,y:y)))
            }
            for (fraction,scale) in [(0.16,0.36),(0.24,0.19),(0.78,0.31)] {
                let a = w*scale
                let x = left+length*fraction
                let y = floor.maxY+a*1.13
                let bead = CGRect(x:x-a*1.25,y:y-a,width:2.5*a,height:2*a)
                g.fill(Path(ellipseIn:bead),with:.radialGradient(
                    Gradient(colors:[iron(0xfff9dd),iron(0xffbd59),iron(0x652002)]),
                    center:CGPoint(x:x+a*0.38*sin(time*1.7+Double(x)),y:y-a*0.38),startRadius:0,endRadius:a*1.2))
            }
        }
    }
}

// The warm front spreads from the middle without moving the cast edge.
private struct HeatFront: AnimatableModifier {
    var level: Double
    var vertical: Bool
    var animatableData: Double {
        get { level }
        set { level = newValue }
    }
    func body(content: Content) -> some View {
        let edge = Color.white.opacity(max(0,min(1,level*1.55-0.55)))
        let core = Color.white.opacity(max(0,min(1,level*1.65)))
        content.mask(LinearGradient(colors:[edge,core,edge],
                                    startPoint:vertical ? .top : .leading,
                                    endPoint:vertical ? .bottom : .trailing))
    }
}
