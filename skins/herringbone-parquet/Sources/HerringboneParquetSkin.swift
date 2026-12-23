import DockMagicKit
import SwiftUI

private func oak(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct HerringboneParquetSkin: DockSkin {
    let id = "herringbone-parquet"
    let name = "Herringbone Parquet"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: oak(0x8d480e).opacity(0.08),
                   text: oak(0x291407), secondaryText: oak(0x48260f), separator: oak(0x603719))
    }
    func background(_ c: SkinContext) -> some View { Floor(c: c) }
}

struct Joinery {
    let outer: CGRect
    let panel: CGRect
    init(_ r: CGRect, side: Bool) {
        let scale = min(1.8, (side ? r.width : r.height) / (side ? 51 : 40))
        let x = min(r.width * 0.12, 4.3*scale)
        let compact = side ? r.height < r.width*0.85 : r.width < r.height*1.2
        let inset: CGFloat = compact ? (side ? 0.85 : 1.6) : (side ? 4.4 : 3.4)
        let y = min(r.height * 0.16, inset*scale)
        let depth = min(3.6, (side ? 3.2 : 2.75)*scale, min(r.width,r.height)*0.08)
        // Bottom labels begin four points into the slot. Put the end rails in the gutter.
        let end = side ? depth : min(1.35, depth)
        outer = r.insetBy(dx: side ? x : -end, dy: y)
        panel = r.insetBy(dx: side ? x + depth : 0, dy: y + depth)
    }
}

struct Bond {
    // In plank widths, each pair occupies six consecutive x+y diagonals.
    static func pair(_ i: Int, _ j: Int) -> [CGRect] {
        let x = 3*i-j, y = 3*i+j
        return [CGRect(x:x,y:y,width:3,height:1), CGRect(x:x+3,y:y,width:1,height:3)]
    }
}

