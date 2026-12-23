import DockMagicKit
import SwiftUI

struct TransitDiagramSkin: DockSkin {
    let id = "transit-diagram"
    let name = "Transit Diagram"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .black,
                   secondaryText: .black, separator: .clear)
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    func background(_ c: SkinContext) -> some View { Diagram(c: c) }
}

private let inks = [Color(red:1, green:0.39, blue:0.035),
                    Color(red:0, green:0.73, blue:0.68),
                    Color(red:0.49, green:0.12, blue:0.42)]

struct Network {
    let side: Bool
    let span, breadth: CGFloat
    let stops: [CGRect]
    let terminal: CGFloat
    let addLane: CGFloat?
    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        self.init(side:vertical, size:c.size, stops:c.tiles, button:c.addButton)
    }
    init(side:Bool, size:CGSize, stops:[CGRect], button:CGRect?) {
        self.side = side
        span = side ? size.height : size.width
        breadth = side ? size.width : size.height
        self.stops = stops
        addLane = button.map { side ? $0.midX : $0.midY }
        terminal = button.map { side ? $0.midY : $0.midX } ?? (side ? size.height : size.width)-6
    }
    func along(_ r: CGRect) -> CGFloat { side ? r.midY : r.midX }
    func point(_ s: CGFloat,_ d: CGFloat) -> CGPoint {
        side ? CGPoint(x:d,y:s) : CGPoint(x:s,y:d)
    }
    var gauge: CGFloat { min(10,breadth * 0.117) }
    var start: CGFloat { gauge/2+2 }
    // The centre service at a station fans out onto both neighbours' outside tracks.
    func service(_ i:Int) -> Int { [1,0,2][i%3] }
    func vertices(_ k:Int) -> [CGPoint] {
        let edge = gauge*0.65
        let lanes = [edge,breadth/2,breadth-edge]
        var lane = k
        var points = [point(start,lanes[lane])]
        for i in stops.indices.dropLast() {
            let outer = i%2 == 0 ? 0 : 2
            let next = lane == outer ? 1 : (lane == 1 ? outer : lane)
            let a = stops[i], b = stops[i+1]
            let gap = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
            let sign:CGFloat = outer == 0 ? 1 : -1
            let move = min(12,breadth * (i%3 == 1 ? 0.18 : 0.16))
            if next != lane {
                let inner = lanes[outer]+sign*move
                let shift = abs(inner-lanes[1])
                let lead = max(0,min(breadth*0.09,min(gap-along(a),along(b)-gap)-shift-move/2-0.5))
                if lane == 1 {
                    points.append(point(gap-move/2-shift-lead,lanes[1]))
                    points.append(point(gap-move/2-lead,inner))
                    points.append(point(gap-move/2,inner))
                } else {
                    points.append(point(gap-move/2,lanes[lane]))
                }
                if next == 1 {
                    points.append(point(gap+move/2,inner))
                    points.append(point(gap+move/2+lead,inner))
                    points.append(point(gap+move/2+shift+lead,lanes[1]))
                } else {
                    points.append(point(gap+move/2,lanes[next]))
                }
                lane = next
            } else {
                let dip = move*0.94
                points.append(point(gap-dip,lanes[lane]))
                points.append(point(gap,lanes[lane]-sign*dip))
                points.append(point(gap+dip,lanes[lane]))
            }
        }
        let end = min(span-start,terminal)
        // Finish the diagonal inside the + station, independent of route order.
        if lane == 1, let addLane {
            let distance = abs(addLane-lanes[1])
            let run = min(4, max(0, end-distance-(stops.last.map { side ? $0.maxY : $0.maxX } ?? start)))
            points.append(point(end-distance-run,lanes[1]))
            points.append(point(end-run,addLane))
            points.append(point(end,addLane))
            return points
        }
        let delta = min(breadth*0.22,max(0,end-(stops.last.map { side ? $0.maxY : $0.maxX } ?? start)-3))
        let offset = lane == 0 ? delta : (lane == 2 ? -delta : 0)
        if lane != 1 {
            points.append(point(end-delta-3,lanes[lane]))
            points.append(point(end-3,lanes[lane]+offset))
        }
        points.append(point(end,lanes[lane]+offset))
        return points
    }
    func line(_ k:Int) -> Path {
        var p = Path()
        p.addLines(vertices(k))
        return p
    }
    func segment(_ k:Int, from:CGFloat, to:CGFloat) -> Path {
        let low = min(from,to), high = max(from,to)
        let points = vertices(k)
        var slice = [CGPoint]()
        for (a,b) in zip(points,points.dropFirst()) {
            let x = side ? a.y : a.x, y = side ? b.y : b.x
            guard x < high, y > low, y > x else { continue }
            func interpolate(_ pos:CGFloat) -> CGPoint {
                let ratio = (pos-x)/(y-x)
                return CGPoint(x:a.x+(b.x-a.x)*ratio,y:a.y+(b.y-a.y)*ratio)
            }
            if slice.isEmpty { slice.append(interpolate(max(low,x))) }
            slice.append(interpolate(min(high,y)))
        }
        if to < from { slice.reverse() }
        var path = Path()
        path.addLines(slice)
        return path
    }
    func plate(_ index: Int) -> CGRect {
        let r = stops[index]
        if side {
            let short = r.height < breadth*0.8
            var box = r.insetBy(dx:max(0,(r.width - max(54,breadth*0.9))/2),dy:short ? 0 : 3.4)
            if short {
                let before = index > 0 ? stops[index-1] : nil
                let after = index+1 < stops.count ? stops[index+1] : nil
                let top = before.map { allowance(gap:r.minY-$0.maxY,neighbor:$0.height,breadth:breadth) } ?? 0
                let bottom = after.map { allowance(gap:$0.minY-r.maxY,neighbor:$0.height,breadth:breadth) } ?? 0
                box.origin.y -= top
                box.size.height += top+bottom
            }
            return box
        }
        let compact = r.width < breadth*1.15
        let left = index > 0 ? r.minX-stops[index-1].maxX : r.minX
        let right = index+1 < stops.count ? stops[index+1].minX-r.maxX : span-r.maxX
        let extra = min(compact ? 0 : 1.4,max(0,min(left,right)/2-0.15))
        return r.insetBy(dx:-extra,dy:0.25)
    }
    func radius(_ r: CGRect) -> CGFloat {
        let half = min(r.width,r.height)/2
        if max(r.width,r.height) < breadth*1.15 { return half }
        return min(half, breadth * (side ? 0.39 : 0.34))
    }
}

