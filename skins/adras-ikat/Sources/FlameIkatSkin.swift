import DockMagicKit
import SwiftUI

struct FlameIkatSkin: DockSkin {
    let id = "flame-ikat"
    let name = "Flame Ikat"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.14, green: 0.026, blue: 0.14),
                   secondaryText: Color(red: 0.27, green: 0.09, blue: 0.24),
                   separator: Color(red: 0.29, green: 0.07, blue: 0.23))
    }
    func background(_ c: SkinContext) -> some View { Adras(c: c) }
}

struct Adras: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x: r.minY,y: r.minX,width: r.height,height: r.width) : r
    }
    // Neighbours share the warp at the midpoint of each gap.
    func boundaries(_ slots: [CGRect], length: CGFloat) -> [CGFloat] {
        guard let first = slots.first, let last = slots.last else { return [0,0,length] }
        var cuts: [CGFloat] = [0,max(0,first.minX-3)]
        for (l,r) in zip(slots, slots.dropFirst()) {
            cuts.append((l.maxX+r.minX)/2)
        }
        cuts.append(min(length,last.maxX+3))
        cuts.append(length)
        return cuts
    }
    @ViewBuilder func fabric(_ dyeOnly: Bool) -> some View {
        let box = local(CGRect(origin: .zero,size: c.size))
        let slots = c.tiles.map(local)
        let cuts = boundaries(slots, length: box.width)
        ZStack {
            ForEach(-1...slots.count, id: \.self) { i in
                let tile = slots.indices.contains(i)
                let a = cuts[i+1]
                let b = cuts[i+2]
                let down = tile && c.pressedIndex == i
                let hot = tile && c.hoveredIndex == i
                if b > a {
                    Loom(a: max(0,a), b: min(box.width,b), h: box.height, side: side,
                         slot: tile ? slots[i] : nil, seed: i+3, end: !tile, dyeOnly: dyeOnly,
                         heat: down ? 1.45 : hot ? (c.isPreview ? 0.63 : 1) : 0)
                        .animation(reduce || c.isPreview ? nil : .easeInOut(duration: down ? 0.14 : 0.52), value: down ? 2 : hot ? 1 : 0)
                }
            }
        }
    }

    var body: some View {
        let box = local(CGRect(origin: .zero,size: c.size))
        let buttons = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }.map(local)
        ZStack {
            fabric(false)
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                    for layer in 0...1 {
                        let spacing: CGFloat = layer == 0 ? 4.2 : 4.8
                        let phase = CGFloat(t.truncatingRemainder(dividingBy:layer == 0 ? 6 : 4))*spacing/(layer == 0 ? 6 : 4)
                        let tilt = box.height*(layer == 0 ? 0.32 : 0.46)
                        var threads = Path()
                        for j in -Int(tilt/spacing)-2...Int(box.width/spacing)+1 {
                            let x = spacing*CGFloat(j)+phase
                            threads.move(to:CGPoint(x:x,y:0))
                            threads.addLine(to:CGPoint(x:x+tilt,y:box.height))
                        }
                        g.stroke(threads,with:.color(.white.opacity(0.30)),lineWidth:1.35)
                    }
                }
            }
            .mask { fabric(true) }
            Canvas { g, _ in
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                for r in buttons {
                    let active = c.pressedControl == .add && c.addButton.map(local) == r ||
                        c.pressedControl == .settings && c.settingsButton.map(local) == r ||
                        c.pressedControl == .pin && c.pinButton.map(local) == r
                    let lit = c.hoveredControl == .add && c.addButton.map(local) == r ||
                        c.hoveredControl == .settings && c.settingsButton.map(local) == r ||
                        c.hoveredControl == .pin && c.pinButton.map(local) == r
                    let s = min(r.width,r.height)
                    let field = CGRect(x:r.midX-s*0.51,y:r.midY-s*0.49,width:s*1.02,height:s*0.98)
                    g.fill(Path(ellipseIn:field.insetBy(dx:-1,dy:-1)),with:.color(.purple.opacity(0.25)))
                    g.fill(Path(ellipseIn:field),with:.linearGradient(Gradient(colors:[.white,active ? .orange : lit ? .pink.opacity(0.4) : Color(red:1,green:0.93,blue:0.84)]),startPoint:field.origin,endPoint:CGPoint(x:r.midX,y:r.maxY)))
                }
            }
        }
    }
}

struct Loom: View, Animatable {
    let a,b,h: CGFloat
    let side: Bool
    let slot: CGRect?
    let seed: Int
    let end: Bool
    let dyeOnly: Bool
    var heat: CGFloat
    var animatableData: CGFloat {
        get { heat }
        set { heat = newValue }
    }

