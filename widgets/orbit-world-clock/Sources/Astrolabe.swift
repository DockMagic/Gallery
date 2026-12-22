import SwiftUI
import DockMagicKit

struct Astrolabe: View {
    let context: PopupContext
    let date: Date
    let sun: Sun
    let readings: [Reading]
    let pinned: String?
    @Binding var planned: Date?
    @State private var drag: DialDrag?
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let pointer = Clock.angle(Civil(date).minutes)
        ZStack {
            Canvas { g, size in
                g.translateBy(x: size.width/2, y: size.height/2)
                plate(&g)
                Globe.draw(g, sun: sun, radius: 86)
                markers(&g)
            }
            .accessibilityHidden(true)
            Canvas { g, _ in
                g.translateBy(x: 18, y: 18)
                g.translateBy(x: 0, y: 2)
                g.fill(disc(14), with: .color(.black.opacity(0.65)))
                g.translateBy(x: 0, y: -2)
                g.fill(disc(13), with: metal)
                g.stroke(disc(12.5), with: .color(.paper.opacity(0.75)), lineWidth: 0.75)
                for i in 0..<32 {
                    let a = Double(i) * .pi/16
                    g.stroke(line(point(9,a),point(12,a)), with: .color(.midnight.opacity(0.65)), lineWidth: 0.8)
                }
                g.fill(disc(9), with: .color(.midnight))
                g.fill(disc(7.7), with: .radialGradient(Gradient(colors: [.paper,.gold,.bronze,Color(ink: 0x684126)]), center: CGPoint(x: -3,y: -4), startRadius: 0, endRadius: 13))
                g.stroke(disc(4), with: .color(.midnight.opacity(0.6)), lineWidth: 0.75)
                g.fill(disc(2.8), with: .color(.midnight))
            }
            .frame(width: 36, height: 36)
            .overlay {
                if planned == nil {
                    DMAnimation(context, fps: 8) { seconds in
                        let a = seconds * Clock.turn / 12
                        Circle().fill(Color.paper)
                            .frame(width: 3, height: 3)
                            .shadow(color: .gold, radius: 2)
                            .opacity(0.65 + 0.3 * cos(a))
                            .offset(x: 10.5 * sin(a), y: -10.5 * cos(a))
                    }
                    .allowsHitTesting(false)
                }
            }
            .scaleEffect(drag != nil ? 1.12 : hovering ? 1.08 : 1)
            .shadow(color: .gold.opacity(hovering || drag != nil ? 0.65 : 0.22), radius: 5)
            .animation(reduced ? nil : .easeOut(duration: 0.18), value: hovering)
            .contentShape(Circle())
            .onHover { hovering = $0 }
            .offset(x: point(177,pointer).x, y: point(177,pointer).y)
            .accessibilityLabel("UTC time handle")
            .accessibilityValue(Civil(date).time)
            .accessibilityAdjustableAction { direction in
                planned = Clock.shift(date, steps: direction == .increment ? 1 : -1)
            }
        }
        .frame(width: 384, height: 384)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 2)
            .onChanged { value in
                let p = value.startLocation
                guard hypot(p.x - 192, p.y - 192) >= 116 else { return }
                if drag == nil { drag = DialDrag(date, start: p) }
                if let target = drag?.move(value.location), target != planned { planned = target }
            }
            .onEnded { _ in drag = nil })
    }

    private var metal: GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [.bronze,.paper,.gold,Color(ink: 0x885526),.gold,.paper,.bronze]), startPoint: CGPoint(x: -12,y: -12), endPoint: CGPoint(x: 11,y: 12))
    }

    func plate(_ g: inout GraphicsContext) {
        let gilt = GraphicsContext.Shading.linearGradient(Gradient(colors: [.bronze,.paper,.gold,.bronze,.paper,.bronze]), startPoint: CGPoint(x: -125,y: -120), endPoint: CGPoint(x: 117,y: 130))
        g.fill(disc(179), with: .color(.midnight))
        g.stroke(disc(178), with: gilt, lineWidth: 1)
        g.stroke(disc(171), with: gilt, lineWidth: 1)
        g.stroke(disc(166.5), with: gilt, lineWidth: 4)
        g.fill(disc(164), with: .radialGradient(Gradient(colors: [Color(ink: 0x183851),Color(ink: 0x0a1b31),Color(ink: 0x071326)]), center: .zero, startRadius: 90, endRadius: 166))
        g.stroke(disc(162.5), with: .color(.bronze), lineWidth: 0.65)
        for i in 0..<144 {
            let a = Double(i) * Clock.turn / 144
            g.stroke(line(point(164.5,a),point(168.5,a)), with: .color(.midnight.opacity(0.45)), lineWidth: 0.65)
            if i % 6 == 0 {
                var stud = g
                let v = point(174.5,a)
                stud.translateBy(x: v.x, y: v.y)
                stud.fill(disc(1.25), with: .color(.gold))
            }
        }
        for i in 0..<48 {
            let a = Double(i) * Clock.turn/48
            var mark = g
            let v = point(145,a)
            mark.translateBy(x: v.x, y: v.y)
            if i % 6 == 0 {
                mark.opacity = 0.65
                rose(&mark, radius: 8)
            } else {
                mark.fill(disc(i % 2 == 0 ? 1.45 : 0.75), with: .color(.bronze.opacity(0.7)))
            }
        }
        g.stroke(disc(125), with: gilt, lineWidth: 1)
        g.stroke(disc(115), with: .color(.bronze), lineWidth: 0.75)
        for i in 0..<96 {
            let a = Double(i) * Clock.turn/96
            let hour = i % 4 == 0
            let r = hour ? 116 : i % 2 == 0 ? 119 : 122
            g.stroke(line(point(Double(r),a),point(124,a)), with: .color(hour ? .paper : .gold), lineWidth: hour ? 1.65 : 0.8)
            if hour {
                let h = (i/4 + 12) % 24
                let numeral = Text(String(format: "%02d",h))
                    .font(.system(size: 13,weight: .semibold,design: .serif))
                    .foregroundColor(h % 6 == 0 ? .paper : .gold)
                g.draw(numeral, at: point(104,a))
            }
        }
        g.stroke(disc(93), with: gilt, lineWidth: 1)
        g.stroke(disc(89), with: gilt, lineWidth: 3)
        g.stroke(disc(86), with: .color(.gold), lineWidth: 1)
    }

    func markers(_ g: inout GraphicsContext) {
        let placed = Reading.placed(readings)
        for (reading, a) in placed {
            let tone: Color = reading.day ? .gold : .patina
            let tip = point(125,reading.angle)
            var leader = Path()
            leader.move(to: tip)
            for j in 1...24 {
                let f = Double(j) / 24
                leader.addLine(to: point(125 + f * 4,reading.angle + Clock.delta(reading.angle,a)*f))
            }
            leader.addLine(to: point(145,a))
            g.stroke(leader, with: .color(tone), lineWidth: 1.1)
            var pin = g
            pin.translateBy(x: tip.x,y: tip.y)
            pin.fill(disc(4.5), with: .color(.midnight))
            pin.fill(disc(3.25), with: .color(tone))
        }
        for (reading, a) in placed {
            let active = reading.id == pinned
            let tone: Color = reading.day ? .gold : .patina
            var tag = g
            let v = point(145,a)
            tag.translateBy(x: v.x, y: v.y)
            let plaque = Path(roundedRect: CGRect(x: -16.5, y: -9, width: 33, height: 18), cornerRadius: 5)
            tag.fill(plaque, with: .color(active ? tone : .midnight))
            tag.stroke(plaque, with: .color(active ? .paper : tone), lineWidth: 0.9)
            tag.draw(Text(reading.id).font(.system(size: 11, weight: .bold)).foregroundColor(active ? .midnight : tone), at: .zero)
        }
    }
}

struct DialDrag {
    let initial: Date
    var lastAngle: Double
    var rotation = 0.0

    init(_ date: Date, start: CGPoint) {
        initial = date
        lastAngle = atan2(start.x - 192,192 - start.y)
    }
    mutating func move(_ p: CGPoint) -> Date? {
        guard hypot(p.x - 192,p.y - 192) > 40 else { return nil }
        let angle = atan2(p.x - 192,192 - p.y)
        rotation += Clock.delta(lastAngle,angle)
        lastAngle = angle
        return Clock.scrub(initial, rotation: rotation)
    }
}
