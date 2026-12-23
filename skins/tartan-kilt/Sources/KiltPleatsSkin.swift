import DockMagicKit
import SwiftUI

struct KiltPleatsSkin: DockSkin {
    let id = "kilt-pleats"
    let name = "Kilt Pleats"
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .white.opacity(0.04),
                   text: .white, secondaryText: .white, separator: .white.opacity(0.68))
    }
    func background(_ c: SkinContext) -> some View { Kilt(c: c) }
}

enum Wool {
    // Two over, two under. The same yarn sequence runs in both directions.
    static func yarn(_ i: Int) -> (Int,Int,Int) {
        let d = abs((i + 64) % 128 - 64)
        switch d {
        case 0...2: return (222,39,51)
        case 3...6, 39...42, 55...58: return (4,17,27)
        case 7...15: return (17,51,96)
        case 16...18: return (235,226,198)
        case 19...23, 43...54: return (10,27,55)
        case 24...38: return (9,153,96)
        default: return (9,111,71)
        }
    }
    static let image: CGImage? = {
        let n = 384
        var bytes = [UInt8]()
        bytes.reserveCapacity(n*n*4)
        var seed: UInt32 = 443
        for y in 0..<n {
            let a = yarn(y)
            for x in 0..<n {
                let b = yarn(x)
                seed = seed &* 1664525 &+ 1013904223
                let grain = Int(seed >> 27) - 16
                let w = [9,7,1,3][(x+y)%4]
                func channel(_ u:Int,_ v:Int) -> UInt8 {
                    UInt8(clamping: (u*w + v*(10-w))/10 + grain)
                }
                bytes.append(channel(a.0,b.0))
                bytes.append(channel(a.1,b.1))
                bytes.append(channel(a.2,b.2))
                bytes.append(255)
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }()

    static func draw(_ g: inout GraphicsContext, _ rect:CGRect, _ origin:CGPoint, _ scale:CGFloat) {
        g.fill(Path(rect),with:.color(Color(red:0.02,green:0.2,blue:0.18)))
        if let image {
            let cloth = Image(decorative:image,scale:2)
            var loom = g
            loom.translateBy(x:origin.x,y:origin.y)
            loom.scaleBy(x:scale,y:scale)
            let local = CGRect(x:(rect.minX-origin.x)/scale,y:(rect.minY-origin.y)/scale,
                               width:rect.width/scale,height:rect.height/scale)
            loom.fill(Path(local),with:.tiledImage(cloth))
        }
    }
}

struct Cut {
    let r: CGRect
    let s: CGFloat
    let pull: CGFloat
    var endInset: CGFloat {
        min(r.width*0.085, (r.width > r.height*1.6 ? 2.0 : 5.0)*s)
    }
    var face: CGRect {
        r.insetBy(dx:endInset+pull*s,dy:(3.6+pull*1.45)*s)
    }
    var notch: CGFloat { 6*s }
    var buckle: CGFloat { endInset + 3*s + notch*pull }
    var reach: CGFloat { min(1,max(0,pull)) }
    var fringe: CGFloat { min(6,max(5,5.6*s)) }
    func glowDistance(half: CGFloat, sett: CGFloat) -> CGFloat {
        (half+8*sett)*reach
    }

    static func folds(from: CGFloat, to: CGFloat, height: CGFloat, scale: CGFloat) -> [CGRect] {
        let width = to-from
        guard width > 0 else { return [] }
        let count = width > 22*scale ? 3 : 2
        let step = width/CGFloat(count)
        return (0..<count).map { CGRect(x:from+CGFloat($0)*step,y:0,width:step,height:height) }
    }
}

struct Kilt: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let h = side ? c.size.width : c.size.height
        let length = side ? c.size.height : c.size.width
        let s = max(0.58,h/78) * (side ? 1.04 : 1)
        let tiles = c.tiles.map { r in
            side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
        }
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                let bar = CGRect(x:0,y:0,width:length,height:h)
                Wool.draw(&g,bar,CGPoint(x:7*s,y:4*s),s*1.13)
                for (i,pair) in zip(tiles,tiles.dropFirst()).enumerated() {
                    let left = Cut(r:pair.0,s:s,pull:0).face
                    let right = Cut(r:pair.1,s:s,pull:0).face
                    let strips = Cut.folds(from:left.maxX,to:right.minX,height:h,scale:s)
                    for (j,strip) in strips.enumerated() {
                        let phase = CGFloat((i*11+j*23)%53)
                        let offset = CGPoint(x:strip.midX-(j == 1 ? 15 : 1)*s,y:(phase+3)*s)
                        Wool.draw(&g,strip,offset,s*0.96)
                        let ridge = Gradient(stops:[
                            .init(color:.white.opacity(0.44),location:0),
                            .init(color:.white.opacity(0.1),location:0.19),
                            .init(color:.clear,location:0.36),
                            .init(color:.black.opacity(0.58),location:0.72),
                            .init(color:.black.opacity(0.98),location:1)
                        ])
                        g.fill(Path(strip),with:.linearGradient(ridge,startPoint:CGPoint(x:strip.minX,y:0),
                                                               endPoint:CGPoint(x:strip.maxX,y:0)))
                    }
                }
                g.fill(Path(bar),with:.linearGradient(Gradient(stops:[
                    .init(color:.white.opacity(0.25),location:0),.init(color:.clear,location:0.05),
                    .init(color:.clear,location:0.89),.init(color:.black.opacity(0.65),location:1)
                ]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
                for control in [c.pinButton,c.settingsButton,c.addButton,c.separator].compactMap({$0}) {
                    let rect = side ? CGRect(x:control.minY,y:control.minX,width:control.height,height:control.width) : control
                    g.fill(Path(roundedRect:rect,cornerRadius:5*s),with:.color(.black.opacity(0.42)))
                }
            }
            ForEach(tiles.indices,id:\.self) { i in
                let r = tiles[i]
                let pressed = c.pressedIndex == i
                let active = c.hoveredIndex == i || pressed
                let amount: CGFloat = pressed ? 1.28 : active ? (c.isPreview ? 0.65 : 1) : 0
                Apron(s:s,side:side,index:i,pull:amount,pressed:pressed)
                    .frame(width:r.width+16*s,height:r.height+16*s)
                    .animation(reduce || c.isPreview || !c.dockVisible ? nil : .easeInOut(duration:pressed ? 0.16 : 0.78),value:amount)
                    .position(x:r.midX,y:r.midY)
                    .id(c.dockVisible)
            }
        }
        .frame(width:length,height:h)
        .transformEffect(side ? CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0) : .identity)
        .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
        .clipped()
    }
}