func allowance(gap:CGFloat,neighbor:CGFloat,breadth:CGFloat) -> CGFloat {
    max(0,min(1.5,neighbor < breadth*0.8 ? (gap-1)/2 : gap+2))
}

func stages(_ t: CGFloat) -> (rim:CGFloat, track:CGFloat) {
    (min(1,max(0,t/0.4)),min(1,max(0,(t-0.4)/0.6)))
}

private struct Diagram: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let n = Network(c)
        ZStack {
            Canvas { g,size in
                let rect = CGRect(origin:.zero,size:size)
                g.fill(Path(rect),with:.linearGradient(Gradient(colors:[.white,Color(white:0.91),.white]),startPoint:.zero,endPoint:n.point(0,n.breadth)))
                for k in inks.indices {
                    let path = n.line(k)
                    g.stroke(path,with:.color(.white),style:StrokeStyle(lineWidth:n.gauge+3.4,lineCap:.round,lineJoin:.round))
                    g.stroke(path,with:.color(inks[k]),style:StrokeStyle(lineWidth:n.gauge,lineCap:.round,lineJoin:.round))
                }
            }
            signals(n)
            Canvas { g,_ in
                func station(_ r: CGRect,_ radius:CGFloat,_ weight:CGFloat,_ active:Bool = false) {
                    let shape = Path(roundedRect:r,cornerRadius:radius)
                    var shadow = g
                    shadow.translateBy(x:0,y:1.5)
                    shadow.fill(shape,with:.color(.black.opacity(0.24)))
                    g.fill(shape,with:.color(active ? inks[1] : .black))
                    let wide = !n.side && r.width > n.breadth*1.2
                    let face = r.insetBy(dx:wide ? 2 : weight,dy:weight)
                    g.fill(Path(roundedRect:face,cornerRadius:max(0,radius-weight)),
                           with:.linearGradient(Gradient(stops:[
                            .init(color:Color(white:0.84),location:0),
                            .init(color:.white,location:0.08),
                            .init(color:.white,location:0.9),
                            .init(color:Color(white:0.91),location:1)]),
                            startPoint:CGPoint(x:0,y:face.minY),endPoint:CGPoint(x:0,y:face.maxY)))
                }
                for (index,tile) in c.tiles.enumerated() {
                    let r = n.plate(index)
                    let compact = n.side ? tile.height < n.breadth*0.8 : tile.width < n.breadth*1.15
                    station(r,n.radius(r),compact || tile.height < n.breadth*0.82 ? 2.45 : 3.1)
                }
                for (i,button) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
                    if let r = button {
                        let control = [SkinControl.add,.settings,.pin][i]
                        station(r.insetBy(dx:-0.6,dy:-0.6),min(r.width,r.height)/2+1,
                                c.pressedControl == control ? 3 : 2,c.hoveredControl == control)
                    }
                }
            }

        }
    }

    func signals(_ n:Network) -> some View {
        ForEach(c.tiles.indices,id:\.self) { i in
            let down = c.pressedIndex == i
            let active = c.hoveredIndex == i || down
            Signal(n:n,i:i,down:down,t:active ? (c.isPreview ? 0.68 : 1) : 0)
                .animation(reduce || c.isPreview ? nil : .linear(duration:active ? 1 : 0.7),value:active)
        }
    }
}

