import SwiftUI

// Measure to the inside of the 0.92 point ink stroke.
func face(_ f: CGRect, side: Bool) -> CGRect {
    let plate = Paper(f,side:side)
    return plate.r.insetBy(dx:plate.rule+0.46,dy:plate.rule+0.46)
}

for (f,side,diameter) in [(CGRect(x:501,y:6,width:63,height:65),false,48.0),
                           (CGRect(x:3,y:202,width:71,height:53),true,40.0)] {
    let area = face(f,side:side)
    let gap = (min(area.width,area.height)-diameter)/2
    print("Ring",gap)
    expect(gap >= 8,"Ring clearance")
}
let narrow = face(CGRect(x:3,y:128,width:71,height:69),side:true)
expect(narrow.width >= 56 && narrow.height >= 48,"40 by 32 side label plus 8 pt")
let wide = CGRect(x:215,y:6,width:325,height:65)
expect(face(wide,side:false).minX <= wide.minX+1,"5pt at wide ends with 6pt text inset")
for side in [true,false] {
    let bar = side ? CGSize(width:77,height:620) : CGSize(width:1420,height:77)
    let bath = MarbledSheet(bar,side:side)
    let sizes = side ? [53,53,69,107,82,53] : [45,45,63,196,273,325]
    var start: CGFloat = 25
    var tiles = [CGRect]()
    for n in sizes {
        let width = CGFloat(n)
        tiles.append(side ? CGRect(x:3,y:start,width:71,height:width) :
                     CGRect(x:start,y:6,width:width,height:65))
        start += width + (side ? 5:10)
    }
    let plates = Paper.layout(tiles,side:side)
    for i in tiles.indices {
        let f = tiles[i]
        let clip = bath.section(i,tiles:tiles,plates:plates,size:bar)
        expect(clip.contains(plates[i].r),"Bookplates stay separate")
        let bands = bath.bands(from:side ? clip.minY:clip.minX,to:side ? clip.maxY:clip.maxX)
        let rest = Pull(frame:f,side:side,progress:0,press:0)
        let hover = Pull(frame:f,side:side,progress:1,press:0)
        let pressed = Pull(frame:f,side:side,progress:1,press:1)
        var maxDrag = 0.0
        var maxPress = 0.0
        var normal = true
        for band in bands {
            for p in band.edge where clip.contains(p) && !plates[i].r.contains(p) {
                let a = hover.bend(p,in:clip)
                let b = pressed.bend(p,in:clip)
                maxDrag = max(maxDrag,hypot(a.x-p.x,a.y-p.y))
                maxPress = max(maxPress,hypot(b.x-a.x,b.y-a.y))
                normal = normal && rest.bend(p,in:clip) == p && b.x.isFinite && b.y.isFinite
                normal = normal && (side ? (clip.minY...clip.maxY).contains(b.y) : (clip.minX...clip.maxX).contains(b.x))
            }
        }
        print("Drag/press",sizes[i],maxDrag,maxPress)
        expect(normal,"Returns to rest and stays in section")
        expect(maxDrag > 6 && maxPress > 1,"Visible movement in exposed ink")
    }
}


// Each full turn of phase is the centre of a tooth.
var centers = [CGFloat]()
var lastPhase = floor(Pull.phase(0,seed:1.7)/(2 * .pi))
for k in 0...4000 {
    let x = CGFloat(k)/10
    let cycle = floor(Pull.phase(x,seed:1.7)/(2 * .pi))
    if cycle > lastPhase { centers.append(x) }
    lastPhase = cycle
}
let pitches = zip(centers.dropFirst(), centers).map { $0 - $1 }
expect(pitches.allSatisfy { (8.999...11.001).contains($0) }, "Fine comb spacing")
expect((pitches.max() ?? 0) - (pitches.min() ?? 0) > 1, "The pitch varies")
print("Tooth spacing",pitches.min() ?? 0,pitches.max() ?? 0)

