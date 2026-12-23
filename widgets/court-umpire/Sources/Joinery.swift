import SwiftUI

extension Color {
    static let timber = Color(red: 0.026, green: 0.16, blue: 0.122)
    static let well = Color(red: 0.009, green: 0.085, blue: 0.067)
    static let leaf = Color(red: 0.11, green: 0.35, blue: 0.245)
    static let parchment = Color(red: 1, green: 0.969, blue: 0.84)
    static let mintInk = Color(red: 0.78, green: 0.88, blue: 0.76)
    static let brass = Color(red: 0.93, green: 0.72, blue: 0.36)
    static let sun = Color(red: 1, green: 0.84, blue: 0.41)
}

struct Nail: View {
    var body: some View {
        Circle().fill(LinearGradient(colors: [.parchment, .brass, .brown], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { Capsule().fill(.black.opacity(0.57)).frame(height: 1.1).padding(.horizontal, 1.5).rotationEffect(.degrees(-37)) }
            .shadow(color: .black.opacity(0.8), radius: 0.6, y: 0.8)
    }
}

struct Timber: View {
    var large = false
    var highlight = false
    var open = false
    var pressed = false
    var body: some View {
        let radius: CGFloat = large ? 15 : 7
        let rim = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            rim.fill(LinearGradient(colors: [.leaf, Color(red: 0.045, green: 0.26, blue: 0.19), .timber],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
            Canvas { ctx, size in
                let w = size.width, h = size.height
                ctx.clip(to: rim.path(in: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)))
                for i in 0..<Int(h / 1.55) {
                    let y = CGFloat(i) * 1.55 + 0.75 * sin(CGFloat(i) * 13)
                    let wave = large ? 4.0 : 1.6
                    let x = (i % 5 == 0 ? -0.1 : -0.42 + 0.52 * sin(CGFloat(i) * 17)) * w
                    var line = Path()
                    for j in 0...36 {
                        let t = CGFloat(j) / 36
                        let pos = x + t * w * (i % 4 == 0 ? 1.7 : 1.15)
                        let bend = sin(pos / 43 + y / 21) + 0.4 * sin(pos / 19 - y / 23)
                        // The fibres bend around two dark knots in each length of wood.
                        let ax = (pos - w * 0.78) / (large ? 48 : 24)
                        let ay = (y - h * 0.29) / (large ? 16 : 8)
                        let bx = (pos - w * 0.17) / (large ? 67 : 28)
                        let by = (y - h * 0.81) / (large ? 20 : 9)
                        let knot = ay * exp(-ax * ax - ay * ay) + by * exp(-bx * bx - by * by)
                        let p = CGPoint(x: pos, y: y + wave * (bend + knot * 4))
                        if j == 0 { line.move(to: p) } else { line.addLine(to: p) }
                    }
                    let ink: Color = i % 3 == 1 ? .parchment.opacity(0.077) : .black.opacity(0.14)
                    ctx.stroke(line, with: .color(ink), lineWidth: i % 6 == 0 ? 1.3 : 0.64)
                }
                if large {
                    for i in 1...4 {
                        let y = (h * CGFloat(i) / 5).rounded()
                        ctx.fill(Path(CGRect(x: 0, y: y, width: w, height: 1)), with: .color(.black.opacity(0.29)))
                        ctx.fill(Path(CGRect(x: 0, y: y + 1, width: w, height: 1)), with: .color(.white.opacity(0.09)))
                    }
                }
            }
            rim.strokeBorder(LinearGradient(colors: [.white.opacity(0.4), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom), lineWidth: large ? 3 : 1.5)
            if large {
                RoundedRectangle(cornerRadius: 11).strokeBorder(Color.brass.opacity(0.72), lineWidth: 1.3).padding(6)
                VStack {
                    ForEach(0..<2, id: \.self) { i in
                        if i == 1 { Spacer() }
                        HStack { Nail().frame(width: 8, height: 8); Spacer(); Nail().frame(width: 8, height: 8) }
                    }
                }.padding(11)
            }
            if open || highlight || pressed {
                rim.strokeBorder(pressed ? .white : open ? .sun : .parchment, lineWidth: open ? 2.6 : 1.65)
                rim.fill(.white.opacity(pressed ? 0.19 : highlight ? 0.075 : 0))
            }
        }.allowsHitTesting(false)
    }
}

struct Ball: View {
    var turn: Double = 0
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 1, blue: 0.59),
                                                  Color(red: 0.87, green: 0.97, blue: 0.12),
                                                  Color(red: 0.49, green: 0.58, blue: 0.02)],
                                         center: UnitPoint(x: 0.31, y: 0.25), startRadius: 0, endRadius: 16))
                .shadow(color: .black.opacity(0.6), radius: 1, y: 1)
            Canvas { ctx, s in
                let d = s.width
                for side in [0.0, 1.0] {
                    var seam = Path()
                    let x = d * (0.2 + 0.6 * side)
                    seam.move(to: CGPoint(x: x, y: d * 0.1))
                    seam.addQuadCurve(to: CGPoint(x: x, y: d * 0.9), control: CGPoint(x: d * (0.56 - side * 0.12), y: d * 0.5))
                    ctx.stroke(seam, with: .color(.timber.opacity(0.63)), lineWidth: max(1.1, d * 0.117))
                    ctx.stroke(seam, with: .color(.white), lineWidth: max(0.6, d * 0.073))
                }
            }.clipShape(Circle()).rotationEffect(.radians(turn - 0.54))
            Circle().strokeBorder(Color.white.opacity(0.38), lineWidth: 0.8)
        }
    }
}