private struct Signal: View, Animatable {
    let n: Network
    let i: Int
    let down:Bool
    var t:CGFloat
    var animatableData:CGFloat {
        get { t }
        set { t = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            guard t > 0,n.stops.indices.contains(i) else { return }
            let phase = stages(down ? 1 : t)
            let k = n.service(i)
            let r = n.plate(i)
            let path = Path(roundedRect:r,cornerRadius:n.radius(r))
            let style = StrokeStyle(lineWidth:down ? 11 : 8.4,lineCap:.round)
            for piece in [path.trimmedPath(from:0,to:phase.rim/2),
                          path.trimmedPath(from:1-phase.rim/2,to:1)] {
                g.stroke(piece,with:.color(inks[k]),style:style)
            }
            guard phase.track > 0 else { return }
            let center = n.along(r)
            let half = (n.side ? r.height : r.width)/2
            let prior = i>0 ? n.along(n.stops[i-1]) : n.start
            let after = i+1<n.stops.count ? n.along(n.stops[i+1]) : n.terminal
            let bright = [Color(red:1,green:0.69,blue:0.13),
                          Color(red:0.05,green:1,blue:0.88),
                          Color(red:0.98,green:0.26,blue:0.78)]
            for (origin,target) in [(center-half+5,prior),(center+half-5,after)] {
                let route = n.segment(k,from:origin,to:target)
                let t = phase.track
                g.stroke(route.trimmedPath(from:0,to:t),with:.color(inks[k]),
                         style:StrokeStyle(lineWidth:n.gauge+2,lineCap:.round,lineJoin:.round))
                let head = pulse(t,distance:abs(target-origin))
                if head.scale > 0 {
                    let tip = route.trimmedPath(from:head.tail,to:t)
                    g.stroke(tip,with:.color(inks[k]),style:StrokeStyle(lineWidth:(n.gauge+4)*head.scale,lineCap:.round,lineJoin:.round))
                    g.stroke(tip,with:.color(bright[k]),style:StrokeStyle(lineWidth:n.gauge*0.86*head.scale,lineCap:.round,lineJoin:.round))
                }
            }
        }
    }
}

func pulse(_ t:CGFloat,distance:CGFloat) -> (tail:CGFloat,scale:CGFloat) {
    let scale = max(0,min(1,t*8,(1-t)*6))
    return (max(0,t-min(0.32,10/max(1,distance))*scale),scale)
}
