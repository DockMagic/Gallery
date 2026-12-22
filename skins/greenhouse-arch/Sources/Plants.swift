import SwiftUI

struct Plant {
    enum Kind { case fern, shoots, trailing }
    let kind: Kind
    let box: CGRect
    let mirrored: Bool
}

extension HousePlan {
    // Fit complete sprays into clear rectangles. A short gap gets fewer leaves.
    func garden() -> [Plant] {
        var result: [Plant] = []
        func place(_ kind: Plant.Kind, _ box: CGRect, mirror: Bool = false) {
            if box.width >= 5 && box.height >= 12 && canPlant(box) &&
                !result.contains(where: { $0.box.intersects(box) }) {
                result.append(Plant(kind: kind, box: box, mirrored: mirror))
            }
        }
        let w = bounds.width, h = bounds.height
        if vertical {
            for right in [false,true] {
                for width: CGFloat in [20,16,12,9,7] {
                    let x = right ? w-width-1.6 : 1.6
                    let top = min(29, (tiles.first?.minY ?? h)-1.4)
                    let start = max(tiles.last?.maxY ?? 0, h-34)
                    place(.fern, CGRect(x:x, y:1.25, width:width, height:top-1.25), mirror:right)
                    // Give the divider its own clearance, even near the ends.
                    for height: CGFloat in [30,24,18,14] where h-height-1.25 >= start {
                        place(.shoots, CGRect(x:x, y:h-height-1.25, width:width, height:height), mirror:right)
                    }
                }
            }
            for (one, two) in zip(tiles, tiles.dropFirst()) {
                let gap = two.minY - one.maxY
                if gap >= 13 {
                    place(.fern, CGRect(x:2, y:one.maxY+0.25, width:min(17,w-4), height:min(21,gap-0.5)))
                }
            }
        } else {
            var end: CGFloat = 1
            for (i, tile) in tiles.enumerated() {
                let gap = tile.minX-end
                let width = min(15,gap-0.2)
                let x = tile.minX-width-0.1
                let height = min(h-3, i % 2 == 0 ? 38 : 30)
                if i == 0 || i % 3 == 2 {
                    place(.shoots, CGRect(x:x,y:h-height-1.2,width:width,height:height))
                } else {
                    place(.fern, CGRect(x:x,y:1.2,width:width,height:height), mirror:i%2 == 0)
                }
                end = tile.maxX
            }
            // Search the service end for room on either side of the buttons.
            let stops = [end] + controls.map { $0.maxX }.sorted()
            for start in stops {
                let limit = controls.map { $0.minX }.filter { $0 > start }.min() ?? w-1
                let width = min(limit-start-0.5,18)
                if width >= 5 {
                    let tall = min(h-3,38)
                    let hanging = start > end && limit < w-1
                    place(hanging ? .fern : .shoots,
                          CGRect(x:start+0.2,y:hanging ? 1.25 : h-tall-1.25,width:width,height:tall),mirror:true)
                }
            }
            for (i,tile) in tiles.enumerated() where tile.width >= 36 {
                let width = min(36,tile.width*0.58)
                let x = i % 2 == 0 ? tile.minX+0.2 : tile.maxX-width-0.2
                let height = min(7,h-tile.maxY-0.85)
                let box = CGRect(x:x,y:h-height-0.75,width:width,height:height)
                if height >= 3.1 && canPlant(box) {
                    result.append(Plant(kind:.trailing,box:box,mirrored:i%2 != 0))
                }
            }
        }
        return result
    }
}

private let greens = [0x0a5238, 0x2d8849, 0x538e31, 0x19653c]

private func blade(_ g: inout GraphicsContext, from a: CGPoint, to b: CGPoint,
                   breadth: CGFloat, color: Int) {
    let dx = b.x-a.x, dy = b.y-a.y
    let length = max(1,hypot(dx,dy))
    func pt(_ t: CGFloat,_ s: CGFloat) -> CGPoint {
        CGPoint(x:a.x+t*dx-s*breadth*dy/length,y:a.y+t*dy+s*breadth*dx/length)
    }
    let leaf = Path { p in
        p.move(to:a)
        p.addCurve(to:b,control1:pt(0.19,0.65),control2:pt(0.65,0.7))
        p.addCurve(to:a,control1:pt(0.68,-0.47),control2:pt(0.24,-0.72))
    }
    g.fill(leaf,with:.color(paint(greens[color % greens.count])))
    if breadth >= 3.2 {
        g.stroke(line(a,pt(0.78,0)),with:.color(paint(0xd6ed7e,0.63)),lineWidth:0.62)
    }
}

func plantings(_ g: inout GraphicsContext, _ plan: HousePlan) {
    for plant in plan.garden() {
        var s = g
        let w = plant.box.width, h = plant.box.height
        s.translateBy(x:plant.mirrored ? plant.box.maxX : plant.box.minX, y:plant.box.minY)
        if plant.mirrored { s.scaleBy(x:-1,y:1) }
        switch plant.kind {
        case .fern:
            let count = w >= 12 ? 2 : 1
            for j in 0..<count {
                let x = w*(count == 1 ? 0.5 : j == 0 ? 0.26 : 0.75)
                let wide = w/CGFloat(count)
                let drop = h*(j == 0 ? 1 : 0.77)
                let rows = max(2,Int(drop/5.6))
                let step = (drop-1.2)/CGFloat(rows+1)
                s.stroke(line(CGPoint(x:x,y:0),CGPoint(x:x,y:drop-step)),with:.color(paint(0x315531)),lineWidth:0.92)
                for row in 0..<rows {
                    let y = 1+step*CGFloat(row)
                    for side: CGFloat in [-1,1] {
                        let start = CGPoint(x:x,y:y+(side < 0 ? 0 : 0.95))
                        let tip = CGPoint(x:x+side*(wide*0.47),y:start.y+step*1.12)
                        blade(&s,from:start,to:tip,breadth:min(wide*0.39,3.7),color:row+(side > 0 ? 1 : 0)+j)
                    }
                }
                blade(&s,from:CGPoint(x:x,y:drop-1.5*step),to:CGPoint(x:x-0.7,y:drop),breadth:2.6,color:1)
            }
        case .shoots:
            let root = CGPoint(x:w*0.52,y:h-0.6)
            let tip = CGPoint(x:w*0.46,y:0.3)
            s.stroke(line(root,tip),with:.color(paint(0x305428)),lineWidth:0.95)
            let n = max(3,Int(h/4.6))
            for i in 0..<n {
                let t = CGFloat(i)/CGFloat(n)
                let y = h*(1-t*0.81)
                let edge = i%2 == 0 ? 0.03 : 0.97
                let top = max(0.3,y-min(10,h*0.48))
                blade(&s,from:CGPoint(x:w*0.5,y:y-0.5),to:CGPoint(x:w*edge,y:top),
                      breadth:min(4.9,w*0.44),color:i)
            }
            blade(&s,from:CGPoint(x:w*0.49,y:h*0.39),to:tip,breadth:min(w*0.45,4.5),color:1)
        case .trailing:
            s.stroke(line(CGPoint(x:0.6,y:h-0.7),CGPoint(x:w-3,y:h-0.7)),with:.color(paint(0x315632)),lineWidth:0.8)
            let n = max(2,Int(w/6))
            for i in 0..<n {
                let x = CGFloat(i)*w/CGFloat(n)
                blade(&s,from:CGPoint(x:x,y:h-0.5),to:CGPoint(x:x+w/CGFloat(n),y:0.25),breadth:h*0.64,color:i)
            }
        }
    }
}
