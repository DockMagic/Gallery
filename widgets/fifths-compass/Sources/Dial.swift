import SwiftUI

struct Dial: View {
    @ObservedObject var model: CompassModel
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var last: Double?
    @State private var moved = false
    let change: () -> Void
    private let side = 328.0
    var body: some View {
        ZStack {
            Housing().shadow(color:.deep.opacity(0.55), radius:5, x:1,y:5)
            ZStack {
                Circle().fill(vellum).padding(26)
                Circle().fill(enamel).padding(67)
                scale
                Rose().frame(width:122,height:122)
                labels
            }.rotationEffect(.degrees(model.angle))
            Triangle().fill(Color.rust).overlay(Triangle().stroke(Color.parchment,lineWidth:1.4))
                .frame(width:22,height:22).offset(y:-150)
        }.frame(width:side,height:side)
        .contentShape(Circle())
        .gesture(turn)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Circle of fifths")
        .accessibilityValue(model.key.map { $0.name + " major" } ?? "Pick a key")
        .accessibilityAdjustableAction { direction in
            let i = (model.key?.position ?? 0) + (direction == .increment ? 1 : -1)
            change()
            model.choose(Key.at(i,prefer:0),reduceMotion:reduce)
        }
        .onDisappear {
            if model.tracking, let key = model.key { model.choose(key,reduceMotion:reduce) }
        }
    }
    private var turn: some Gesture {
        DragGesture(minimumDistance:0).onChanged { event in
            if !moved && hypot(event.translation.width,event.translation.height) < 3 { return }
            guard let a = bearing(event.location) else { last = nil; return }
            if !moved { model.stop(); change(); moved = true; last = bearing(event.startLocation) }
            let delta = Wheel.distance(from:last ?? a,to:a)
            last = a
            let previous = Wheel.nearest(model.angle)
            model.drag(by:delta)
            if previous != Wheel.nearest(model.angle) { model.sound([]) }
        }.onEnded { event in
            defer { last = nil; moved = false }
            let tap = bearing(event.location) ?? 0
            let i = Wheel.nearest(model.angle - (moved ? 0 : tap))
            change()
            model.choose(Key.at(i,prefer:model.book.tune.fifths ?? 0), reduceMotion:reduce)
        }
    }
    private var scale: some View {
        Canvas { g,size in
            g.translateBy(x:side/2,y:side/2)
            func line(_ a:Double,_ start:Double,_ end:Double, _ color:Color,_ width:Double) {
                let p = CGPoint(x:start*sin(a),y:-start*cos(a))
                let q = CGPoint(x:end*sin(a),y:-end*cos(a))
                g.stroke(poly([p,q],close:false),with:.color(color),lineWidth:width)
            }
            for i in 0..<120 {
                let a = Double(i) * .pi / 60
                line(a,140,i%5 == 0 ? 149 : 144,.gilded, i%5 == 0 ? 1.7 : 0.85)
                if i%10 == 5 {
                    line(a,98,137,.bronze.opacity(0.72),1)
                    line(a,66,69,.gilded.opacity(0.8),1.5)
                }
            }
            for d in [63.0,66,97,138,149] {
                g.stroke(Path(ellipseIn:CGRect(x:-d,y:-d,width:2*d,height:2*d)),with:.color(.gilded),lineWidth:d == 97 ? 2 : 0.9)
            }
        }
    }
    private var labels: some View {
        ForEach(0..<12,id:\.self) { i in
            let key = Key.at(i,prefer:model.key?.fifths ?? 0)
            let selected = model.key?.position == i
            let a = Double(i)*30
            ZStack {
                musicText(key.name,size:21).foregroundStyle(selected ? Color.parchment : .deep)
                    .frame(width:43,height:32).background {
                        if selected { Capsule().fill(Color.rust) }
                    }
                    .rotationEffect(.degrees(-a-model.angle)).offset(y:-117)
                Text(key.chord(5)).font(.system(size:13,weight:.semibold,design:.rounded)).kerning(-0.45).foregroundStyle(selected ? Color.gilded : .parchment)
                    .rotationEffect(.degrees(-a-model.angle)).offset(y:-81)
            }.rotationEffect(.degrees(a))
        }
    }
    func bearing(_ p:CGPoint) -> Double? {
        let x = p.x-side/2, y = p.y-side/2
        guard hypot(x,y) > 22 else { return nil }
        return atan2(Double(x),-Double(y))*180 / Double.pi
    }
}

struct Staff: View {
    let key: Key
    var body: some View {
        Canvas { g,size in
            let mid = size.height/2
            for i in -2...2 {
                let y = mid+Double(i)*9
                g.stroke(poly([CGPoint(x:0,y:y),CGPoint(x:size.width,y:y)],close:false),with:.color(.ocean.opacity(0.66)),lineWidth:1)
            }
            g.translateBy(x:6,y:mid-34)
            var clef = Path()
            clef.move(to:CGPoint(x:24,y:50))
            clef.addCurve(to:CGPoint(x:27,y:33),control1:CGPoint(x:11,y:45),control2:CGPoint(x:15,y:33))
            clef.addCurve(to:CGPoint(x:21,y:55),control1:CGPoint(x:42,y:33),control2:CGPoint(x:42,y:55))
            clef.addCurve(to:CGPoint(x:18,y:24),control1:CGPoint(x:4,y:55),control2:CGPoint(x:1,y:37))
            clef.addCurve(to:CGPoint(x:25,y:2),control1:CGPoint(x:30,y:14),control2:CGPoint(x:31,y:9))
            clef.addCurve(to:CGPoint(x:19,y:24),control1:CGPoint(x:18,y:9),control2:CGPoint(x:16,y:13))
            clef.addLine(to:CGPoint(x:27,y:58))
            clef.addCurve(to:CGPoint(x:13,y:62),control1:CGPoint(x:29,y:69),control2:CGPoint(x:14,y:72))
            g.stroke(clef,with:.color(.deep),style:StrokeStyle(lineWidth:2.4,lineCap:.round))
            g.fill(Path(ellipseIn:CGRect(x:10,y:58,width:7,height:7)),with:.color(.deep))
            let offsets = key.fifths < 0 ? [0,-3,1,-2,2,-1,3] : [-4,-1,-5,-2,1,-3,0]
            for i in 0..<abs(key.fifths) {
                var pen = g
                pen.translateBy(x:58+Double(i)*17,y:34+Double(offsets[i])*4.5)
                if key.fifths > 0 {
                    for x in [-3.0,3] {
                        pen.stroke(poly([CGPoint(x:x,y:-12-x/4),CGPoint(x:x,y:12-x/4)],close:false),with:.color(.deep),lineWidth:1.6)
                    }
                    for y in [-4.0,4] {
                        pen.stroke(poly([CGPoint(x:-6,y:y+1.7),CGPoint(x:6,y:y-1.7)],close:false),with:.color(.deep),lineWidth:3.5)
                    }
                } else {
                    var flat = Path()
                    flat.move(to:CGPoint(x:-3,y:-16)); flat.addLine(to:CGPoint(x:-3,y:6))
                    flat.addCurve(to:CGPoint(x:-3,y:-1),control1:CGPoint(x:14,y:-2),control2:CGPoint(x:3,y:-10))
                    pen.stroke(flat,with:.color(.deep),lineWidth:2.5)
                }
            }
        }.frame(height:78).accessibilityLabel(key.signature)
    }
}
