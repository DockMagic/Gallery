import SwiftUI

private struct ThreadLine: Shape {
    var start: CGPoint
    var end: CGPoint
    var bend: CGFloat
    var animatableData: AnimatablePair<AnimatablePair<CGPoint.AnimatableData,CGPoint.AnimatableData>,CGFloat> {
        get { .init(.init(start.animatableData,end.animatableData),bend) }
        set { start.animatableData = newValue.first.first; end.animatableData = newValue.first.second; bend = newValue.second }
    }
    func path(in rect: CGRect) -> Path {
        let delta = end-start
        let mid = (start+end)*0.5
        let normal = CGPoint(x:-delta.y,y:delta.x) * (bend / max(delta.length,120))
        var path = Path()
        path.move(to:start)
        path.addQuadCurve(to:end,control:mid+normal)
        if delta.length > 100 {
            let p = mid+normal*0.5
            path.move(to:p+CGPoint(x:0,y:-2.1))
            path.addLine(to:p+CGPoint(x:1.6,y:0))
            path.addLine(to:p+CGPoint(x:0,y:2.1))
            path.addLine(to:p+CGPoint(x:-1.6,y:0))
            path.closeSubpath()
        }
        return path
    }
}

struct StarLabel: View {
    let star: Idea
    let tone: Color
    let selected: Bool
    var body: some View {
        let r = star.radius
        let labelSize = star.labelSize
        VStack(spacing:4) {
            ZStack {
                Circle().fill(ink).frame(width:r*1.55,height:r*1.55)
                if let mark = star.mark, mark != .star {
                    Circle().fill(ink).overlay(Circle().fill(tone.opacity(0.17)))
                        .overlay(Circle().strokeBorder(tone,lineWidth:1.1))
                    Image(systemName:mark.icon).font(.system(size:r*1.07,weight:.medium)).foregroundStyle(tone)
                } else if star.id == 0 {
                    NorthStar(color:tone)
                } else {
                    Canvas { ctx,size in shine(&ctx,CGPoint(x:r,y:r),r,tone,rays:r>10 ? 8 : 4) }
                }
                if selected {
                    Circle().strokeBorder(tone.opacity(0.85),style:StrokeStyle(lineWidth:1.1,dash:[7,4]))
                        .padding(-5)
                }
                if star.folded {
                    Image(systemName:"plus").font(.system(size:11,weight:.bold))
                        .foregroundStyle(ink).frame(width:17,height:17).background(tone,in:Circle())
                        .offset(x:r+10,y:-3)
                }
            }
            .frame(width:r*2,height:r*2)
            .shadow(color:tone.opacity(0.53),radius:star.id == 0 ? 10 : 5)
            Text(star.label)
                .font(star.font)
                .foregroundStyle(star.id == 0 ? gold : r > 10 ? tone : pearl)
                .multilineTextAlignment(.center).lineLimit(nil)
                .frame(width:labelSize.width-10,height:labelSize.height)
                .fixedSize(horizontal:false,vertical:true)
                .padding(.horizontal,5)
                .background(Color(red:0.095,green:0.10,blue:0.267),in:RoundedRectangle(cornerRadius:7))
        }
        .contentShape(Rectangle())
        .accessibilityElement(children:.combine)
    }
}

enum ThreadMotion {
    static func pull(_ delta: CGPoint, trailing: Bool) -> CGPoint {
        guard trailing else { return delta }
        let lag = min(0.14,16/max(1,delta.length))
        return delta * (1-lag)
    }
    static func flex(_ delta: CGPoint) -> CGFloat { min(19,delta.length*0.18) }
}

struct Chart: View {
    let map: SkyMap
    let center: CGPoint
    var scale: CGFloat = 1
    var exporting = false
    var moving = Set<Int>()
    var delta = CGPoint.zero
    var select: (Int) -> Void = { _ in }
    var drag: (Int,CGPoint,Bool) -> Void = { _,_,_ in }
    @Environment(\.accessibilityReduceMotion) var reduced

    func location(_ s: Idea) -> CGPoint {
        let base = center + s.point*scale
        guard moving.contains(s.id) else { return base }
        // A little tension builds in the outgoing threads until the pointer lets go.
        return base + ThreadMotion.pull(delta,trailing:s.id != map.selection && !reduced)
    }
    var body: some View {
        let stars = map.visible
        let marks = map.colors
        let points = Dictionary(uniqueKeysWithValues:stars.map { ($0.id,location($0)) })
        ZStack {
            ForEach(stars) { s in
                if let p = points[s.parent ?? -1], let end = points[s.id] {
                    let flex: CGFloat = !reduced && moving.contains(s.id) ? ThreadMotion.flex(delta) : 0
                    ThreadLine(start:p,end:end,bend:(s.id%2 == 0 ? -1 : 1)*(12+flex))
                        .stroke(gold.opacity(s.parent == 0 ? 0.91 : 0.73),lineWidth:s.parent == 0 ? 1.55 : 1.12)
                        .allowsHitTesting(false)
                }
            }
            ForEach(stars) { s in
                let pos = location(s)
                let selected = !exporting && map.selection == s.id
                let offset = (points[s.parent ?? -1] ?? pos) - pos
                StarLabel(star:s,tone:marks[s.id]?.color ?? gold,selected:selected)
                    .onTapGesture { select(s.id) }
                    .gesture(DragGesture(minimumDistance:3,coordinateSpace:.named("chart"))
                        .onChanged { v in drag(s.id,CGPoint(x:v.translation.width,y:v.translation.height),false) }
                        .onEnded { v in drag(s.id,CGPoint(x:v.translation.width,y:v.translation.height),true) })
                    .position(x:pos.x,y:pos.y + (s.labelSize.height+4)/2)
                    .transition(reduced ? .identity : .offset(x:offset.x,y:offset.y).combined(with:.opacity))
                    .zIndex(selected ? 2 : 1)
            }
        }
    }
}

enum Picture {
    @MainActor static func png(_ map: SkyMap) -> Data? {
        let area = map.visible.reduce(CGRect.null) { $0.union($1.bounds) }.insetBy(dx:-44,dy:-44)
        let w = max(480,area.width), h = max(330,area.height)
        let center = CGPoint(x:w/2-area.midX,y:h/2-area.midY)
        let scene = ZStack {
            Sky()
            Chart(map:map,center:center,exporting:true)
        }.frame(width:w,height:h)
        let renderer = ImageRenderer(content:scene)
        renderer.scale = min(2,4096/max(w,h))
        guard let cg = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
    }
}
