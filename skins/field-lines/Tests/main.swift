import SwiftUI

func separation(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
    hypot(a.x-b.x,a.y-b.y)
}

for (horizontal, length, width) in [(true,45,57),(true,63,77),(true,196,77),(true,273,77),(true,315,77),(false,63,90),(false,79,90),(false,125,90)] {
    let n = CGFloat(length), w = CGFloat(width)
    var tight = 100.0, textGap = 100.0, nearest = 100.0, edge = 100.0
    var sum = 0.0, spin = 0.0, maximum = 0.0, pull = 0.0, count = 0.0
    var symmetry = true, smooth = true
    for seed in 1...6 {
        let plate = Magnet(length:n,cross:w,side:!horizontal,seed:UInt64(seed))
        for chain in plate.chains {
            let arc = chain.arc
            for item in chain.filings {
                let d = item.distance
                let one = arc.point(d), two = arc.point(2*arc.half-d)
                if abs(one.x+two.x-n) > 0.001 || abs(one.y-two.y) > 0.001 { symmetry = false }
                let start = item.pose(arc,0,0), end = item.pose(arc,1,0)
                let travel = separation(start.0,end.0)
                sum += travel
                maximum = max(maximum,travel)
                spin += abs(start.1-end.1)*180/CGFloat.pi
                count += 1
                pull = max(pull,separation(end.0,item.pose(arc,1,1).0))
                for press in [CGFloat(0),1] {
                    var last = start
                    for f in 0...20 {
                        let pose = item.pose(arc,CGFloat(f)/20,press)
                        if separation(pose.0,last.0) > 2.0 || abs(pose.1-last.1) > 0.12 { if smooth { print("step",separation(pose.0,last.0),abs(pose.1-last.1)) }; smooth = false }
                        last = pose
                        for t in [CGFloat(-0.5),-0.3,0,0.3,0.5] {
                            let x = pose.0.x + pose.2*t*cos(pose.1)
                            let y = pose.0.y + pose.2*t*sin(pose.1)
                            let radius = item.thickness(arc,CGFloat(f)/20)*(abs(t) < 0.49 ? 0.48 : 0.15)
                            tight = min(tight,hypot(x-n/2,y-w/2)-radius-min(22.5,n*0.36))
                            edge = min(edge,x-radius,n-x-radius)
                            nearest = min(nearest,y-radius)
                            let inset: CGFloat = horizontal ? 6 : 22
                            textGap = min(textGap,hypot(max(0,inset-min(x,n-x)),max(0,22-y))-radius)
                        }
                    }
                }
            }
        }
    }
    print(horizontal ? "bottom" : "side",length,[sum/count,maximum,spin/count,pull,tight,textGap,nearest,edge].map{String(format:"%.2f",$0)})
    expect(symmetry,"Mirrored red and blue arcs")
    expect(smooth,"No jumping during travel")
    expect(sum/count > 9 && spin/count > 20,"Noticeable travel and rotation")
    expect(pull > 3,"Press draws iron toward the poles")
    expect(nearest > 0 && edge > -5.5,"Canvas margin")
    if length <= 63 { expect(tight >= 8,"Room for gauge") }
    if length > 65 { expect(textGap >= (horizontal ? 5 : 8),"Room for text") }
}

for (length, width, side) in [(196,77,false),(273,77,false),(315,77,false),(63,90,true),(79,90,true),(125,90,true)] {
    let plate = Magnet(length:CGFloat(length),cross:CGFloat(width),side:side,seed:2)
    var gap: CGFloat = 0
    var inside: CGFloat = 0
    var fine = true
    for chain in plate.chains {
        let arc = chain.arc
        let grains = chain.filings.filter { !$0.speck }
        if !grains.allSatisfy({ (3...5).contains($0.size) && $0.width < 1.25 }) { fine = false }
        if !arc.local {
            let bulge = arc.point(0).y - arc.point(arc.half).y
            expect(bulge > (arc.rail == .outer ? 8 : 3.5),"Clear bow from pole to midpoint")
        }
        for p in [CGFloat(0),0.5,1] {
            for f in [CGFloat(0),0.25,0.5,0.75,0.938,1] {
                var previous: CGPoint?
                for grain in grains {
                    let (pos,theta,size) = grain.pose(arc,f,p)
                    let dx = cos(theta)*size/2, dy = sin(theta)*size/2
                    inside = max(inside,pos.y+abs(dy)+abs(cos(theta))*grain.thickness(arc,f)/2-arc.band)
                    if let last = previous, f >= 0.938 && !arc.local {
                        gap = max(gap,separation(last,CGPoint(x:pos.x-dx,y:pos.y-dy)))
                    }
                    previous = CGPoint(x:pos.x+dx,y:pos.y+dy)
                }
            }
        }
    }
    print("Arc joints and window intrusion",length,gap,inside)
    expect(fine,"Fine iron grains")
    expect(inside <= 0,"Grains stay out of the white window")
    expect(gap < 0.95,"Nearly touching at preview, hover and press")
    expect(plate.chains.filter { $0.arc.local }.count == 4,"Two short fans on each edge")
}
