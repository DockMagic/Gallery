import SwiftUI

enum Glaze: Int {
    case jade, lagoon, lapis, ink, honey, milk

    var rgb: (Double, Double, Double) {
        switch self {
        case .jade:   (0.00, 0.79, 0.46)
        case .lagoon: (0.05, 0.93, 0.76)
        case .lapis:  (0.035, 0.29, 0.82)
        case .ink:    (0.025, 0.105, 0.25)
        case .honey:  (1, 0.69, 0.025)
        case .milk:   (1, 0.965, 0.825)
        }
    }

    func color(_ scale: Double = 1, light: Double = 0) -> Color {
        let (r,g,b) = rgb
        return Color(red: min(1,r * scale + light), green: min(1,g * scale + light),
                     blue: min(1,b * scale + light))
    }
}

struct Cut {
    let path: Path
    let glaze: Glaze
    let center: CGPoint
    let from: CGPoint
    let to: CGPoint
    let variation: Double
    let order: Int
    let tip: Path

    init(_ vertices: [CGPoint], _ glaze: Glaze, order: Int = -1) {
        var path = Path()
        path.addLines(vertices)
        path.closeSubpath()
        self.path = path
        self.glaze = glaze
        self.order = order
        var tip = Path()
        if order > 0 { tip.addLines(Array(vertices[2...4])) }
        self.tip = tip
        let box = path.boundingRect
        center = CGPoint(x: box.midX, y: box.midY)
        let seed = box.midX * 13.27 + box.midY * 7.85
        variation = 0.5 + 0.5 * sin(seed)
        let dx = box.width * 0.48 * cos(seed * 1.79)
        let dy = box.height * (0.28 + 0.22 * variation)
        from = CGPoint(x: box.midX - dx, y: box.midY - dy)
        to = CGPoint(x: box.midX + dx, y: box.midY + dy)
    }

    func draw(_ g: inout GraphicsContext, seam: CGFloat) {
        let gain = 0.98 + 0.16 * variation
        let colors = [glaze.color(gain,light: 0.17), glaze.color(gain),
                      glaze.color(gain * 0.84), glaze.color(gain * 0.90)]
        g.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: from, endPoint: to))
        g.stroke(path, with: .linearGradient(Gradient(colors: [.white.opacity(0.53), .black.opacity(0.5)]),
                                             startPoint: from, endPoint: to),
                 style: StrokeStyle(lineWidth: seam * 1.9, lineJoin: .round))
        g.stroke(path, with: .color(Color(red: 0.12, green: 0.115, blue: 0.075)),
                 style: StrokeStyle(lineWidth: seam, lineJoin: .round))
    }
}

struct Rosette {
    let frame: CGRect
    let tile: Int
    let cuts: [Cut]
    let star: Path
    let core: Path
    let seam: CGFloat

    init(_ frame: CGRect, tile: Int) {
        self.frame = frame
        self.tile = tile
        let radius = min(frame.width, frame.height) * 0.5
        seam = min(1, radius * 0.033)
        let small = radius < 14
        let cx = frame.midX, cy = frame.midY
        let step = Double.pi / 4
        // Fit a full hover star to the shorter side on any Dock edge.
        func polar(_ i: Double, _ distance: CGFloat) -> CGPoint {
            let a: Double = i * step
            let dx: Double = cos(a), dy: Double = sin(a)
            let r: CGFloat = radius * distance * (1 + 0.022 * sin(cx + cy * 5.4 + i * 21))
            return CGPoint(x: cx + dx * r, y: cy + dy * r)
        }
        let tips = (0..<8).map { polar(Double($0), small ? 0.88 : 0.855) }
        let roots = (0..<8).map { polar(Double($0)+0.5, 0.49) }
        let points = (0..<8).map { polar(Double($0), small ? 0.31 : 0.36) }
        let notches = (0..<8).map { polar(Double($0)+0.5, 0.225) }
        var pieces = [Cut]()
        var outline = Path(), middle = Path()
        for i in 0..<8 {
            let prev = (i+7)%8
            if i == 0 {
                outline.move(to: tips[i])
                middle.move(to: points[i])
            } else {
                outline.addLine(to: tips[i])
                middle.addLine(to: points[i])
            }
            outline.addLine(to: roots[i])
            middle.addLine(to: notches[i])
            pieces.append(Cut([points[i],notches[prev],roots[prev],tips[i],roots[i],notches[i]],
                              i.isMultiple(of:2) ? .jade : .lagoon, order: (i * 3)%8 + 1))
        }
        outline.closeSubpath()
        middle.closeSubpath()
        cuts = pieces
        star = outline
        core = middle
    }
}

