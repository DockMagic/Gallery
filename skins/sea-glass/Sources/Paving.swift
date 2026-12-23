import SwiftUI

// Split the sand along shared perpendicular bisectors before softening the corners.
func paving(_ length:CGFloat, _ width:CGFloat) -> [[CGPoint]] {
    guard width > 0, length > 0 else { return [] }
    let count = max(1,Int((length/(width*0.53)).rounded()))
    let pitch = length/CGFloat(count)
    var random = Drift(seed:312)
    var sites = [CGPoint]()
    for column in 0..<count {
        for row in 0...1 {
            let x = CGFloat(column) + (row == 0 ? 0.36:0.64) + 0.32*(random.next()-0.5)
            let y = CGFloat(row)*0.5 + 0.15 + 0.2*random.next()
            sites.append(CGPoint(x:x*pitch,y:y*width))
        }
    }
    return sites.enumerated().map { index,site in
        var vertices = [CGPoint.zero,CGPoint(x:length,y:0),CGPoint(x:length,y:width),CGPoint(x:0,y:width)]
        let low = max(0,index-5), high = min(sites.count,index+6)
        for j in low..<high where j != index {
            let other = sites[j]
            func distance(_ p:CGPoint)->CGFloat {
                (p.x-(site.x+other.x)/2)*(other.x-site.x) +
                (p.y-(site.y+other.y)/2)*(other.y-site.y)
            }
            guard var a = vertices.last else { break }
            var clipped = [CGPoint]()
            for b in vertices {
                let u = distance(a), v = distance(b)
                if (u<0) != (v<0) {
                    let t = u/(u-v)
                    clipped.append(CGPoint(x:a.x+t*(b.x-a.x),y:a.y+t*(b.y-a.y)))
                }
                if v<0 { clipped.append(b) }
                a = b
            }
            vertices = clipped
        }
        return vertices
    }
}

func worn(_ points:[CGPoint])->Path {
    var path = Path()
    guard let last = points.last, let first = points.first else { return path }
    func toward(_ a:CGPoint,_ b:CGPoint,_ f:CGFloat)->CGPoint {
        CGPoint(x:a.x+f*(b.x-a.x),y:a.y+f*(b.y-a.y))
    }
    var previous = last
    path.move(to:toward(last,first,0.5))
    for (i,corner) in points.enumerated() {
        let next = points[(i+1)%points.count]
        let f:CGFloat = i.isMultiple(of:2) ? 0.32:0.23
        path.addLine(to:toward(corner,previous,f))
        path.addQuadCurve(to:toward(corner,next,f),control:corner)
        previous = corner
    }
    path.closeSubpath()
    return path
}
