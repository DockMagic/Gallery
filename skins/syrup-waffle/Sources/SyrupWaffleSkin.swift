import DockMagicKit
import SwiftUI

private func bakedColor(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct SyrupWaffleSkin: DockSkin {
    let id = "syrup-waffle"
    let name = "Syrup Waffle"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: bakedColor(0xde7400).opacity(0.12),
                   text: bakedColor(0x401b09), secondaryText: bakedColor(0x63300e), separator: bakedColor(0x83360c))
    }
    func background(_ c: SkinContext) -> some View { Waffle(c: c) }
}

private func box(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: radius, style: .circular)
}

private func shade(_ g: GraphicsContext, _ r: CGRect, _ radius: CGFloat, _ colors: [Int], diagonal: Bool = false) {
    g.fill(box(r,radius), with: .linearGradient(Gradient(colors: colors.map(bakedColor)),
        startPoint: CGPoint(x:r.minX,y:r.minY), endPoint: CGPoint(x:diagonal ? r.maxX : r.minX,y:r.maxY)))
}

struct Rim {
    let side: Bool
    let tile: CGRect
    let wells: [CGRect]
    let butter: CGRect
    let pitch: CGFloat
    init(_ frames: [CGRect], _ i: Int, _ vertical: Bool, _ breadth: CGFloat) {
        side = vertical
        tile = frames[i]
        func swap(_ r: CGRect) -> CGRect {
            vertical ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
        }
        let r = swap(frames[i])
        let p = min(vertical ? 12 : 11, max(6,breadth * (vertical ? 0.139 : 0.157)))
        pitch = p
        let a = i == 0 ? r.minX - p*0.48 : (swap(frames[i-1]).maxX+r.minX)/2
        let b = i+1 == frames.count ? r.maxX + p*0.48 : (swap(frames[i+1]).minX+r.maxX)/2
        let y = p*0.51
        let nx = max(2,Int(((b-a)/p).rounded()))
        let span = breadth-2*y
        let ny = max(2,Int((span/p).rounded()))
        let dx = (b-a)/CGFloat(nx), dy = span/CGFloat(ny)
        let diameter = min(dx,dy,p)*0.73
        let end = min(diameter,vertical ? 7.3 : 8.0)
        func cell(_ x: Int, _ j: Int) -> CGRect {
            let d = x == 0 || x == nx ? end : diameter
            return swap(CGRect(x:a+CGFloat(x)*dx-d/2,y:y+CGFloat(j)*dy-d/2,width:d,height:d))
        }
        var cells = [CGRect]()
        for x in 0..<nx { cells.append(cell(x,0)) }
        for j in 0..<ny { cells.append(cell(nx,j)) }
        for x in (1...nx).reversed() { cells.append(cell(x,ny)) }
        for j in (1...ny).reversed() { cells.append(cell(0,j)) }
        wells = cells
        butter = swap(CGRect(x:a+end/2+1.75,y:y+p*0.46,width:b-a-end-3.5,height:span-p*0.92))
    }
    func bake(_ g: GraphicsContext, avoiding controls: [CGRect]) {
        for w in wells where !controls.contains(where: { $0.intersects(w.insetBy(dx:-0.7,dy:-0.7)) }) {
            Self.pocket(g,w)
        }
        Self.pat(g,butter)
    }
    static func pat(_ g: GraphicsContext, _ r: CGRect) {
        shade(g,r.insetBy(dx:-0.8,dy:-0.7),5,[0xa44608,0x853206])
        shade(g,r,4.6,[0xffe47a,0xffbb34,0xe68c13])
        let face = r.insetBy(dx:0.6,dy:1.2).offsetBy(dx:0,dy:-0.85)
        shade(g,face,4,[0xffffda,0xffef91])
        shade(g,face.insetBy(dx:0.8,dy:1),3.4,[0xfff6ad,0xffed93,0xffe57a])
    }
    static func pocket(_ g: GraphicsContext, _ w: CGRect) {
            let k = w.width*0.195
            shade(g,w.insetBy(dx:-1.15,dy:-1.15),k+0.6,[0xd67210,0xffc142,0xffef92])
            shade(g,w,k,[0x4e1803,0x842c04,0xec7311,0xffc23b],diagonal:true)
            shade(g,w.insetBy(dx:k,dy:k),k*0.6,[0x602003,0x923503,0xd76509])
    }
}

