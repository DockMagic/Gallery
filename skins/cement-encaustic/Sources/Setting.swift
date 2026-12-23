import SwiftUI
import DockMagicKit

// Work along the length of the Dock. Transpose the finished setting on side Docks.
struct Tessera {
    var box: CGRect
    var quarter: Int
    var pigment: Int
    var petal: Bool
    var corner = false
    var delay = 0.0

    // Rotate in unit space. At any angle the projection of a unit square
    // onto either axis is |cos| + |sin|. Reserve that much space in the joint.
    func turn(_ phase: Double, press: Double) -> (degrees: Double, scale: Double) {
        let degrees = angle(phase) + 20*press
        let radians = degrees * .pi / 180
        let scale = (1 - 0.13*press) / (abs(cos(radians))+abs(sin(radians)))
        return (degrees,scale)
    }

    func angle(_ phase: Double) -> Double {
        let t = max(0, min(1, corner ? phase / 0.39 : (phase - 0.39 - delay) / 0.48))
        return 90 * t * t * (3 - 2 * t)
    }
}

struct Course {
    var owners: [Int]
    var pieces: [Tessera] = []

    mutating func run(_ box: CGRect, along: Bool, pitch: CGFloat, seed: Int, flip: Bool) {
        let length = along ? box.width : box.height
        guard length > 0 else { return }
        let n = max(1, Int((length / pitch).rounded()))
        let d = length / CGFloat(n)
        for j in 0..<n {
            let a = CGFloat(j) * d
            let cell = along
                ? CGRect(x: box.minX+a, y: box.minY, width: d, height: box.height)
                : CGRect(x: box.minX, y: box.minY+a, width: box.width, height: d)
            let pair = j / 2
            let petal = (pair + seed) % 2 == 1
            let pigment = petal ? 2 : ((pair/2 + seed) % 2)
            let q = flip ? (j % 2 == 0 ? 2:3) : (j % 2 == 0 ? 1:0)
            let distance = Double(min(j,n-1-j)) / Double(max(1,(n-1)/2))
            pieces.append(Tessera(box:cell, quarter:along ? q : 4-q, pigment:pigment,
                                  petal:petal, delay:0.13*distance))
        }
    }
}

struct Setting {
    let side: Bool
    let length, breadth: CGFloat
    let tiles: [CGRect]
    var courses: [Course] = []
    var slabs: [CGRect] = []
    var seats: [Seat] = []
    var fixed: [Tessera] = []

