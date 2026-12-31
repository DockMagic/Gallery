import SwiftUI
import DockMagicKit

struct Reach {
    var start: CGFloat
    var end: CGFloat
    static let all = Reach(start:0,end:1)
    func contains(_ f: CGFloat) -> Bool { start <= f && f <= end }

    func subtracting(_ pools: [Reach]) -> [Reach] {
        var startOfGap = start
        var result = [Reach]()
        for pool in pools where pool.end > startOfGap && pool.start < end {
            if pool.start > startOfGap { result.append(Reach(start:startOfGap,end:pool.start)) }
            startOfGap = max(startOfGap,pool.end)
        }
        if startOfGap < end { result.append(Reach(start:startOfGap,end:end)) }
        return result
    }

    static func merge(_ pieces: [Reach]) -> [Reach] {
        var result = [Reach]()
        for p in pieces.sorted(by:{ $0.start < $1.start }) where p.end > p.start {
            if let last = result.last, last.end >= p.start - 0.00001 {
                result[result.count-1].end = max(last.end,p.end)
            } else { result.append(p) }
        }
        return result
    }
}

struct Stain {
    let extent: Reach
    let strength: CGFloat
}

struct WaterState {
    var pools = [Reach]()
    var stains = [Stain]()
    var branches = [CGFloat]()
    static func full(_ count: Int) -> WaterState {
        WaterState(pools:[.all],stains:[Stain(extent:.all,strength:1)],
                   branches:Array(repeating:1,count:count))
    }
}

struct Soak {
    var initial = WaterState()
    var filling = false
    var began = Date.distantPast
    static let circuit = 1.2
    static let seep = 0.2
    static let retreat = 3.6
    static let fade = 0.7
    var duration: Double { filling ? Self.circuit+Self.seep : Self.retreat+Self.fade }

    func state(at date: Date, track: WaterTrack, seed: Int) -> WaterState {
        let elapsed = max(0,date.timeIntervalSince(began))
        let joints = track.joints
        if elapsed >= duration { return filling ? .full(joints.count) : WaterState() }
        if elapsed == 0 { return initial }
        var result = WaterState()
        if filling {
            let t = min(1,elapsed/Self.circuit)
            let run = 0.5*t*(1.30-0.30*t)
            result.pools = Reach.merge(initial.pools + [Reach(start:0,end:run),Reach(start:1-run,end:1)])
            result.stains = result.pools.map { Stain(extent:$0,strength:1) }
            result.branches = joints.enumerated().map { i,joint in
                let old = initial.branches.indices.contains(i) ? initial.branches[i] : 0
                let arrival = initial.pools.contains { $0.contains(joint.at) } ? 0 : joint.arrival
                return max(old,min(1,(elapsed-arrival)/Self.seep))
            }
        } else {
            let t = elapsed/Self.retreat
            let n = max(5,Int(track.length/29))
            var q = Quarry(seed:UInt64(seed)+927)
            var a: CGFloat = 0
            for k in 1...n {
                let b = (CGFloat(k) + (k == n ? 0 : 0.33*q.signed())) / CGFloat(n)
                let onset = 0.58*q.unit()
                let life = 0.31+0.11*q.unit()
                let retreat = min(1,max(0,(t-onset)/life))
                let center = 0.5+0.3*q.signed()
                // Each stain retains the shape of its pool until
                // both water fronts have retreated to the last low point.
                let strength = min(1,max(0,1-(t-onset-life)*Self.retreat/Self.fade))
                for old in initial.pools {
                    let l = max(a,old.start), r = min(b,old.end)
                    guard r > l else { continue }
                    if strength > 0 {
                        result.stains.append(Stain(extent:Reach(start:l,end:r),strength:strength))
                    }
                    if retreat < 1 {
                        result.pools.append(Reach(start:l+(r-l)*center*retreat,end:r-(r-l)*(1-center)*retreat))
                    }
                }
                a = b
            }
            result.pools = Reach.merge(result.pools)
            result.branches = joints.enumerated().map { i,joint in
                guard initial.branches.indices.contains(i) else { return 0 }
                let depth = result.pools.reduce(CGFloat(0)) { best,p in
                    let l = p.start == 0 ? 1 : joint.at-p.start
                    let r = p.end == 1 ? 1 : p.end-joint.at
                    return max(best,min(l,r))
                }
                return min(initial.branches[i],depth*track.length/4)
            }
        }
        // Re-entering during evaporation must not erase residual dampness.
        if elapsed < Self.fade {
            for mark in initial.stains {
                let alpha = mark.strength - elapsed/Self.fade
                if alpha > 0 {
                    let covered = filling ? result.pools : initial.pools
                    for rest in mark.extent.subtracting(covered) {
                        result.stains.append(Stain(extent:rest,strength:alpha))
                    }
                }
            }
        }
        return result
    }
}