// Neighboring stars share a belt of diamonds. Every joint belongs to both
// adjoining stones, including the slight deviations from the regular grid.
struct Field {
    let frame: CGRect
    let cuts: [Cut]

    init(_ frame: CGRect, vertical: Bool) {
        self.frame = frame
        let length = vertical ? frame.height : frame.width
        let breadth = vertical ? frame.width : frame.height
        let n = max(1, Int((length / (breadth * 0.66)).rounded()))
        let a = length / CGFloat(2*n)
        let b = breadth / 2
        let r = min(a, b * 0.70)
        var stones = [Cut]()
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            vertical ? CGPoint(x:frame.midX+y,y:frame.minY+x)
                     : CGPoint(x:frame.minX+x,y:frame.midY+y)
        }
        // The crown and the waist of each lozenge line up across repeats.
        func waist(_ i: Int, _ sign: CGFloat) -> CGPoint {
            let x = CGFloat(i)*a
            let shift = i == 0 || i == 2*n ? 0 : a*0.045*sin(x+sign)
            return point(x+shift,sign*(b*0.72+b*0.026*sin(frame.minX+frame.minY+x)))
        }
        var previous = [[CGPoint]](repeating: [],count:2)
        for i in 0..<n {
            let x = a * CGFloat(2*i+1)
            let turquoise = i.isMultiple(of:2)
            var star = [CGPoint]()
            for k in 0..<16 {
                let angle = CGFloat(k) * .pi / 8
                let distance = r * (k.isMultiple(of:2) ? 0.89 : 0.51)
                let radius = distance * (1+0.043*sin(x+CGFloat(k)*17.5+frame.midY))
                star.append(point(x+radius*cos(angle),radius*sin(angle)))
            }
            for sign: CGFloat in [-1,1] {
                let top = sign > 0 ? 4 : 12
                let v = waist(2*i+1,sign)
                let tip = star[top]
                let left = point(x-a,sign*b)
                let right = point(x+a,sign*b)
                let stripe = sign > 0 ? 0 : 1
                for side: CGFloat in [-1,1] {
                    let dx = Int(side)
                    let index = 2*i+1+dx
                    let direction = -Int(sign)*dx
                    let apex = star[top+direction*2]
                    let far = star[side > 0 ? 0 : 8]
                    let end = point(x+side*a,0)
                    let w = waist(index,sign)
                    let notch = point(x+side*a*0.50,sign*b)
                    let joint = point(x+side*r*0.47,sign*b*0.55)
                    let near = star[(top+direction*3+16)%16]
                    // A single bow-tie piece joins the adjacent star points.
                    let wing = [far,near,apex]
                    if side > 0 && i+1 < n {
                        previous[stripe] = wing
                    } else if side < 0 && i > 0 {
                        stones.append(Cut(previous[stripe] + [w] + wing.reversed(),.ink))
                    } else {
                        stones.append(Cut([end] + wing + [w],.ink))
                    }
                    stones.append(Cut([apex,star[top+direction],tip,v,joint],.ink))
                    stones.append(Cut([apex,joint,w],.milk))
                    stones.append(Cut([notch,v,joint,w],turquoise ? .jade : .lapis))
                    stones.append(Cut([side < 0 ? left : right,notch,w],.milk))
                }
                stones.append(Cut([point(x-a*0.50,sign*b),point(x+a*0.50,sign*b),v],
                                  turquoise ? .honey : .lagoon))
            }
            stones.append(Cut(star,turquoise ? .lagoon : .honey))
            let center = (0..<4).map { k in
                let angle = CGFloat(k) * .pi / 2
                return point(x+r*0.33*cos(angle),r*0.33*sin(angle))
            }
            stones.append(Cut(center,turquoise ? .milk : .lapis))
        }
        cuts = stones
    }
}

