import DockMagicKit
import SwiftUI

struct WashedLinenSkin: DockSkin {
    let id = "washed-linen"
    let name = "Washed Linen"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4, shadow: false) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .brown.opacity(0.10),
                   text: Linen.ink, secondaryText: Linen.secondary, separator: Linen.ink.opacity(0.54))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, size in Linen.fabric(&g, size, c.edge != .bottom, c.pinButton) }
            DMAnimation(c, fps: 3) { t in
                Canvas { g, size in Linen.sun(&g, size, t) }
            }
            Canvas { g, _ in
                for (i, frame) in c.tiles.enumerated() {
                    Linen.press(&g, frame, c.hoveredIndex == i, c.pressedIndex == i)
                }
                if let r = c.pinButton { Linen.press(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
                if let r = c.addButton { Linen.press(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { Linen.press(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
            }
        }
    }
}

enum Linen {
    static let ink = Color(red: 0.18, green: 0.16, blue: 0.14)
    static let secondary = Color(red: 0.29, green: 0.26, blue: 0.23)
    static let flax = Color(red: 0.43, green: 0.30, blue: 0.18)
    static let cream = Color(red: 1, green: 0.965, blue: 0.88)

    // One repeating swatch at two pixels per point. Alternate the yarn on top at each crossing.
    static let swatch = makeSwatch()
    static func makeSwatch() -> CGImage {
        let n = 512
        var bytes = [UInt8](repeating: 255, count: n*n*4)
        var seed: UInt32 = 5283
        func noise() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed >> 16)/65536 - 0.5
        }
        let yarn = (0..<256).map { _ in noise()*24 }
        let slope: [Double] = [-17.0, 11, 6, -4]
        for y in 0..<n {
            for x in 0..<n {
                let u = x + 4 + Int((1.2*sin(Double(y)*Double.pi/64 + Double(x/32))).rounded())
                let v = y + 4 + Int((1.1*cos(Double(x)*Double.pi/128 + Double(y/40))).rounded())
                let warp = (u/4 + v/4)%2 == 0
                let a = slope[u%4] + yarn[(u/4)%128]
                let b = slope[v%4] + yarn[128+(v/4)%128]
                let shade: Double = warp ? a+b*0.42 : b+a*0.42
                let light = Int(shade + noise()*15)
                let p = (y*n+x)*4
                bytes[p] = UInt8(clamping: 225+light)
                bytes[p+1] = UInt8(clamping: 207+light)
                bytes[p+2] = UInt8(clamping: 179+light)
            }
        }
        return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
                       provider:CGDataProvider(data:Data(bytes) as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    }

    static func fabric(_ g: inout GraphicsContext, _ s: CGSize, _ side: Bool, _ pin: CGRect?) {
        let length = side ? s.height : s.width
        let width = side ? s.width : s.height
        let head = side && pin != nil ? 3.0 : 5.0
        let cloth = Image(decorative: swatch, scale: 2)
        var base = g
        base.clip(to: Path(side ? CGRect(x:0,y:head,width:width,height:length-head-5) : CGRect(x:5,y:0,width:length-10,height:width)))
        for x in stride(from:0.0,to:s.width,by:256) {
            for y in stride(from:0.0,to:s.height,by:256) {
                base.draw(cloth,in:CGRect(x:x,y:y,width:256,height:256))
            }
        }
        func point(_ along: Double,_ across: Double) -> CGPoint {
            side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
        }
        // Paired folds taper into the cloth.
        for (i,f) in [0.14,0.19,0.59,0.86].enumerated() {
            let x = length*f
            let d = [0.56,0.33,-0.72,0.44][i]*min(width,length/5)
            let y = i%2 == 0 ? 0.0 : width
            let end = width-y
            let w = min(18,width*0.22)
            var fold = Path()
            fold.move(to:point(x-w,y))
            fold.addQuadCurve(to:point(x+d,end), control:point(x+d*0.32,width*0.52))
            fold.addQuadCurve(to:point(x+w,y), control:point(x+d*0.65,width*0.52))
            fold.closeSubpath()
            let a = point(x-w,y)
            let b = point(x+w,y-2*w*d/(end-y))
            base.fill(fold,with:.linearGradient(Gradient(colors:[.clear,flax.opacity(0.18),cream.opacity(0.34),.clear]),startPoint:a,endPoint:b))
        }
        for sign in [1.0,-1.0] {
            func edge(_ x:Double,_ y:Double)->CGPoint { point(sign > 0 ? x*head/5 : length-x,y) }
            for j in 0..<Int(width/1.65) {
                let y = 1.65*Double(j)+0.9
                let tip = 1.7+1.4*sin(y*1.8)+0.3*cos(y)
                var fiber = Path()
                fiber.move(to:edge(6.5,y))
                fiber.addQuadCurve(to:edge(tip,y+0.72*sin(y)),control:edge(3,y+0.8*cos(y)))
                g.stroke(fiber,with:.color(j%3 == 0 ? cream : Color(red:0.84,green:0.73,blue:0.58)),style:StrokeStyle(lineWidth:1.35,lineCap:.round))
            }
            for k in 0..<3 {
                var hem = Path()
                hem.move(to:edge(5.5+Double(k),0))
                hem.addLine(to:edge(5.5+Double(k),width))
                g.stroke(hem,with:.color(k == 1 ? cream : flax.opacity(0.55)),lineWidth:0.85)
            }
        }
    }

    static func drift(_ t: Double) -> Double { 19*sin(t*0.061)+7*sin(t*0.097) }
    static func sun(_ g: inout GraphicsContext,_ s:CGSize,_ t:Double) {
        let side = s.height > s.width
        let length = max(s.height,s.width)
        let breadth = min(s.height,s.width)
        let offset = drift(t)
        let rect = Path(CGRect(origin:.zero,size:s).insetBy(dx:side ? 0 : 5,dy:side ? 5 : 0))
        g.clip(to:rect)
        let step = max(120,min(240,length/2.4))
        for i in -1...Int(length/step)+1 {
            let x = Double(i)*step + offset
            let start = side ? CGPoint(x:0,y:x) : CGPoint(x:x,y:0)
            let end = side ? CGPoint(x:step*0.34,y:x+step*0.84) : CGPoint(x:x+step*0.84,y:step*0.34)
            let band = Gradient(colors:[.clear,cream.opacity(0.38),cream.opacity(0.36),.clear,flax.opacity(0.11),.clear])
            let area = side ? CGRect(x:0,y:x-breadth*0.5,width:breadth,height:step+breadth*0.5) : CGRect(x:x-breadth*0.5,y:0,width:step+breadth*0.5,height:breadth)
            g.fill(Path(area),with:.linearGradient(band,startPoint:start,endPoint:end))
            for j in 0..<3 {
                let phase = Double(i*7+j*3)
                let along = x + step*(0.16+0.16*Double(j)) + 5*sin(t*0.13+phase)
                let across = breadth*(0.5+0.39*cos(phase+t*0.07))
                let p = side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
                let r = min(62,breadth*0.69)
                let oval = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
                g.fill(oval,with:.radialGradient(Gradient(colors:[cream.opacity(0.33),cream.opacity(0.16),.clear]),center:p,startRadius:0,endRadius:r))
            }
        }
    }

    static func press(_ g:inout GraphicsContext,_ frame:CGRect,_ hover:Bool,_ down:Bool) {
        let r = frame.insetBy(dx:1,dy:1)
        let radius = min(9,min(r.width,r.height)*0.19)
        let shape = Path(roundedRect:r,cornerRadius:radius)
        g.fill(shape,with:.color(cream.opacity(hover || down ? 0.91 : 0.24)))
        guard hover || down else { return }
        g.stroke(shape,with:.color(flax.opacity(down ? 0.98 : 0.77)),lineWidth:1.6)
        g.clip(to:shape)
        g.stroke(shape,with:.color(flax.opacity(down ? 0.27 : 0.14)),lineWidth:6)
        g.fill(shape,with:.linearGradient(Gradient(colors:[flax.opacity(down ? 0.33 : 0.16),.clear,.clear]),startPoint:r.origin,endPoint:CGPoint(x:r.minX+3,y:r.minY+14)))
    }
}