    static func swap(_ r: CGRect) -> CGRect {
        CGRect(x:r.minY, y:r.minX, width:r.height, height:r.width)
    }

    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        func local(_ r: CGRect) -> CGRect { vertical ? Self.swap(r) : r }
        self.init(size: local(CGRect(origin:.zero,size:c.size)).size, side: vertical,
                  tiles: c.tiles.map(local), divider: c.separator.map(local),
                  pin: c.pinButton.map(local), controls: [c.addButton,c.settingsButton].compactMap{$0}.map(local))
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], divider: CGRect?, pin: CGRect?, controls: [CGRect]) {
        self.side = side
        self.tiles = tiles
        length = size.width
        breadth = size.height
        let h = breadth
        let scale = h/77
        let start = pin.map { $0.maxX } ?? 0
        let end = divider?.minX ?? controls.map(\.minX).min() ?? length
        if let pin {
            seats.append(Seat(section:CGRect(x:0,y:0,width:start,height:h), control:pin, pin:true))
        }
        let sorted = controls.sorted { $0.midY < $1.midY }
        var endStart = divider?.maxX ?? end
        if let divider {
            let clear = (sorted.first?.minX ?? length) - divider.maxX
            let span = side ? 0 : min(h*0.16, max(0,clear-12*scale))
            endStart += span
            let joint = CGRect(x:end,y:0,width:endStart-end,height:h)
            if span >= 5 {
                slabs.append(joint)
                for top in [true,false] {
                    let box = CGRect(x:divider.maxX,y:top ? 0:h-span,width:span,height:span)
                    fixed.append(Tessera(box:box,quarter:top ? 0:3,pigment:2,petal:true))
                }
            }
        }
        for (i,b) in sorted.enumerated() {
            let y = i == 0 ? 0 : (sorted[i-1].midY+b.midY)/2
            let bottom = i+1 == sorted.count ? h : (b.midY+sorted[i+1].midY)/2
            let section = CGRect(x:endStart,y:y,width:length-endStart,height:bottom-y)
            seats.append(Seat(section:section,control:b,pin:false))
        }
        guard !tiles.isEmpty else {
            let count = max(1,Int(((end-start)/(h*0.23)).rounded()))
            let d = (end-start)/CGFloat(count)
            for i in 0..<count {
                var row = Course(owners:[])
                let col = CGRect(x:start+CGFloat(i)*d,y:0,width:d,height:h)
                row.run(col,along:false,pitch:h*0.24,seed:i/2,flip:i%2==0)
                fixed += row.pieces
            }
            return
        }
        // Cross joints belong to both adjoining slabs. One set of stones moves for either neighbour.
        var joints: [CGRect] = []
        var caps: [CGRect] = []
        let cornerSize = min((side ? 14.5 : 17.6)*scale, (tiles.map(\.width).min() ?? h)*0.4)

        for i in 0...tiles.count {
            let x0 = i == 0 ? start : tiles[i-1].maxX
            let x1 = i == tiles.count ? end : tiles[i].minX
            let inset = side ? min(2*scale,2) : 0
            let left = x0 - (i == 0 ? 0 : inset)
            let right = x1 + (i == tiles.count ? 0 : (i == 0 ? inset*2 : inset))
            joints.append(CGRect(x:left,y:0,width:max(0,right-left),height:h))

            let owners = [i-1,i].filter { tiles.indices.contains($0) }
            var cross = Course(owners:owners)
            let corner = cornerSize
            if side {
                let origin = max(start, min(end-corner,(x0+x1-corner)/2))
                caps.append(CGRect(x:origin,y:0,width:corner,height:corner))
                for top in [true,false] {
                    let r = CGRect(x:origin,y:top ? 0:h-corner,width:corner,height:corner)
                    cross.pieces.append(Tessera(box:r,quarter:top ? 1 : 2,pigment:i%2,petal:false,corner:true))
                }
            }
            let strip = CGRect(x:left,y:corner,width:max(0,right-left),height:h-2*corner)
            cross.run(strip, along:false, pitch:side ? 11*scale:10.6*scale, seed:i, flip:i%2==0)
            courses.append(cross)
        }
        for (i,r) in tiles.enumerated() {
            let left = joints[i], right = joints[i+1]
            // Give circular gauges extra room on a square plate.
            let square = !side && r.width < 1.35*r.height
            let depth = side ? 11.1 : (square ? 10.7:14.6)
            let rail = min(depth*scale, r.minY + (side ? 8.1:8.6)*scale)
            let face = CGRect(x:left.maxX,y:rail,width:right.minX-left.maxX,height:h-2*rail)
            slabs.append(face)
            var edge = Course(owners:[i])
            for top in [true,false] {
                var a = left.midX, b = right.midX
                if side {
                    a = caps[i].maxX
                    b = caps[i+1].minX
                } else {
                    if i == 0 { a = start }
                    if i == tiles.count-1 { b = end }
                    let unit = cornerSize
                    for leading in [true,false] {
                        let square = CGRect(x:leading ? a:b-unit,y:top ? 0:h-unit,width:unit,height:unit)
                        let q = top ? (leading ? 0:1) : (leading ? 3:2)
                        edge.pieces.append(Tessera(box:square,quarter:q,pigment:i%2,petal:false,corner:true))
                    }
                    a += unit
                    b -= unit
                }
                guard b>a else { continue }
                let band = CGRect(x:a,y:top ? 0:h-rail,width:b-a,height:rail)
                let pitch = rail * [1.05,0.94,1.12][i%3]
                edge.run(band,along:true,pitch:max(1,pitch),seed:i,flip:!top)
            }
            courses.append(edge)
        }
    }
}

struct Seat {
    let section: CGRect
    let control: CGRect
    var border = Course(owners:[])

    init(section: CGRect, control: CGRect, pin: Bool) {
        self.section = section
        self.control = control
        for first in [true,false] {
            let width = first ? control.minX-section.minX : section.maxX-control.maxX
            let box: CGRect
            if pin {
                let h = first ? control.minY-section.minY:section.maxY-control.maxY
                box = CGRect(x:section.minX,y:first ? section.minY:control.maxY,width:section.width,height:h)
            } else {
                guard width >= 5 else { continue }
                box = CGRect(x:first ? section.minX:control.maxX,y:section.minY,width:width,height:section.height)
            }
            let n = box.width < box.height*0.32 ? 3:2
            let d = box.height/CGFloat(n)
            for j in 0..<n {
                let cell = CGRect(x:box.minX,y:box.minY+CGFloat(j)*d,width:box.width,height:d)
                let q = j%2 == 0 ? (first || pin ? 3:2) : (first || pin ? 0:1)
                let leaf = n == 3 && j != 1
                let color = leaf ? 2 : (pin && !first ? 1:0)
                border.pieces.append(Tessera(box:cell,quarter:q,pigment:color,petal:leaf))
            }
        }
    }
}