struct Inlay {
    let vertical: Bool
    let size: CGSize
    let edge: CGFloat
    let cells: [Rosette]
    let fields: [Field]
    let joints: [CGRect]
    let trim: [Cut]
    var length: CGFloat { vertical ? size.height : size.width }

    func distance(_ p: CGPoint) -> CGFloat { vertical ? p.y : p.x }

    init(size: CGSize, vertical: Bool, tiles: [CGRect], buttons: [CGRect], divider: CGRect?) {
        self.size = size
        self.vertical = vertical
        let width = vertical ? size.width : size.height
        let length = vertical ? size.height : size.width
        let edge = min(6.5, width * 0.091)
        self.edge = edge
        let breadth = width - edge * 2
        func lo(_ r: CGRect) -> CGFloat { vertical ? r.minY : r.minX }
        func hi(_ r: CGRect) -> CGFloat { vertical ? r.maxY : r.maxX }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            vertical ? CGRect(x:y, y:x, width:h, height:w) : CGRect(x:x, y:y, width:w, height:h)
        }
        var cells = [Rosette]()
        var fields = [Field]()
        var joints = [CGRect]()
        var trim = [Cut]()
        func panel(_ start: CGFloat, _ end: CGFloat, _ tile: Int, first: Bool, last: Bool) {
            let span = end - start
            guard span > 0, breadth > 0 else { return }
            let gap = min(11, breadth*0.265)
            let leading = first ? 0 : gap/2
            let trailing = last ? 0 : gap/2
            if span > leading+trailing {
                fields.append(Field(box(start+leading,edge,span-leading-trailing,breadth),vertical:vertical))
            }
            if trailing > 0 {
                borderStones(box(end-trailing,edge,gap,breadth))
            }
            let count = max(1,Int((span / breadth).rounded()))
            let across = max(1,Int((breadth / span + 0.27).rounded(.down)))
            let w = span / CGFloat(count), h = breadth / CGFloat(across)
            for i in 0..<count {
                for j in 0..<across {
                    let f = box(start + CGFloat(i)*w,edge + CGFloat(j)*h,w,h)
                    cells.append(Rosette(f,tile:tile))
                }
            }
        }
        // Small bays turn the pattern around the pin, divider and buttons.
        func borderStones(_ f: CGRect, subdued: Bool = false) {
            let tall = f.height > f.width
            let short = min(f.width,f.height), long = max(f.width,f.height)
            guard short > 0 else { return }
            let count = max(1,Int((long / max(9,short*1.10)).rounded()))
            let step = long/CGFloat(count)
            for i in 0..<count {
                let r = tall
                    ? CGRect(x:f.minX,y:f.minY+CGFloat(i)*step,width:short,height:step)
                    : CGRect(x:f.minX+CGFloat(i)*step,y:f.minY,width:step,height:short)
                let t = CGPoint(x:r.midX,y:r.minY), b = CGPoint(x:r.midX,y:r.maxY)
                let l = CGPoint(x:r.minX,y:r.midY), v = CGPoint(x:r.maxX,y:r.midY)
                let center = CGPoint(x:r.midX,y:r.midY)
                let even = i.isMultiple(of:2)
                let face: Glaze = subdued ? .jade : (even ? .honey : .jade)
                trim.append(Cut([l,t,v,b],face))
                trim.append(Cut([l,t,CGPoint(x:r.minX,y:r.minY)],.lapis))
                trim.append(Cut([v,t,CGPoint(x:r.maxX,y:r.minY)],even ? .jade : .milk))
                trim.append(Cut([l,b,CGPoint(x:r.minX,y:r.maxY)],even ? .milk : .lagoon))
                trim.append(Cut([v,b,CGPoint(x:r.maxX,y:r.maxY)],.lapis))
                if short >= 14 && step >= 14 && !subdued {
                    var star = [CGPoint]()
                    for j in 0..<16 {
                        let angle = CGFloat(j)*CGFloat.pi/8
                        let radius = min(step,short)*(j.isMultiple(of:2) ? 0.43 : 0.24)
                        star.append(CGPoint(x:center.x+cos(angle)*radius,y:center.y+sin(angle)*radius))
                    }
                    trim.append(Cut(star,even ? .lapis : .honey))
                }
            }
        }
        func endPanel(_ start: CGFloat, _ end: CGFloat) {
            guard end > start, breadth > 0 else { return }
            let area = box(start,edge,end-start,breadth)
            let group = buttons.filter { area.intersects($0) }
            guard let first = group.first else {
                borderStones(area)
                return
            }
            let controls = group.reduce(first) { $0.union($1) }.intersection(area)
            let stacked = group.count == 1 ? vertical : controls.height >= controls.width
            // A very narrow lip cannot fit a separate row. Carry the larger
            // diamonds under the translucent button plates in that case.
            let before = stacked ? controls.minX-area.minX : controls.minY-area.minY
            let after = stacked ? area.maxX-controls.maxX : area.maxY-controls.maxY
            if max(before,after) < 8 {
                borderStones(area,subdued:true)
            } else if stacked {
                borderStones(CGRect(x:area.minX,y:area.minY,width:controls.minX-area.minX,height:area.height))
                borderStones(CGRect(x:controls.minX,y:area.minY,width:controls.width,height:area.height),subdued:true)
                borderStones(CGRect(x:controls.maxX,y:area.minY,width:area.maxX-controls.maxX,height:area.height))
            } else {
                borderStones(CGRect(x:area.minX,y:area.minY,width:area.width,height:controls.minY-area.minY))
                borderStones(CGRect(x:area.minX,y:controls.minY,width:area.width,height:controls.height),subdued:true)
                borderStones(CGRect(x:area.minX,y:controls.maxY,width:area.width,height:area.maxY-controls.maxY))
            }
        }
        // Use the midpoints of the gaps as grout joints. Keep the handles in
        // their own strip, and tile both ends all the way to the plaster.
        let sorted = tiles.indices.sorted { lo(tiles[$0]) < lo(tiles[$1]) }
        let stops = buttons + [divider].compactMap { $0 }
        var cursor = edge
        if let first = sorted.first, let last = sorted.last {
            let before = stops.map(hi).filter { $0 <= lo(tiles[first]) }.max()
            let after = stops.map(lo).filter { $0 >= hi(tiles[last]) }.min()
            if let before {
                cursor = (before + lo(tiles[first]))/2
                endPanel(edge,cursor)
            }
            for (n,index) in sorted.enumerated() {
                let end: CGFloat
                if n+1 < sorted.count { end = (hi(tiles[index]) + lo(tiles[sorted[n+1]]))/2 }
                else if let after { end = (hi(tiles[index]) + after)/2 }
                else { end = length-edge }
                panel(cursor,end,index,first:n == 0,last:n+1 == sorted.count)
                cursor = end
            }
        }
        if let divider, lo(divider) >= cursor {
            if sorted.isEmpty {
                let split = max(edge,lo(divider)-3)
                endPanel(cursor,split)
                cursor = split
            }
            let end = min(length-edge, hi(divider)+3)
            joints.append(box(cursor,edge,end-cursor,breadth))
            cursor = end
        }
        endPanel(cursor,length-edge)
        self.fields = fields
        self.trim = trim
        self.cells = cells
        self.joints = joints
    }
}
