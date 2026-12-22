import DockMagicKit
import SwiftUI

let paper = Color(red: 1, green: 239/255, blue: 199/255)

struct LinoNightSkin: DockSkin {
    let id = "lino-night"
    let name = "Lino Night"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: paper, secondaryText: paper, separator: paper)
    }
    func background(_ c: SkinContext) -> some View { PrintView(c: c) }
}

// A curved blade with an angled heel and a fine exit.
func cut(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ bend: CGFloat = 0) -> Path {
    let dx = b.x-a.x, dy = b.y-a.y
    let d = max(1,hypot(dx,dy))
    func p(_ t: CGFloat, _ h: CGFloat) -> CGPoint {
        CGPoint(x:a.x+t*dx-h*dy/d, y:a.y+t*dy+h*dx/d)
    }
    var path = Path()
    path.move(to:p(0, -width*0.23))
    path.addQuadCurve(to:b, control:p(0.43,2*bend-width))
    path.addQuadCurve(to:p(0.12,width*0.48), control:p(0.58,2*bend+width*0.77))
    path.closeSubpath()
    return path
}

struct Block {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let reserved: [CGRect]
    let moon: CGRect

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect], pin: CGRect?, line: CGRect?) {
        self.size = size
        self.side = side
        self.tiles = tiles
        reserved = controls + [pin,line].compactMap{$0}
        if side {
            let w = pin?.minX ?? size.width
            let h = tiles.map(\.minY).min() ?? line?.minY ?? size.height
            moon = CGRect(x:0,y:0,width:min(w,46),height:min(h,44))
        } else {
            let x = line?.maxX ?? tiles.map(\.maxX).max() ?? 0
            let end = controls.map(\.minX).min() ?? size.width
            moon = CGRect(x:x,y:0,width:max(0,end-x),height:size.height)
        }
    }

    func safe(_ path: Path, avoiding frames: [CGRect]) -> Bool {
        let r = path.cgPath.boundingBoxOfPath
        return CGRect(origin:.zero,size:size).contains(r) && !frames.contains{$0.intersects(r)}
    }

    func sky(_ time: Double, rays: Bool) -> Path {
        var out = Path()
        let unit = min(1.5, min(moon.width/(side ? 26 : 33),moon.height/(side ? 31 : 26)))
        guard unit >= 0.48 else { return out }
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x:moon.midX+x*unit,y:moon.midY+y*unit)
        }
        if !rays {
            out.move(to:pt(3,-10))
            out.addCurve(to:pt(-10,1),control1:pt(-4,-11),control2:pt(-10,-6))
            out.addCurve(to:pt(10,4),control1:pt(-9,12),control2:pt(5,14))
            out.addQuadCurve(to:pt(-3,-2),control:pt(-2,8))
            out.addQuadCurve(to:pt(3,-10),control:pt(-3,-7))
            out.closeSubpath()
            if !safe(out,avoiding:tiles+reserved) { return Path() }
            return out
        }
        let region = side ? moon.insetBy(dx:0.6,dy:0.6) : moon.insetBy(dx:5,dy:9)
        for i in 0..<24 {
            let angle = CGFloat(i)*CGFloat.pi/12
            let x = cos(angle), y = sin(angle)
            let limit = min(region.width/max(0.01,abs(x)),region.height/max(0.01,abs(y)))/(2*unit)
            let inner: CGFloat = x > 0.49 && y < 0.01 ? 4 : 12
            let length = (limit-inner) * (i.isMultiple(of:2) ? 0.93 : 0.67)
            guard length*unit >= (side ? 3.3 : 5) else { continue }
            let outer = inner + length * (0.91 + 0.08*sin(time*0.95+Double(i)*0.81))
            let ray = cut(pt(x*inner,y*inner),pt(x*outer,y*outer),2.2*unit,0.48*unit)
            if (side || region.contains(ray.cgPath.boundingBoxOfPath)) && safe(ray,avoiding:tiles+reserved) {out.addPath(ray)}
        }
        return out
    }

    // Each run starts at a tile corner and runs out into black paper.
    // Stable seeds keep individual nicks still as the pointer moves.
    func carvings(excluding active: Int?) -> [Path] {
        var marks = [Path]()
        let obstacles = tiles + reserved + [moon]
        func cluster(_ box: CGRect, vertical: Bool, backward: Bool, seed: Int) {
            let span = vertical ? box.height : box.width
            let depth = min(12,vertical ? box.width : box.height)
            guard depth >= 2.5, span >= 9 else { return }
            var state = UInt64(seed+113)
            func roll() -> CGFloat {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat(state >> 40)/16777216
            }
            let phase = roll()*6.28
            var start = roll()*2
            while span-start >= 8 {
                let length = min(span-start,9+roll()*(depth < 5 ? 10 : 16))
                let rise = sin(phase + start/13)
                let heel = 0.50 - 0.09*rise
                let tip = 0.50 + 0.40*rise
                let weight = (depth < 5 ? 0.42 : 0.30) + roll()*0.11
                let curve = (roll()-0.5)*0.33
                func point(_ t: CGFloat, _ v: CGFloat) -> CGPoint {
                    let u = start + t*length
                    let x = backward ? span-u : u
                    let h = heel + (tip-heel)*t + curve*4*t*(1-t) + v*weight
                    let y = depth * min(0.94,max(0.06,h))
                    return vertical ? CGPoint(x:box.midX+y-depth/2,y:box.minY+x)
                                    : CGPoint(x:box.minX+x,y:box.midY+y-depth/2)
                }
                var blade = Path()
                blade.move(to:point(0,-0.74))
                blade.addLine(to:point(0.19,-1))
                blade.addLine(to:point(0.33,-0.57))
                blade.addLine(to:point(0.39,-0.82))
                blade.addLine(to:point(0.68,-0.32-roll()*0.30))
                blade.addLine(to:point(1,0))
                blade.addLine(to:point(0.63,0.45))
                blade.addLine(to:point(0.55,0.22))
                blade.addLine(to:point(0.48,0.68))
                blade.addLine(to:point(0.16,1))
                blade.addLine(to:point(0.035,0.62))
                blade.closeSubpath()
                if safe(blade,avoiding:obstacles) {marks.append(blade)}
                start += length + 1.4 + roll()*3
            }
        }
        for (index,r) in tiles.enumerated() where index != active {
            let length = side ? r.height : r.width
            for edge in [false,true] {
                let depth = side ? (edge ? size.width-r.maxX : r.minX) : (edge ? size.height-r.maxY : r.minY)
                let cross = edge ? (side ? r.maxX : r.maxY) : 0
                for end in [false,true] {
                    let seed = index*37 + (edge ? 13 : 0) + (end ? 7 : 0)
                    let span = side ? min(length*0.34,CGFloat(18+(seed*19+27)%29))
                                    : min(length*0.46,CGFloat(31+(seed*19+27)%54))
                    let start = (side ? r.minY : r.minX) + (end ? length-span : 0)
                    let box = side ? CGRect(x:cross,y:start,width:depth,height:span)
                                   : CGRect(x:start,y:cross,width:span,height:depth)
                    cluster(box,vertical:side,backward:end,seed:seed)
                }
            }
            if index > 0 && index-1 != active {
                let prev = tiles[index-1]
                let gap = side ? CGRect(x:1,y:prev.maxY,width:size.width-2,height:r.minY-prev.maxY)
                               : CGRect(x:prev.maxX,y:1,width:r.minX-prev.maxX,height:size.height-2)
                let half = side ? gap.width/2 : gap.height/2
                for end in [false,true] {
                    let run = half * (end == index.isMultiple(of:2) ? 0.96 : 0.59)
                    let box = side ? CGRect(x:end ? gap.maxX-run : gap.minX,y:gap.minY,width:run,height:gap.height)
                                   : CGRect(x:gap.minX,y:end ? gap.maxY-run : gap.minY,width:gap.width,height:run)
                    cluster(box,vertical:!side,backward:end,seed:index*59+(end ? 18 : 1))
                }
            }
        }
        if side {
            let start = (reserved.filter{$0.minY < moon.maxY}.map(\.maxX).max() ?? moon.maxX)+3
            if size.width-start > 12 {
                for i in 0..<3 {
                    let h = moon.height/3
                    let x = start + CGFloat([5,0,9][i])
                    let row = CGRect(x:x,y:h*CGFloat(i)+1,width:size.width-x-2,height:h-2)
                    cluster(row,vertical:false,backward:false,seed:89+i*11)
                }
            }
        } else if let first = tiles.first, active != 0 {
            cluster(CGRect(x:1,y:2,width:first.minX-2,height:size.height-4),vertical:true,backward:true,seed:73)
        }
        return marks
    }
    func wreath(_ index: Int, pressed: Bool) -> [Path] {
        guard tiles.indices.contains(index) else {return []}
        let r = tiles[index]
        let obstacles = tiles+reserved+[moon]
        var paths = [Path]()
        for i in 0..<4 {
            let horizontal = i.isMultiple(of:2)
            let length = horizontal ? r.width : r.height
            let count = max(3,Int((length/12).rounded()))
            let step = length/CGFloat(count)
            func point(_ t: CGFloat,_ d: CGFloat) -> CGPoint {
                switch i {
                case 0: return CGPoint(x:r.minX+t,y:r.minY-d)
                case 1: return CGPoint(x:r.maxX+d,y:r.minY+t)
                case 2: return CGPoint(x:r.maxX-t,y:r.maxY+d)
                default: return CGPoint(x:r.minX-d,y:r.maxY-t)
                }
            }
            for j in 0..<count {
                let start = step*CGFloat(j)
                let narrow = side && !horizontal
                let reach: CGFloat = narrow ? (j.isMultiple(of:2) ? 4.1 : 3.4) : (j.isMultiple(of:2) ? 5.85 : 4.55)
                for scale: CGFloat in [1,0.8,0.62,0.48,0.36] {
                    let a = point(start+0.5,(narrow ? 2.4 : (pressed ? 3.35 : 2.85))*scale)
                    let b = point(start+step*0.92,reach*scale)
                    let width: CGFloat = narrow ? (pressed ? 4.5 : 4.0) : (pressed ? 5.8 : 4.8)
                    let mark = cut(a,b,width*scale,narrow ? 0.25 : -0.35)
                    if safe(mark,avoiding:obstacles) { paths.append(mark); break }
                }
            }
        }
        return paths
    }
}

