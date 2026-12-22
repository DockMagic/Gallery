import DockMagicKit
import SwiftUI

private let butter = Color(red:1, green:0.92, blue:0.59)
private let milk = Color(red:1, green:0.995, blue:0.95)
struct ChalkLectureSkin: DockSkin {
    let id = "chalk-lecture"
    let name = "Chalk Lecture"
    var colors: SkinColors {
        SkinColors(palette:.evergreen, hover:butter.opacity(0.09), pressed:butter.opacity(0.19),
                   selected:milk.opacity(0.08), text:milk, secondaryText:butter, separator:milk.opacity(0.6))
    }
    var shell: SkinShell { SkinShell(cornerRadius:4) }
    func background(_ c: SkinContext) -> some View { Blackboard(c:c) }
}

struct Sketch {
    let box: CGRect
    let kind: Int
    var line: Path {
        var p = Path()
        func point(_ x:Double,_ y:Double) -> CGPoint {
            CGPoint(x:box.minX+x*box.width,y:box.minY+y*box.height)
        }
        if kind == 0 {
            for i in 0...5 {
                let a = Double(i)*4 * Double.pi/5 - 1.73
                let v = point(0.5+0.49*cos(a),0.5+0.49*sin(a))
                if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
            }
        } else if kind == 1 {
            p.addLines([point(0.02,0.94),point(0.29,0.04),point(0.98,0.84),point(0,0.96)])
        } else if box.width > box.height {
            p.move(to:point(0,0.6))
            p.addQuadCurve(to:point(1,0.42),control:point(0.43,0.03))
            p.addLines([point(0.78,0),point(1,0.42),point(0.8,1)])
        } else {
            p.move(to:point(0.18,0))
            p.addQuadCurve(to:point(0.5,1),control:point(1,0.44))
            p.addLines([point(0,0.78),point(0.5,1),point(1,0.84)])
        }
        return p
    }
    static func phase(_ seconds:Double, _ index:Int) -> (draw:Double,wipe:Double) {
        let t = (seconds+Double(index)*5.37+3).truncatingRemainder(dividingBy:18)
        return (min(1,t/1.5),min(1,max(0,(t-16.3)/1.4)))
    }
}

struct Board {
    let size: CGSize
    let obstacles: [CGRect]
    let side: Bool
    let tiles: [CGRect]
    var margin: Double { size.height-(obstacles.map(\.maxY).max() ?? 0) }
    var shelf: Double { min(11,max(0,margin)) }

    // Use the rounded corners of adjacent plates at narrow seams.
    func clearsPlate(_ box:CGRect,_ tile:CGRect) -> Bool {
        let radius = min(side ? 17 : 13,tile.width/4,tile.height/2)
        let inner = tile.insetBy(dx:radius,dy:radius)
        let dx = max(0,inner.minX-box.maxX,box.minX-inner.maxX)
        let dy = max(0,inner.minY-box.maxY,box.minY-inner.maxY)
        return dx*dx+dy*dy >= radius*radius
    }
    var sketches: [Sketch] {
        let props = supplies.map { $0.0 }
        var result = [Sketch]()
        let w = size.width, h = size.height
        func place(_ x:Double,_ y:Double,_ width:Double,_ height:Double,_ k:Int) {
            let box = CGRect(x:x-width/2,y:y-height/2,width:width,height:height)
            let area = box.insetBy(dx:-0.85,dy:-0.85)
            guard CGRect(x:0,y:0,width:w,height:h-shelf).contains(area),
                  !obstacles.contains(where:{tiles.contains($0) ? !clearsPlate(area,$0) : $0.intersects(area)}),
                  !props.contains(where:{$0.intersects(area)}),
                  !result.contains(where:{$0.box.insetBy(dx:-3,dy:-3).intersects(area)}) else { return }
            result.append(Sketch(box:box,kind:k))
        }
        if side {
            let d = min(17,w*0.22)
            place(w*0.19,12,d,d,0)
            place(w*0.81,12,d,d,1)
        }
        var last = 0.0
        var seam = 0
        let sorted = obstacles.sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
        for r in sorted + [CGRect(x:w,y:h-shelf,width:0,height:0)] {
            let end = side ? r.minY : r.minX
            let mid = (last+end)/2
            let gap = end-last
            if last > 0 && gap >= 4 && tiles.contains(r) {
                let k = (seam+1)%3
                let near = seam%2 == 0
                if side {
                    let x = near ? 5.2 : w-5.2
                    place(x,mid,8.6,min(11,gap+3),k)
                } else if gap >= 10 {
                    place(mid,h*(near ? 0.32 : 0.62),min(12,gap-2),k == 2 ? 20 : 11,k)
                } else {
                    place(mid,5.6,9,9,k)
                }
                seam += 1
            } else if !side && (gap >= 18 || (last == 0 && gap >= 11)) {
                let d = min(17,gap-2)
                place(mid,h*0.29,d,d,end == w ? 1 : 0)
                if gap > 18 && end != w { place(mid,h*0.59,11,19,2) }
            } else if side && gap >= 8 {
                place(w*0.5,mid,21,min(11,gap-2),2)
            }
            last = max(last,side ? r.maxY : r.maxX)
        }
        return result
    }

