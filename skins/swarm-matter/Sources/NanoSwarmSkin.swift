import DockMagicKit
import SwiftUI

struct NanoSwarmSkin: DockSkin {
    let id = "nano-swarm"
    let name = "Nano Swarm"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .white,
                   secondaryText: Color(white: 0.90), separator: Color(white: 0.73))
    }
    func background(_ c: SkinContext) -> some View {
        SwarmBar(c:c, grid:SwarmGrid(size:c.size, side:c.edge != .bottom, frames:c.tiles))
    }
}

private struct SwarmBar: View {
    let c: SkinContext
    let grid: SwarmGrid
    @Environment(\.accessibilityReduceMotion) var reduce
    var moving: Bool { !reduce && c.dockVisible && !c.isPreview }

    var body: some View {
        ZStack {
            Canvas { g,_ in
                grid.drawSheet(&g)
            }
            if moving {
                DMAnimation(c, fps:8) { time in
                    Canvas { g,_ in
                        grid.orient(&g)
                        let width = min(66,grid.length * 0.12)
                        let crest = (grid.length + 2 * width) * (time.truncatingRemainder(dividingBy:20) / 20) - width
                        for f in grid.facets {
                            let x = f.center.x - crest
                            guard abs(x) < width + 12 else { continue }
                            let phase = (x + 8 * sin(f.center.y * 0.095) + 4 * f.key) / max(1,width)
                            if abs(phase) < 1 {
                                f.clear(&g)
                                f.draw(&g, pose:.wave(phase))
                            }
                        }
                    }
                }
            }
            ForEach(grid.tiles.indices,id: \.self) { i in
                let pressed = c.pressedIndex == i
                let active = c.hoveredIndex == i || pressed
                let phase = active ? (c.isPreview && !pressed ? 0.79 : 1.0) : 0
                Rim(grid:grid,index:i,progress:phase,press:pressed ? 1 : 0)
                    .animation(moving ? .linear(duration:1) : nil, value:active)
                    .animation(moving ? .easeInOut(duration:0.2) : nil, value:pressed)
                    .zIndex(active ? 2 : 1)
            }
            Canvas { g,_ in
                if let r = c.addButton { socket(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { socket(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
                if let r = c.pinButton { socket(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
            }.zIndex(3)
        }
    }

    func socket(_ g: inout GraphicsContext, _ r: CGRect, _ hot: Bool, _ down: Bool) {
        let p = CGPoint(x:r.midX,y:r.midY)
        let rad = min(r.width,r.height)*0.49
        let outline = Path(ellipseIn:CGRect(x:p.x-rad,y:p.y-rad,width:rad*2,height:rad*2))
        g.fill(outline,with:.radialGradient(Gradient(colors:[
            Color(white:0.036),Color(white:0.055),Color.black.opacity(0.78)
        ]),center:p,startRadius:rad*0.52,endRadius:rad))
        let silver = Color(red:0.56,green:0.61,blue:0.74)
        let violet = Color(red:0.66,green:0.36,blue:1)
        g.stroke(outline, with:.linearGradient(Gradient(colors:[
            down ? violet : .black,hot ? violet : silver.opacity(0.34),down ? .black : (hot ? violet : silver)
        ]),startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.maxX,y:r.maxY)),lineWidth:hot ? 2 : 1.2)
    }
}

extension SwarmGrid {
    func drawSheet(_ g: inout GraphicsContext) {
        orient(&g)
        g.fill(restingHull,with:.linearGradient(Gradient(colors:[
            Color(red:0.065,green:0.072,blue:0.092), Color(white:0.016),
            Color(red:0.032,green:0.033,blue:0.049)
        ]),startPoint:.zero,endPoint:CGPoint(x:0,y:breadth)))
        trim(&g)
        for f in facets { f.draw(&g, pose:SwarmPose()) }
    }

    func drawRim(_ g: inout GraphicsContext, index: Int, progress: Double, press: Double) {
        orient(&g, lifted:true)
        let tile = tiles[index]
        let motion = max(progress, press)
        let active = facets.compactMap { source -> RaisedScale? in
            guard source.owner == index || source.neighbor == index else { return nil }
            let f = source.facing(index)
            let d = f.distance(in:tile)
            guard motion > 0.4 * d else { return nil }
            return RaisedScale(f, tile:tile, motion:motion, press:press)
        }
        // A solid growing plinth is exposed wherever the scales turn
        // edge-on. Its outer teeth follow the same center-out delay.
        let expanded = movingHull(tile,motion:motion,press:press)
        g.clip(to:expanded)
        var backing = g
        backing.clip(to:restingHull,options:.inverse)
        backing.fill(expanded,with:.color(Color(red:0.085,green:0.045,blue:0.15)))
        var bed = g
        bed.clip(to:restingHull)
        for item in active { item.scale.clear(&bed) }
        for item in active { item.castShadow(&bed) }
        for item in active { item.wall(&g) }
        for item in active { item.scale.draw(&g, pose:item.pose) }
        for item in active { item.upperCourse(&g) }
    }

    func orient(_ g: inout GraphicsContext, lifted: Bool = false) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
        g.clip(to:lifted ? hull : restingHull)
    }

    func trim(_ g: inout GraphicsContext) {
        g.stroke(restingHull,with:.color(Color(red:0.21,green:0.23,blue:0.30)),lineWidth:2.6)
    }
}

private struct Rim: View, Animatable {
    let grid: SwarmGrid
    let index: Int
    var progress, press: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { AnimatablePair(progress,press) }
        set { progress = newValue.first; press = newValue.second }
    }

    var body: some View {
        if progress > 0 || press > 0 {
            Canvas { g,_ in
                grid.drawRim(&g, index: index, progress: progress, press: press)
            }
        }
    }
}

extension Flake {
    func clear(_ g: inout GraphicsContext) {
        let path = home
        // A recessed second layer shows through the opening as the outer
        // scale rocks edge-on. The same seam remains visible under pressure.
        g.fill(path,with:.linearGradient(Gradient(colors:[
            Color(red:0.047,green:0.03,blue:0.093),
            Color(red:0.13,green:0.09,blue:0.24)
        ]),startPoint:a,endPoint:tip))
        g.stroke(path,with:.color(Color(white:0.018)),style:StrokeStyle(lineWidth:0.8,lineJoin:.round))
    }

    func draw(_ g: inout GraphicsContext, pose: SwarmPose) {
        let (p,q,r) = vertices(pose)
        let reverse = pose.angle > .pi / 2
        let face = polygon([p,q,r])
        let base = p.toward(q,0.5)
        let bright = (along ? (tip.y > a.y) : (tip.x > a.x))
        let glint = 0.17 * sin(pose.angle)
        let k = 0.24 + 0.39 * key + (bright ? 0.12 : 0) + glint
        let highlight = reverse ? Color(red:0.65 + 0.32*key,green:0.36 + 0.47*key,blue:1)
                                : Color(red:k*0.87,green:k*0.95,blue:k*1.1)
        let shadow = reverse ? Color(red:0.27 + key*0.19,green:0.026,blue:0.66 + key*0.32)
                             : Color(red:0.035 + key*0.075,green:0.042 + key*0.075,blue:0.075 + key*0.12)
        let edge = reverse ? Color(red:0.88,green:0.75,blue:1)
                           : Color(red:0.79,green:0.86,blue:1)
        let edgeDepth = sin(pose.angle) * (2.0 + key + 0.3 * pose.height)
        if edgeDepth > 0.05 {
            let dx = along ? edgeDepth : 0
            let dy = along ? 0 : edgeDepth
            let wing = reverse ? q : p
            let back = polygon([wing,r,r.offset(-dx,-dy),wing.offset(-dx,-dy)])
            g.fill(back,with:.linearGradient(Gradient(colors:[
                Color(red:0.16,green:0.025,blue:0.30),edge,Color(red:0.48,green:0.18,blue:0.89)
            ]),startPoint:wing,endPoint:r))
        }
        g.fill(face,with:.linearGradient(Gradient(colors:bright ? [highlight,shadow] : [shadow,highlight]),
                                         startPoint:base,endPoint:r))
        let ridge = base.toward(r,0.34 + 0.34 * key)
        g.fill(polygon([p,ridge,r]),with:.color(edge.opacity(0.09 + key * 0.17)))
        g.fill(polygon([q,ridge,r]),with:.color(.black.opacity(0.19)))
        let lip = polygon([p, q, q.toward(r,0.15),p.toward(r,0.06)])
        g.fill(lip,with:.color(edge.opacity((bright ? 0.54 : 0.19) + glint)))
        g.stroke(face,with:.color(.black.opacity(0.85)),style:StrokeStyle(lineWidth:0.75,lineJoin:.round))
    }
}

// Draw each layer across the whole rim before the next, so neighboring
// faces can cover one another without hiding a wall out of order.
struct RaisedScale {
    let scale: Flake
    let pose: SwarmPose
    let tilt: Double

    init(_ f: Flake, tile: CGRect, motion: Double, press: Double) {
        scale = f
        var step = SwarmPose.rim(motion,distance:f.distance(in:tile),press:press,key:f.key)
        tilt = f.innerBase ? 0 : f.standing(motion,tile:tile) * (1 - press)
        // Hold a few upper faces almost edge-on where the wave breaks.
        step.angle -= max(0,step.angle - 1.73) * tilt
        pose = step
    }

    func castShadow(_ g: inout GraphicsContext) {
        let f = scale
        guard pose.height > 0 else { return }
        let (a,b,c) = f.vertices(pose)
        let s = pose.height / 4
        let direction: Double = f.key < 0.5 ? -1 : 1
        let shadow = polygon([a,b,c].map { f.displace($0,out:2.5*s,slide:direction*5*s) })
        g.fill(shadow,with:.color(.black.opacity(0.83*s)))
        g.stroke(shadow,with:.color(.black.opacity(0.42*s)),style:StrokeStyle(lineWidth:2.5*s,lineJoin:.round))
    }

    func wall(_ g: inout GraphicsContext) {
        let f = scale
        guard f.innerBase, pose.height > 0 else { return }
        let (p,q,_) = f.vertices(pose)
        let z = f.wallDepth(pose)
        let footP = f.displace(p,out:-z)
        let footQ = f.displace(q,out:-z)
        let lip = p.toward(q,0.5)
        let foot = footP.toward(footQ,0.5)
        let k = f.key
        let bevel = polygon([p,q,footQ,footP])
        let colors = [Color(red:0.90,green:0.70,blue:1),
                      Color(red:0.80+0.17*k,green:0.44+0.27*k,blue:1),
                      Color(red:0.50,green:0.10,blue:0.97),
                      Color(red:0.048,green:0.005,blue:0.14)]
        g.fill(bevel,with:.linearGradient(Gradient(colors:colors),startPoint:lip,endPoint:foot))
        g.fill(polygon([p,p.toward(q,0.37),footQ,footP]),with:.color(.black.opacity(0.09 + 0.21*k)))
        g.stroke(bevel,with:.color(.black.opacity(0.74)),style:StrokeStyle(lineWidth:0.65,lineJoin:.round))
    }

    // Overlapping vanes unfold out of the outer course. Their hinges
    // travel with the scales below. The free corners tip up at the crest.
    func upperCourse(_ g: inout GraphicsContext) {
        let f = scale
        guard !f.innerBase, f.key > 0.24 else { return }
        let open = max(pose.height / 4,tilt * eased((pose.angle - 1.3)/1.3))
        guard open > 0.01 else { return }
        let (p,q,r) = f.vertices(pose)
        let mid = p.toward(q,0.5)
        let axis = mid.toward(r,0.67)
        let reach = max(0,f.depth - f.wallDepth(pose))
        let spread = (0.58 + 0.34 * f.key) * open
        let turn = tilt * 1.14
        let size = spread * cos(turn)
        let a = axis.toward(q,size)
        let b = axis.toward(p,size)
        let tip = f.displace(axis,out:-open * reach * 0.30,slide:open * (3.6 + 2.7*f.key))
        let z = min(reach * 0.52,1.1 + sin(turn) * 2.7) * open
        let liftA = f.displace(a,out:z,slide:0.75*open)
        let liftB = f.displace(b,out:z,slide:0.75*open)
        let dark = Color(red:0.095,green:0.014,blue:0.22)
        let light = Color(red:0.86,green:0.70,blue:1)
        let purple = Color(red:0.52,green:0.13,blue:0.98)
        let shade = polygon([a,b,tip].map { f.displace($0,out:-0.9*open,slide:1.6*open) })
        g.fill(shade,with:.color(.black.opacity(0.78)))
        g.stroke(shade,with:.color(.black.opacity(0.46)),style:StrokeStyle(lineWidth:1.2*open,lineJoin:.round))
        let edge = polygon([liftA,a,b,tip,liftB])
        g.fill(edge,with:.linearGradient(Gradient(colors:[light,purple,dark]),startPoint:liftA,endPoint:tip))
        g.stroke(edge,with:.color(.black.opacity(0.85)),style:StrokeStyle(lineWidth:0.7*open,lineJoin:.round))
        let crown = polygon([liftA,liftB,tip])
        g.fill(crown,with:.linearGradient(Gradient(colors:[light,purple,dark]),startPoint:liftA,endPoint:tip))
        g.fill(polygon([liftB,tip,liftA.toward(liftB,0.4)]),with:.color(.black.opacity(0.28)))
        g.stroke(crown,with:.color(.black.opacity(0.8)),style:StrokeStyle(lineWidth:0.64*open,lineJoin:.round))
    }
}
