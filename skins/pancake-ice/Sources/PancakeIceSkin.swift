import DockMagicKit
import SwiftUI

struct PancakeIceSkin: DockSkin {
    let id = "pancake-ice"
    let name = "Pancake Ice"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ice(0x071c36), secondaryText: ice(0x193953), separator: ice(0xb5e1e7))
    }
    func background(_ c: SkinContext) -> some View { Pack(c: c) }
}

private func ice(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

private struct Drift {
    var state: UInt64
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 40) / 16777216
    }
}

private struct Pack: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var moving: Bool { c.dockVisible && !reduced && !c.isPreview }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let side = c.edge != .bottom
                let box = CGRect(origin: .zero, size: size)
                g.fill(Path(box), with: .linearGradient(Gradient(colors: [ice(0x285363),ice(0x0a2939),ice(0x163f4c)]), startPoint: .zero, endPoint: side ? CGPoint(x:size.width,y:0) : CGPoint(x:0,y:size.height)))
            }
            let field = Slush(size: c.size, tiles: c.tiles, side: c.edge != .bottom)
            ForEach(field.groups.indices, id: \.self) { i in
                let active = c.hoveredIndex == i || c.pressedIndex == i
                let phase: CGFloat = active ? (c.isPreview || reduced ? 0.54 : 1) : 0
                Water(rafts: field.groups[i], tile: i < c.tiles.count ? c.tiles[i] : .zero,
                      active: active, phase: phase)
                    .frame(width: c.size.width, height: c.size.height)
                    .animation(moving ? .linear(duration: active ? 1.9 : 1.15) : nil, value: phase)
                    .id(moving)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let active = c.hoveredIndex == i || c.pressedIndex == i
                slab(c.tiles[i],i,active,c.pressedIndex == i,false)
            }
            if let r = c.addButton { slab(r,43,c.hoveredControl == .add,c.pressedControl == .add,true) }
            if let r = c.settingsButton { slab(r,52,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
            if let r = c.pinButton { slab(r,61,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
        }
        .frame(width:c.size.width,height:c.size.height)
    }

    func slab(_ r:CGRect,_ seed:Int,_ active:Bool,_ pressed:Bool,_ small:Bool) -> some View {
        let side = c.edge != .bottom
        let dx = min(small && !side ? 1.7 : (side && !small ? 2.6 : 2.9), r.minX, c.size.width-r.maxX)
        let dy = min(side ? 1.45 : (small ? 1.45 : 3.8),r.minY,c.size.height-r.maxY)
        let phase = active ? (c.isPreview || reduced ? 0.54 : 1.0) : 0.0
        return Floe(seed: seed, side: side, small: small, phase:phase, pressure:pressed ? 1 : 0)
            .frame(width:r.width+2*dx,height:r.height+2*dy)
            .position(x:r.midX,y:r.midY)
            .animation(moving ? .linear(duration: active ? 1.9 : 1.15) : nil,value:phase)
            .animation(moving ? .easeOut(duration: pressed ? 0.16 : 0.46) : nil,value:pressed)
            .id(moving ? 1 : 0)
    }
}

struct Swell {
    var phase: CGFloat
    var pressure: CGFloat
    var drop: CGFloat { 4.15 * depth }
    var depth: CGFloat {
        let t = min(1,phase*3.4)
        let down = t*t*(3-2*t)
        let bob = 0.73 + 0.27*cos(max(0,phase-0.38)*8.5)
        return down*bob + pressure*0.37
    }
}

private struct Floe: View, Animatable {
    let seed:Int
    let side,small:Bool

    var phase,pressure:CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(phase,pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,s in
            let box = CGRect(origin:.zero,size:s)
            let swell = Swell(phase:phase,pressure:pressure)
            let d = swell.depth
            let unit = min(1.45,min(s.width,s.height)/48)
            let scale = small ? unit*0.8 : unit
            let wide = !side && !small && s.width > 1.4*s.height
            let sink = d * scale
            let compact = !small && min(s.width,s.height) < 47
            let rise = (small ? 1.1 : 2.05)*scale
            let drop = swell.drop * scale * (compact ? 0.79 : 1)
            let inset: CGFloat = small ? 2.55 : (compact ? 2.95 : 3.95)
            let xInset: CGFloat = wide ? 0.66 : (compact ? 1.95 : 2.75)
            let left = xInset + sink*(wide ? 0.1 : (compact ? 0.45 : 0.85))
            let y = max(0.9*scale,inset-rise) + drop
            let bottom = min(box.height-0.9*scale,box.height-inset-rise+drop)
            let rect = CGRect(x:left,y:y,width:s.width-2*left,height:bottom-y)
            let radius = min(rect.width*0.46,rect.height*0.46,(side ? 18 : (wide ? 12.5 : 18))*scale + sink*2)
            guard radius > 0 else { return }
            var rng = Drift(state:UInt64(seed+37))
            var edges:[CGPoint] = []
            var normals:[CGVector] = []
            var widths:[CGFloat] = []
            var rough:[CGFloat] = []
            let a = rect.width/2-radius
            let b = rect.height/2-radius
            // Sample straight runs and quarter circles at the same physical pitch.
            for q in 0..<4 {
                let start = CGFloat(q)*CGFloat.pi/2
                let length = q%2 == 0 ? 2*b : 2*a
                let total = length + radius * .pi/2
                let count = max(3,Int(((q%2 == 0 ? s.height : s.width)-7*scale)/(2.85*scale)))
                var u:CGFloat = 0
                for index in 0..<count {
                    u = (CGFloat(index)+0.4*rng.next())*total/CGFloat(count)
                    let theta = start + max(0,u-length)/radius
                    let nx = cos(theta), ny = sin(theta)
                    let rem = max(0,length-u)
                    let x = rect.midX + (q==0 || q==3 ? a : -a) + sin(start)*rem
                    let y = rect.midY + (q<2 ? b : -b) - cos(start)*rem
                    let fade = wide ? max(0,min(1,(abs(nx)-0.22)*1.6)) : 0
                    let crest = 0.5+0.5*sin((x+y)*0.26+CGFloat(seed))
                    let w = (side ? 3.8 : 2.65) + 2.65*crest + 1.75*rng.next()
                    let jitter = (rng.next()-0.5)*(1.5-0.77*fade)*scale
                    edges.append(CGPoint(x:x+nx*(radius+jitter),y:y+ny*(radius+jitter)))
                    normals.append(CGVector(dx:nx,dy:ny))
                    let limit: CGFloat = small ? 3.9 : (compact ? 3.05 : (side ? 6.45 : 4.75))
                    let clearance: CGFloat = sink * max(0, -ny) * (compact ? 2.25 : (side ? 1.95 : 1.2))
                    let room: CGFloat = max(1, limit + 1.1 * (rough.last ?? 0.4) - clearance)
                    let crestWidth = min(w,room)
                    // Narrow, faceted frost at the label ends, thickening into the shoulders.
                    let endWidth = min(2.35, (1.56 + 0.8*crest)*scale)
                    let shoulder = abs(ny)*scale*(1.5 + 0.65*d)
                    widths.append((1-fade)*crestWidth*scale + fade*(endWidth+shoulder))
                    rough.append(rng.next())

                }
            }
            func point(_ i:Int,_ depth:CGFloat) -> CGPoint {
                let n = normals[i]
                return CGPoint(x:edges[i].x-n.dx*widths[i]*depth,y:edges[i].y-n.dy*widths[i]*depth)
            }
            func outline(_ t:CGFloat,_ drop:CGFloat = 0) -> Path {
                var path = Path()
                path.addLines(edges.indices.map { i in
                    let p = point(i,t)
                    return CGPoint(x:p.x,y:p.y+drop)
                })
                path.closeSubpath()
                return path
            }
            if d > 0 {
                g.stroke(outline(0),with:.color(ice(0x001924).opacity(min(1,d))),lineWidth:2*scale)
            }
            let foot = min(max(0,s.height-rect.maxY-0.8*scale),max(0,3.1-2.9*d)*scale)
            g.fill(outline(0,foot),with:.color(ice(0x427f99)))
            g.fill(outline(0,foot*0.64),with:.color(ice(0x88cbda)))
            let top = outline(0)
            g.fill(top,with:.linearGradient(Gradient(colors:[ice(0xffffff),ice(0xbee2ed),ice(0x91c2d6)]),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
            g.fill(outline(1),with:.color(ice(0xe6f4fa)))
            func band(_ outer:[CGFloat],_ inner:[CGFloat],_ color:Color) {
                var strip = Path()
                strip.addLines(edges.indices.map { point($0,outer[$0]) })
                strip.closeSubpath()
                strip.addLines(edges.indices.map { point($0,inner[$0]) })
                strip.closeSubpath()
                g.fill(strip,with:.color(color),style:FillStyle(eoFill:true))
            }
            let zero = edges.map { _ in CGFloat.zero }
            band(zero,rough.map{0.81+0.26*$0},ice(0x508ca9).opacity(0.8))
            band(zero,rough.map{0.57+0.28*$0},ice(0xb7dfef))
            band(rough.map{0.15*$0},rough.map{0.33+0.41*$0},.white)
            for i in edges.indices where rough[i] > 0.4 {
                let j = (i+1)%edges.count
                let k = (j+1)%edges.count
                var cap = Path()
                cap.addLines([point(i,0.2),point(j,0.07),point(k,0.65),point(j,0.98)])
                g.fill(cap,with:.color(rough[i]>0.69 ? .white : ice(0xa7cfdf)))
            }
            if wide {
                // Shade individual ridges along the thin end walls.
                for i in edges.indices where abs(normals[i].dx) > 0.85 {
                    let j = (i+1)%edges.count
                    var facet = Path()
                    facet.addLines([point(i,0.35),point(j,0.56),point(j,0.91),point(i,1)])
                    g.fill(facet,with:.color(ice(0x347392).opacity(0.32+0.48*rough[i])))
                }
            }
            if d > 0 {
                // Water climbs in lobes. Keep the middle of long ends clear for labels.
                let lap = edges.indices.map { i -> CGFloat in
                    let p = edges[i]
                    let n = normals[i]
                    let along = p.x + p.y + 0.36*(p.x-p.y)
                    let tide = sin(along*0.145 - phase*10 + n.dy*2)
                    let crest = 0.5 + 0.5*cos(along*0.28 + phase*7)
                    let reach = 1.04 + 0.75*tide + 0.42*crest + rough[i]*0.1
                    let cap: CGFloat = small || compact ? 1.03 : (side ? 1.18 : 1.48)
                    return min(wide && abs(n.dx) > 0.8 ? 1 : cap,d*reach)
                }
                band(zero,lap,ice(0x00889b).opacity(0.81))
                band(zero,lap.map{$0*0.48},ice(0x003144).opacity(0.81))
                band(lap.map{$0*0.69},lap,ice(0x58e2e3).opacity(0.72))
            }
        }
    }
}

struct Wake {
    let tile: CGRect
    let phase: CGFloat

    func radius(_ index: Int) -> CGFloat {
        // Leave the first half of the swell in the narrow visible channels.
        let t = min(1,max(0,phase))
        return 9*t + 16*t*t - CGFloat(index)*3.5
    }

    func bounds(_ index: Int) -> CGRect {
        let travel = radius(index)
        return tile.insetBy(dx:1.6-travel,dy:2.3-travel)
    }

    func strength(_ index: Int) -> CGFloat {
        let r = radius(index)
        return max(0,min(1,r/1.6,(18-r)/9))
    }

    func corner(_ index: Int) -> CGFloat {
        let b = bounds(index)
        return min(b.width/2,b.height/2,min(tile.height,tile.width)*0.35+radius(index))
    }

    func offset(_ p: CGPoint) -> CGSize {
        let u = (p.x-tile.midX)/max(1,tile.width/2)
        let v = (p.y-tile.midY)/max(1,tile.height/2)
        let distance = max(abs(p.x-tile.midX)-tile.width/2,abs(p.y-tile.midY)-tile.height/2)
        let front = min(18,radius(0))
        let drift = 1.7*sin(p.x*0.33+p.y*0.19) + 1.1*cos(p.y*0.51-p.x*0.24)
        let weight = max(0,min(1,(front-distance+drift)/7))
        let travel = weight * min(13,front)
        let length = max(0.1,hypot(u,v))
        return CGSize(width: travel*u/length, height: travel*v/length)
    }
}

private struct Raft {
    let origin: CGPoint
    let angle: CGFloat
    let span: CGFloat
    let seed: UInt64
}

private struct Slush {
    var groups: [[Raft]]
    init(size: CGSize, tiles: [CGRect], side: Bool) {
        groups = Array(repeating: [], count: tiles.count+1)
        var rng = Drift(state: 8293)
        for _ in 0..<Int(size.width*size.height/44) {
            let p = CGPoint(x:rng.next()*size.width,y:rng.next()*size.height)
            var owner = tiles.count
            var nearest: CGFloat = 19
            for (i,r) in tiles.enumerated() {
                let gap = max(abs(p.x-r.midX)-r.width/2,abs(p.y-r.midY)-r.height/2)
                if gap < nearest {
                    nearest = gap
                    owner = i
                }
            }
            if nearest < -9 { continue }
            let a = (side ? CGFloat.pi/2 : 0) + rng.next()*1.4-0.7
            let span = 3+10*rng.next()
            groups[owner].append(Raft(origin:p,angle:a,span:span,seed:rng.state))
        }
    }
}

private struct Water: View, Animatable {
    let rafts: [Raft]
    let tile: CGRect
    let active: Bool
    var phase: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let wake = Wake(tile:tile,phase:phase)
            if phase > 0 {
                // Overlapping pools feather into the water at different distances.
                let horizontal = tile.width >= tile.height
                let short = min(tile.width,tile.height)
                let span = max(tile.width,tile.height)-short
                let count = max(1,Int(ceil(span/15)))
                let wash = min(1,phase*2.5)
                let gradient = Gradient(stops: [
                    .init(color:ice(0x021822).opacity(0.74*wash),location:0),
                    .init(color:ice(0x041e2c).opacity(0.52*wash),location:0.61),
                    .init(color:ice(0x092936).opacity(0),location:1)
                ])
                for i in 0...count {
                    let shift = span*(CGFloat(i)/CGFloat(count)-0.5)
                    let jitter = 2.5*sin(CGFloat(i)*4.2+tile.midX*0.25+phase*2)
                    let x = tile.midX + (horizontal ? shift : jitter)
                    let y = tile.midY + (horizontal ? jitter : shift)
                    let radius = short/2 + wash*(10+3*cos(CGFloat(i)*2.7))
                    let center = CGPoint(x:x,y:y)
                    let pool = CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2)
                    g.fill(Path(ellipseIn:pool),with:.radialGradient(gradient,center:center,startRadius:0,endRadius:radius))
                }
            }
            for raft in rafts {
                var local = g
                let shift = phase > 0 ? wake.offset(raft.origin) : .zero
                local.translateBy(x:raft.origin.x+shift.width,y:raft.origin.y+shift.height)
                local.rotate(by:.radians(raft.angle))
                var rng = Drift(state:raft.seed)
                for j in 0..<9 {
                    let w = j == 0 ? raft.span : 0.5+2*rng.next()
                    let h = j == 0 ? raft.span*0.38 : w*0.67
                    let u = j == 0 ? 0 : (rng.next()-0.5)*raft.span*1.6
                    let v = j == 0 ? 0 : (rng.next()-0.5)*7
                    var p = Path()
                    p.move(to:CGPoint(x:u-w/2,y:v))
                    p.addLine(to:CGPoint(x:u-w*0.16,y:v-h*0.55))
                    p.addLine(to:CGPoint(x:u+w*0.5,y:v-h*0.1))
                    p.addLine(to:CGPoint(x:u+w*0.25,y:v+h*0.45))
                    p.closeSubpath()
                    local.fill(p,with:.color(ice(0xb4e3ec).opacity(j == 0 ? 0.12 : 0.16+0.5*rng.next())))
                }
            }
            guard active && phase > 0 else { return }
            // Each front shares the slab centre. The neighbouring ice masks the wave.
            for j in 0..<3 {
                let alpha = wake.strength(j)
                guard alpha > 0 else { continue }
                let path = Path(roundedRect:wake.bounds(j),cornerRadius:wake.corner(j))
                let breaks: [CGFloat] = [16,6,9,4,23,9,12,10]
                let shift = 13*CGFloat(j) + 5*phase
                let shadow = StrokeStyle(lineWidth:2.45,lineCap:.round,dash:breaks,dashPhase:shift)
                let light = StrokeStyle(lineWidth:1.35,lineCap:.round,dash:breaks,dashPhase:shift)
                g.stroke(path,with:.color(ice(0x087588).opacity(0.85*alpha)),style:shadow)
                g.stroke(path,with:.color(ice(0xa7f2f5).opacity(0.94*alpha)),style:light)
            }
        }
    }
}