enum Motion {
    static let flipTime = 0.4
    static let rollTime = 0.6
    static func turn(_ distance: CGFloat, diameter: CGFloat) -> Double {
        2 * distance / max(1, diameter)
    }
    // At 90 degrees the reverse leaf takes over, printed upside down relative to the front.
    static func angle(_ t: Double) -> Double { t < 0.5 ? -180 * t : 180 * (1 - t) }
}

struct CompactBall: View, Animatable {
    var fraction: Double
    let diameter: CGFloat
    let span: CGFloat
    let header: CGFloat
    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }
    var body: some View {
        GeometryReader { geo in
            let travel: CGFloat = span * CGFloat(fraction)
            let lift: CGFloat = min(1, min(CGFloat(fraction), 1 - CGFloat(fraction)) * 6)
            let start: CGFloat = header * 0.55 + (header > 10 ? 1 : 0)
            Ball(turn: Motion.turn(travel, diameter: diameter))
                .frame(width: diameter, height: diameter)
                .position(x: (geo.size.width - span) / 2 + travel, y: start + lift * (header + 1.5 - start))
        }
    }
}

struct ServeRail: View {
    let side: Side
    let span: CGFloat
    let diameter: CGFloat
    var horizontal = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let travel = side == .left ? 0.0 : span
        ZStack {
            Capsule().fill(Color.well.opacity(0.78))
                .frame(width: horizontal ? span : 3, height: horizontal ? 3 : span)
                .overlay { Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 0.6) }
            ForEach([0,1], id: \.self) { i in
                Circle().fill(Color.well).overlay { Circle().strokeBorder(Color.mintInk.opacity(0.33), lineWidth: 1) }
                    .frame(width: diameter * 0.83, height: diameter * 0.83)
                    .offset(x: horizontal ? (CGFloat(i) - 0.5) * span : 0, y: horizontal ? 0 : (CGFloat(i) - 0.5) * span)
            }
            Ball(turn: Motion.turn(travel, diameter: diameter))
                .frame(width: diameter, height: diameter)
                .offset(x: horizontal ? travel - span / 2 : 0, y: horizontal ? 0 : travel - span / 2)
                .animation(reduce ? nil : .easeInOut(duration: Motion.rollTime), value: side)
        }.frame(width: diameter + (horizontal ? span : 0), height: diameter + (horizontal ? 0 : span))
    }
}