    // Measure from each actual tile edge in the rotated bar coordinates.
    static let insetLimit: CGFloat = 7
    static func edgeDepth(_ tile: CGRect, _ h: CGFloat, _ lower: Bool) -> CGFloat {
        let margin = lower ? h-tile.maxY : tile.minY
        return max(0,min(h/2,margin+insetLimit))
    }

    static func seamDepth(_ gap: CGFloat, _ width: CGFloat, _ end: Bool) -> CGFloat {
        max(0,min(width,end ? gap : gap+insetLimit))
    }

    static func noise(_ x: CGFloat) -> CGFloat {
        let v = sin(x*78.233)*43758.5453
        return v-floor(v)
    }
    static func wave(_ t: CGFloat,_ x: CGFloat) -> CGFloat {
        min(1,max(0,t*1.55 - x*0.55))
    }
    static func pitchCount(_ width: CGFloat, _ scale: CGFloat) -> Int {
        max(1,Int((width/(27*min(1.15,max(0.93,scale)))).rounded()))
    }

    static func span(_ position: CGFloat, _ pitch: CGFloat, _ random: CGFloat,
                     _ progress: CGFloat, _ press: CGFloat) -> CGFloat {
        let taper = pow(max(0,1-abs(position)),position > 0 ? 1.21 : 0.85)
        let rest = pitch*0.50*taper
        let extensionLength = progress*(5.5+4.5*random)-press*3.6
        return max(0.8,rest+extensionLength*(0.68+0.32*taper))
    }

