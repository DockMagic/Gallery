import DockMagicKit
import SwiftUI

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct TuftedLeatherSkin: DockSkin {
    let id = "tufted-leather"
    let name = "Tufted Leather"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 11) }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear, selected: ink(0xffba82).opacity(0.08),
                   text: ink(0xfff4d9), secondaryText: ink(0xffdfbd), separator: ink(0xe5b475))
    }
    func background(_ c: SkinContext) -> some View { Upholstery(c: c) }
}

// One repeat of the hide. Light the slopes of two crossing sets of folds,
// with a deeper pull and a leather-covered dome at each intersection.
enum Hide {
    static func relief(_ x: Double, _ y: Double) -> Double {
        let a = x / 40 + y / 28
        let b = x / 40 - y / 28
        let u = abs(sin(.pi * a + 0.075 * sin(2 * .pi * b)))
        let v = abs(sin(.pi * b + 0.06 * sin(2 * .pi * a)))
        return pow(0.002 + u*v, 0.49)
    }
    static let swatch: CGImage? = {
        let w = 160, h = 112
        var pixels = [UInt8]()
        for j in 0..<h {
            for i in 0..<w {
                let x = (Double(i)+0.5)/4 - 10
                let y = (Double(j)+0.5)/4 - 3.6
                let row = (y/14).rounded()
                let dx = 40 * ((x/40-row/2) - (x/40-row/2).rounded())
                let dy = y-row*14
                let r = hypot(dx,dy)
                let z = relief(x,y)
                let sx = 9*(relief(x+0.25,y)-relief(x-0.25,y))
                let sy = 9*(relief(x,y+0.25)-relief(x,y-0.25))
                let light = (0.76+0.33*sx+0.60*sy)/sqrt(1+sx*sx+sy*sy)
                let grain = Double((i*7177+j*4973+i*j*37)%101)/101-0.5
                var base = z*(0.39+0.67*light) * min(1,max(0.08,(r-2.8)/3.5))
                var shine = pow(max(0,light+grain*0.035),10)*z*0.87
                if r < 3.25 {
                    base = (0.76-0.09*dy-0.045*dx)*min(1,(3.25-r)*1.6)
                    shine = 0.83*exp(-pow(dx+0.9,2)/2.6-pow(dy+1.45,2)/0.7)
                } else if r < 4.1 {
                    shine = max(0,dy)*0.035
                }
                func channel(_ value: Double) -> UInt8 { UInt8(clamping: Int(value + grain*14)) }
                pixels.append(channel(26+125*base+133*shine))
                pixels.append(channel(5+23*base+107*shine))
                pixels.append(channel(10+29*base+89*shine))
                pixels.append(255)
            }
        }
        guard let data = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: w,height: h,bitsPerComponent: 8,bitsPerPixel: 32,bytesPerRow: w*4,
                       space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                       provider: data,decode: nil,shouldInterpolate: true,intent: .defaultIntent)
    }()
}

private struct Upholstery: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let scale = (side ? c.size.width : c.size.height)/50
        ZStack(alignment: .topLeading) {
            Canvas { g,size in
                let length = side ? size.height : size.width
                let bounds = CGRect(origin: .zero,size: size)
                let shape = Path(roundedRect: bounds, cornerRadius: 11)
                g.clip(to: shape)
                g.fill(shape,with: .color(ink(0x59131c)))
                if let tile = Hide.swatch, scale > 0 {
                    let original = g
                    let image = g.resolve(Image(decorative: tile,scale: 1))
                    if side {
                        g.translateBy(x: size.width,y: 0)
                        g.rotate(by: .degrees(90))
                    }
                    g.scaleBy(x: scale*0.86,y: scale*1.019)
                    for x in stride(from: CGFloat(0),to: length/(scale*0.86),by: 40) {
                        for y in [CGFloat(0),28] {
                            g.draw(image,in: CGRect(x:x,y:y,width:40.15,height:28.15))
                        }
                    }
                    g.scaleBy(x:1/0.86,y:1/1.019)
                    for end in [false,true] {
                        var roll = g
                        if end {
                            roll.translateBy(x:length/scale,y:0)
                            roll.scaleBy(x:-1,y:1)
                        }
                        let gap = c.tiles.map { rect in
                            end ? length - (side ? rect.maxY : rect.maxX) : (side ? rect.minY : rect.minX)
                        }.min() ?? length/2
                        let width = Trim.armWidth(gap/scale, side)
                        if width > 3 { arm(&roll, width:width, betweenControls:side && end) }
                    }
                    g = original
                    for rect in [c.pinButton,c.addButton,c.settingsButton].compactMap({ $0 }) {
                        let center = CGPoint(x:rect.midX,y:rect.midY)
                        let radius = max(rect.width,rect.height)*0.68
                        g.fill(shape,with:.radialGradient(Gradient(colors:[ink(0x190209).opacity(0.7),.clear]),center:center,startRadius:radius*0.35,endRadius:radius))
                    }
                }
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let rect = c.tiles[i]
                let depth: CGFloat = c.pressedIndex == i ? 1.45 : (c.hoveredIndex == i ? 1 : 0)
                Cushion(depth:depth,scale:scale,side:side,first:i == 0 && !side)
                    .frame(width:rect.width+4*scale,height:rect.height+4*scale)
                    .animation(reduced || !c.dockVisible ? nil : .spring(response: depth == 0 ? 0.86 : (depth > 1 ? 0.2 : 0.52), dampingFraction:0.81),value:depth)
                    .offset(x:rect.minX-2*scale,y:rect.minY-2*scale)
            }
        }
        .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
        .transaction { if !c.dockVisible || reduced { $0.disablesAnimations = true; $0.animation = nil } }
    }
}