// The joint extends partway up the bevel. Its edge follows the very same
// vertices used to cut the stone. The flat face always remains above water.
extension Stone {
    var waterline: Path {
        polygon(zip(foot,face).map { $0.toward($1,flag ? 0.39 : 0.56) })
    }

    func protectedCenter(side: Bool) -> Path {
        var area = Path()
        if flag {
            let horizontal = !side
            let inside = box.insetBy(dx:horizontal ? 2.45 : 3.2,dy:horizontal ? 5 : 3.2)
            area.addRoundedRect(in:inside,cornerSize:CGSize(width:6,height:6))
            if reserve > 0 {
                area.addEllipse(in:CGRect(x:box.midX-reserve,y:box.midY-reserve,width:reserve*2,height:reserve*2))
            }
        }
        return area
    }
}

struct CrossJoint {
    let at: CGFloat
    let mouth: CGPoint
    let tip: CGPoint
    var arrival: CGFloat {
        // Inverse of the main stream's distance curve.
        let distance = min(at,1-at)
        return Soak.circuit*(1.3-sqrt(max(0,1.69-2.4*distance)))/0.6
    }

    func path(_ amount: CGFloat) -> Path {
        guard amount > 0 else { return Path() }
        let end = mouth.toward(tip,amount)
        let width = 1.95*min(1,amount*4)/max(1,mouth.distance(tip))
        let dx = (mouth.y-tip.y)*width, dy = (tip.x-mouth.x)*width
        var p = Path()
        p.move(to:CGPoint(x:mouth.x+dx,y:mouth.y+dy))
        p.addLine(to:CGPoint(x:end.x+dx*0.34,y:end.y+dy*0.34))
        p.addQuadCurve(to:CGPoint(x:end.x-dx*0.34,y:end.y-dy*0.34),control:end.toward(mouth,-0.11))
        p.addLine(to:CGPoint(x:mouth.x-dx,y:mouth.y-dy))
        p.closeSubpath()
        return p
    }
}

struct WaterTrack {
    struct Sample {
        let at: CGPoint
        let normal: CGPoint
        func offset(_ d: CGFloat) -> CGPoint {
            CGPoint(x:at.x+normal.x*d,y:at.y+normal.y*d)
        }
    }
    let length: CGFloat
    let points: [Sample]
    let joints: [CrossJoint]
    let bed, faces, shoulders, centers, rims, glints: Path

