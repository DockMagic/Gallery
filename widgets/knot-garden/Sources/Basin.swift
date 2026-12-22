import SwiftUI

struct Rigging: Shape {
    let points:[CGPoint]
    let edges:[Line]
    var swing:CGFloat
    var animatableData:CGFloat {
        get { swing }
        set { swing = newValue }
    }
    func path(in rect:CGRect) -> Path {
        var path = Path()
        for edge in edges { path.addLines(edge.samples(points,swing:swing)) }
        return path
    }
}
struct Basin: View {
    let round:RoundState
    let bad:Set<Int>
    let finish:(Int,CGPoint)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var active:Int?
    @State private var location = CGPoint.zero
    @State private var moving:Int?
    @State private var sway:CGFloat = 0
    var body:some View {
        var draft = round
        if let i = active { draft.points[i] = location }
        let points = draft.points, lines = draft.lines
        let red = active == nil ? bad : draft.conflicts().0
        return ZStack {
            Canvas { g,s in
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(sea))
                for i in 0..<44 {
                    let x = CGFloat((47+i*137)%475), y = CGFloat((26+i*79)%365)
                    var wave = Path()
                    wave.move(to:CGPoint(x:x,y:y))
                    for k in 1...4 { wave.addLine(to:CGPoint(x:x+CGFloat(k*4),y:y+(k%2==0 ? 0 : 2))) }
                    g.stroke(wave,with:.color(foam.opacity(0.17)),lineWidth:1.6)
                }
                for i in 0..<4 {
                    var h = g
                    h.translateBy(x:i%2==0 ? 0 : s.width,y:i<2 ? 0 : s.height)
                    h.scaleBy(x:i%2==0 ? 1 : -1,y:i<2 ? 1 : -1)
                    h.fill(Path(CGRect(x:0,y:0,width:102,height:20)),with:.color(navy.opacity(0.6)))
                    for k in 0..<10 {
                        h.fill(Path(CGRect(x:k*10,y:0,width:9,height:16)),with:.color(sand.opacity(k%2==0 ? 0.96 : 0.8)))
                    }
                    for x in [12,88] {
                        h.fill(Path(ellipseIn:CGRect(x:x-5,y:4,width:10,height:10)),with:.color(navy))
                        h.fill(Path(ellipseIn:CGRect(x:x-3,y:5,width:6,height:6)),with:.color(foam))
                    }
                }
            }
            ForEach(0..<4,id:\.self) { group in
                let subset = lines.indices.filter { j in
                    let moves = lines[j].a == moving || lines[j].b == moving
                    return (moves ? 1 : 0) + (red.contains(j) ? 2 : 0) == group
                }.map { lines[$0] }
                let shape = Rigging(points:points,edges:subset,swing:group%2==1 ? sway : 0)
                shape.stroke(navy.opacity(0.75),lineWidth:6)
                shape.stroke(group>=2 ? coral : sand,lineWidth:3.7)
                if group<2 { shape.stroke(foam,style:StrokeStyle(lineWidth:1.2,dash:[3,5])) }
            }
            ForEach(points.indices,id:\.self) { i in
                Hull(index:i).rotationEffect(.degrees(Double((i*71)%130)-65))
                    .scaleEffect(active==i ? 1.1 : 1)
                    .position(points[i]).zIndex(active==i ? 1 : 0)
                    .gesture(DragGesture(minimumDistance:2,coordinateSpace:.named("water"))
                        .onChanged { v in
                            guard !bad.isEmpty else { return }
                            let p = round.points[i]
                            let q = RoundState.clamp(CGPoint(x:p.x+v.translation.width,y:p.y+v.translation.height))
                            let delta = active == nil ? 0 : location.x-q.x+(location.y-q.y)*0.6
                            moving = i; active = i; location = q
                            if !reduce { withAnimation(.spring(response:0.26,dampingFraction:0.54)) { sway = max(-9,min(9,delta*2)) } }
                        }.onEnded { _ in
                            guard active == i else { return }
                            finish(i,location); active = nil
                            withAnimation(.spring(response:0.43,dampingFraction:0.39)) { sway = 0 }
                        })
            }
        }.coordinateSpace(name:"water").clipShape(RoundedRectangle(cornerRadius:16))
    }
}
struct Hull:View {
    let index:Int
    var body:some View {
        Canvas { g,_ in
            let paint = [coral,sand,Color(red:0.24,green:0.69,blue:0.97),Color(red:0.55,green:0.84,blue:0.58)][index%4]
            var hull = Path()
            hull.move(to:CGPoint(x:21,y:2))
            hull.addQuadCurve(to:CGPoint(x:31,y:36),control:CGPoint(x:36,y:12))
            hull.addQuadCurve(to:CGPoint(x:11,y:36),control:CGPoint(x:21,y:40))
            hull.addQuadCurve(to:CGPoint(x:21,y:2),control:CGPoint(x:6,y:12))
            hull.closeSubpath()
            g.fill(hull.offsetBy(dx:1,dy:3),with:.color(navy.opacity(0.48)))
            g.fill(hull,with:.color(foam))
            g.stroke(hull,with:.color(navy),lineWidth:2)
            g.clip(to:hull)
            for y in [10,16,30] {
                g.fill(Path(CGRect(x:11,y:y,width:20,height:4)),with:.color(paint))
            }
            g.fill(Path(roundedRect:CGRect(x:14,y:18,width:14,height:10),cornerRadius:3),with:.color(navy))
            g.fill(Path(CGRect(x:16,y:20,width:10,height:3)),with:.color(foam))
        }.frame(width:42,height:42).contentShape(Rectangle())
    }
}