struct Apron: View, Animatable {
    let s: CGFloat
    let side:Bool
    let index:Int
    var pull: CGFloat
    let pressed: Bool
    var animatableData: CGFloat {
        get { pull }
        set { pull = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let cut = Cut(r:CGRect(origin:.zero,size:size).insetBy(dx:8*s,dy:8*s),s:s,pull:pull)
            let f = cut.face
            let outline = Path(roundedRect:f,cornerRadius:2.4*s)
            let center = CGPoint(x:f.midX,y:f.midY)
            var shadow = g
            shadow.addFilter(.shadow(color:.black.opacity(0.92),radius:1.5*s,x:0,y:(3-pull)*s))
            shadow.fill(outline,with:.color(.black))
            var cloth = g
            cloth.clip(to:outline)
            let sett = s*(1.08+CGFloat(index%3)*0.085)
            // Place the centre of the red warp and weft at the glow origin.
            Wool.draw(&cloth,f,CGPoint(x:center.x-0.25*sett,y:center.y-0.25*sett),sett)
            cloth.fill(outline,with:.color(Color(red:0.014,green:0.06,blue:0.105).opacity(pressed ? 0.84 : 0.64)))
            if pull > 0 {
                glow(&cloth,cut,sett)
            }
            let hem = Gradient(colors:[.white.opacity(0.3),.clear,.clear,.black.opacity(0.65)])
            cloth.stroke(outline,with:.linearGradient(hem,startPoint:CGPoint(x:0,y:f.minY),
                                                      endPoint:CGPoint(x:0,y:f.maxY)),lineWidth:3*s)
            fringe(&g,cut,sett)
            for leading in [true,false] {
                var belt = g
                let lip = (side ? 1.65 : 2.8)*s
                let x = leading ? cut.r.minX : cut.r.maxX
                belt.translateBy(x:x,y:leading ? f.minY-lip : f.maxY+lip)
                belt.scaleBy(x:leading ? s : -s,y:leading ? s : -s)
                let tilt = (2.2+CGFloat(index%3))*(1-cut.reach)
                belt.rotate(by:.degrees(Double(tilt)))
                strap(&belt,cut)
            }
        }
    }

