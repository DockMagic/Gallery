import SwiftUI

struct Rocks: View {
    let stones: [Stone]
    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width/600
            ForEach(stones) { stone in
                LayerImage(Drawing.rocks[stone.id])
                    .frame(width:stone.frame.width*scale,height:stone.frame.height*scale)
                    .position(x:stone.center.x*scale,y:stone.center.y*scale)
            }
        }
    }
}

struct Spill: Identifiable {
    let id = UUID()
    let origin: Point
    let direction: Point
}

struct Grains: View {
    let spill: Spill
    @State private var settle = false
    var body: some View {
        ForEach(0..<5,id:\.self) { i in
            let v = spill.direction*(Double(i)*1.7+3)
            let u = spill.direction.perpendicular*Double(i%3-1)*3
            let p = spill.origin + u + v*(settle ? 1 : 0.15)
            Circle().fill(i%2 == 0 ? Color.parchment : Color.brown)
                .frame(width:i%2 == 0 ? 1.9 : 1.5,height:1.65)
                .shadow(color:.black.opacity(0.35),radius:0.5,x:0.5,y:1)
                .position(x:p.x*0.96,y:p.y*0.96)
                .opacity(settle ? 0 : 0.95)
        }.onAppear { withAnimation(.easeOut(duration:0.34)) { settle = true } }
    }
}

struct Board: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.43,green:0.26,blue:0.13),.amber,Color(red:0.68,green:0.45,blue:0.25),.amber,.brown],
                           startPoint:.leading,endPoint:.trailing)
            ForEach(0..<10,id:\.self) { i in
                Rectangle().fill(.brown.opacity(0.3)).frame(width:0.5).offset(x:Double(i)*1.6-7)
            }
        }.frame(width:18)
        .shadow(color:.black.opacity(0.45),radius:4,x:4,y:2)
    }
}

struct SandCanvas: View {
    @ObservedObject var model: Studio
    let tool: Int
    let sweep: CGImage?
    let progress: Double
    var demonstrating = false
    var visibleStroke: Stroke? {
        if !demonstrating { return stroke }
        let path = stride(from: -8,through:256,by:4).map { x in
            Point(Double(x),310+36*sin(Double(x)/80))
        }
        return Stroke(teeth:3,points:path)
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stroke: Stroke?
    @State private var moving: Int?
    @State private var draft: Garden?
    @State private var previewMarks: CGImage?
    @State private var spills: [Spill] = []
    @State private var lastSpill: Point?
    @State private var lastRedraw = Date.distantPast
    @State private var previewJob: Task<CGImage?,Never>?
    @State private var generation = 0

    var body: some View {
        ZStack {
            LayerImage(Drawing.bed)
            if let sweep {
                LayerImage(sweep).mask(Rectangle().scaleEffect(x:1-progress,y:1,anchor:.trailing))
                Board().offset(x:(progress-0.5)*606)
            } else {
                LayerImage(previewMarks ?? model.marks)
            }
            if let stroke = visibleStroke {
                Canvas { ctx,size in
                    ctx.scaleBy(x:size.width/600,y:size.height/400)
                    let path = Drawing.path(stroke,model.state.garden.stones)
                    ctx.opacity = 0.84
                    ctx.withCGContext { Drawing.furrows(path,on:$0) }
                }
            }
            ForEach(spills) { Grains(spill:$0) }
            Rocks(stones:draft?.stones ?? model.state.garden.stones)
            if let line = visibleStroke { BambooRake(stroke:line) }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0)
            .onChanged { drag in change(drag) }
            .onEnded { drag in finish(drag) })
        .onDisappear { if stroke != nil || draft != nil { commit() } }
    }

