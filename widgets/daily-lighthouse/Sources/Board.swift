import DockMagicKit
import SwiftUI

struct Board:View {
    let c:PopupContext
    let sea:Sea
    let round:Round
    let ray:Sea.Light
    let rotate:(Int)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var arrived = Set<Int>()
    @State private var hover:Int?
    func point(_ i:Int)->CGPoint {
        CGPoint(x:33+i%6*66,y:33+i/6*66)
    }
    var body:some View {
        ZStack {
            RoundedRectangle(cornerRadius:18).fill(water)
            ForEach(0..<36,id:\.self) { i in
                if sea.pieces.contains(i) {
                    RoundedRectangle(cornerRadius:13).fill(.white.opacity(hover==i ? 0.20 : 0.085))
                        .frame(width:56,height:56).position(point(i))
                } else if i != sea.tower && !sea.boats.contains(i) {
                    Circle().fill(.white.opacity(0.21)).frame(width:4,height:4).position(point(i))
                }
            }
            Rays(sea:sea,ray:ray,instant:c.isPreview || reduce)
                .id(round.jsonKey)
            ForEach(sea.pieces.sorted(),id:\.self) { i in
                let prism = sea.prisms.contains(i)
                let slash = round.slash.contains(i)
                Button { rotate(i) } label:{
                    ZStack {
                        if prism {
                            Triangle().fill(water.opacity(0.82))
                                .overlay(Triangle().stroke(.white,style:StrokeStyle(lineWidth:2.4,lineJoin:.round)))
                                .frame(width:36,height:36)
                                .rotationEffect(.degrees(slash ? 0 : 90))
                        }
                        Capsule().fill(.white).frame(width:prism ? 35 : 44,height:5)
                            .rotationEffect(.degrees(slash ? -45 : 45))
                    }.frame(width:60,height:60).contentShape(Rectangle())
                }.buttonStyle(.plain).onHover { inside in hover = inside ? i : nil }
                .accessibilityLabel(prism ? "Turn prism" : "Turn mirror")
                .position(point(i))
            }
            Tower().position(point(sea.tower))
            ForEach(sea.boats.sorted(),id:\.self) { i in
                let lit = ray.hits[i] != nil && (c.isPreview || reduce || arrived.contains(i))
                Group {
                    if lit {
                        DMAnimation(c,fps:12) { t in
                            Boat(lit:true).frame(width:39)
                                .rotationEffect(.degrees(5*sin(t*1.9+Double(i))))
                                .offset(y:1.6*cos(t*1.9+Double(i)))
                        }
                    } else { Boat(lit:false).frame(width:39) }
                }.frame(width:54,height:54).background(water,in:Circle()).position(point(i))
            }
        }.task(id:round.jsonKey) {
            guard !c.isPreview && !reduce else { return }
            arrived.formIntersection(ray.hits.keys)
            var depth = 0
            for (boat,d) in ray.hits.sorted(by:{$0.value<$1.value}) {
                try? await Task.sleep(for:.seconds(Double(d-depth)*0.065))
                guard !Task.isCancelled else { return }
                arrived.insert(boat)
                depth = d
            }
        }
    }
}

extension Round {
    var jsonKey:String { "\(seed)-\(moves)" }
}
struct Rays:View {
    let sea:Sea
    let ray:Sea.Light
    let instant:Bool
    @State private var draw = false
    var body:some View {
        ZStack {
            ForEach(ray.edges.indices,id:\.self) { n in
                let (i,j,d,t) = ray.edges[n]
                let p = CGPoint(x:33+i%6*66,y:33+i/6*66)
                let distance:CGFloat = j == nil ? 25 : 66
                let q = CGPoint(x:p.x+[1,0,-1,0][d]*distance,y:p.y+[0,1,0,-1][d]*distance)
                Path { path in path.move(to:p); path.addLine(to:q) }
                    .trim(from:0,to:instant || draw ? 1 : 0)
                    .stroke(sun,style:StrokeStyle(lineWidth:3.5,lineCap:.round))
                    .shadow(color:sun.opacity(0.65),radius:4)
                    .animation(.linear(duration:0.065).delay(Double(t)*0.065),value:draw)
            }
        }.onAppear { if !instant { draw = true } }
    }
}

struct Triangle:Shape {
    func path(in r:CGRect)->Path {
        Path { p in
            p.addLines([CGPoint(x:0,y:r.maxY),CGPoint(x:r.maxX,y:r.maxY),CGPoint(x:r.maxX,y:0)])
            p.closeSubpath()
        }
    }
}
struct Tower:View {
    var body:some View {
        ZStack {
            Path { p in
                p.addLines([CGPoint(x:13,y:24),CGPoint(x:31,y:24),CGPoint(x:36,y:51),CGPoint(x:8,y:51)])
                p.closeSubpath()
            }.fill(.white)
            Rectangle().fill(water).frame(width:23,height:6).offset(y:10)
            Rectangle().fill(sun).frame(width:16,height:11).shadow(color:sun,radius:6).offset(y:-9)
            Capsule().fill(.white).frame(width:30,height:4).offset(y:-2)
            Triangle().fill(.white).frame(width:17,height:17).rotationEffect(.degrees(225)).offset(y:-14)
        }.frame(width:44,height:54).offset(y:9)
    }
}