struct CourtMark: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            Canvas { ctx, s in
                let r = CGRect(origin: .zero, size: s).insetBy(dx: 1, dy: 1)
                ctx.fill(Path(r), with: .color(.leaf))
                var lines = Path(r)
                for y in [0.17,0.83] {
                    lines.move(to: CGPoint(x: 1, y: h * y)); lines.addLine(to: CGPoint(x: w - 1, y: h * y))
                }
                for x in [0.24,0.76] {
                    lines.move(to: CGPoint(x: w * x, y: h * 0.17)); lines.addLine(to: CGPoint(x: w * x, y: h * 0.83))
                }
                lines.move(to: CGPoint(x: w * 0.24, y: h / 2)); lines.addLine(to: CGPoint(x: w * 0.76, y: h / 2))
                lines.move(to: CGPoint(x: w / 2, y: 0)); lines.addLine(to: CGPoint(x: w / 2, y: h))
                ctx.stroke(lines, with: .color(.parchment.opacity(0.92)), lineWidth: h > 18 ? 1.5 : 1)
            }
            Ball().frame(width: h * 0.56, height: h * 0.56).position(x: w * 0.76, y: h * 0.61)
        }
    }
}

struct CardLeaf: View, Animatable {
    var previous: String
    var value: String
    var progress: Double
    var end: Double
    var gold: Bool
    var font: CGFloat
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        let t = max(0, min(1, progress - end + 1))
        let front = t < 0.5
        let angle = Motion.angle(t)
        let shown = front ? previous : value
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let thick = h > 32 ? 3.0 : 1.45
            let loop = min(w * 0.105, h * 0.115)
            let shape = RoundedRectangle(cornerRadius: min(5, h * 0.135))
            ZStack {
                shape.fill(gold ? Color.brown : Color(red: 0.51, green: 0.49, blue: 0.38))
                shape.fill(LinearGradient(colors: gold ? [.sun, Color(red: 1, green: 0.89, blue: 0.52), .brass] :
                                            [.parchment, Color(red: 1, green: 0.995, blue: 0.92), Color(red: 0.87, green: 0.84, blue: 0.72)],
                                            startPoint: .top, endPoint: .bottom)).padding(.bottom, thick)
                Text(shown).font(.system(size: font, weight: .heavy, design: .rounded)).monospacedDigit()
                    .tracking(-font * 0.045).foregroundStyle(Color.well).lineLimit(1).minimumScaleFactor(0.48)
                    .padding(.horizontal, w * 0.05).offset(y: h > 24 ? 0.6 : -0.35)
                if h >= 19 && w >= 14 {
                    ForEach([0.21,0.79], id: \.self) { fraction in
                        Capsule().fill(Color.well).frame(width: loop * 1.16, height: loop * 1.45)
                            .overlay { Capsule().fill(LinearGradient(colors: [.brown, .parchment, .brass], startPoint: .leading, endPoint: .trailing)).frame(width: loop * 0.73, height: loop * 1.35).offset(y: -loop * 0.2) }
                            .position(x: fraction * w, y: loop * 0.95)
                    }
                }
                shape.fill(Color.black.opacity(0.39 * sin(t * .pi)))
            }
            .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), perspective: 0.21)
            if abs(angle) > 80 {
                Capsule().fill(Color.brass).frame(width: w, height: thick).position(x: w/2, y: h/2)
            }
        }
    }
}

struct FlipCard: View {
    let value: String
    let font: CGFloat
    var gold = false
    @State private var old = ""
    @State private var step = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius: min(6, h * 0.15)).fill(Color.well)
                    .shadow(color: .black.opacity(0.55), radius: 1, y: 1)
                CardLeaf(previous: old, value: value, progress: step, end: step, gold: gold, font: font)
                    .padding(.horizontal, w > 32 ? 2 : 0.5).padding(.vertical, h > 30 ? 2 : 0.5)
                if w > 32 && h > 25 {
                    HStack {
                        Nail().frame(width: 4, height: 4)
                        Spacer()
                        Nail().frame(width: 4, height: 4)
                    }
                }
            }
        }
        .onChange(of: value) { before, _ in
            old = before
            withAnimation(reduce ? nil : .easeInOut(duration: Motion.flipTime)) { step += 1 }
        }
    }
}