    init(_ stone: Stone, side: Bool, banks: [Stone], size: CGSize) {
        let r = stone.box
        let source = side ? CGPoint(x:r.midX,y:r.minY) : CGPoint(x:r.minX,y:r.midY)
        let foot = stone.foot
        let first = foot.indices.min { foot[$0].distance(source) < foot[$1].distance(source) } ?? 0
        let loop = (0...foot.count).map { foot[(first+$0)%foot.count] }
        var distances: [CGFloat] = [0]
        for i in 1..<loop.count {
            distances.append(distances[i-1]+loop[i-1].distance(loop[i]))
        }
        let total = max(1,distances.last ?? 1)
        length = total
        let count = max(12,Int(total/1.15))
        var samples = [CGPoint]()
        var j = 1
        for i in 0..<count {
            let d = total * CGFloat(i)/CGFloat(count)
            while j < loop.count-1 && distances[j] < d { j += 1 }
            let f = (d-distances[j-1])/max(0.001,distances[j]-distances[j-1])
            samples.append(loop[j-1].toward(loop[j],f))
        }
        var track = [Sample]()
        for i in 0...count {
            let a = samples[(i+count-2)%count], b = samples[(i+2)%count]
            let len = max(0.01,a.distance(b))
            let normal = CGPoint(x:(b.y-a.y)/len,y:(a.x-b.x)/len)
            track.append(Sample(at:samples[i%count],normal:normal))
        }
        points = track

        let local = banks.filter { $0.box.intersects(r.insetBy(dx:-16,dy:-16)) }
        let bounds = CGRect(origin:.zero,size:size).insetBy(dx:2.65,dy:2.65)
        bed = Path(roundedRect:bounds,cornerRadius:6)
        var solid = Path(), safe = Path(), outlines = Path()
        for s in local {
            let line = s.waterline
            solid.addPath(polygon(s.face))
            outlines.addPath(line)
            safe.addPath(s.protectedCenter(side:side))
        }
        faces = solid
        shoulders = outlines
        centers = safe
        rims = outlines.strokedPath(StrokeStyle(lineWidth:5.2,lineJoin:.round))

        // Find adjacent pairs in the two flanking courses. Follow the cant
        // of each shared seam from its mouth towards the outside of the bar.
        var branches = [CrossJoint]()
        var q = Quarry(seed:UInt64(abs(r.midX*31+r.midY*13)))
        for low in [true,false] {
            let row = local.filter { s in
                let b = s.box
                if s.flag { return false }
                if side { return low ? b.midX < r.minX : b.midX > r.maxX }
                return low ? b.midY < r.minY : b.midY > r.maxY
            }.sorted { side ? $0.box.midY < $1.box.midY : $0.box.midX < $1.box.midX }
            for (left,right) in zip(row,row.dropFirst()) {
                let a = left.box, b = right.box
                let u = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
                guard u > (side ? r.minY : r.minX), u < (side ? r.maxY : r.maxX) else { continue }
                let v = side ? (a.midX+b.midX)/2 : (a.midY+b.midY)/2
                let edge = side ? (low ? r.minX : r.maxX) : (low ? r.minY : r.maxY)
                let room = low ? edge-2.85 : (side ? size.width : size.height)-edge-2.85
                let reach = min(room,5+3*q.unit())
                guard reach > 1 else { continue }
                func seam(_ depth: CGFloat) -> CGPoint {
                    let z = edge+(low ? -depth : depth)
                    let shear = min(4,max(-4,z-v))*0.43*sin(u*0.159)
                    return side ? CGPoint(x:z,y:u+shear) : CGPoint(x:u+shear,y:z)
                }
                let mouth = seam(0)
                guard let index = samples.indices.min(by:{ samples[$0].distance(mouth) < samples[$1].distance(mouth) }) else { continue }
                branches.append(CrossJoint(at:CGFloat(index)/CGFloat(count),mouth:mouth,tip:seam(reach)))
            }
        }
        joints = branches

        var sky = Path()
        var cursor = Int(2+q.unit()*8)
        while cursor < count {
            let n = Int(4+q.unit()*8)
            let shift = 0.6+1.05*q.unit()
            let width = 1.15+1.03*q.unit()
            var upper = [CGPoint](), lower = [CGPoint]()
            for k in 0...n {
                let p = track[(cursor+k)%count]
                let t = CGFloat(k)/CGFloat(n)
                let half = width*sqrt(t*(1-t))
                upper.append(p.offset(shift+half))
                lower.append(p.offset(shift-half))
            }
            sky.addPath(polygon(upper+lower.reversed()))
            cursor += n+Int(9+q.unit()*19)
        }
        glints = sky
    }

    // These broad sweeps control arrival time only. The banks cut the
    // visible shape of the pool and the width of each cross-joint.
    func sweep(_ span: Reach, reach: CGFloat) -> Path {
        let count = points.count-1
        let lo = span.start*CGFloat(count), hi = span.end*CGFloat(count)
        guard hi-lo > 0.05 else { return Path() }
        var inner = [CGPoint](), outer = [CGPoint]()
        for i in Int(lo)...min(count,Int(hi.rounded(.up))) {
            let x = max(lo,min(hi,CGFloat(i)))
            let k = min(count-1,Int(x)), f = x-CGFloat(k)
            let a = points[k], b = points[k+1]
            let front = min(lo == 0 ? 1 : (x-lo)/1.7,hi == CGFloat(count) ? 1 : (hi-x)/1.7)
            let extent = reach*sqrt(min(1,max(0,front)))
            inner.append(a.offset(-extent).toward(b.offset(-extent),f))
            outer.append(a.offset(extent).toward(b.offset(extent),f))
        }
        return polygon(inner+outer.reversed())
    }

