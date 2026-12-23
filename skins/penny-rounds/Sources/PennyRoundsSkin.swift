import SwiftUI
import DockMagicKit

struct PennyRoundsSkin: DockSkin {
    let id = "penny-rounds"
    let name = "Penny Rounds"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: Color.teal.opacity(0.12),
                   selected: Color.teal.opacity(0.06), text: Color(red: 0.065, green: 0.19, blue: 0.17),
                   secondaryText: Color(red: 0.21, green: 0.32, blue: 0.30), separator: Color.black.opacity(0.42))
    }
    func background(_ c: SkinContext) -> some View { FloorView(c: c) }
}

func wave(_ progress: Double, _ position: Double) -> Double {
    min(1, max(0, (progress * 1.18 - position) / 0.18))
}

func flipWidth(_ turn: Double) -> CGFloat {
    max(0.36, abs(cos(.pi * turn)))
}

private let cement = Color(red: 0.77, green: 0.79, blue: 0.77)
private let shade = Color(red: 0.18, green: 0.31, blue: 0.29)

private func porcelain(_ g: inout GraphicsContext, _ p: CGPoint, _ d: CGFloat,
                       _ mint: Bool, _ turn: Double = 0, vertical: Bool = false) {
    let back = turn > 0.5
    let width = flipWidth(turn)
    let w = vertical ? d : d * width
    let h = vertical ? d * width : d
    let box = CGRect(x:p.x-w/2, y:p.y-h/2, width:w, height:h)
    let seed = sin(p.x*7+p.y*13)
    let top = back ? Color(red:1,green:0.56,blue:0.43) :
        mint ? Color(red:0.59,green:0.89,blue:0.79) : Color.white
    let foot = back ? Color(red:0.93,green:0.26,blue:0.20) :
        mint ? Color(red:0.29,green:0.70+seed*0.05,blue:0.60) :
        Color(red:0.91+seed*0.03,green:0.92+seed*0.025,blue:0.89+seed*0.03)
    g.fill(Path(ellipseIn:box.offsetBy(dx:0.16,dy:0.52).insetBy(dx:-0.22,dy:-0.22)),with:.color(shade.opacity(0.49)))
    g.fill(Path(ellipseIn:box),with:.linearGradient(Gradient(colors:width < 0.59 ? [Color(red:1,green:0.72,blue:0.68),Color(red:1,green:0.37,blue:0.34)] : [.white,top,foot,foot]),
        startPoint:CGPoint(x:p.x-w*(0.22+seed*0.15),y:box.minY),endPoint:CGPoint(x:p.x+w*0.14,y:box.maxY)))
}

struct Rosette {
    let center: CGPoint
    let pitch: CGFloat
    var points: [CGPoint] {
        (0..<6).map { i in
            let a = CGFloat(i) * .pi / 3
            return CGPoint(x:center.x + pitch*cos(a), y:center.y + pitch*sin(a))
        }
    }
}

func seams(_ tiles: [CGRect], _ s: CGSize, _ side: Bool) -> [Rosette] {
    let breadth = side ? s.width : s.height
    let pitch: CGFloat = side ? 5.45 : 5.65
    var result = [Rosette]()
    for (first,second) in zip(tiles,tiles.dropFirst()) {
        let along = side ? (first.maxY+second.minY)/2 : (first.maxX+second.minX)/2
        let inset = pitch * (side ? 1.50 : 1.41)
        for cross in [inset,breadth-inset] {
            let point = side ? CGPoint(x:cross,y:along) : CGPoint(x:along,y:cross)
            result.append(Rosette(center:point,pitch:pitch))
        }
    }
    return result
}