    var body: some View {
        Canvas { g, _ in
            if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let w = b-a
            let k = h/50
            guard k > 0, w > 0 else { return }
            let strength = min(1,heat*1.4)
            let press = max(0,(heat-1)/0.45)
            let dyes = [0.922,0.109,0.438].enumerated().map { i,hue in
                Color(hue:hue,saturation:0.83+0.17*Double(strength),
                      brightness:[0.96,1,0.72][i]-0.13*Double(strength))
            }
            let plum = Color(red:0.27,green:0.012,blue:0.15)
            let silk = Gradient(colors:[Color(red:0.88,green:0.81,blue:0.84),.white,Color(red:1,green:0.978,blue:0.95),.white,Color(red:0.88,green:0.81,blue:0.84)])
            let count = Self.pitchCount(w,k)
            let pitch = w/CGFloat(count)
            for lower in [false,true] {
                var ctx = g
                ctx.translateBy(x:a,y:lower ? h : 0)
                if lower { ctx.scaleBy(x:1,y:-1) }
                let cap = slot.map { Self.edgeDepth($0,h,lower) } ?? h/2
                let toothScale = min(k,cap/10)
                let start = seed + (lower ? 1 : 0)
                var outline = Path()
                outline.move(to:CGPoint(x:0,y:5.7*toothScale))
                var bands = Array(repeating:Path(),count:3)
                var shadows = Path()
                var sheen = Path()
                var resists = Path()
                for i in 0..<count {
                    let key = CGFloat(start*173+i*29)
                    let offset = Self.noise(key)-0.5
                    let u = (CGFloat(i)+0.5)/CGFloat(count)
                    let delay = abs(u*2-1)
                    let lift = Self.wave(heat,delay)
                    let drift = (lift*4.5-press*3)*sin((u-0.5)*3.14)
                    let center = pitch*(CGFloat(i)+0.5+offset*0.16)+drift
                    let tall = (start+i)%2 == 0
                    let top = toothScale*(0.25+(1-lift)*(tall ? 0.2 : 1.1)+press*1.15)
                    outline.addLine(to:CGPoint(x:center,y:top))
                    outline.addLine(to:CGPoint(x:CGFloat(i+1)*pitch,y:toothScale*(5.7+0.4*sin(key)-lift*3.9)))
                    // Ease away from round gauges at the centre of compact slots.
                    let compact = w < 1.32*h
                    let relief = compact ? 1.65*max(0,1-abs(u-0.5)*3) : 0
                    let available = max(0,cap-0.95-relief)
                    let limit = end ? 13*k : available*(tall ? 1 : 0.73)
                    let height = max(0,limit-top-(0.5+offset)*toothScale)
                    let rows = max(3,Int(((limit-0.6*toothScale)/1.25).rounded()))
                    let step = height/CGFloat(rows)
                    for row in 0..<rows {
                        let v = (CGFloat(row)+0.5)/CGFloat(rows)
                        let t = v < 0.32 ? (v-0.32)/0.32 : (v-0.32)/0.68
                        let random = Self.noise(key+CGFloat(row)*1.71)
                        let ripple = Self.wave(heat,min(1,delay*0.8+random*0.2))
                        let half = Self.span(t,pitch*(tall ? 1.44 : 0.95),random,ripple,press)
                        let x = center + (random-0.5)*4.6 + t*offset*10
                        let y = top+step*CGFloat(row)
                        // Each weft row offsets the resist boundary independently.
                        let strip = CGRect(x:x-half,y:y,width:2*half,height:step+0.25)
                        bands[(start+i)%3].addRect(strip)
                        shadows.addRect(strip.offsetBy(dx:0.35,dy:0.95*k))
                        if row%3 == 1 { sheen.addRect(strip) }
                        if t > -0.25 && t < 0.59 {
                            let eye = pitch*0.27*(0.62+t)*(1-0.6*ripple)
                            let direction: CGFloat = (start+i)%2 == 0 ? 1 : -1
                            let notch = x + direction*(half-eye*0.48)
                            resists.addRect(CGRect(x:notch-eye*0.5,y:y,width:eye,height:step+0.15))
                        }
                    }
                }
                outline.addLine(to:CGPoint(x:w,y:h/2+0.15))
                outline.addLine(to:CGPoint(x:0,y:h/2+0.15))
                outline.closeSubpath()
                if !dyeOnly { ctx.fill(outline,with:.linearGradient(silk,startPoint:.zero,endPoint:CGPoint(x:0,y:h))) }
                ctx.clip(to:outline)
                // Clip the complete dye pass, including shadow, resist and moiré mask.
                ctx.clip(to:Path(CGRect(x:0,y:0,width:w,height:cap)))
                if !dyeOnly { ctx.fill(shadows,with:.color(plum.opacity(0.20))) }
                for j in 0..<3 { ctx.fill(bands[j],with:.color(dyes[j])) }
                ctx.fill(sheen,with:.color(.white.opacity(0.14)))
                ctx.fill(resists,with:.color(.white.opacity(0.84)))
            }
            if dyeOnly { return }
            for left in [true,false] {
                if end && left != (seed == 2) { continue }
                var ctx = g
                ctx.translateBy(x:left ? a : b,y:0)
                if !left { ctx.scaleBy(x:-1,y:1) }
                let gap = slot.map { left ? $0.minX-a : b-$0.maxX } ?? w
                let seamCap = Self.seamDepth(gap,w,end)
                ctx.clip(to:Path(CGRect(x:0,y:0,width:seamCap,height:h)))
                let rows = max(4,Int((h*0.77/1.25).rounded()))
                let step = h*0.77/CGFloat(rows)
                var dyed = [Path(),Path()]
                var bleed = [Path(),Path()]
                for row in 0..<rows {
                    let key = CGFloat(seed*53+row+(left ? 37 : 0))
                    let random = Self.noise(key)
                    let u = (CGFloat(row)+0.5)/CGFloat(rows)
                    let progress = Self.wave(heat,0.6+0.4*random)
                    let length = Self.strand(gap,k,u,random,progress,press,end)
                    let y = h*0.115+CGFloat(row)*step
                    let index = (Int(u*4+0.45*random)+(left ? 1 : 0))%2
                    let rect = CGRect(x:0,y:y,width:length,height:step+0.15)
                    bleed[index].addRect(rect.offsetBy(dx:0.75,dy:0.25))
                    dyed[index].addRect(rect)
                    let inner = length*(0.18+0.42*Self.noise(key+65))
                    dyed[1-index].addRect(CGRect(x:0,y:y,width:inner,height:step))
                }
                for j in 0...1 {
                    ctx.fill(bleed[j],with:.color(dyes[(seed+j)%3].opacity(0.26)))
                    ctx.fill(dyed[j],with:.color(dyes[(seed+j)%3]))
                }
            }
        }
    }

    static func strand(_ gap: CGFloat,_ scale: CGFloat,_ u: CGFloat,_ random: CGFloat,
                       _ progress: CGFloat,_ press: CGFloat,_ end: Bool) -> CGFloat {
        let corner = pow(abs(2*u-1),3)
        if end {
            let peak = abs(cos(u*6.283))
            return min(max(0,gap-0.8),scale*(2+6*peak+4.5*random))
        }
        let room = min(gap+insetLimit-0.75,max(0,gap-0.45)+scale*(0.65*random+corner*7))
        let base = gap*(0.27+0.57*random)+scale*(0.35*random+corner*(2+4*random))
        return max(0,min(room,base+progress*(0.55+random+3*corner)-press*(0.5+corner)))
    }
}