    var supplies: [(CGRect,Int)] {
        var items = [(CGRect,Int)]()
        let base = size.height-0.65
        func add(_ x:Double,_ w:Double,_ h:Double,_ kind:Int) {
            let r = CGRect(x:x,y:base-h,width:w,height:h)
            if h >= 4 && x >= 1 && r.maxX <= size.width-1 && r.minY >= 0 &&
                !obstacles.contains(where:{$0.intersects(r)}) &&
                !items.contains(where:{$0.0.insetBy(dx:-2,dy:0).intersects(r)}) {
                items.append((r,kind))
            }
        }
        if side {
            // Stand the eraser on its short end beside the controls.
            add(size.width-12.5,11,23,0)
            if items.isEmpty { add(1.5,11,23,0) }
            if items.isEmpty { add(size.width-25,22,min(10,margin-1.6),0) }
        } else {
            for x in stride(from:size.width-27,through:2,by:-1) {
                add(x,24,14,0)
                if !items.isEmpty { break }
            }
            if items.isEmpty {
                add(size.width-12,10,23,0)
                if items.isEmpty { add(1.5,10,23,0) }
            }
        }
        if let eraser = items.first?.0 {
            let left = eraser.minX > size.width-eraser.maxX
            let available = left ? eraser.minX : size.width-eraser.maxX
            let length = min(55,available-7)
            let x = left ? eraser.minX-length-4 : eraser.maxX+4
            let diameter = min(7,margin-0.8)
            if length >= 23 {
                add(x,length*0.55,diameter,1)
                add(x+length*0.55+3,length*0.45-3,diameter,2)
            }
        }
        return items
    }

}

func loopPoint(_ r:CGRect,_ a:Double) -> CGPoint {
    func bend(_ v:Double) -> Double { (v < 0 ? -1 : 1)*pow(abs(v),0.62) }
    let wobble = 0.65*sin(5*a)+0.38*sin(11*a)+0.19*cos(31*a)
    return CGPoint(x:r.midX+(r.width/2+0.5+wobble)*bend(cos(a)),
                   y:r.midY+(r.height/2+0.5+wobble)*bend(sin(a)))
}