private func drawFloor(_ g: inout GraphicsContext,_ s: CGSize,_ side: Bool, _ tiles: [CGRect],
                       _ rings: [Rosette], _ controls: [CGRect]) {
    let breadth = side ? s.width : s.height
    let length = side ? s.height : s.width
    guard breadth > 4, length > 4 else { return }
    func point(_ a:CGFloat,_ b:CGFloat) -> CGPoint {
        side ? CGPoint(x:b,y:a) : CGPoint(x:a,y:b)
    }
    let low = tiles.first.map { side ? $0.minY : $0.minX } ?? 0
    let high = tiles.last.map { side ? $0.maxY : $0.maxX } ?? 0
    var pieces: [(CGPoint,CGFloat,Bool)] = []
    // Fit complete seven-tile units in the exposed end blocks.
    let pitch: CGFloat = side ? 4.65 : 5.45
    let step = pitch * sqrt(3)/2
    let rows = max(3,Int((breadth-5)/step)+1)
    let margin = (breadth-CGFloat(rows-1)*step)/2
    for (a,b) in [(CGFloat.zero,low-3),(high+3,length)] where b-a > pitch {
        let columns = Int((b-a)/pitch)
        let start = a+pitch/2
        var stars = [CGPoint]()
        let tail = side && a > 0
        for row in stride(from:tail ? 2 : 1,to:rows-1,by:4) {
            let y = margin+CGFloat(row)*step
            var next = 1
            for j in 1..<max(1,columns-1-row%2) where j >= next {
                let p = point(start+(CGFloat(j)+CGFloat(row%2)/2)*pitch,y)
                let ring = Rosette(center:p,pitch:pitch)
                if controls.contains(where:{ button in
                    let extent = max(13,min(button.width,button.height)-1)/2 + pitch*0.45
                    return ring.points.contains { abs($0.x-button.midX)<extent && abs($0.y-button.midY)<extent }
                }) { continue }
                stars.append(p)
                next = j+5
            }
        }
        for row in 0..<rows {
            let odd = row%2
            for j in 0..<(columns-odd) {
                let x = start+(CGFloat(j)+CGFloat(odd)/2)*pitch
                let p = point(x,margin+CGFloat(row)*step)
                let mint = stars.contains { abs(hypot($0.x-p.x,$0.y-p.y)-pitch)<0.01 }
                pieces.append((p,pitch*0.89,mint))
            }
        }
    }
    for tile in tiles {
        if !side && tile.width < tile.height*1.4 { continue }
        let start = side ? tile.minY : tile.minX
        let span = side ? tile.height : tile.width
        let rim: CGFloat = side ? 4.1 : 5.55
        let n = max(1,Int((span/(rim+0.8)).rounded()))
        for j in 0..<n {
            let a = start+(CGFloat(j)+0.5)*span/CGFloat(n)
            for b in [rim/2+0.35,breadth-rim/2-0.8] {
                let p = point(a,b)
                if rings.contains(where:{hypot($0.center.x-p.x,$0.center.y-p.y)<11.5}) { continue }
                pieces.append((p,rim,false))
            }
        }
    }
    for ring in rings {
        pieces.append((ring.center,ring.pitch*0.9,false))
        for p in ring.points { pieces.append((p,ring.pitch*0.9,true)) }
    }
    let core = CGRect(origin:.zero,size:s).insetBy(dx:3.15,dy:side ? 3.15 : 4.15)
    g.fill(Path(roundedRect:core,cornerRadius:2),with:.color(cement))
    for ring in rings {
        let r = ring.pitch*1.03
        g.fill(Path(ellipseIn:CGRect(x:ring.center.x-r,y:ring.center.y-r,width:2*r,height:2*r)),with:.color(cement))
    }
    for (p,d,m) in pieces {
        let shadow = CGRect(x:p.x-d/2-0.18,y:p.y-d/2+0.12,width:d+0.36,height:d+0.48)
        g.fill(Path(ellipseIn:shadow),with:.color(shade.opacity(0.45)))
        porcelain(&g,p,d,m)
    }
}

private struct FloorView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let rings = seams(c.tiles,c.size,side)
        let controls = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
        ZStack(alignment:.topLeading) {
            Canvas { g, s in
                drawFloor(&g,s,side,c.tiles,rings,controls)
                for button in controls {
                    let size = max(13,min(button.width,button.height)-1)
                    let plaque = CGRect(x:button.midX-size/2,y:button.midY-size/2,width:size,height:size)
                    let path = Path(roundedRect:plaque,cornerRadius:size*0.34)
                    g.fill(path.offsetBy(dx:0,dy:0.9),with:.color(shade.opacity(0.52)))
                    g.fill(path,with:.linearGradient(Gradient(colors:[.white,.white,Color(white:0.93)]),
                        startPoint:plaque.origin,endPoint:CGPoint(x:plaque.midX,y:plaque.maxY)))
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let active = c.hoveredIndex == i || c.pressedIndex == i
                let nearby = rings.filter { r.insetBy(dx:-14,dy:-14).contains($0.center) }
                Panel(side:side, rings:nearby.map { CGPoint(x:$0.center.x-r.minX+3,y:$0.center.y-r.minY+3) }, pressed:c.pressedIndex == i, progress:active ? (c.isPreview ? 0.58 : 1) : 0)
                    .frame(width:r.width+12,height:r.height+12)
                    .frame(width:r.width,height:r.height)
                    .offset(x:r.minX,y:r.minY)
                    .animation(reduce || !c.dockVisible || c.isPreview ? nil : .linear(duration:1.55),value:active)
                    .id(c.dockVisible && !reduce)
            }
        }.clipped()
    }
}

