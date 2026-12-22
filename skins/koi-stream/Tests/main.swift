import SwiftUI

func luminance(_ hex: Int, plate: Double = 0) -> Double {
    var result = 0.05
    for (shift,k) in [(16,0.2126),(8,0.7152),(0,0.0722)] {
        let rgb = Double((hex >> shift) & 255)
        let wash = Double((KoiStreamSkin.plateColor >> shift) & 255)
        let x = (rgb * (1-plate) + wash * plate) / 255
        result += k * (x < 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4))
    }
    return result
}
for ink in [KoiStreamSkin.ink, KoiStreamSkin.secondary] {
    let contrast = luminance(0x162032,plate:KoiStreamSkin.plateOpacity) / luminance(ink)
    print("Contrast against ink spots",contrast)
    expect(contrast >= 4.5,"Tile text on black koi markings")
}

func channel(_ side: Bool, _ length: CGFloat, _ width: CGFloat) -> Channel {
    let size = side ? CGSize(width:width,height:length) : CGSize(width:length,height:width)
    let divider = side ? CGRect(x:6,y:length-43,width:width-12,height:1)
                       : CGRect(x:length-74,y:6,width:1,height:width-12)
    var controls = [divider]
    if side { controls.append(CGRect(x:width/2-8,y:4,width:16,height:16)) }
    return Channel(size:size,side:side,controls:controls)
}

for side in [false,true] {
    for width: CGFloat in [36,55,77,118] {
        for length: CGFloat in [144,260,576,1388,2048] {
            let w = channel(side,length,width)
            let school = School()
            var inside = true, turns = 0, smallest: CGFloat = 10
            var previous = [CGFloat]()
            for j in 0...500 {
                let t = Double(j)/9
                let fraction: CGFloat? = j < 44 ? nil : j < 155 ? 0.01 : j < 280 ? 0.99 : j < 319 ? 0.5 : nil
                let focus = fraction.map { w.start + w.span * $0 }
                let poses = school.sample(w,time:t,focus:focus,still:false)
                for (i,p) in poses.enumerated() {
                    let s = sin(p.angle), c = cos(p.angle)
                    for (x,dy) in School.hull {
                        for y in [dy,-dy] {
                            let a = p.origin.x + (x*c-y*s)*p.scale
                            let b = p.origin.y + (x*s+y*c)*p.scale
                            let u = side ? b : a, v = side ? a : b
                            if u < w.start-0.001 || u > w.end+0.001 || v < 2.99 || v > width-2.99 { inside = false }
                        }
                    }
                    if p.age < 0.12 { turns += 1 }
                    if i > 0 {
                        smallest = min(smallest,(school.fish[i].along-school.fish[i-1].along)/w.length)
                    }
                    if j > 0 && abs(school.fish[i].along-previous[i]) > w.length*0.14 { inside = false }
                }
                previous = school.fish.map { $0.along }
            }
            let key = "side \(side) \(length)x\(width)"
            expect(inside,"Fit and swim speed \(key)")
            expect(turns > 0,"Turns generate ripples \(key)")
            if smallest < 0.65 { print("Close pair",key,smallest) }
            expect(smallest > 0.81,"Fish stay in order \(key)")
        }
    }
}

for side in [false,true] {
    let w = channel(side,side ? 576 : 1388,77)
    let target = w.start + 0.28*w.span
    let school = School()
    func meanDistance() -> Double {
        school.fish.map { abs($0.along-target) }.reduce(0,+)/Double(w.count)
    }
    _ = school.sample(w,time:0,focus:nil,still:false)
    let idle = meanDistance()
    let firstPhase = school.fish[0].wave
    for j in 1...99 { _ = school.sample(w,time:Double(j)/9,focus:target,still:false) }
    let gathered = meanDistance()
    expect(gathered < idle,"Gather around pointer")
    print("Phase",firstPhase,school.fish[0].wave)
    expect(school.fish[0].wave > firstPhase,"Tail strokes")
    for j in 100...180 { _ = school.sample(w,time:Double(j)/9,focus:nil,still:false) }
    print("Distance from hovered tile before, during and after",idle,gathered,meanDistance())
    expect(meanDistance() > gathered,"Disperse on exit")
    _ = school.sample(w,time:20,focus:target,still:true)
    expect(abs(meanDistance()-gathered) < 15,"Still frame gathers immediately")
    let last = school.fish[0].along
    _ = school.sample(w,time:20,focus:target,still:false)
    expect(last == school.fish[0].along,"Repeated timestamp does not move fish")
}

for side in [false,true] {
    for length: CGFloat in [144,260,576,1388] {
        let w = channel(side,length,77)
        let size = side ? CGSize(width:77,height:length) : CGSize(width:length,height:77)
        let pond = Pond(w:w,size:size,controls:[])
        var valid = true
        for i in 0...120 {
            let leaves = pond.floatingLeaves(time:Double(i)/3)
            for leaf in leaves {
                let a = side ? leaf.center.y : leaf.center.x
                let b = side ? leaf.center.x : leaf.center.y
                if a-leaf.radius < w.start || a+leaf.radius > w.end ||
                   b-leaf.radius < 0 || b+leaf.radius > w.width { valid = false }
            }
        }
        expect(valid,"Whole leaves clear of controls")
        let first = pond.floatingLeaves(time:0)[0]
        let next = pond.floatingLeaves(time:4)[0]
        expect(first.angle != next.angle && first.center != next.center,"Leaves drift and turn")
    }
}