private func crust(_ size: CGSize, _ p: CGFloat) -> Path {
    var path = Path()
    let w = size.width, h = size.height
    let radius = min(11,p)
    path.move(to: CGPoint(x:radius,y:1.4))
    func row(_ x: CGFloat,_ y: CGFloat,_ u: CGFloat,_ v: CGFloat,_ length: CGFloat) {
        let count = max(1,Int((length/p).rounded()))
        let step = length/CGFloat(count)
        for i in 0..<count {
            func point(_ f: CGFloat,_ offset: CGFloat) -> CGPoint {
                let t = (CGFloat(i)+f)*step
                return CGPoint(x:x+t*u+offset*v,y:y+t*v-offset*u)
            }
            path.addCurve(to:point(1,0),control1:point(0.16,1.85),control2:point(0.84,1.85))
        }
    }
    row(radius,1.4,1,0,w-2*radius)
    path.addQuadCurve(to:CGPoint(x:w-1.4,y:radius),control:CGPoint(x:w,y:0))
    row(w-1.4,radius,0,1,h-2*radius)
    path.addQuadCurve(to:CGPoint(x:w-radius,y:h-1.4),control:CGPoint(x:w,y:h))
    row(w-radius,h-1.4,-1,0,w-2*radius)
    path.addQuadCurve(to:CGPoint(x:1.4,y:h-radius),control:CGPoint(x:0,y:h))
    row(1.4,h-radius,0,-1,h-2*radius)
    path.addQuadCurve(to:CGPoint(x:radius,y:1.4),control:.zero)
    path.closeSubpath()
    return path
}

struct Waffle: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let side = c.edge != .bottom
        let breadth = side ? c.size.width : c.size.height - 3.5
        let rims = c.tiles.indices.map { Rim(c.tiles,$0,side,breadth) }
        let outline = crust(CGSize(width:c.size.width,height:side ? c.size.height : breadth),rims.first?.pitch ?? 9)
        ZStack {
            Canvas { g,size in
                g.clip(to:outline)
                shade(g,CGRect(origin:.zero,size:size),0,[0xffce55,0xf59a23,0xffc44a])
                g.stroke(outline,with:.color(bakedColor(0xffdf72)),lineWidth:5)
                g.stroke(outline,with:.color(bakedColor(0x994009)),lineWidth:2.6)
                let occupied = [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0 }
                for rim in rims { rim.bake(g, avoiding: occupied) }
                let step = rims.first?.pitch ?? 9
                let length = side ? size.height : size.width
                func grid(_ start: CGFloat, _ finish: CGFloat) {
                    guard finish-start > 4 else { return }
                    let columns = max(1,Int(((finish-start)/step).rounded()))
                    let rows = max(1,Int((breadth/step).rounded()))
                    let dx = (finish-start)/CGFloat(columns)
                    let dy = breadth/CGFloat(rows)
                    let d = min(dx,dy,step)*0.73
                    for i in 0..<columns {
                        for j in 0..<rows {
                            let x = start+(CGFloat(i)+0.5)*dx
                            let y = (CGFloat(j)+0.5)*dy
                            let w = CGRect(x:(side ? y : x)-d/2,y:(side ? x : y)-d/2,width:d,height:d)
                            Rim.pocket(g,w)
                        }
                    }
                }
                if let first = rims.first, let last = rims.last {
                    grid(0,(side ? first.tile.minY : first.tile.minX)-step)
                    grid((side ? last.tile.maxY : last.tile.maxX)+step,length)
                } else { grid(0,length) }
                if let line = c.separator {
                    g.fill(box(line.insetBy(dx:side ? 0 : -1.5,dy:side ? -1.5 : 0),1),with:.color(bakedColor(0xffc751)))
                }
                for (control,frame) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
                    if let r = frame {
                        Rim.pat(g,r)
                        if c.pressedControl == control || c.hoveredControl == control {
                            g.fill(box(r,4),with:.color((c.pressedControl == control ? Color.orange : .white).opacity(0.4)))
                        }
                    }
                }
            }
            if c.dockVisible {
                ForEach(rims.indices,id: \.self) { i in
                    let active = c.hoveredIndex == i || c.pressedIndex == i
                    Pour(rim:rims[i], progress:active ? 1 : 0, pressed:c.pressedIndex == i, left:c.edge == .left, controls:[c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0 })
                        .animation(reduced ? nil : .linear(duration:active ? 2.85 : 1.65),value:active)
                }
            }
        }
    }
}