private func tack(_ g: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ d: CGFloat) {
    let disk = Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
    g.stroke(disk,with:.color(ink(0x2d1009)),lineWidth:0.55)
    let light = CGPoint(x:p.x-r*0.34+d*0.33,y:p.y-r*0.48)
    g.fill(disk,with:.linearGradient(Gradient(colors:[0x976e3b,0x775329,0x41250e].map(ink)),startPoint:CGPoint(x:p.x,y:p.y-r),endPoint:CGPoint(x:p.x,y:p.y+r)))
    let glint = Path(ellipseIn:CGRect(x:light.x-0.34,y:light.y-0.31,width:0.68,height:0.62))
    g.fill(glint,with:.color(ink(0xfcd48d).opacity(0.65+0.2*Double(d))))
}

private func arm(_ g: inout GraphicsContext, width w: CGFloat, betweenControls: Bool) {
    let r = w/2
    let cy: CGFloat = betweenControls ? 25 : (w < 10 ? 16 : max(12,r+1.2))
    let start: CGFloat = betweenControls ? 1 : cy
    let stem = Path(roundedRect:CGRect(x:0.5,y:start,width:w-1,height:49-start),cornerRadius:r*0.65)
    let leather = Gradient(colors:[0x370912,0x8a2428,0xba5445,0x821d25,0x520b17,0x29040a].map(ink))
    g.stroke(stem,with:.color(ink(0x22040a)),lineWidth:1)
    g.fill(stem,with:.linearGradient(leather,startPoint:.zero,endPoint:CGPoint(x:w,y:0)))
    let face = Path(ellipseIn:CGRect(x:0.5,y:cy-r+0.5,width:w-1,height:w-1))
    g.stroke(face,with:.color(ink(0x2b0408)),lineWidth:1)
    let hide = Gradient(colors:[0xbf6250,0x941f26,0x64101c,0x36060e].map(ink))
    g.fill(face,with:.radialGradient(hide,center:CGPoint(x:r*0.76,y:cy-r*0.46),startRadius:0,endRadius:r*1.35))
    let nail = min(1.18,r*0.18)
    let track = r-nail-0.68
    let count = max(5,Int(track*2*CGFloat.pi/(nail*2.65)))
    for i in 0..<count {
        let a = CGFloat(i)*2*CGFloat.pi/CGFloat(count)
        tack(&g,CGPoint(x:r+track*cos(a),y:cy+track*sin(a)),nail,0)
    }
}

enum Trim {
    static func armWidth(_ gap: CGFloat, _ side: Bool) -> CGFloat {
        max(0,min(side ? 18 : 20,gap-(side ? 1 : 0)))
    }
    static func compression(_ depth: CGFloat) -> CGFloat {
        min(1.8,1.2*max(0,depth))
    }
    static func bow(_ t: CGFloat, _ depth: CGFloat) -> CGFloat {
        4*t*(1-t)*depth
    }
    static func row(_ span: CGFloat) -> [CGFloat] {
        let count = max(1,Int((span/3.44).rounded()))
        return (0...count).map { CGFloat($0)/CGFloat(count) }
    }
}

