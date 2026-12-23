import SwiftUI

// Crop to the occupied pegs. A single scale preserves distances, radii and shared shafts.
struct TrainLayout {
    struct Item {
        let wheel: Wheel
        let center: CGPoint
        let radius: CGFloat
        let stacked: Bool
        let matchingPair: Bool
        // Show both faces when two identical outlines would cover each other exactly.
        var faceRadius: CGFloat { matchingPair ? radius*0.69 : radius }
    }
    let items: [Item]
    let scale: CGFloat
    static func bounds(_ wheels: [Wheel]) -> CGRect {
        wheels.reduce(CGRect.null) { box,w in
            let r = CGFloat(w.radius) + 1
            return box.union(CGRect(x:CGFloat(w.x)-r,y:CGFloat(w.y)-r,width:r*2,height:r*2))
        }
    }
    init(_ wheels: [Wheel], size: CGSize, jammed: Bool) {
        let box = Self.bounds(wheels)
        let xPad: CGFloat = jammed ? 2.15 : 0.6
        let yPad: CGFloat = jammed ? 1.25 : 0.6
        // Allow for the drop shadow only when a wheel is big enough to cast one.
        let maxScale = max(0,min((size.width-2*xPad)/box.width,(size.height-2*yPad)/box.height))
        let maxRadius = maxScale * CGFloat(wheels.map(\.radius).max() ?? 0)
        let shade = maxRadius >= 5 ? min(2.7,1.2+maxRadius*0.1) : 0.35
        let step = max(0,min(maxScale,(size.height-2*yPad-shade)/box.height))
        scale = step
        // Larger discs underneath keep both members of a compound gear visible.
        let order = wheels.sorted { a,b in
            if a.radius != b.radius { return a.radius > b.radius }
            return !a.front && b.front
        }
        var shafts = [Int:Int]()
        items = order.map { w in
            let center = CGPoint(x:size.width/2+(CGFloat(w.x)-box.midX)*step,
                                 y:(size.height-shade)/2+(CGFloat(w.y)-box.midY)*step)
            let underneath = shafts.updateValue(w.teeth,forKey:w.y*47+w.x)
            return Item(wheel:w,center:center,radius:CGFloat(w.radius)*step,stacked:underneath != nil,matchingPair:underneath == w.teeth)
        }
    }
}

struct Miniature: View {
    let book: Workshop
    let drive: Drive
    let time: Double
    var body: some View {
        Canvas { g,s in
            let layout = TrainLayout(book.wheels,size:s,jammed:!drive.jam.isEmpty)
            // Halve the tooth count as a set on small faces, so the teeth still mesh.
            let divisor = layout.scale >= 3.2 ? 1 : 2
            for item in layout.items {
                let w = item.wheel
                let pose = drive.pose(w,at:item.center,time:time)
                let jam = drive.jam.contains(w)
                let metal: Alloy = w == book.kit.motor ? .brass : w == book.kit.output ? .enamel : .part(w.teeth)
                let r = item.faceRadius
                let p = pose.center
                if item.stacked {
                    g.fill(circlePath(p,r+min(1,r*0.24)),with:.color(ink))
                }
                if r < 2.3 {
                    g.fill(circlePath(p,r),with:.color(jam ? rust : metal.shades[4]))
                    if r > 1 { g.fill(circlePath(p,0.45*r),with:.color(ink)) }
                } else {
                    let count = r < 5 ? min(8,max(6,w.teeth/divisor)) : max(6,w.teeth/divisor)
                    let blank = Blank(radius:r,teeth:w.teeth,compact:true,displayTeeth:count)
                    // Convert the resting phase to the displayed pitch, retaining actual angular travel.
                    let phase = drive.angle(w,0) * (Double(w.teeth)/Double(count) - 1)
                    blank.paint(&g,p,pose.angle+phase,metal,jam:jam)
                }
                if item.stacked && r > 2 {
                    g.stroke(circlePath(p,r*0.54),with:.color(jam ? rust : gold),lineWidth:min(1.3,r*0.2))
                }
            }
        }
    }
}