for side in [false,true] {
    let f = side ? CGRect(x:3,y:128,width:71,height:69) : CGRect(x:218,y:6,width:273,height:65)
    let bounds = side ? CGRect(x:0,y:114,width:77,height:83) : CGRect(x:213,y:0,width:283,height:77)
    for phase in [0.35,0.71,1.0] {
        let pull = Pull(frame:f,side:side,progress:phase,press:phase == 1 ? 1:0)
        var fixed = true
        var travel = 0.0
        for k in 0...76 {
            let t = CGFloat(k)
            let a = side ? bounds.minY : bounds.minX
            let b = side ? bounds.maxY : bounds.maxX
            for x in [a-1,a,a+1,b-1,b,b+1] {
                let p = side ? CGPoint(x:t,y:x) : CGPoint(x:x,y:t)
                fixed = fixed && pull.bend(p,in:bounds) == p
            }
            let p = side ? CGPoint(x:t,y:127) : CGPoint(x:260+t,y:9)
            let q = pull.bend(p,in:bounds)
            travel = max(travel,q.y-p.y)
        }
        expect(fixed,"Outer points stay fixed throughout hover and press")
        if phase >= 0.71 { expect(travel > 3,"Ribbons pull inward at the visible margin") }
    }
}
let sample = Pull(frame: CGRect(x:218,y:6,width:273,height:65),side:false,progress:1,press:0)
let area = CGRect(x:213,y:0,width:283,height:77)
let depths = (0...2500).map { sample.stroke(at:230+CGFloat($0)/10,in:area) }
expect((10...12).contains(depths.max() ?? 0),"Full pull reaches 10–12 pt")
let peaks = (1..<(depths.count-1)).filter { depths[$0] > depths[$0-1] && depths[$0] > depths[$0+1] }
expect((23...27).contains(peaks.count),"A countable line of feathers")
for y: CGFloat in [2,75] {
    let tips = peaks.map { sample.bend(CGPoint(x:230+CGFloat($0)/10,y:y),in:area).x - (230+CGFloat($0)/10) }
    expect(tips.allSatisfy { $0 > 0 },"All tips turn right")
}
let old = Strokes(hover:0,press:nil,count:2,preview:false)
let next = Strokes(hover:1,press:nil,count:2,preview:false)
var delta = next-old
delta.scale(by:0.5)
let crossing = old+delta
expect(crossing[0] == 0.5 && crossing[2] == 0.5, "Both strokes interpolate when crossing between tiles")

// Check the segments actually used to fill the ribbon, including places
// where the resting marbling doubles back in the direction of a tooth.
struct LinePiece {
    let a: CGPoint
    let b: CGPoint

    func separates(_ c: CGPoint, _ d: CGPoint) -> Bool {
        let dx = b.x-a.x, dy = b.y-a.y
        let first = dx*(c.y-a.y) - dy*(c.x-a.x)
        let second = dx*(d.y-a.y) - dy*(d.x-a.x)
        return first*second < 0
    }

    func crosses(_ other: LinePiece) -> Bool {
        separates(other.a,other.b) && other.separates(a,b)
    }
}

for side in [false,true] {
    let frame = side ? CGRect(x:3,y:128,width:71,height:69) : CGRect(x:218,y:6,width:273,height:65)
    let area = side ? CGRect(x:0,y:114,width:77,height:83) : CGRect(x:213,y:0,width:283,height:77)
    let bath = MarbledSheet(side ? CGSize(width:77,height:576) : CGSize(width:1388,height:77),side:side)
    let bands = bath.bands(from:side ? area.minY:area.minX,to:side ? area.maxY:area.maxX)
    for t in (0...27).map({ CGFloat($0)/27 }) + [0.71,1.2] {
        let pull = Pull(frame:frame,side:side,progress:min(1,t),press:t > 1 ? 1:0)
        var last = [Int:[LinePiece]]()
        var collisions = 0
        for band in bands {
            let rest = t == 0 ? band.edge : bath.relaxed(band,pulls:[pull])
            let line = pull.deform(rest,in:area)
            var current = [Int:[LinePiece]]()
            for i in 1..<line.count {
                let p = line[i-1], q = line[i]
                if max(p.x,q.x) < area.minX || min(p.x,q.x) > area.maxX ||
                    max(p.y,q.y) < area.minY || min(p.y,q.y) > area.maxY { continue }
                let segment = LinePiece(a:p,b:q)
                for k in Int(floor(min(p.x,q.x)))...Int(floor(max(p.x,q.x))) {
                    if let near = last[k], near.contains(where:segment.crosses) {
                        if collisions < 1 { print("Crossed",side,t,band.level,p,q) }
                        collisions += 1
                    }
                    current[k,default:[]].append(segment)
                }
            }
            last = current
        }
        expect(collisions == 0, "Adjacent ribbons stay in order at \(t), side \(side)")
    }
}