private struct Blackboard: View {
    let c: SkinContext
    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let b = Board(size:c.size,obstacles:c.occupied+[c.separator].compactMap{$0},side:c.edge != .bottom,tiles:c.tiles)
        let marks = b.sketches
        ZStack {
            Canvas { g,s in
                paint(&g,b)
            }
            DMAnimation(c,fps:10) { t in
                Canvas { g,s in
                    for (i,m) in marks.enumerated() {
                        let phase = Sketch.phase(still ? 0 : t,i)
                        if phase.wipe >= 1 && !still { continue }
                        var ink = g
                        let r = m.box
                        if phase.wipe > 0 && !still {
                            let x = r.minX-1+(r.width+2)*phase.wipe
                            ink.clip(to:Path(CGRect(x:x,y:0,width:s.width,height:s.height)))
                        }
                        let path = m.line.trimmedPath(from:0,to:still ? 1 : phase.draw)
                        let weight:Double = min(r.width,r.height) < 11 ? 1.25 : 1.75
                        ink.stroke(path,with:.color((m.kind == 1 ? milk : butter).opacity(0.87)),
                                   style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round))
                        ink.translateBy(x:0.4,y:-0.35)
                        ink.stroke(path,with:.color(milk.opacity(0.78)),
                                   style:StrokeStyle(lineWidth:0.85,dash:[1,1.6,2.7,0.8,0.6,2]))
                        ink.translateBy(x:-0.65,y:0.6)
                        ink.stroke(path,with:.color(.black.opacity(0.38)),
                                   style:StrokeStyle(lineWidth:0.8,dash:[0.7,2,0.4,4,1,3]))
                    }
                    if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                        for control in [c.separator,c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) { g.clip(to:Path(control),style:FillStyle(),options:.inverse) }
                        let age = still ? 2 : -(start?.timeIntervalSinceNow ?? -2)
                        circle(&g,c.tiles[i],age)
                    }
                }
            }
        }.onChange(of:c.hoveredIndex) { start = Date() }
    }

    func circle(_ g:inout GraphicsContext,_ r:CGRect,_ age:Double) {
        var p = Path()
        let count = Int(216*min(1,max(0.12,age/0.38)))
        for j in 0...count {
            let v = loopPoint(r,Double(j)*Double.pi/100-1.22)
            if j == 0 { p.move(to:v) } else { p.addLine(to:v) }
        }
        g.stroke(p,with:.color(butter.opacity(0.27)),lineWidth:4)
        g.stroke(p,with:.color(butter),style:StrokeStyle(lineWidth:2.15,lineCap:.round,lineJoin:.round))
        g.translateBy(x:0.6,y:-0.8)
        g.stroke(p,with:.color(milk.opacity(0.7)),style:StrokeStyle(lineWidth:0.8,dash:[3,1,6,2]))
        let u = (age-0.29)/0.48
        if u >= 0 && u < 1 {
            let v = loopPoint(r,-0.72)
            for j in 0..<15 {
                let a = Double(j)*2.4
                let d = (4+Double(j%7)*1.8)*sqrt(u)
                let dot = CGRect(x:v.x+d*cos(a),y:v.y+d*sin(a)+6*u*u,width:2.3,height:2.3)
                g.fill(Path(ellipseIn:dot),with:.color(milk.opacity(1-u)))
            }
        }
    }
    func paint(_ g:inout GraphicsContext,_ b:Board) {
        let w = b.size.width, h = b.size.height
        let bounds = CGRect(origin:.zero,size:b.size)
        let deep = Color(red:0.025,green:0.16,blue:0.135)
        let jade = Color(red:0.12,green:0.33,blue:0.265)
        g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[deep,jade,deep,jade,deep]),
            startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
        var seed: UInt64 = 172
        func rand() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed%65536)/65536
        }
        // Broad eraser swipes with fine, uneven streaks of chalk.
        for _ in 0..<Int(w*h/1200) {
            let x = w*rand(), y = h*rand(), slope = rand()*36-18
            for _ in 0..<18 {
                let dy = rand()*23
                var p = Path()
                p.move(to:CGPoint(x:x-55*rand(),y:y+dy))
                p.addQuadCurve(to:CGPoint(x:x+60*rand(),y:y+dy+slope),
                               control:CGPoint(x:x,y:y+dy+slope-7))
                g.stroke(p,with:.color(milk.opacity(0.013+rand()*0.025)),lineWidth:rand()*2)
            }
        }
        for _ in 0..<Int(w*h/14) {
            let grain = CGRect(x:w*rand(),y:h*rand(),width:rand()*1.6,height:0.75)
            g.fill(Path(grain),with:.color(milk.opacity(rand()*0.15)))
        }
        for tile in c.tiles {
            g.fill(Path(roundedRect:tile,cornerRadius:min(b.side ? 17 : 13,tile.width/4,tile.height/2)),with:.color(Color.black.opacity(0.23)))
        }
        let y = h-b.shelf
        func strip(_ r:CGRect,_ colors:[Color],_ radius:Double = 0) {
            g.fill(Path(roundedRect:r,cornerRadius:radius),with:.linearGradient(Gradient(colors:colors),
                  startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
        }
        let oak = Color(red:0.75,green:0.39,blue:0.17)
        let gold = Color(red:1,green:0.76,blue:0.45)
        let bark = Color(red:0.29,green:0.13,blue:0.06)
        strip(CGRect(x:0,y:y,width:w,height:b.shelf),[gold,oak,oak,bark])
        for _ in 0..<Int(w/2) {
            let x = rand()*w-25, v = y+1+rand()*(b.shelf-2)
            var fiber = Path()
            fiber.move(to:CGPoint(x:x,y:v))
            fiber.addQuadCurve(to:CGPoint(x:x+15+rand()*60,y:v),control:CGPoint(x:x+18,y:v+rand()*3-1.5))
            g.stroke(fiber,with:.color((rand() < 0.6 ? bark : gold).opacity(0.44)),lineWidth:0.65)
        }
        strip(CGRect(x:0,y:y,width:w,height:1.6),[milk,gold])
        strip(CGRect(x:0,y:y+1.6,width:w,height:0.75),[oak,bark])
        for (r,k) in b.supplies {
            var local = g
            local.translateBy(x:r.midX,y:r.midY)
            let standing = r.height > r.width
            if standing { local.rotate(by:.degrees(-90)) }
            let a = max(r.width,r.height), d = min(r.width,r.height)
            local.translateBy(x:-a/2,y:-d/2)
            func layer(_ rect:CGRect,_ colors:[Color],_ radius:Double) {
                local.fill(Path(roundedRect:rect,cornerRadius:radius),with:.linearGradient(Gradient(colors:colors),
                    startPoint:CGPoint(x:0,y:rect.minY),endPoint:CGPoint(x:0,y:rect.maxY)))
            }
            if k == 0 {
                layer(CGRect(x:0,y:0,width:a,height:d),[gold,oak,bark],2)
                layer(CGRect(x:1,y:1,width:a-2,height:d*0.31),[milk,gold,oak],1)
                layer(CGRect(x:0.5,y:d*0.46,width:a-1,height:d*0.54),[.black,.gray,.black],1)
                for j in 1..<Int(a/2) {
                    local.fill(Path(CGRect(x:Double(j*2),y:d*0.54,width:0.9,height:d*0.4)),with:.color(.black.opacity(0.65)))
                }
            } else {
                let tone = k == 1 ? milk : butter
                let shade = k == 1 ? Color.gray : oak
                layer(CGRect(x:0,y:0,width:a-1,height:d),[tone,k == 1 ? .white : butter,tone,shade],1.9)
                let end = CGRect(x:a-4,y:0,width:4,height:d)
                local.fill(Path(ellipseIn:end),with:.color(shade))
                local.fill(Path(ellipseIn:end.insetBy(dx:0.55,dy:0.55)),with:.color(tone))
            }
        }
    }
}
