import DockMagicKit
import SwiftUI

struct CharredCedarSkin: DockSkin {
    let id = "charred-cedar"
    let name = "Charred Cedar"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.055), text: Color(white: 0.96),
                   secondaryText: Color(white: 0.81), separator: .white.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Cedar(c: c) }
}

struct Grain {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
}

func line(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points) }
}

struct Bark {
    let length, width: CGFloat
    var contour = Path()
    var cuts = [[CGPoint]]()
    var scales: [(Path, Path, CGFloat)] = []
    var seams: [(Path, CGPoint, CGFloat)] = []
    init(_ length: CGFloat, _ width: CGFloat) {
        self.length = length
        self.width = width
        var rng = Grain(seed: 233)
        let n = max(3, Int((width / 6.8).rounded()))
        let h = width / CGFloat(n)
        var ends = [CGPoint]()
        for side in 0...1 {
            var cut = [CGPoint]()
            for i in 0...n {
                let x = i % 3 == 0 ? 4.6 + rng.next()*1.4 : rng.next()*1.8
                cut.append(CGPoint(x: side == 0 ? x : length-x, y: CGFloat(side == 0 ? i : n-i)*h))
            }
            cuts.append(cut)
            ends += cut
        }
        contour = line(ends)
        contour.closeSubpath()
        // Adjacent strips share a fractured ridge. Cross splits stop at that ridge.
        var previous = [CGPoint]()
        for row in 0...n {
            var ridge = [CGPoint]()
            var x: CGFloat = -18
            while x < length + 28 {
                let inset = row == 1 ? -1.6 : (row == n-1 ? 1.6 : 0)
                let y = (CGFloat(row) + (rng.next()-0.5)*0.62)*h + inset
                ridge.append(CGPoint(x:x,y:y))
                x += h*(0.48 + rng.next()*0.82)
            }
            defer { previous = ridge }
            if row == 0 { continue }
            var a = 0, b = 0
            var joint: CGPoint?
            while a+1 < previous.count && b+1 < ridge.count {
                let end = previous[a].x + h*(0.64 + rng.next()*1.45)
                var u = a+1, v = b+1
                while u+1 < previous.count && previous[u].x < end-2 { u += 1 }
                while v+1 < ridge.count && ridge[v].x < previous[u].x-h*(rng.next()*1.45-0.18) { v += 1 }
                let top = Array(previous[a...u])
                let low = Array(ridge[b...v])
                let mid = CGPoint(x:(top[0].x+low[0].x)/2, y:(top[0].y+low[0].y)/2)
                let bend = joint ?? CGPoint(x:mid.x+(rng.next()-0.5)*3, y:mid.y)
                let next = CGPoint(x:(previous[u].x+ridge[v].x)/2+(rng.next()-0.5)*3,
                                   y:(previous[u].y+ridge[v].y)/2)
                var plate = line(top+[next]+low.reversed()+[bend])
                plate.closeSubpath()
                joint = next
                scales.append((plate,line([bend]+top),rng.next()))
                seams.append((line([low[0],bend]+top),mid,rng.next()))
                a = u
                b = v
            }
        }
    }
    func draw(_ g: inout GraphicsContext) {
        g.fill(contour, with:.color(.black))
        for (p,lip,t) in scales {
            let r = p.boundingRect
            let silver = Color(white:0.33+0.32*t)
            g.fill(p,with:.linearGradient(Gradient(colors:[silver,Color(white:0.09+t*0.12),.black]),
                  startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
            var flake = g
            flake.clip(to:p)
            flake.stroke(lip,with:.color(.white.opacity(0.39*t+0.12)),lineWidth:2.6)
            let split = line([CGPoint(x:r.minX,y:r.midY),CGPoint(x:r.midX,y:r.midY+1.4*t),CGPoint(x:r.maxX,y:r.midY-1)])
            flake.stroke(split,with:.color(.black.opacity(0.56)),lineWidth:0.65)
            g.stroke(p,with:.color(.black),lineWidth:1.05)
        }
        for (index,cut) in cuts.enumerated() {
            let inward: CGFloat = index == 0 ? 1 : -1
            let inner = cut.map { CGPoint(x:$0.x+inward*3.9,y:$0.y) }
            let face = line(cut + inner.reversed())
            var end = g
            end.clip(to:face)
            end.fill(face,with:.color(Color(red:0.68,green:0.62,blue:0.55)))
            for k in 0..<3 {
                let curve = cut.map { CGPoint(x:$0.x+inward*(0.55+CGFloat(k)*1.25+0.55*sin($0.y/7)),y:$0.y) }
                end.stroke(line(curve),with:.color(.black.opacity(0.54)),lineWidth:0.65)
            }
            for pt in cut {
                end.stroke(line([pt,CGPoint(x:pt.x+inward*5,y:pt.y+1)]),with:.color(.black),lineWidth:1)
            }
        }
    }
}

enum Embers {
    static let rise = 0.68
    static let delay = 0.16
    static let cooling = 1.85

    static func breath(_ time: Double, group: Int) -> Double {
        let period = 2.84 + Double(group)*0.16
        return 0.75 + 0.25*sin(2 * .pi * time / period + Double(group)*1.12)
    }

    static func intensity(_ band: Int, preview: Bool) -> Double {
        let halfway = (rise + 2*delay)/2
        let t = preview ? (halfway - Double(band)*delay)/rise : 1
        return 0.92*t*(2-t)
    }

    static func band(at x: CGFloat, tile: CGRect) -> Int {
        Int(3*abs(x-tile.midX)/(tile.width/2+8))
    }
}

struct Cedar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let l = side ? c.size.height : c.size.width
        let w = side ? c.size.width : c.size.height
        let bark = Bark(l,w)
        let tiles = c.tiles.map { r in
            side ? CGRect(x:r.minY,y:w-r.maxX,width:r.height,height:r.width) : r
        }
        let animate = c.dockVisible && !reduced && !c.isPreview
        ZStack {
            Canvas { g,_ in
                bark.draw(&g)
                for control in [c.pinButton,c.addButton,c.settingsButton].compactMap({ $0 }) {
                    let center = side ? CGPoint(x:control.midY,y:w-control.midX) : CGPoint(x:control.midX,y:control.midY)
                    let radius = max(16,min(control.width,control.height)*1.25)
                    let shade = Path(ellipseIn:CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius))
                    g.fill(shade,with:.radialGradient(Gradient(colors:[.black.opacity(0.78),.clear]),center:center,startRadius:radius*0.43,endRadius:radius))
                }
            }
            ForEach(tiles.indices,id: \.self) { i in
                let r = tiles[i]
                let down = c.pressedIndex == i
                let lit = down || c.hoveredIndex == i
                let bands = (0..<3).map { crackGroups(bark,r,$0) }
                EmberClock(c:c, breathing:animate && lit && !down) { time in
                    ForEach(0..<3,id: \.self) { band in
                        let groups = bands[band]
                        Canvas { g,_ in
                            g.translateBy(x:6-r.minX,y:0)
                            g.clip(to:Path(r.insetBy(dx:-5,dy:-12)))
                            for control in [c.separator,c.pinButton,c.addButton,c.settingsButton].compactMap({ $0 }) {
                                let box = side ? CGRect(x:control.minY,y:w-control.maxX,width:control.height,height:control.width) : control
                                g.clip(to:Path(box),style:FillStyle(),options:.inverse)
                            }
                            for (group,cracks) in groups.enumerated() {
                                g.opacity = animate && !down ? Embers.breath(time,group:group) : 1
                                g.drawLayer { layer in
                                    for (size,alpha) in [(7.0,0.13),(4.0,0.29),(2.2,0.55)] {
                                        layer.stroke(cracks,with:.color(Color(red:1,green:0.2,blue:0.01).opacity(alpha)),lineWidth:size)
                                    }
                                    let core = Color(red:1,green:down ? 0.79 : 0.46,blue:0.13)
                                    layer.stroke(cracks,with:.color(core),lineWidth:down ? 1.7 : 1)
                                }
                            }
                        }
                        .frame(width:r.width+12,height:w)
                        .offset(x:r.midX-l/2)
                        .opacity(lit ? (down ? 1 : Embers.intensity(band,preview:c.isPreview)) : 0)
                        .animation(animate ? (down ? .easeOut(duration:0.1) : lit ?
                            .easeOut(duration:Embers.rise).delay(Double(band)*Embers.delay) : .easeInOut(duration:Embers.cooling)) : nil,value:lit ? (down ? 2 : 1) : 0)
                    }
                }
            }
            Canvas { g,_ in
                for (i,r) in tiles.enumerated() {
                    plank(&g,r,i,c.pressedIndex == i,side)
                }
            }
        }
        .frame(width:l,height:w)
        .clipShape(bark.contour)
        .rotationEffect(.degrees(side ? 90 : 0))
        .frame(width:c.size.width,height:c.size.height)
    }

    func crackGroups(_ bark: Bark,_ r: CGRect,_ band: Int) -> [Path] {
        var groups = Array(repeating:Path(),count:3)
        for (p,m,t) in bark.seams where abs(m.x-r.midX) < r.width/2+8 {
            if Embers.band(at:m.x,tile:r) == band { groups[Int(t*3)].addPath(p) }
        }
        return groups
    }

    static func plankBounds(_ r: CGRect, side: Bool) -> CGRect {
        r.insetBy(dx:side ? 5 : 0,dy:side ? 7.4 : 2.6)
    }

    func plank(_ g: inout GraphicsContext,_ r:CGRect,_ i:Int,_ down:Bool,_ side:Bool) {
        var rng = Grain(seed:UInt64(i+19))
        let face = Self.plankBounds(r,side:side)
        let count = max(4,Int(face.width/9))
        var points = [CGPoint]()
        for sign: CGFloat in [1,-1] {
            let start = sign > 0 ? face.minX : face.maxX
            let base = sign > 0 ? face.minY : face.maxY
            for j in 0...count {
                let x = start + sign * face.width * CGFloat(j)/CGFloat(count)
                points.append(CGPoint(x:x,y:base+sign*(rng.next()-0.5)*1.3))
            }
            for j in 1...5 {
                let x = start + sign * (face.width + rng.next()*1.8-0.9)
                points.append(CGPoint(x:x,y:base+sign*face.height*CGFloat(j)/6))
            }
        }
        var path = line(points)
        path.closeSubpath()
        var shadow = g
        shadow.translateBy(x:0.45,y:down ? 0.4 : 1.55)
        for thickness in [6.0,4,2] {
            shadow.stroke(path,with:.color(.black.opacity(0.34)),lineWidth:thickness)
        }
        shadow.fill(path,with:.color(.black))
        g.fill(path,with:.color(Color(red:0.094,green:0.088,blue:0.083)))
        var brush = g
        brush.clip(to:path)
        // Nested growth bands taper round a common bend in the grain.
        let peak = face.minX + face.width*(0.2+0.6*rng.next())
        let spread = min(face.width*0.33,35)
        for j in 0...6 {
            let base = face.minY + face.height * CGFloat(j)/6 + rng.next()*1.5
            let slope = (rng.next()-0.5)*3
            var ridge = [CGPoint]()
            for k in 0...count*3 {
                let u = CGFloat(k)/CGFloat(count*3)
                let x = face.minX-2 + (face.width+4)*u
                let d = (x-peak)/spread
                let bend = (3-CGFloat(j))*1.25*exp(-d*d)
                ridge.append(CGPoint(x:x,y:base+slope*u+bend+rng.next()*0.5))
            }
            let edge = j < 2 || j > 4
            let lip = ridge.enumerated().map { k,p in
                CGPoint(x:p.x,y:p.y+(0.3+sin(CGFloat(k)*0.42)*0.65+rng.next()*0.7))
            }
            brush.fill(line(ridge+lip.reversed()),with:.color(.white.opacity(edge ? 0.12 : 0.043)))
            brush.stroke(line(ridge),with:.color(.black.opacity(edge ? 0.72 : 0.4)),lineWidth:1.1)
        }
        brush.stroke(line(Array(points.prefix(count+1))),with:.color(.white.opacity(down ? 0.04 : 0.15)),lineWidth:2.2)
        if down { g.fill(path,with:.color(.black.opacity(0.36))) }
    }
}

// One clock for the hovered tile. Preserve the last sample for the
// opacity fade while the clock is absent during cooling.
private struct EmberClock<Content: View>: View {
    let c: SkinContext
    let breathing: Bool
    let content: (Double) -> Content
    @State private var lastTime = 0.0

    var body: some View {
        ZStack {
            content(lastTime)
            if breathing {
                DMAnimation(c, fps: 10) { time in
                    Color.clear.onChange(of: time, initial: true) { _, value in
                        lastTime = value
                    }
                }
            }
        }
    }
}