    func glow(_ g: inout GraphicsContext,_ cut:Cut,_ sett:CGFloat) {
        let f = cut.face
        let center = CGPoint(x:f.midX,y:f.midY)
        let red = Color(red:1,green:0.075,blue:0.1)
        for horizontal in [true,false] {
            let half = (horizontal ? f.width : f.height)*0.5
            let distance = cut.glowDistance(half:half,sett:sett)
            let dx = horizontal ? distance : 0
            let dy = horizontal ? 0 : distance
            let start = CGPoint(x:center.x-dx,y:center.y-dy)
            let end = CGPoint(x:center.x+dx,y:center.y+dy)
            var stripe = Path()
            stripe.move(to:start)
            stripe.addLine(to:end)
            let fade = min(0.48,9*sett/max(distance*2,0.01))
            for j in 0...8 {
                let width = CGFloat(18-2*j)*sett
                let strength = [0.016,0.025,0.036,0.045,0.06,0.085,0.10,0.13,0.36][j]
                let light = red.opacity(strength*min(1,cut.reach*2.5))
                let gradient = Gradient(stops:[.init(color:.clear,location:0),
                    .init(color:light,location:fade),.init(color:light,location:1-fade),
                    .init(color:.clear,location:1)])
                g.stroke(stripe,with:.linearGradient(gradient,startPoint:start,endPoint:end),lineWidth:width)
            }
        }
    }

    func fringe(_ g: inout GraphicsContext,_ cut:Cut,_ sett:CGFloat) {
        let f = cut.face
        let recess = CGRect(x:f.minX,y:f.maxY,width:f.width,height:cut.fringe+0.8)
        g.fill(Path(recess),with:.color(.black.opacity(0.81)))
        // Group neighbouring warp threads by dye, with a slight twist at each tip.
        let dyes = [0,4,10,17,21,32,63]
        var strands = Array(repeating:Path(),count:dyes.count)
        let pitch = max(0.63,0.78*s)
        for j in 0..<max(0,Int((f.width-2*s)/pitch)) {
            let x = f.minX+s+CGFloat(j)*pitch
            let yarn = Int(floor((x-f.midX)*2/sett+0.5))
            let key = (yarn%128+128)%128
            let color = Wool.yarn(key)
            let group = dyes.firstIndex { Wool.yarn($0) == color } ?? 0
            let twist = CGFloat(2-j%5)*pitch*0.32
            let drift = CGFloat(((j/5)*13+index)%9-4)*0.24*s
            let length = cut.fringe+CGFloat((j*7)%11-5)*0.16
            strands[group].move(to:CGPoint(x:x,y:f.maxY-0.6*s))
            strands[group].addLine(to:CGPoint(x:x+drift+twist,y:f.maxY+length))
        }
        for (i,path) in strands.enumerated() {
            let dye = Wool.yarn(dyes[i])
            let yarn = Color(red:Double(dye.0)/255,green:Double(dye.1)/255,blue:Double(dye.2)/255)
            g.stroke(path,with:.linearGradient(Gradient(colors:[.black,yarn,yarn,.white.opacity(0.48)]),
                startPoint:CGPoint(x:0,y:f.maxY-s),endPoint:CGPoint(x:0,y:f.maxY+cut.fringe)),lineWidth:pitch*0.91)
        }
    }

    func strap(_ g: inout GraphicsContext,_ cut:Cut) {
        let anchor = cut.endInset/s
        let span = min(cut.r.width/s-3,anchor+23+2*pull)
        let leather = Path(roundedRect:CGRect(x:-3,y:-3.9,width:span+3,height:7.8),cornerRadius:2.5)
        g.stroke(leather,with:.color(.black.opacity(0.9)),lineWidth:2.4)
        g.fill(leather,with:.linearGradient(Gradient(colors:[Color(red:0.94,green:0.59,blue:0.31),Color(red:0.63,green:0.29,blue:0.12),Color(red:0.26,green:0.09,blue:0.04)]),startPoint:CGPoint(x:0,y:-4),endPoint:CGPoint(x:0,y:4)))
        for j in 0...3 {
            let x = anchor+3+CGFloat(j)*cut.notch/s
            let hole = Path(ellipseIn:CGRect(x:x-1.3,y:-1.3,width:2.6,height:2.6))
            g.stroke(hole,with:.color(.orange.opacity(0.55)),lineWidth:0.8)
            g.fill(hole,with:.color(.black))
        }
        g.translateBy(x:cut.buckle/s,y:0)
        let buckle = Path(roundedRect:CGRect(x:-4.5,y:-5,width:9,height:10),cornerRadius:2)
        g.stroke(buckle,with:.color(.black),lineWidth:3.8)
        g.stroke(buckle,with:.linearGradient(Gradient(colors:[.white,.gray,.white,.gray]),startPoint:CGPoint(x:-3,y:-5),endPoint:CGPoint(x:3,y:6)),lineWidth:2.3)
        g.fill(Path(CGRect(x:-5,y:-0.8,width:6,height:1.6)),with:.color(.white))
    }
}
