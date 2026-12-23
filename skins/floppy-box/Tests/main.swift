import SwiftUI

let sizes: [(CGFloat,CGFloat,Bool)] = [
    (45,57,false),(65,77,false),(71,77,false),(196,77,false),
    (273,77,false),(352,77,false),(46.8158,68.8158,true),(53,77,true),
    (69,77,true),(82,77,true),(98,77,true),(107,77,true),
    (100,120,false),(80,120,true),(135,120,true),(500,120,false)
]
for (span,depth,side) in sizes {
    func at(_ t: CGFloat, _ p: CGFloat = 0) -> DiskFit {
        DiskFit(span:span,depth:depth,side:side,phase:t,press:p)
    }
    let rest=at(0), full=at(1), peak=at(0.66), preview=at(0.48)
    let which = "\(span) by \(depth) side=\(side)"
    let excursion=full.metalX-rest.metalX
    expect(abs(excursion-rest.travel)<0.001,"travel "+which)
    expect(peak.metalX > full.metalX + 1, "overshoot "+which)
    expect(full.foot < rest.foot - 3 && full.top < rest.top,"lift/drop "+which)
    expect(at(1,1).foot > full.foot + 1.9, "press "+which)
    let darkEnd=rest.slotX+rest.slotW
    let holeStart=rest.metalX+rest.metalW-rest.window-1.65*rest.unit
    expect(rest.metalX < rest.slotX && holeStart > darkEnd,"closed "+which)
    expect(preview.metalX > rest.slotX+rest.slotW*0.6 && preview.metalX<full.metalX && full.metalX>darkEnd,"dark opening "+which)
    expect(rest.slotW-0.9*rest.unit >= 14,"visible magnetic disk "+which)
    expect(rest.window >= 3,"square window "+which)
    expect(rest.width == (side ? depth : span) && rest.height == (side ? span : depth),"upright "+which)
    expect(rest.laneX+rest.laneWidth+0.65*rest.unit < rest.width+rest.overhang-rest.cut, "clear bevel "+which)
    if depth == 77 && !rest.tight {
        expect(rest.shutterH >= 12 && rest.shutterH <= 14,"shutter depth "+which)
        expect(rest.foot-full.foot >= 8,"deep gap "+which)
    }
    var within=true, clearance=CGFloat.infinity
    for frame in 0...100 {
        for p: CGFloat in [0,0.5,1] {
            let f=at(CGFloat(frame)/100,p)
            within = within && f.metalX >= f.laneX && f.metalX+f.metalW <= f.laneX+f.laneWidth && f.labelTop < f.labelBase
            within = within && f.seatedFoot+1.55*f.unit < f.height+(side ? 6:0) && f.top-0.45*f.unit >= (side ? -6:0)
            if (depth==77 && (span==53 || span==65)) || span==46.8158 {
                let radius: CGFloat = side ? (span==53 ? 20:17):24
                let x=f.width/2-f.labelX, y=f.height/2
                let step=max(0,f.notch-(f.foot-f.labelBase))
                let corner=hypot(x-step,f.labelBase-y-step)
                let edge=min(x,y-f.labelTop,f.labelBase-y,corner)
                clearance=min(clearance,edge-radius)
            }
        }
    }
    expect(within,"containment "+which)
    if clearance.isFinite {
        expect(clearance >= 3,"ring untouched "+which)

    }
}