private struct Cushion: View, Animatable {
    var depth: CGFloat
    let scale: CGFloat
    let side: Bool
    let first: Bool
    var animatableData: CGFloat {
        get { depth }
        set { depth = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let s = max(0.1,scale)
            let d = min(1.5,max(0,depth))
            g.scaleBy(x:s,y:s)
            let bounds = CGRect(origin:.zero,size:CGSize(width:size.width/s,height:size.height/s)).insetBy(dx:2,dy:2)
            guard min(bounds.width,bounds.height)>18 else { return }
            let slim = !side && bounds.width > 46
            let short = bounds.height < 36
            let shift = Trim.compression(d)
            let lead: CGFloat = first && slim ? 1.95 : 0
            let box = bounds.insetBy(dx:lead/2,dy:0).offsetBy(dx:lead/2,dy:0).insetBy(dx:shift,dy:shift).insetBy(dx:slim ? -1.05 : (side ? 2.5 : 1.4),dy:short ? 0.45 : 2.15)
            let bend = (short ? 0.15 : 0.42)*d
            func rim(_ inset: CGFloat,_ y: CGFloat = 0) -> Path {
                let b = box.insetBy(dx:inset,dy:inset).offsetBy(dx:0,dy:y)
                let r = 6-inset
                let l = b.minX, h = b.maxX, t = b.minY, v = b.maxY
                var p = Path()
                p.move(to:CGPoint(x:l+r,y:t))
                p.addQuadCurve(to:CGPoint(x:h-r,y:t),control:CGPoint(x:b.midX,y:t+2*bend))
                p.addQuadCurve(to:CGPoint(x:h,y:t+r),control:CGPoint(x:h,y:t))
                p.addLine(to:CGPoint(x:h,y:v-r))
                p.addQuadCurve(to:CGPoint(x:h-r,y:v),control:CGPoint(x:h,y:v))
                p.addQuadCurve(to:CGPoint(x:l+r,y:v),control:CGPoint(x:b.midX,y:v-2*bend))
                p.addQuadCurve(to:CGPoint(x:l,y:v-r),control:CGPoint(x:l,y:v))
                p.addLine(to:CGPoint(x:l,y:t+r))
                p.addQuadCurve(to:CGPoint(x:l+r,y:t),control:CGPoint(x:l,y:t))
                return p
            }
            func wash(_ colors:[Int]) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map(ink)),startPoint:CGPoint(x:0,y:box.minY),endPoint:CGPoint(x:0,y:box.maxY))
            }
            g.stroke(rim(-0.55-shift/2),with:.color(ink(0x26030a).opacity(0.64)),lineWidth:shift+0.6)
            g.fill(rim(-0.75,0.8),with:.color(ink(0x130306).opacity(0.85)))
            g.fill(rim(-0.6,1),with:.color(ink(0x320711)))
            g.translateBy(x:0,y:-0.45+0.55*d)
            g.fill(rim(-0.4),with:wash([0xf6a580,0x9d302d,0x751b21,0x4a0d15,0xa93831]))
            g.stroke(rim(0.8),with:.color(ink(0xea7963).opacity(0.45)),lineWidth:0.65)
            g.fill(rim(1.4),with:.color(ink(0x330611)))
            g.fill(rim(slim ? 1.1 : 2.2),with:wash([0xad423c,0x751825,0x630e1b,0x5a0c18,0x340710]))
            var dent = g
            dent.clip(to:rim(slim ? 1.1 : 2.2))
            dent.opacity = Double(min(1,d))
            dent.fill(rim(0),with:wash([0x430812,0x701621,0x68121c,0x7d2026,0xa94838]))
            var bowl = dent
            bowl.translateBy(x:box.midX,y:box.midY)
            bowl.scaleBy(x:box.width*0.51,y:box.height*0.48)
            let oval = Path(CGRect(x:-1,y:-1,width:2,height:2))
            bowl.opacity = Double(0.47*d)
            let hollow = Gradient(colors:[ink(0x350713),ink(0x4b0b16).opacity(0.68),ink(0x731622).opacity(0)])
            bowl.fill(oval,with:.radialGradient(hollow,center:CGPoint(x:0,y:-0.11),startRadius:0.15*d,endRadius:1.04))
            for a: CGFloat in [-1,1] {
                for b: CGFloat in [-1,1] {
                    var fold = dent
                    fold.translateBy(x:box.midX+a*(box.width/2-2),y:box.midY+b*(box.height/2-2))
                    fold.scaleBy(x:-a,y:-b)
                    for tip in [CGPoint(x:14,y:3),CGPoint(x:10,y:6),CGPoint(x:5,y:8)] {
                        let end = CGPoint(x:min(box.width*0.36,tip.x)*(0.8+0.2*d),y:tip.y)
                        var line = Path()
                        line.move(to:CGPoint(x:1,y:1))
                        line.addQuadCurve(to:end,control:CGPoint(x:end.x*0.45,y:end.y*0.28))
                        var ridge = fold
                        ridge.translateBy(x:0,y:0.85)
                        ridge.stroke(line,with:.linearGradient(Gradient(colors:[ink(0xe98c69).opacity(0.85),.clear]),startPoint:.zero,endPoint:end),lineWidth:1.1)
                        fold.stroke(line,with:.linearGradient(Gradient(colors:[ink(0x2c050a),.clear]),startPoint:.zero,endPoint:end),lineWidth:1.3)
                    }
                }
            }
            for t in Trim.row(box.width-12) {
                let x = box.minX+6+t*(box.width-12)
                let inset = 0.48+Trim.bow(t,bend)
                tack(&g,CGPoint(x:x,y:box.minY+inset),1.32,d)
                tack(&g,CGPoint(x:x,y:box.maxY-inset),1.32,d)
            }
            for t in Trim.row(box.height-12) {
                let y = box.minY+6+t*(box.height-12)
                let r: CGFloat = slim ? 0.95 : 1.32
                let inset: CGFloat = slim ? 0 : 0.8
                tack(&g,CGPoint(x:box.minX+inset,y:y),r,d)
                tack(&g,CGPoint(x:box.maxX-inset,y:y),r,d)
            }
            for a: CGFloat in [-1,1] {
                for b: CGFloat in [-1,1] {
                    tack(&g,CGPoint(x:box.midX+a*(box.width/2-2.25),y:box.midY+b*(box.height/2-2.25)),1.28,d)
                }
            }
        }
    }
}
