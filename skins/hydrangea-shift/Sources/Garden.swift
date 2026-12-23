import SwiftUI

// Work lengthwise, then map the centres (but not the light source) back
// to screen coordinates. This keeps the light above the flowers on either side.
struct Garden: Equatable {
    let side: Bool
    let length, breadth: CGFloat
    let plots: [Plot]
    let buttons: [CGRect]
    var scale: CGFloat { min(1.38, max(0.74, breadth/76)) }

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) {
        self.side = side
        length = side ? size.height : size.width
        breadth = side ? size.width : size.height
        plots = tiles.map { Plot(box: side ? Garden.turn($0) : $0, side: side) }
        buttons = controls.map { side ? Garden.turn($0) : $0 }
    }
    static func turn(_ r: CGRect) -> CGRect {
        CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width)
    }
    func screen(_ r: CGRect) -> CGRect { side ? Self.turn(r) : r }
    func screen(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
    }

    struct Plot: Equatable {
        var box: CGRect
        var face: CGRect
        var corner: CGFloat
        var safe: CGRect
        var curve: CGFloat

        init(box: CGRect, side: Bool) {
            self.box = box
            let unit = min(box.width, box.height)
            let small = box.width <= box.height * (side ? 0.83 : 1.12)
            if small {
                // A ring occupies about three quarters of its short axis.
                let reach = unit*0.375 + 8
                safe = CGRect(x: box.midX-reach, y: box.midY-reach, width: 2*reach, height: 2*reach)
                curve = reach
                face = box.insetBy(dx: min(-1, box.width/2-reach), dy: min(side ? 6 : 0, box.height/2-reach))
                corner = min(face.width,face.height)*0.41
            } else if side {
                let margin = max(5, (box.height-58)/2)
                let end = max(5, (box.width-56)/2)
                safe = box.insetBy(dx: end, dy: margin)
                curve = min(10, unit * 0.18)
                face = box.insetBy(dx: min(13,end-0.5), dy: margin-0.5)
                corner = min(17, unit * 0.25)
            } else {
                safe = box.insetBy(dx: 1, dy: min(box.height*0.17, 10.8))
                curve = min(6, unit * 0.1)
                face = box.insetBy(dx: -0.8, dy: box.height*0.096)
                corner = min(15, unit*0.23)
            }
        }
        func clearance(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            let dx = max(0, abs(x-safe.midX)-safe.width/2+curve)
            let dy = max(0, abs(y-safe.midY)-safe.height/2+curve)
            return hypot(dx, dy) - curve
        }
    }

    static func noise(_ n: Double) -> Double {
        let a = sin(n*73.126+3.421)*43758.545
        return a-floor(a)
    }

    // Use the actual distance along the rim, including the turn onto the short end.
    func flower(x: CGFloat, y: CGFloat, radius: CGFloat, seed: Double,
                owner: Plot? = nil, bed: Bool = false) -> Floret {
        let delay: Double
        if let owner {
            let along = min(abs(x-owner.box.midX),owner.box.width/2)
            let around = max(0, min(y, breadth-y)-9*scale)
            let end = max(1, (owner.box.width+breadth)/2-9*scale)
            let distance = min(1, (along+around)/end)
            // On the short side panels give the turn onto the end a little more time.
            let travel = side ? distance * (0.57+0.43*distance) : distance
            delay = min(1, max(0, travel + (Self.noise(seed+37)-0.5)*0.04))
        } else {
            delay = 0
        }
        let tint = Self.noise(seed+71)
        let group = (sin(x*0.051+y*0.048)+1)/2
        return Floret(point: screen(x,y), radius: radius, angle: Self.noise(seed+9)*1.57,
                      variation: bed ? 0.34*tint+0.66*group : 0.54*tint+0.46*group,
                      shade: Self.noise(seed+8), delay: delay, bed: bed)
    }

    func limit(_ x: Double, _ y: Double, _ proposed: Double, near: [Plot]) -> Double {
        var r = min(proposed, x-0.35, length-x-0.35, y-0.35, breadth-y-0.35)
        for plot in near { r = min(r, plot.clearance(x,y)) }
        for button in buttons {
            let dx = max(0, abs(x-button.midX)-button.width/2)
            let dy = max(0, abs(y-button.midY)-button.height/2)
            r = min(r,hypot(dx,dy))
        }
        return r / 1.09
    }
    func rim(_ index: Int) -> [Floret] {
        let plot = plots[index]
        let b = plot.box
        let neighbors = Array(plots[max(0,index-1)...min(plots.count-1,index+1)])
        var flowers: [Floret] = []
        for flank in 0...1 {
            let seed = Double(index*431 + flank*169)
            let nominal = (side ? 10.2 : 14.0)*scale
            let count = max(3,Int((b.width/nominal).rounded()))
            let step = b.width / CGFloat(count)
            for i in 0..<count {
                let n = seed+Double(i)*4.67
                let x = b.minX + step*(Double(i)+0.5+(Self.noise(n)-0.5)*0.36)
                // Find the centre of the open strip between the silhouette and
                // the rounded content boundary, even at the shoulder of a gauge.
                var depth = min(11*scale, breadth/3)
                for _ in 0..<4 {
                    depth = min(11*scale, (depth + plot.clearance(x,depth))*0.5)
                }
                let billow = 0.5 + 0.5*sin(x/(scale*13)+Double(flank)*2)
                let spread = max(0,depth-4.5) * 0.56
                let inset = depth + spread * (billow-0.3 + 0.46*(Self.noise(n+1)-0.5))
                let y = flank == 0 ? inset : breadth-inset
                let r = limit(x,y,scale*(7.8+Self.noise(n+3)*5.9),near: neighbors)
                if r > 2.9 { flowers.append(flower(x:x,y:y,radius:r,seed:n,owner:plot)) }
            }
        }
        return flowers
    }

    // Adjacent panels share one row in their gap. Either can turn it rose.
    func join(_ index: Int) -> [Floret] {
        let before = index > 0 ? plots[index-1] : nil
        let after = index < plots.count ? plots[index] : nil
        let near = [before,after].compactMap { $0 }
        guard let host = before ?? after else { return [] }
        let x0 = before?.box.maxX ?? max(0,host.box.minX-12*scale)
        let x1 = after?.box.minX ?? min(length,host.box.maxX+12*scale)
        let count = max(3, Int(((breadth-15*scale)/(side ? 13*scale : 11*scale)).rounded()))
        let step = (breadth-15*scale)/Double(count)
        var flowers = [Floret]()
        for j in 0..<count {
            let n = Double(index*937+j*13)+123.6
            let y = 7.5*scale + (Double(j)+0.5+(Self.noise(n)-0.5)*0.32)*step
            var x = (x0+x1)/2
            if let before, let after {
                let diff = after.clearance(x,y)-before.clearance(x,y)
                x += min(8, max(-8, diff*0.5))
            }
            x += (Self.noise(n+2)-0.5)*1.6
            let r = limit(x,y,(7.8+Self.noise(n+5)*5.7)*scale,near:near)
            if r > 3.05 {
                flowers.append(flower(x:x,y:y,radius:r,seed:n,owner:host))
            }
        }
        return flowers
    }
}
