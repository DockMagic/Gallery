import SwiftUI

struct Fold {
    let length: Double
    let breadth: Double
    let side: Bool
    var scale: Double { max(side ? 1.23 : 1, breadth/62) }
    var seams: [Double] = []
    var eyePosition: Double? = nil
    var endEye: Double { (eyePosition ?? (length - (side ? 24 : 48)))/scale }
    mutating func locateEyes(_ tiles: [CGRect], add: CGRect?) {
        func start(_ r: CGRect) -> Double { side ? r.minY : r.minX }
        func finish(_ r: CGRect) -> Double { side ? r.maxY : r.maxX }
        if let last = tiles.last, let add, start(add) > finish(last) {
            eyePosition = (finish(last)+start(add))/2
        }
        // The rounded corners leave a wider opening at the rail than at mid-height.
        seams = []
        for (a,b) in zip(tiles,tiles.dropFirst()) {
            let gap = start(b)-finish(a)
            let mid = finish(a)+gap/2
            if gap >= 5 && mid - (seams.last ?? -100) > 88*scale && mid < (endEye-30)*scale {
                seams.append(mid)
            }
        }
    }
    var reach: Double { min(19,length/2) }
    func inset(_ x: Double) -> Double {
        let t = max(0, 1 - min(x,length-x)/max(1,reach))
        return min(10,breadth*0.18)*t
    }
    func map(_ x: Double, _ y: Double) -> CGPoint {
        let v = y + inset(x)*(1-2*y/max(1,breadth))
        return side ? CGPoint(x:v,y:x) : CGPoint(x:x,y:v)
    }
    var outline: Path {
        var path = Path()
        path.addLines([map(0,0),map(reach,0),map(length-reach,0),map(length,0),
                       map(length,breadth),map(length-reach,breadth),map(reach,breadth),map(0,breadth)])
        path.closeSubpath()
        return path
    }

    // Open a lens between plies at each knot. Every ply shares the same
    // deformation, including the nested contours inside the lens.
    func point(_ x: Double, _ y: Double, eye: Double = 0) -> CGPoint {
        let u = x/scale
        let h = breadth/scale
        let k = (u/49).rounded()
        let center = k*49 + 7*sin(k*3.7)
        let axis = k.truncatingRemainder(dividingBy: 2) == 0 ? 0.0 : h
        let end = endEye
        let knot = abs(u-end)<20 ? h/2 : axis
        let dx = abs(u-end)<20 ? (u-end)/19 : (u-center)/15
        let bulge = pow(max(0,1-dx*dx),2) * (knot == h/2 ? 1 : min(1,(abs(u-end)-20)/9))
        let dy = y-knot
        let split = eye == 0 ? (dy >= 0 ? 1.0 : -1.0)*exp(-abs(dy)/13) : eye
        let pinch = 1.0 - 0.45*pow(max(0,cos(0.18*u+sin(0.06*u))),6)
        let bend = 3.9*sin(0.071*u+0.63*sin(0.12*u)+0.058*y) + 0.9*sin(0.18*u+0.077*y)
        // Let only the outside of the bundle turn sharply into the forged ends.
        let distance = min(x,length-x)
        let flow = min(1,max(0,(distance-42)/48))
        let strength = 0.12 + 0.88*flow
        let curl = knot == h/2 ? 6.6 : 7.6*flow
        let v = y + strength*(bend + (pinch-1)*sin(y*0.22+0.6)*3) + curl*bulge*split
        let transverse = v*scale
        let compressed = transverse + inset(x)*(1-2*transverse/max(1,breadth))*0.22
        return side ? CGPoint(x:compressed,y:x) : CGPoint(x:x,y:compressed)
    }

    func heart(_ width: Double) -> Path {
        var path = Path()
        guard endEye>19 else { return path }
        for i in 0...48 {
            let angle = Double(i)*Double.pi/24
            let x = (endEye+width*1.46*cos(angle))*scale
            let p = point(x,breadth/(2*scale),eye:0.001)
            let d = width*scale*sin(angle)
            let q = CGPoint(x:p.x+(side ? d : 0), y:p.y+(side ? 0 : d))
            if i == 0 { path.move(to:q) } else { path.addLine(to:q) }
        }
        path.closeSubpath()
        return path
    }

    func seamEyes(_ fraction: Double) -> Path {
        var path = Path()
        for (i,x) in seams.enumerated() {
            let edge = i.isMultiple(of:2) ? 1.0 : -1.0
            let base = edge > 0 ? 4.3 : breadth-4.3
            for j in 0...40 {
                let t = Double(j)*Double.pi/20
                let u = fraction*cos(t)
                let v = 3.8*fraction*sin(t) - 3.3*u*u + 0.65*u
                let p = map(x+9*u,base+edge*v)
                if j == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
            path.closeSubpath()
        }
        return path
    }

    func paths(brushed: Bool = false) -> (Path,Path) {
        var layers = Path()
        var brush = Path()
        func ribbon(_ a: Double,_ b: Double,_ top: Double,_ bottom: Double,_ eye: Double = 0) {
            var lower = [CGPoint]()
            var fibers = Array(repeating:Path(),count:brushed && eye == 0 ? 6 : 0)
            for j in 0...max(1,Int(ceil(b-a))) {
                let x = min(b,a+Double(j))
                let drift = eye == 0 ? 0.83*sin(x*0.062+top) : 0
                let p = point(x,top+drift,eye:eye)
                let q = point(x,bottom-drift,eye:-eye)
                lower.append(q)
                if j == 0 { layers.move(to:p) }
                else { layers.addLine(to:p) }
                if j.isMultiple(of:4) {
                    for k in fibers.indices {
                        let t = (Double(k)+0.5)/6
                        let sample = CGPoint(x:p.x+t*(q.x-p.x), y:p.y+t*(q.y-p.y))
                        if j == 0 || (j/4+7*k)%13 == 0 { fibers[k].move(to:sample) }
                        else { fibers[k].addLine(to:sample) }
                    }
                }
            }
            for fiber in fibers { brush.addPath(fiber) }
            for p in lower.reversed() { layers.addLine(to:p) }
            layers.closeSubpath()
        }
        let h = breadth/scale
        for i in -1...Int(h/23)+1 {
            let y = Double(i)*23
            ribbon(0,length,y+0.9,y+8.2)
            ribbon(0,length,y+13.5,y+17.8)
        }
        let end = endEye
        for i in 0...Int(length/scale/49)+1 {
            let k = Double(i)
            let u = k*49+7*sin(k*3.7)
            let y = i.isMultiple(of:2) ? 0.0 : h
            let a = max(0,u-15)
            let b = min(length/scale,u+15,end-20)
            if b>a { ribbon(a*scale,b*scale,y,y,0.46) }
        }
        if end>19 { ribbon((end-19)*scale,min(length,(end+19)*scale),h/2,h/2,0.46) }
        return (layers,brush)
    }
}

enum Heat {
    static let reach: CGFloat = 10
    static func radius(_ r: CGRect) -> CGFloat { min(11,min(r.width,r.height)*0.22) }
    static func window(_ r: CGRect, _ d: CGFloat) -> Path {
        Path(roundedRect:r.insetBy(dx:-d,dy:-d),cornerRadius:radius(r)+d)
    }
    static func halo(_ r: CGRect, excluding neighbors: [CGRect]) -> Path {
        var region = window(r,reach).subtracting(window(r,0))
        for neighbor in neighbors where neighbor != r && neighbor.insetBy(dx:-2.8,dy:-2.8).intersects(region.boundingRect) {
            region = region.subtracting(window(neighbor,2.8))
        }
        return region
    }
}