    func point(_ location: CGPoint) -> Point {
        Point(location.x/0.96,location.y/0.96).inset(0)
    }
    func change(_ drag: DragGesture.Value) {
        let start = point(drag.startLocation), p = point(drag.location)
        if draft == nil && stroke == nil {
            model.message = ""
            if let i = model.state.garden.hit(start) {
                moving = i
                draft = model.state.garden
            } else if tool > 0 {
                stroke = Stroke(teeth:tool,points:[start])
            } else {
                draft = model.state.garden
                if draft?.add(at:start) == true {
                    moving = (draft?.stones.count ?? 1)-1
                } else {
                    model.message = model.state.garden.stones.count == 5 ? "Five stones placed. Click one to remove it." : "Give the stone a little more room."
                }
            }
        }
        if let i = moving {
            let origin = model.state.garden.stones.indices.contains(i) ? model.state.garden.stones[i].center : start
            draft?.move(i,to:origin+(p-start))
            if previewJob == nil, drag.time.timeIntervalSince(lastRedraw) > 0.055, let draft {
                let token = generation
                let job = Task.detached(priority:.userInitiated) { Drawing.marks(draft,scale:1) }
                previewJob = job
                Task { @MainActor in
                    let result = await job.value
                    if generation == token {
                        previewMarks = result
                        previewJob = nil
                    }
                }
                lastRedraw = drag.time
            }
        } else if let last = stroke?.points.last {
            stroke?.extend(to:p)
            if !reduceMotion, (p-(lastSpill ?? start)).length > 10 {
                let normal = (p-last).unit.perpendicular * (spills.count%2 == 0 ? 1 : -1)
                var edge = p + normal * (Double(tool/2)*Stroke.pitch+3)
                for s in model.state.garden.stones { edge = s.divert(edge) }
                spills.append(Spill(origin:edge,direction:normal))
                if spills.count > 12 { spills.removeFirst(2) }
                lastSpill = p
            }
            if let line = stroke, line.points.count > 500 {
                var next = model.state.garden
                next.lay(line)
                model.update(next)
                stroke = Stroke(teeth:tool,points:[p])
            }
        }
    }

    func finish(_ drag: DragGesture.Value) {
        if let i = moving, model.state.garden.stones.indices.contains(i), tool == 0,
           hypot(drag.translation.width,drag.translation.height) < 3 {
            draft?.stones.remove(at:i)
        }
        stroke?.extend(to:point(drag.location),final:true)
        commit()
    }
    func commit() {
        var garden = draft ?? model.state.garden
        if let stroke { garden.lay(stroke) }
        model.update(garden)
        stroke = nil
        draft = nil
        generation += 1
        previewJob?.cancel()
        previewJob = nil
        previewMarks = nil
        moving = nil
        lastSpill = nil
        // Let the last grains finish settling even after the pointer lifts.
        if !spills.isEmpty {
            let token = generation
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(360))
                if generation == token && stroke == nil { spills.removeAll() }
            }
        }
    }
}

// In local coordinates the tines sit at y = 0 and the handle points ahead.
struct BambooRake: View {
    let stroke: Stroke
    private let bamboo = [Color(red:0.38,green:0.20,blue:0.085),
                          Color(red:0.83,green:0.55,blue:0.29),
                          Color(red:1,green:0.84,blue:0.57),
                          Color(red:0.66,green:0.38,blue:0.17),
                          Color(red:0.38,green:0.22,blue:0.10)]
    var body: some View {
        if let tip = stroke.points.last, stroke.points.count > 1 {
            let direction = tip - stroke.points[max(0,stroke.points.count-4)]
            let pitch = Stroke.pitch*0.96
            let cross = LinearGradient(colors:bamboo,startPoint:.leading,endPoint:.trailing)
            ZStack {
                ForEach(0..<stroke.teeth,id:\.self) { i in
                    Capsule().fill(cross).frame(width:4.5,height:10)
                        .offset(x:Double(i-stroke.teeth/2)*pitch,y:-4)
                }
                Capsule().fill(cross).frame(width:7,height:42).offset(y:-28)
                ForEach(0..<3,id:\.self) { i in
                    Capsule().fill(Color.charcoal.opacity(0.77))
                        .frame(width:7.5,height:1.2).offset(y:-15-Double(i)*1.8)
                }
                RoundedRectangle(cornerRadius:2)
                    .fill(LinearGradient(colors:bamboo,startPoint:.bottom,endPoint:.top))
                    .frame(width:Double(stroke.teeth-1)*pitch+12,height:8).offset(y:-9)
            }
            .frame(width:60,height:100)
            .rotationEffect(.radians(atan2(direction.y,direction.x) + .pi/2))
            .shadow(color:.black.opacity(0.42),radius:2.5,x:2,y:3)
            .position(x:tip.x*0.96,y:tip.y*0.96)
            .allowsHitTesting(false)
        }
    }
}
