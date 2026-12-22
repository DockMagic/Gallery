import DockMagicKit
import SwiftUI

struct PaperCutoutsSkin: DockSkin {
    let id = "paper-cutouts"
    let name = "Paper Cutouts"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: Paper.color(0xfff7e5),
                   secondaryText: Paper.color(0xf3e5ce), separator: Paper.color(0xb5aec1))
    }
    func background(_ c: SkinContext) -> some View { Collage(c: c) }
}

enum Paper {
    static func color(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
    static let pigments = [0x245eff,0xea6022,0x55aa32]
    static let ink = color(0x091433)
    static func sway(_ time: Double, _ i: Int) -> Double {
        sin(time * (2 * .pi / 18) + Double(i)*2.4) * 0.055
    }

    // Hand-cut contours in a unit square. The last silhouette flares into
    // the margin where it meets the narrow space between two tiles.
    static func cut(_ box: CGRect, _ kind: Int, flip: Bool) -> Path {
        let outlines: [[(Double,Double)]] = [
            [(0,0.95),(0.04,0.53),(0.12,0.34),(0.26,0.17),(0.53,0.06),(0.73,0.05),(1,0),(0.98,0.28),(0.87,0.59),(0.69,0.8),(0.49,0.93),(0.26,0.91)],
            [(0,0.91),(0.03,0.54),(0.11,0.28),(0.28,0.09),(0.55,0),(0.77,0.06),(0.94,0.25),(1,0.6),(0.96,0.86),(0.65,1),(0.66,0.68),(0.6,0.46),(0.46,0.44),(0.34,0.56),(0.32,0.87)],
            [(0.1,0),(0.58,0.03),(0.91,0),(1,0.24),(0.91,0.49),(0.98,0.72),(0.86,0.91),(0.65,1),(0.45,0.87),(0.28,0.94),(0.09,0.87),(0,0.63),(0.08,0.39),(0,0.23)],
            [(0,0),(0.93,0),(0.84,0.09),(0.69,0.15),(0.61,0.25),(0.58,0.42),(0.63,0.57),(0.61,0.78),(0.52,0.94),(0.41,1),(0.43,0.82),(0.36,0.67),(0.36,0.48),(0.42,0.29),(0.39,0.21),(0.26,0.22),(0.12,0.17),(0.04,0.11)],
            [(0,0),(0.98,0),(0.92,0.15),(0.79,0.22),(0.68,0.2),(0.6,0.28),(0.64,0.54),(0.61,0.78),(0.54,0.92),(0.45,0.96),(0.37,0.84),(0.36,0.68),(0.4,0.39),(0.36,0.24),(0.15,0.15)]
        ]
        var path = Path()
        for (i,point) in outlines[kind].enumerated() {
            let x = flip ? 1-point.0 : point.0
            let pos = CGPoint(x:box.minX+x*box.width,y:box.minY+point.1*box.height)
            if i == 0 { path.move(to:pos) } else { path.addLine(to:pos) }
        }
        path.closeSubpath()
        return path
    }

    static func reserve(_ frames: [CGRect]) -> Path {
        var path = Path()
        for frame in frames { path.addRect(frame.insetBy(dx:-0.3,dy:-0.3)) }
        return path
    }

    static func lifted(_ r: CGRect) -> Path {
        var p = Path()
        // Walk each edge in screen coordinates. Keep the torn waves shallow on long tiles.
        let d = min(r.width,r.height)
        let corners = [CGPoint(x:r.minX,y:r.minY),CGPoint(x:r.maxX,y:r.minY),
                       CGPoint(x:r.maxX,y:r.maxY),CGPoint(x:r.minX,y:r.maxY)]
        for j in 0..<4 {
            let a = corners[j], b = corners[(j+1)%4]
            let length = hypot(b.x-a.x,b.y-a.y)
            let u = (b.x-a.x)/length, v = (b.y-a.y)/length
            let count = max(8,Int(length/5))
            for k in 0...count {
                let t = Double(k)/Double(count)
                let s = min(10,d*0.21) + t*(length-2*min(10,d*0.21))
                let phase = Double(j)*1.7 + s/d*5
                let h = 2.6 + 2.15*sin(phase*1.33) + 0.39*cos(3.3*phase)
                let point = CGPoint(x:a.x+u*s-v*h,y:a.y+v*s+u*h)
                if k == 0 && j == 0 { p.move(to:point) }
                else if k == 0 { p.addQuadCurve(to:point,control:a) }
                else { p.addLine(to:point) }
            }
        }
        let first = min(10,d*0.21)
        let phase = first/d*5
        let inset = 2.6 + 2.15*sin(phase*1.33) + 0.39*cos(3.3*phase)
        p.addQuadCurve(to:CGPoint(x:r.minX+first,y:r.minY+inset),control:corners[0])
        p.closeSubpath()
        return p
    }
}

struct Collage: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    struct Piece {
        let path: Path
        let grain: Path
        let color: Color
        let wide: Bool
    }