    func waterArea(_ state: WaterState) -> Path {
        var area = Path()
        for p in state.pools { area.addPath(sweep(p,reach:4.2)) }
        for (j,amount) in zip(joints,state.branches) {
            area.addPath(j.path(amount))
        }
        return area
    }

    func draw(_ g: inout GraphicsContext, _ state: WaterState, pressed: Bool) {
        g.clip(to:bed)
        // The inner 2.6 points of each wetted bank darken independently.
        var damp = g
        damp.clip(to:shoulders)
        damp.clip(to:centers,options:.inverse)
        damp.clip(to:rims)
        let stain = sand(pressed ? 0x2D3028 : 0x443E30)
        var soaked = Path()
        for mark in state.stains {
            let patch = sweep(mark.extent,reach:6.8)
            if mark.strength >= 1 {
                soaked.addPath(patch)
            } else {
                damp.fill(patch,with:.color(stain.opacity(mark.strength*0.50)))
            }
        }
        damp.fill(soaked,with:.color(stain.opacity(pressed ? 0.61 : 0.5)))
        guard !state.pools.isEmpty else { return }
        var water = g
        water.clip(to:faces,options:.inverse)
        water.clip(to:shoulders,options:.inverse)
        water.clip(to:waterArea(state))
        water.fill(bed,with:.color(sand(pressed ? 0x387598 : 0x76B8DB).opacity(pressed ? 0.7 : 0.68)))
        water.fill(glints,with:.color(sand(0xE3F4FB).opacity(pressed ? 0.96 : 0.89)))
        if pressed {
            water.stroke(glints,with:.color(sand(0xD8EFFF).opacity(0.66)),lineWidth:1.05)
        }
    }
}

struct Joint: View {
    let c: SkinContext
    let stone: Stone
    let index: Int
    let banks: [Stone]
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var flow = Soak()
    @State private var moving = false
    @State private var track: WaterTrack?
    private var pressed: Bool { c.pressedIndex == index }
    private var inside: Bool { pressed || c.hoveredIndex == index }
    private func makeTrack() -> WaterTrack {
        WaterTrack(stone,side:c.edge != .bottom,banks:banks,size:c.size)
    }

    var body: some View {
        ZStack {
            Color.clear
            if c.isPreview || reduced {
                if inside {
                    let outline = makeTrack()
                    let sample = Soak(filling:true,began:Date(timeIntervalSinceReferenceDate:0))
                    let frame = sample.state(at:Date(timeIntervalSinceReferenceDate:0.66),track:outline,seed:index)
                    layer(outline,c.isPreview ? frame : .full(outline.joints.count))
                }
            } else if c.dockVisible, let track {
                if moving {
                    DMAnimation(c,fps:30) { _ in
                        layer(track,flow.state(at:Date(),track:track,seed:index))
                    }
                } else if flow.filling { layer(track,.full(track.joints.count)) }
            }
        }
        .task(id: [inside,c.dockVisible,reduced,c.isPreview]) {
            guard c.dockVisible, !reduced, !c.isPreview else {
                moving = false
                flow = Soak()
                track = nil
                return
            }
            guard inside || flow.filling else { return }
            let outline = track ?? makeTrack()
            let now = Date()
            let old = flow.state(at:now,track:outline,seed:index)
            let next = Soak(initial:old,filling:inside,began:now)
            flow = next
            track = outline
            moving = true
            do { try await Task.sleep(for:.seconds(next.duration)) }
            catch { return }
            if !Task.isCancelled {
                moving = false
                if !inside { track = nil }
            }
        }
    }

    func layer(_ outline: WaterTrack,_ state: WaterState) -> some View {
        let area = stone.box.insetBy(dx:-15,dy:-15)
        return Canvas { g,_ in
            g.translateBy(x:-area.minX,y:-area.minY)
            outline.draw(&g,state,pressed:pressed)
        }
        .frame(width:area.width,height:area.height)
        .position(x:area.midX,y:area.midY)
    }
}