struct PrintView: View {
    let c: SkinContext
    var body: some View {
        let active = c.pressedIndex ?? c.hoveredIndex
        let block = Block(size:c.size, side:c.edge != .bottom, tiles:c.tiles,
                          controls:[c.addButton,c.settingsButton].compactMap{$0},
                          pin:c.pinButton,line:c.separator)
        ZStack {
            Color.black
            Canvas { g,_ in
                for mark in block.carvings(excluding:active) { g.fill(mark,with:.color(paper)) }
                g.fill(block.sky(0,rays:false),with:.color(paper))
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,_ in
                    g.fill(block.sky(t,rays:true),with:.color(paper))
                }
            }
            if let active {
                let marks = block.wreath(active,pressed:c.pressedIndex != nil)
                StrokeSequence(active:active, marks:marks)
            }
        }
    }
}

struct StrokeSequence: View {
    let active: Int
    let marks: [Path]
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var progress = 1.0

    var body: some View {
        Canvas { g,_ in
            for mark in marks.prefix(Self.visible(marks.count,progress)) {
                g.fill(mark,with:.color(paper))
            }
        }
        .task(id:active) {
            if reduce { progress = 1; return }
            let frames = max(1,marks.count-1)
            for frame in 0...frames {
                if Task.isCancelled {return}
                progress = Double(frame)/Double(frames)
                if frame < frames {try? await Task.sleep(for:.milliseconds(max(10, 440/frames)))}
            }
        }
    }

    static func visible(_ total:Int,_ progress:Double) -> Int {
        min(total, 1+Int((Double(max(0,total-1))*progress).rounded()))
    }
}