private struct Panel: View, Animatable {
    let side: Bool
    let rings: [CGPoint]
    let pressed: Bool
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,s in drawPanel(&g,s) }
    }
    func drawPanel(_ g: inout GraphicsContext,_ s: CGSize) {
        let r = CGRect(origin:.zero,size:s).insetBy(dx:6,dy:6)
        let compact = !side && r.width < r.height*1.4
        let d = discDiameter(side ? r.width : r.height, side)
        let rail: CGFloat = compact ? -2.5 : (side ? 6 : 4.35)
        var mask = Path(CGRect(origin:.zero,size:s))
        for p in rings {
            mask.addEllipse(in:CGRect(x:p.x-10.2,y:p.y-10.2,width:20.4,height:20.4))
        }
        g.clip(to:mask,style:FillStyle(eoFill:true))
        let outer = r.insetBy(dx:side ? rail : endInset(d),dy:side ? (d-4)/2 : rail)
        let slab = outer.insetBy(dx:-d/2,dy:-d/2)
        for i in 1...5 {
            let spread = CGFloat(i)*0.32
            let shadow = slab.insetBy(dx:-spread,dy:compact ? 1.85 : -spread)
            g.fill(Path(roundedRect:shadow,cornerRadius:5+spread),with:.color(shade.opacity(0.1)))
        }
        g.fill(Path(roundedRect:slab.insetBy(dx:0.3,dy:compact ? 1.75 : 0.3),cornerRadius:4),with:.color(Color(red:0.73,green:0.79,blue:0.76)))
        let stride = d*0.80
        let face = outer.insetBy(dx:stride+0.65,dy:stride+0.65)
        g.fill(Path(roundedRect:face,cornerRadius:3),with:.linearGradient(
            Gradient(colors:[.white,Color(red:0.985,green:0.985,blue:0.96),.white]),
            startPoint:CGPoint(x:0,y:face.minY),endPoint:CGPoint(x:0,y:face.maxY)))
        for row in 0...1 {
            let shift = CGFloat(row)*stride
            let box = outer.insetBy(dx:shift,dy:shift)
            let nx = max(2,Int((outer.width/(d+0.48)).rounded()))
            let ny = max(2,Int((outer.height/(d+0.48)).rounded()))
            for e in 0..<4 {
                let v = e%2 == 1
                let count = v ? ny : nx
                let span = v ? outer.height : outer.width
                let pitch = span/CGFloat(count)
                let n = row == 0 ? count+1 : max(0,count-2)
                for j in 0..<n {
                    let idx = e<2 ? j : n-1-j
                    if row == 0 && v && (idx == 0 || idx == count) { continue }
                    let offset: CGFloat = row == 0 ? 0 : 1.5
                    let along = (CGFloat(idx)+offset)*pitch
                    let x = v ? (e==1 ? box.maxX : box.minX) : outer.minX+along
                    let y = v ? outer.minY+along : (e==0 ? box.minY : box.maxY)
                    let start = (e/2)*(nx+ny)+(v ? nx : 0)
                    let phase = Double(start+j+row)/Double(2*(nx+ny)+1)
                    let diameter = d*(1+0.021*sin(Double(x*5+y)))

                    if rings.contains(where:{ hypot($0.x-x,$0.y-y)<12.6 }) { continue }
                    let railEdge = v == side
                    let col = idx % 6
                    let mint = railEdge && row == 0 && col == 3
                    porcelain(&g,CGPoint(x:x,y:y),diameter,mint,
                              pressed ? 1 : wave(progress,phase),vertical:v)
                }
            }
        }
    }
}

func discDiameter(_ breadth: CGFloat, _ side: Bool) -> CGFloat {
    min(side ? 5.15 : 4.55,max(4.15,breadth * (side ? 0.075 : 0.08)))
}

func endInset(_ diameter: CGFloat) -> CGFloat {
    (diameter-8)/2
}