func level(_ progress: CGFloat,_ index: Int,_ count: Int) -> CGFloat {
    min(1,max(0,(progress-0.78*CGFloat(index)/CGFloat(max(1,count-1)))/0.15))
}

func stretch(_ progress: CGFloat) -> CGFloat {
    let u = min(1,max(0,(progress-0.48)/0.52))
    return u*u*(3-2*u)
}

private func gleam(_ g: GraphicsContext,_ r: CGRect,_ flipped: Bool) {
    var light = g
    light.translateBy(x:flipped ? r.maxX : r.minX,y:r.minY)
    light.scaleBy(x:flipped ? -r.width : r.width,y:r.height)
    var arc = Path()
    arc.move(to:CGPoint(x:0.12,y:0.59))
    arc.addQuadCurve(to:CGPoint(x:0.65,y:0.17),control:CGPoint(x:0.02,y:0.03))
    arc.addQuadCurve(to:CGPoint(x:0.12,y:0.59),control:CGPoint(x:0.28,y:0.26))
    light.fill(arc,with:.color(bakedColor(0xfffbd3)))
}

// Split the rim at corners so each spill follows a single row of pockets.
func runs(_ cells: [CGRect]) -> [Range<Int>] {
    var groups = [Range<Int>]()
    var start = 0
    while start+1 < cells.count {
        let first = cells[start]
        let count = [4,3,5,2,3][groups.count % 5]
        var end = start+1
        while end < min(cells.count,start+count) {
            let cell = cells[end]
            if abs(first.midX-cell.midX) > 0.1 && abs(first.midY-cell.midY) > 0.1 { break }
            end += 1
        }
        if end > start+1 { groups.append(start..<end) }
        start = end
    }
    return groups
}

private func spill(_ context: GraphicsContext, _ first: CGRect, _ last: CGRect, _ index: Int, _ amount: CGFloat) {
    var g = context
    let vertical = abs(first.midX-last.midX) < 0.1
    let bounds = first.union(last)
    g.translateBy(x:vertical ? bounds.maxX : bounds.minX,y:bounds.minY)
    if vertical { g.rotate(by:.degrees(90)) }
    g.scaleBy(x:vertical ? bounds.height : bounds.width,y:vertical ? bounds.width : bounds.height)
    let bend = CGFloat(index%4)*0.09
    var pool = Path()
    pool.move(to:CGPoint(x:0.02,y:0.48))
    pool.addCurve(to:CGPoint(x:0.53,y:0.09+bend),control1:CGPoint(x:0.03,y:-0.22),control2:CGPoint(x:0.32,y:0.23))
    pool.addCurve(to:CGPoint(x:0.98,y:0.55),control1:CGPoint(x:0.72,y:0.04),control2:CGPoint(x:0.98,y:-0.14))
    pool.addCurve(to:CGPoint(x:0.46,y:0.93-bend),control1:CGPoint(x:0.96,y:1.19),control2:CGPoint(x:0.73,y:0.62))
    pool.addCurve(to:CGPoint(x:0.02,y:0.48),control1:CGPoint(x:0.21,y:1.11),control2:CGPoint(x:0.05,y:0.76))
    g.opacity = amount*0.72
    g.fill(pool,with:.linearGradient(Gradient(colors:[0x9a3b00,0xb24600,0xe07a00,0x9a3b00].map(bakedColor)),startPoint:.zero,endPoint:CGPoint(x:0,y:1)))
    guard max(bounds.width,bounds.height) > first.width*2.8 else { return }
    if index%2 == 1 {
        g.translateBy(x:1,y:0)
        g.scaleBy(x:-1,y:1)
    }
    var shine = Path()
    shine.move(to:CGPoint(x:0.065,y:0.72))
    shine.addCurve(to:CGPoint(x:0.83,y:0.17),control1:CGPoint(x:0.12,y:-0.33),control2:CGPoint(x:0.48,y:0.56+bend))
    shine.addCurve(to:CGPoint(x:0.065,y:0.72),control1:CGPoint(x:0.51,y:0.92+bend),control2:CGPoint(x:0.21,y:0.01))
    g.opacity = amount*0.93
    g.fill(shine,with:.color(bakedColor(0xfff6d1)))
}

