import SwiftUI
import DockMagicKit

private func jade(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255,
          blue: Double(rgb & 255)/255, opacity: alpha)
}

struct JadeRingSkin: DockSkin {
    let id = "jade-ring"
    let name = "Jade Ring"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 15) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: jade(0x317848,0.08),
                   text: jade(0x082e20), secondaryText: jade(0x214e37), separator: jade(0x19462a,0.65))
    }
    func background(_ c: SkinContext) -> some View { Stone(c: c) }
}

// Generate a single translucent mineral inclusion field, shared across all cuts.
enum Mineral {
    static func noise(_ x: Double, _ y: Double) -> Double {
        let i = Int(floor(x)), j = Int(floor(y))
        func value(_ u: Int, _ v: Int) -> Double {
            var n = (u &* 374761393) &+ (v &* 668265263)
            n = (n ^ (n >> 13)) &* 1274126177
            return Double((n ^ (n >> 16)) & 65535)/65535
        }
        func blend(_ a: Double,_ b: Double,_ t: Double) -> Double { a+(b-a)*t*t*(3-2*t) }
        let f = x-Double(i)
        return blend(blend(value(i,j),value(i+1,j),f),
                     blend(value(i,j+1),value(i+1,j+1),f),y-Double(j))
    }
    static func field(_ u: Double,_ v: Double) -> Double {
        let x = u+v*0.63+noise(u*1.5,v*1.7)*0.58+noise(u*5,v*5)*0.14
        var a = 0.0, k = 1.0, weight = 0.51
        for _ in 0..<6 {
            a += weight*noise(x*k*1.7,v*k+23)
            k *= 2.13
            weight *= 0.52
        }
        return min(1,max(0,(a-0.5)*2.65+0.5))
    }
    static let cloud: CGImage? = {
        let w = 2048, h = 160
        var bytes = [UInt8]()
        bytes.reserveCapacity(w*h*4)
        for y in 0..<h {
            for x in 0..<w {
                let f = field(Double(x)/70,Double(y)/58)
                let milk = f < 0.49
                let strength = min(1,abs(f-0.49)*3.1)
                bytes.append(milk ? 249 : 2)
                bytes.append(milk ? 255 : 65)
                bytes.append(milk ? 218 : 39)
                bytes.append(UInt8(strength * (milk ? 166 : 144)))
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }()
    static func radius(_ r: CGRect,_ progress: Double) -> Double {
        let near = min(r.width,r.height)*0.42
        let far = hypot(r.width+18,r.height+10)/2
        return near+(far+14-near)*(1-pow(1-progress,2))
    }
    static func cut(_ r: CGRect,_ side: Bool) -> CGRect {
        // Wide plaques share the jade at their ends to preserve label clearance.
        let wide = !side && r.width > r.height*1.35
        return r.insetBy(dx:side ? -4 : (wide ? -8.8 : -4.8), dy:side ? -2.85 : -5)
    }
    static func face(_ r: CGRect,_ side: Bool) -> CGRect {
        let band = side ? 6.75 : 8.6
        let outer = cut(r,side)
        return outer.insetBy(dx:band,dy:band)
    }
    // Leave a shared shadow channel between adjacent resting rings.
    static func resting(_ r: CGRect,_ side: Bool) -> CGRect {
        r.insetBy(dx:side ? -3.6 : -4.35,dy:side ? -2.35 : -3.4)
    }
    static func rust(_ x: Double,_ u: Double,_ end: Int) -> Double {
        let centers = end == 0 ? [0.19,0.68] : [0.13,0.48,0.83]
        let n = field(x/10+Double(end)*13,u*5)
        var cover = 0.0
        for (i,center) in centers.enumerated() {
            let width = i == 1 ? 18.0 : 16.5
            let v = (u-center)/(end == 0 ? 0.27 : 0.195)
            let d = hypot((x-2)/(width-2),v)+0.32*(n-0.5)
            cover = max(cover,min(1,max(0,(1.1-d)*3.4)))
        }
        return cover * min(1,max(0,(18-x)/3)) * (0.64+0.36*n)
    }
    static let tips: [CGImage?] = (0...1).map { end in
        var bytes = [UInt8]()
        for y in 0..<180 {
            for x in 0..<36 {
                let u = Double(y)/180
                let depth = Double(x)/2
                let a = rust(depth,u,end)
                let f = field(depth/6,u*8+Double(end))
                bytes += [UInt8(126+103*f),UInt8(43+80*f),UInt8(12+37*f),UInt8(255*a)]
            }
        }
        guard let provider = CGDataProvider(data:Data(bytes) as CFData) else { return nil }
        return CGImage(width:36,height:180,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:144,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }
    static func drift(_ t: Double) -> Double { 13*sin(t*0.055)+5*sin(t*0.109) }
}

private struct Stone: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start = Date.distantPast
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            LinearGradient(stops:[
                .init(color:jade(0xeee8c6),location:0), .init(color:jade(0xf4efcc),location:0.016),
                .init(color:jade(0xf9f8df),location:0.055), .init(color:jade(0xc2e390),location:0.16),
                .init(color:jade(0x88c775),location:0.37), .init(color:jade(0xe8fbc9),location:0.56),
                .init(color:jade(0xb2da87),location:0.73), .init(color:jade(0x8ac775),location:0.91),
                .init(color:jade(0xf7f6db),location:0.977), .init(color:jade(0xe4edbd),location:1)],
                           startPoint:side ? .top : .leading,endPoint:side ? .bottom : .trailing)
            Canvas { g,s in
                let length = side ? s.height : s.width
                let breadth = side ? s.width : s.height
                var stone = g
                if side {
                    stone.translateBy(x:breadth,y:0)
                    stone.rotate(by:.degrees(90))
                }
                let bar = CGRect(origin:.zero,size:s)
                polish(&g,bar,15,3,false)
                if side {
                    let lip = Gradient(colors:[jade(0xffffef,0.85),.clear,jade(0x00361d,0.58)])
                    g.stroke(Path(roundedRect:bar.insetBy(dx:1.1,dy:1.1),cornerRadius:13.9),
                             with:.linearGradient(lip,startPoint:.zero,endPoint:CGPoint(x:s.width,y:0)),lineWidth:2.2)
                }
                for (i,r) in c.tiles.enumerated() where i != c.hoveredIndex && i != c.pressedIndex {
                    let rect = Mineral.resting(r,side)
                    let ring = Path(roundedRect:rect,cornerRadius:corner(rect))
                    var cast = g
                    cast.addFilter(.shadow(color:jade(0x002812,0.8),radius:1.6,x:0,y:1.5))
                    cast.fill(ring,with:.color(jade(0x60ab39,0.92)))
                }
                for end in 0...1 {
                    guard let bitmap = Mineral.tips[end] else { continue }
                    var tip = stone
                    if end == 1 {
                        tip.translateBy(x:length,y:breadth)
                        tip.scaleBy(x:-1,y:-1)
                    }
                    tip.draw(Image(decorative:bitmap,scale:2),in:CGRect(x:0,y:0,width:18,height:breadth))
                }
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,s in
                    let length = side ? s.height : s.width
                    let breadth = side ? s.width : s.height
                    func grain(_ ctx: inout GraphicsContext,_ opacity: Double) {
                        guard let bitmap = Mineral.cloud else { return }
                        if side {
                            ctx.translateBy(x:breadth,y:0)
                            ctx.rotate(by:.degrees(90))
                        }
                        ctx.opacity = opacity
                        let rect = CGRect(x:Mineral.drift(t)-24,y:0,width:max(length+48,900),height:breadth)
                        ctx.draw(Image(decorative:bitmap,scale:1),in:rect)
                    }
                    var base = g
                    grain(&base,0.48)
                    if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                        let r = c.tiles[i]
                        let pressed = c.pressedIndex == i
                        let progress = c.isPreview ? 0.62 : (reduced || pressed ? 1 : min(1,max(0,Date().timeIntervalSince(start)/0.95)))
                        let radius = Mineral.radius(r,progress)
                        let cut = Mineral.cut(r,side)
                        let deep = jade(pressed ? 0x00452b : 0x008448)
                        let bright = jade(pressed ? 0x098150 : 0x11cd79)
                        let wave = Gradient(stops:[.init(color:deep,location:0),
                            .init(color:bright,location:0.72),.init(color:deep,location:0.88),
                            .init(color:deep.opacity(0),location:1)])
                        g.fill(Path(roundedRect:cut,cornerRadius:corner(cut)),with:.radialGradient(wave,
                            center:CGPoint(x:r.midX,y:r.midY),startRadius:0,endRadius:radius))
                        g.clip(to:Path(roundedRect:cut,cornerRadius:corner(cut)))
                        g.clip(to:Path(ellipseIn:CGRect(x:r.midX-radius,y:r.midY-radius,width:2*radius,height:2*radius)))
                        grain(&g,0.82)
                    }
                }
            }
            Canvas { g,s in
                for (i,r) in c.tiles.enumerated() {
                    let active = i == c.hoveredIndex || i == c.pressedIndex
                    let rect = active ? Mineral.cut(r,side) : Mineral.resting(r,side)
                    var layer = g
                    if !active {
                        if let j = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(j) {
                            let cut = Mineral.cut(c.tiles[j],side)
                            layer.clip(to:Path(roundedRect:cut,cornerRadius:corner(cut)),options:.inverse)
                        }
                        layer.stroke(Path(roundedRect:rect,cornerRadius:corner(rect)),
                                     with:.color(jade(0x123b20,0.82)),lineWidth:1.35)
                    }
                    if active {
                        var reflection = layer
                        reflection.clip(to:Path(roundedRect:rect,cornerRadius:corner(rect)))
                        let ramp = Gradient(colors:[jade(0xfffee1,0.54),.clear,jade(0x00361d,0.49)])
                        let bar = CGRect(origin:.zero,size:s).insetBy(dx:2.5,dy:2.5)
                        reflection.stroke(Path(roundedRect:bar,cornerRadius:12.5),with:.linearGradient(ramp,
                            startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)),lineWidth:5)
                    }
                    plaque(&layer,rect,Mineral.face(r,side),c.pressedIndex == i,false,c.hoveredIndex == i)
                }
                func button(_ rect: CGRect?,_ lit: Bool,_ down: Bool) {
                    guard let r = rect else { return }
                    let cut = r.insetBy(dx:-1,dy:-1)
                    g.fill(Path(ellipseIn:cut),with:.color(jade(0x499552,0.55)))
                    if lit || down { g.fill(Path(ellipseIn:cut),with:.color(jade(0x00b764))) }
                    plaque(&g,cut,r.insetBy(dx:3,dy:3),down,true,lit)
                }
                button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
                button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:15))
        .onChange(of:c.hoveredIndex) { start = Date() }
    }
    func corner(_ r: CGRect) -> CGFloat { min(19,min(r.width,r.height)*0.31) }

    func polish(_ g: inout GraphicsContext,_ rect: CGRect,_ radius: CGFloat,_ width: CGFloat,_ pressed: Bool) {
        let shade = jade(0x00361d,0.68)
        let shine = jade(0xffffef,0.91)
        let ramp = Gradient(colors:pressed ? [shade,.clear,shine] : [shine,.clear,shade])
        let d = width/2
        let contour = Path(roundedRect:rect.insetBy(dx:d,dy:d),cornerRadius:radius-d)
        g.stroke(contour,with:.linearGradient(ramp,startPoint:CGPoint(x:rect.midX,y:rect.minY),
            endPoint:CGPoint(x:rect.midX,y:rect.maxY)),lineWidth:width)
    }
    func plaque(_ g: inout GraphicsContext,_ outer: CGRect,_ face: CGRect,_ down: Bool,_ small: Bool,_ lit: Bool) {
        let radius = small ? outer.height/2 : corner(outer)
        let band = face.minY-outer.minY
        let path = Path(roundedRect:face,cornerRadius:max(3,radius-band))
        let top = CGPoint(x:outer.midX,y:outer.minY)
        let bottom = CGPoint(x:outer.midX,y:outer.maxY)
        let shine = jade(0xfffee6,lit ? 0.22 : (small || down ? 0.58 : 0.84))
        let shadow = jade(0x003c26,0.48)
        let f = band/outer.height
        let curve = Gradient(stops:[
            .init(color:jade(0x224720,0.28),location:0),
            .init(color:down ? shadow : shine,location:f*0.35),
            .init(color:jade(0x00361d,0.2),location:f),
            .init(color:.clear,location:0.5),
            .init(color:jade(0xfffee1,0.28),location:1-f),
            .init(color:down ? shine : shadow,location:1)])
        g.fill(Path(roundedRect:outer,cornerRadius:radius),with:.linearGradient(curve,startPoint:top,endPoint:bottom))
        let x = (face.minX-outer.minX)/outer.width
        let edge = Gradient(stops:[
            .init(color:jade(0x093622,0.4),location:0),
            .init(color:shine.opacity(0.78),location:0.42*x),
            .init(color:.clear,location:x),
            .init(color:.clear,location:1-x),
            .init(color:shine.opacity(0.45),location:1-0.6*x),
            .init(color:jade(0x083621,0.52),location:1)])
        var sides = g
        if !side && !small && outer.width > outer.height*1.35 { sides.opacity = 0.42 }
        sides.fill(Path(roundedRect:outer,cornerRadius:radius),with:.linearGradient(edge,
            startPoint:CGPoint(x:outer.minX,y:outer.midY),endPoint:CGPoint(x:outer.maxX,y:outer.midY)))
        let colors = down ? [jade(0xd9edc6),jade(0xfaf9dd)] : [jade(0xfffeeb),jade(0xe4f3cf)]
        g.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:top,endPoint:bottom))
        if lit && !down {
            var edge = g
            edge.clip(to:path)
            edge.stroke(path,with:.color(jade(0x9ccd56,0.13)),lineWidth:7)
        }
    }
}
