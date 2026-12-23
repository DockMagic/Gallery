import DockMagicKit
import SwiftUI
import CoreGraphics
import Foundation

struct ViolinVarnishSkin: DockSkin {
    let id = "violin-varnish"
    let name = "Violin Varnish"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: Color.orange.opacity(0.07),
                   text: Color(red: 1, green: 0.954, blue: 0.829),
                   secondaryText: Color(red: 1, green: 0.868, blue: 0.677),
                   separator: Color(red: 1, green: 0.79, blue: 0.5))
    }
    func background(_ c: SkinContext) -> some View { Back(c: c) }
}

struct Flame {
    static func tilt(_ t: Double) -> Double {
        0.5 + 0.5 * cos(t * 1.36)
    }
    static func reach(_ x: Double, _ plate: CGRect) -> Double {
        let u = min(1, max(0, (plate.width / 2 + 3 - abs(x - plate.midX)) / 10))
        return u * u * (3 - 2 * u)
    }

    // A bookmatched cut. The two halves share the same curl at the joint.
    static func maple(_ area: CGRect, height: Double, active: CGRect?, tilt: Double, down: Bool) -> CGImage? {
        let w = Int(ceil(area.width)), h = Int(ceil(height))
        guard w > 0, h > 0 else { return nil }
        var pixels = [UInt8](repeating:255, count:w*h*4)
        let scale = max(0.86, height / 68)
        var seed: UInt32 = 7353
        for j in 0..<h {
            let v = (Double(j)+0.5) / Double(h)
            let d = abs(v - 0.5)*2
            let y = d * 38.5
            let slope = y * 0.29 + sin(y * 0.31)*0.48
            let light = 1 - d*d*0.62 + 0.29 * exp(-pow((d-0.73)*8,2))
            let reflection = 27 * exp(-pow((v-0.075)*42,2))
            for i in 0..<w {
                let x = area.minX + (Double(i)+0.5)*area.width/Double(w)
                let u = x / scale
                let strength = active.map { reach(x,$0) } ?? 0
                let angle = strength * (down ? 1.94 : 0.51 + 0.98*tilt)
                let curl = u + slope + 2.8*sin(u*0.072+y*0.12) + 0.87*sin(u*0.18-y*0.27)
                let phase = curl*0.445 + 1.8*sin(u*0.052) + 0.14*sin(y*0.56+u*0.2)
                let wave = cos(phase + angle * Double.pi)
                let flame = wave * (0.83 + 0.23*sin(u*0.23)) + 0.18*cos(phase*2.1+angle*3.14)
                seed = seed &* 1664525 &+ 1013904223
                let grain = sin(y*3.2 + sin(u*0.09)*0.68 + flame) * 5 + Double(seed >> 24)*0.082 - 10
                let glow = strength * (down ? -0.16 : 0.43 + 0.25*cos(phase*0.33+tilt*5))
                let tone = max(0, light + flame*(0.32 + strength*0.29) + glow + 0.09*sin(u*0.051))
                let joint = d < 0.029 ? (v < 0.5 ? -31.0 : 22.0) : 0.0
                let glint = reflection + grain + max(0,tone-1.25)*62 + joint
                let k = (j*w+i)*4
                pixels[k] = UInt8(clamping:Int(68 + 138*tone + glint))
                pixels[k+1] = UInt8(clamping:Int(10 + 60*tone*tone + 24*tone + glint))
                pixels[k+2] = UInt8(clamping:Int(6 + 18*tone*tone + glint*0.74))
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }
}

private struct Back: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    var bar: CGRect { local(CGRect(origin:.zero,size:c.size)) }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                paint(&g, area:bar, active:nil, tilt:0, samples:[])
            }
            if let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) {
                let r = local(c.tiles[index])
                let area = bar.intersection(r.insetBy(dx:-3,dy:-bar.height)).integral
                // Sample the moving curl once per hover, outside the animation clock.
                let fixed = c.isPreview || c.pressedIndex != nil
                let angles: [Double] = fixed ? [0.5] : [0,0.25,0.5,0.75,1]
                let samples = angles.compactMap {
                    Flame.maple(area,height:bar.height,active:r,tilt:$0,down:c.pressedIndex != nil)
                }
                DMAnimation(c, fps: 10) { t in
                    Canvas { g,_ in
                        paint(&g, area:area, active:r, tilt:c.isPreview ? 0.5 : Flame.tilt(t),samples:samples)
                    }
                }
                .frame(width:side ? area.height : area.width,height:side ? area.width : area.height)
                .offset(x:side ? 0 : area.minX,y:side ? area.minX : 0)
            }
        }
    }

    func paint(_ g: inout GraphicsContext, area: CGRect, active: CGRect?, tilt: Double, samples:[CGImage]) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        g.translateBy(x:-area.minX,y:0)
        let rim = arch(bar.insetBy(dx:0.6,dy:0.6), rise:2.1, waist:5.2, body:true)
        g.clip(to:rim)
        let down = c.pressedIndex != nil && active != nil
        if !samples.isEmpty {
            let phase = tilt * Double(samples.count - 1)
            let low = Int(phase)
            g.draw(Image(decorative:samples[low],scale:1),in:area)
            if low+1 < samples.count {
                var next = g
                next.opacity = phase - Double(low)
                next.draw(Image(decorative:samples[low+1],scale:1),in:area)
            }
        } else if let wood = Flame.maple(area,height:bar.height,active:active,tilt:tilt,down:down) {
            g.draw(Image(decorative:wood,scale:1),in:area)
        }
        g.stroke(rim,with:.color(Color.black.opacity(0.74)),lineWidth:5)
        g.stroke(rim,with:.color(Color.orange.opacity(0.85)),lineWidth:2.8)
        g.stroke(rim,with:.color(.black),lineWidth:1.35)
        for tile in c.tiles {
            let r = local(tile)
            if r.intersects(area) { plate(&g,r,active:r == active,down:down) }
        }
        for (button,state) in [(c.pinButton, SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
            guard let button else { continue }
            let b = local(button)
            let size = min(b.width,b.height)*0.99
            let seat = CGRect(x:b.midX-size/2,y:b.midY-size/2,width:size,height:size)
            let p = Path(ellipseIn:seat)
            g.fill(p,with:.radialGradient(Gradient(colors:[.black.opacity(c.hoveredControl == state ? 0.38 : 0.72),.black.opacity(c.pressedControl == state ? 0.9 : 0.56)]),center:seat.center,startRadius:0,endRadius:size/2))
            g.stroke(p,with:shade(seat,[.black,Color.yellow.opacity(0.65)]),lineWidth:1.2)
        }
    }

    func shade(_ r: CGRect,_ colors:[Color]) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY))
    }

    func plate(_ g: inout GraphicsContext,_ tile:CGRect,active:Bool,down:Bool) {
        let compact = tile.width < tile.height * 0.9
        let r = tile.insetBy(dx:side ? (compact ? 0.8 : 2.4) : -1.8,dy:side ? 3.1 : 1.4)
        let rise = min(side ? 5.0 : 5.6,r.height*0.105)
        let p = arch(r,rise:rise,waist:side && !compact ? 2.2 : 1.4)
        let cream = Color(red:1,green:0.83,blue:0.53)
        g.stroke(p,with:shade(r,[cream.opacity(0.6),.black.opacity(0.23),.black.opacity(0.69)]),lineWidth:4.6)
        let wine = Color(red:0.23,green:0.047,blue:0.022)
        let amber = Color(red:0.51,green:0.15,blue:0.035)
        let face = shade(r,[amber.opacity(0.38), wine.opacity(0.91), wine.opacity(0.96),
                            wine.opacity(0.96), wine.opacity(0.96), wine.opacity(0.9), Color.black.opacity(0.56)])
        g.fill(p,with:face)
        if active {
            g.fill(p,with:.color(down ? .black.opacity(0.34) : .orange.opacity(0.045)))
        }
        g.stroke(p,with:.color(Color(red:0.081,green:0.018,blue:0.008)),lineWidth:3.3)
        g.stroke(p,with:shade(r,[cream,cream.opacity(0.74),cream]),lineWidth:1.45)
    }

    func shoulder(_ p:inout Path,from a:Double,to b:Double,y:Double,sign:Double) {
        let span = min(abs(b-a)*0.29,bar.height*1.24)*sign
        p.addCurve(to:CGPoint(x:a+span,y:y+sign),control1:CGPoint(x:a+span*0.21,y:y+sign*8),
                   control2:CGPoint(x:a+span*0.47,y:y-sign*0.4))
        p.addLine(to:CGPoint(x:b-span,y:y+sign))
        p.addCurve(to:CGPoint(x:b,y:y),control1:CGPoint(x:b-span*0.47,y:y-sign*0.4),
                   control2:CGPoint(x:b-span*0.21,y:y+sign*8))
    }

    func arch(_ r:CGRect,rise:Double,waist:Double, body:Bool = false) -> Path {
        var p = Path()
        let a = r.minX, b = r.maxX, t = r.minY, f = r.maxY
        let l = min(r.width*0.33,r.height*0.37)
        p.move(to:CGPoint(x:a,y:t))
        if body {
            shoulder(&p,from:a,to:b,y:t,sign:1)
        } else {
            p.addCurve(to:CGPoint(x:b,y:t),control1:CGPoint(x:a+l,y:t+rise*1.33),control2:CGPoint(x:b-l,y:t+rise*1.33))
        }
        p.addQuadCurve(to:CGPoint(x:b,y:f),control:CGPoint(x:b-waist*2,y:r.midY))
        if body {
            shoulder(&p,from:b,to:a,y:f,sign:-1)
        } else {
            p.addCurve(to:CGPoint(x:a,y:f),control1:CGPoint(x:b-l,y:f-rise*1.33),control2:CGPoint(x:a+l,y:f-rise*1.33))
        }
        p.addQuadCurve(to:CGPoint(x:a,y:t),control:CGPoint(x:a+(body && side ? 3.2 : waist*2),y:r.midY))
        p.closeSubpath()
        return p
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x:midX,y:midY) }
}