private struct Pour: View, Animatable {
    let rim: Rim
    var progress: CGFloat
    let pressed: Bool
    let left: Bool
    let controls: [CGRect]
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        if progress > 0 || pressed {
            syrup
        }
    }
    private var syrup: some View {
        Canvas { g,size in
            if pressed { g.fill(box(rim.butter,4),with:.color(bakedColor(0xf99000).opacity(0.32))) }
            for (i,w) in rim.wells.enumerated() {
                let f = pressed ? 1 : level(progress,i,rim.wells.count)
                if f <= 0 { break }
                let r = w.insetBy(dx:-0.54,dy:-0.54)
                if controls.contains(where: { $0.intersects(r.insetBy(dx:-0.35,dy:-0.35)) }) { continue }
                let pool = CGRect(x:r.minX,y:r.maxY-r.height*f,width:r.width,height:r.height*f)
                var liquid = g
                liquid.opacity = 0.92
                shade(liquid,pool,1.05,[0x9a3b00,0xa73e00,0xe07a00,0x9a3b00])
            }
            for (index,group) in runs(rim.wells).enumerated() {
                let last = group.upperBound-1
                let fill = pressed ? 1 : level(progress,last,rim.wells.count)
                if fill <= 0.48 { break }
                let a = rim.wells[group.lowerBound], b = rim.wells[last]
                if !controls.contains(where: { $0.intersects(a.union(b)) }) {
                    spill(g,a,b,index,(fill-0.48)/0.52)
                }
            }
            let f = stretch(progress)
            guard f > 0 else { return }
            let d = rim.pitch
            let x = rim.side ? (left ? size.width-d*0.51 : d*0.51) : (rim.wells.map(\.midX).max() ?? rim.tile.maxX)
            let full = min(d*(rim.side ? 4.15 : 2.12),rim.side ? rim.tile.height : size.height)
            let y = rim.side ? rim.tile.midY-full/2 : size.height-full-0.65
            let h = full*f
            let radius = min(h*0.4,d*0.445)
            g.translateBy(x:x,y:y)
            var drop = Path()
            drop.move(to:CGPoint(x:-radius,y:0))
            drop.addCurve(to:CGPoint(x:-radius,y:h-radius),control1:CGPoint(x:0,y:h*0.23),control2:CGPoint(x:-radius,y:h-radius*1.65))
            drop.addArc(center:CGPoint(x:0,y:h-radius),radius:radius,startAngle:.degrees(180),endAngle:.zero,clockwise:true)
            drop.addCurve(to:CGPoint(x:radius,y:0),control1:CGPoint(x:radius,y:h-radius*1.65),control2:CGPoint(x:0,y:h*0.23))
            drop.closeSubpath()
            g.fill(drop,with:.linearGradient(Gradient(colors:[0x752600,0xe07a00,0xad4200,0x802800].map(bakedColor)),startPoint:CGPoint(x:-radius,y:0),endPoint:CGPoint(x:radius,y:0)))
            let bead = CGRect(x:-radius,y:h-2*radius,width:2*radius,height:2*radius)
            shade(g,bead,radius,[0x9a3b00,0xe07a00,0xb84200,0x792500],diagonal:true)
            g.stroke(drop,with:.color(bakedColor(0x8b3200).opacity(0.88)),lineWidth:min(radius*0.32,1.25))
            gleam(g,bead,false)
            g.fill(Path(ellipseIn:CGRect(x:radius*0.25,y:h-radius*0.61,width:radius*0.38,height:radius*0.27)),with:.color(bakedColor(0xffde62)))
        }
    }
}