private struct Floor: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let bounds = CGRect(origin:.zero,size:size)
                g.fill(Path(bounds),with:.color(oak(0x734324)))
                parquet(&g, size)
                let rim = Path(roundedRect: bounds.insetBy(dx:1,dy:1), cornerRadius:7)
                g.stroke(rim,with:.color(oak(0x70401f)),lineWidth:2)
                g.stroke(rim,with:.linearGradient(Gradient(colors:[oak(0xffdf9e),oak(0xa96736)]),startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)),lineWidth:0.9)
            }
            Canvas { g, _ in
                for (i,r) in c.tiles.enumerated() {
                    plate(&g, Joinery(r,side:side), i == c.hoveredIndex, i == c.pressedIndex, i)
                }
                for (r,h,p) in [(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin),
                                (c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                                (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)] {
                    if let r {
                        g.fill(Path(roundedRect:r.insetBy(dx:1,dy:1),cornerRadius:4),
                               with:.color(oak(p ? 0xe8bd81 : 0xffebc2).opacity(h || p ? 0.95 : 0.54)))
                    }
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let r = Joinery(c.tiles[i],side:side).panel
                Wax(c:c).id(i).opacity(c.pressedIndex == nil ? 1 : 0).frame(width:r.width,height:r.height).offset(x:r.minX,y:r.minY)
            }
        }.clipShape(RoundedRectangle(cornerRadius:8,style:.circular))
    }

    func parquet(_ g: inout GraphicsContext, _ size: CGSize) {
        let length = side ? size.height : size.width
        let across = side ? size.width : size.height
        let w = max(5.5,min(13,across*0.148))
        let step = w * sqrt(2)
        g.drawLayer { layer in
            if side {
                layer.translateBy(x:across,y:0)
                layer.rotate(by:.degrees(90))
            }
            layer.rotate(by:.degrees(-45))
            layer.scaleBy(x:w,y:w)
            let light = [0xefd09a,0xf6dba9,0xe8b87d,0xf1c58c]
            let amber = [0xca8d55,0xb87943,0xdca466,0xc68a54]
            for i in -1...Int(length/(3*step)) {
                for j in -2...(Int(across/step)+3) {
                    for r in Bond.pair(i,j) {
                        let flat = r.width > 1
                        let k = abs(i*17 + j*7 + i*j*3)%4
                        let base = oak((flat ? light : amber)[k])
                        let a = r.origin
                        let b = CGPoint(x:a.x+(flat ? 0 : 1),y:a.y+(flat ? 1 : 0))
                        let face = Path(r.insetBy(dx:0.022,dy:0.022))
                        layer.fill(face,with:.linearGradient(Gradient(colors:[base,base.opacity(0.8),base,base.opacity(0.88)]),startPoint:a,endPoint:b))
                        var grain = Path()
                        for f: CGFloat in [0.14,0.42,0.73] {
                            let start = CGPoint(x:a.x+(flat ? 0 : f),y:a.y+(flat ? f : 0))
                            grain.move(to:start)
                            grain.addQuadCurve(to:CGPoint(x:start.x+(flat ? 3 : 0),y:start.y+(flat ? 0 : 3)),
                                               control:CGPoint(x:r.midX+(flat ? 0 : f-0.42),y:r.midY+(flat ? f-0.42 : 0)))
                        }
                        layer.stroke(grain,with:.color(.white.opacity(0.21)),lineWidth:0.045)
                    }
                }
            }
        }
    }

    func veneer(_ g: inout GraphicsContext, _ p: CGRect, _ index: Int) {
        var wood = g
        wood.clip(to: Path(p))
        wood.translateBy(x:p.minX,y:p.minY)
        let tall = p.height > p.width
        let length = max(p.width,p.height), width = min(p.width,p.height)
        if tall {
            wood.translateBy(x:width,y:0)
            wood.rotate(by:.degrees(90))
        }
        var fibres = Path(), rays = Path()
        let phase = CGFloat(index)*2.3
        for i in 0...Int(width/2.7) {
            let f = CGFloat(i)
            let y = 2.7*f + 1.1*sin(f*1.7+phase)
            let bend = 3*sin(f*0.56+phase)
            fibres.move(to:CGPoint(x:0,y:y))
            fibres.addCurve(to:CGPoint(x:length,y:y+sin(f+phase)),
                            control1:CGPoint(x:length*0.38,y:y+bend),
                            control2:CGPoint(x:length*0.64,y:y-bend))
        }
        wood.stroke(fibres,with:.color(oak(0x854408).opacity(0.12)),lineWidth:0.65)
        wood.translateBy(x:0,y:0.84)
        wood.stroke(fibres,with:.color(.white.opacity(0.19)),lineWidth:0.8)
        for i in 0...Int(length/22) {
            let f = CGFloat(i)
            let x = (f+0.45)*length/CGFloat(1+Int(length/22))
            let y = width*(0.47+0.31*sin(phase+f*4.2))
            rays.addEllipse(in:CGRect(x:x-3,y:y,width:5+2*cos(f+phase),height:1.15))
            rays.addEllipse(in:CGRect(x:x+1,y:y+1.7,width:3,height:0.75))
        }
        wood.fill(rays,with:.color(.white.opacity(0.34)))
    }

    func plate(_ g: inout GraphicsContext, _ cut: Joinery, _ hot: Bool, _ down: Bool, _ index: Int) {
        let r = cut.outer, p = cut.panel
        func corners(_ rect: CGRect) -> [CGPoint] {
            [rect.origin,CGPoint(x:rect.maxX,y:rect.minY),CGPoint(x:rect.maxX,y:rect.maxY),CGPoint(x:rect.minX,y:rect.maxY)]
        }
        let a = corners(r), b = corners(p)
        g.fill(Path(r.offsetBy(dx:0,dy:1).insetBy(dx:-0.65,dy:-0.65)),with:.color(oak(0x4b240e).opacity(0.53)))
        g.fill(Path(r),with:.color(oak(0x532810)))
        for i in 0..<4 {
            let j = (i+1)%4
            var strip = Path()
            strip.addLines([a[i],a[j],b[j],b[i]])
            strip.closeSubpath()
            let lit = (i == 0 || i == 3) != down
            let tones = hot || down ? [0xb67037,0x612506,0x401904,0x8a4318] : [0xf5c688,0xb1743e,0x834820,0xd49b57]
            let start = CGPoint(x:(a[i].x+a[j].x)/2,y:(a[i].y+a[j].y)/2)
            let end = CGPoint(x:(b[i].x+b[j].x)/2,y:(b[i].y+b[j].y)/2)
            g.fill(strip,with:.linearGradient(Gradient(colors:tones.map(oak)),startPoint:start,endPoint:end))
            if !lit { g.fill(strip,with:.color(oak(0x351300).opacity(0.39))) }
            g.stroke(strip,with:.color(oak(0x4c220b).opacity(0.83)),lineWidth:0.65)
        }
        let face = down ? [0xd3a46e,0xf6d59e] : hot ? [0xffe3a7,0xf5c57b] : [0xfbe3b7,0xf1cc94]
        g.fill(Path(p),with:.linearGradient(Gradient(colors:face.map(oak)),startPoint:p.origin,endPoint:b[3]))
        veneer(&g, p, index)
        if hot && !down {
            let reflection = Gradient(stops: [
                .init(color:.white.opacity(0.66),location:0),
                .init(color:.white.opacity(0.29),location:0.38),
                .init(color:.white.opacity(0.08),location:0.44),
                .init(color:.white.opacity(0.22),location:1)
            ])
            g.fill(Path(p),with:.linearGradient(reflection,startPoint:CGPoint(x:p.midX,y:p.minY),
                                                endPoint:CGPoint(x:p.midX+p.height*0.07,y:p.maxY)))
        }
        g.stroke(Path(p.insetBy(dx:0.4,dy:0.4)),with:.color(down ? .brown.opacity(0.5) : .white.opacity(0.55)),lineWidth:0.8)
    }
}

struct Sweep {
    let a: CGPoint
    let b: CGPoint

    init(_ size: CGSize, progress: CGFloat) {
        let length = max(size.width, size.height)
        let halfWidth = min(size.width, size.height)/2
        let slope: CGFloat = 0.48
        let span = length*0.21+7
        // Clear the farthest corner even where the reflection slants across it.
        let margin = span*(1+slope*slope) + slope*halfWidth + 1
        let x = (length+2*margin)*progress-margin
        func point(_ d: CGFloat) -> CGPoint {
            let y = halfWidth+d*slope
            return size.height > size.width ? CGPoint(x:y,y:x+d) : CGPoint(x:x+d,y:y)
        }
        a = point(-span)
        b = point(span)
    }
}

private struct Wax: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start = Date()
    @State private var finished = false
    var body: some View {
        if c.isPreview {
            shine(0.53)
        } else if !reduced && !finished {
            DMAnimation(c, fps: 12) { _ in
                let t = min(1, max(0,Date().timeIntervalSince(start)/1.65))
                shine(t)
            }.task {
                try? await Task.sleep(for:.seconds(1.75))
                if !Task.isCancelled { finished = true }
            }
        }
    }

    private func shine(_ t: CGFloat) -> some View {
        Canvas { g, size in
            let sweep = Sweep(size, progress:t)
            let colors: [Color] = [.clear,.white.opacity(0.22),.white.opacity(0.98),.white.opacity(0.35),.clear]
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:colors),startPoint:sweep.a,endPoint:sweep.b))
        }
    }
}