    static func pieces(_ tiles: [CGRect], size: CGSize, bottom: Bool, pin: CGRect?, divider: CGRect?, buttons: [CGRect]) -> [Piece] {
        var result = [Piece]()
        func place(_ box: CGRect, _ kind: Int, _ pigment: Int, _ flip: Bool = false, transform: CGAffineTransform = .identity) {
            guard min(box.width,box.height) >= 6, max(box.width,box.height) >= 9 else { return }
            let path = Paper.cut(box,kind,flip:flip)
            var grain = Path()
            for n in 0..<Int(box.width*box.height/3) {
                let x = box.minX + box.width * (Double(n)*0.618).truncatingRemainder(dividingBy:1)
                let y = box.minY + box.height * (Double(n)*0.413).truncatingRemainder(dividingBy:1)
                if path.contains(CGPoint(x:x,y:y)) {
                    grain.addEllipse(in:CGRect(x:x,y:y,width:0.9,height:0.45))
                }
            }
            result.append(Piece(path:path.applying(transform),grain:grain.applying(transform),color:Paper.color(Paper.pigments[pigment%3]),wide:box.width>box.height))
        }
        guard let first = tiles.first, let last = tiles.last else { return [] }
        let w = size.width, h = size.height
        if bottom {
            let end = first.minX
            place(CGRect(x:-3,y:-3,width:end+3,height:h*0.66),2,1)
            place(CGRect(x:-2,y:h*0.49,width:end+2,height:h*0.56),0,0)
        } else {
            let left = pin?.minX ?? w*0.5
            let right = pin?.maxX ?? w*0.5
            place(CGRect(x:-3,y:-2,width:left+1,height:first.minY+1),0,1)
            place(CGRect(x:right+2,y:-3,width:w-right+2,height:first.minY+2),1,2)
        }
        for i in tiles.indices.dropFirst() {
            let a = tiles[i-1], b = tiles[i]
            let gap = bottom ? b.minX-a.maxX : b.minY-a.maxY
            guard gap >= 5, bottom || i%2 == 0 || tiles.count == 2 else { continue }
            let mid = bottom ? a.maxX+gap/2 : a.maxY+gap/2
            let width = min(gap*3.65,32)
            let height = min((bottom ? h : w)*0.51, gap*3.1+2)
            let opposite = bottom ? i%2 == 0 : i%4 == 0
            // Orient the flared base toward the available edge.
            let transform = bottom
                ? CGAffineTransform(a:1,b:0,c:0,d:opposite ? -1 : 1,tx:mid,ty:opposite ? h+0.3 : -0.3)
                : CGAffineTransform(a:0,b:1,c:opposite ? -1 : 1,d:0,tx:opposite ? w+0.2 : -0.2,ty:mid)
            place(CGRect(x:-width/2,y:0,width:width,height:height),bottom && i%3 != 0 ? 3 : 4,bottom ? i+1 : max(0,i/2-1),opposite,transform:transform)
        }
        if bottom {
            let stop = buttons.map(\.minX).min() ?? w
            let start = last.maxX
            let split = divider?.midX ?? (start+stop)/2
            let top = divider?.minY ?? h*0.24
            let low = divider?.maxY ?? h*0.76
            place(CGRect(x:start+1,y:-3,width:stop-start-2,height:top+2),0,2)
            place(CGRect(x:split+2,y:top-3,width:stop-split-3,height:min(24,h*0.55)),1,1)
            place(CGRect(x:start+1,y:low-1,width:stop-start-3,height:h-low+4),2,0)
            let edge = buttons.map(\.maxX).max() ?? w
            place(CGRect(x:edge+2,y:h*0.24,width:w-edge+2,height:h*0.72),0,2,true)
        } else {
            let start = last.maxY
            let stop = buttons.map(\.minY).min() ?? h
            let end = divider?.maxX ?? w*0.8
            let left = divider?.minX ?? w*0.2
            place(CGRect(x:-3,y:start+1,width:left+2,height:stop-start+3),2,0)
            place(CGRect(x:end+1,y:start+1,width:w-end+2,height:stop-start+4),0,1)
        }
        return result
    }

    var body: some View {
        let bottom = c.edge == .bottom
        let thickness = bottom ? c.size.height : c.size.width
        let blocked = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
        let active = c.pressedIndex ?? c.hoveredIndex
        let scraps = Self.pieces(c.tiles,size:c.size,bottom:bottom,pin:c.pinButton,divider:c.separator,buttons:[c.addButton,c.settingsButton].compactMap { $0 })
        let clearArea = Paper.reserve(c.occupied + blocked.map { $0.insetBy(dx:-1.5,dy:-1.5) })
        ZStack(alignment:.topLeading) {
            Paper.ink
            DMAnimation(c, fps: 6) { time in
                Canvas { g, size in
                    for (i,piece) in scraps.enumerated() {
                        var layer = g
                        let drift = Paper.sway(time,i)*16
                        layer.translateBy(x:piece.wide ? drift : 0,y:piece.wide ? 0 : drift)
                        var shadow = layer
                        shadow.addFilter(.shadow(color:.black.opacity(0.6),radius:0.9,x:0.6,y:0.8))
                        shadow.fill(piece.path,with:.color(piece.color))
                        layer.fill(piece.grain,with:.color(.white.opacity(0.19)))
                    }
                }
            }
            clearArea.fill(Paper.ink)
            ForEach(c.tiles.indices,id: \.self) { i in
                let tile = c.tiles[i]
                let on = active == i
                let down = c.pressedIndex == i
                let clearance = blocked.reduce(bottom ? tile.minX : tile.minY) { gap, r in
                    let space = bottom ? tile.minX-r.maxX : tile.minY-r.maxY
                    return space >= 0 ? min(space,gap) : gap
                }
                let slide = min(16,thickness*0.31)
                let lift = min(2, thickness*0.04, max(0,(bottom ? tile.minY : clearance)-1))
                let path = Paper.lifted(tile.insetBy(dx:-1.6,dy:-1.2).offsetBy(dx:0,dy:0.9))
                ZStack {
                    path.fill(Paper.color(0x10235e)).offset(x:0.4,y:1)
                    path.fill(Paper.color(0x204bc0))
                        .shadow(color:.black.opacity(0.6),radius:down ? 0.6 : 2,y:down ? 0.5 : 2)
                        .offset(y:on && !down ? -lift : 0)
                }
                .offset(x:on ? 0 : (bottom ? -slide : 0),y:on ? 0 : (bottom ? 0 : -slide))
                .clipShape(Path(tile.insetBy(dx:-2,dy:-2)))
                .opacity(on ? 1 : 0)
                .animation(reduced ? nil : .easeOut(duration:0.24),value:on)
                .animation(reduced ? nil : .easeOut(duration:0.12),value:down)
            }
            Paper.reserve(blocked.map { $0.insetBy(dx:-1,dy:-1) }).fill(Paper.ink)
        }
        .clipped()
    }
}
