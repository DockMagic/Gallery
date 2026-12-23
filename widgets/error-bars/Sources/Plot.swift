import SwiftUI

enum Ink {
    static let black = Color(red: 0.075, green: 0.092, blue: 0.094)
    static let teal = Color(red: 0, green: 0.436, blue: 0.419)
    static let light = Color(red: 0.23, green: 0.69, blue: 0.65)
    static let dark = Color(red: 0.0, green: 0.29, blue: 0.28)
    static let paper = Color(red: 0.997, green: 0.994, blue: 0.976)
    static let secondary = Color(white: 0.35)
    static let rule = black.opacity(0.18)
}

struct PlotScale {
    let bottom: Double
    let span: Double
    let step: Double
    let ticks: [Double]

    init(_ rows: [Series], _ bars: Bars) {
        var lo = Double.infinity, hi = -Double.infinity
        for row in rows {
            let s = row.stats
            let error = s.radius(bars) ?? 0
            lo = min(lo, s.values.min() ?? s.mean, s.mean-error)
            hi = max(hi, s.values.max() ?? s.mean, s.mean+error)
        }
        if !lo.isFinite || !hi.isFinite { lo = 0; hi = 1 }
        if hi <= lo {
            let pad = lo == 0 ? 1 : abs(lo)*0.1
            hi += pad
            lo -= pad
        }
        let width = hi-lo
        let rough = width/4
        let power = pow(10.0, floor(log10(rough)))
        let unit = ([1.0, 2, 2.5, 5, 10].first { $0*power >= rough*0.87 } ?? 10)*power
        step = unit
        let start = floor(lo/unit)
        let end = ceil(hi/unit)
        let lower = min(lo, start*unit)
        bottom = lower
        span = max(width, end*unit-lower)
        ticks = (0...8).map { start+Double($0) }.filter { $0 <= end }.map { $0*unit }
    }

    func fraction(_ value: Double) -> CGFloat {
        min(1, max(0, (value-bottom)/span))
    }

    func label(_ value: Double) -> String {
        // Allow the half-step in ticks such as 0.0425 or 0.000125.
        let places = 1 - Int(floor(log10(step)))
        let magnitude = abs(value)
        let exponent = magnitude > 0 && (magnitude < 0.0001 || magnitude >= 100000)
            ? Int(floor(log10(magnitude))) : 0
        return Figures.number(value, digits: min(16,max(2,places + exponent)))
    }
}

struct DotMark {
    var x: CGFloat
    var y: CGFloat
    var flagged: Bool
    var index: Int
}

struct PlotColumn {
    let center: CGFloat
    let mean: CGFloat
    let length: CGFloat?
    let width: CGFloat
    let dots: [DotMark]
    let radius: CGFloat
    let overlapping: Int

    init(series: Series, rect: CGRect, scale: PlotScale, mode: Bars, tiny: Bool) {
        let s = series.stats
        let w = rect.width
        let h = rect.height
        func y(_ v: Double) -> CGFloat { rect.maxY - scale.fraction(v)*h }
        mean = y(s.mean)
        length = s.radius(mode).map { $0 / scale.span * h }
        width = tiny ? max(3.7, min(26, w*0.36, h*0.82)) : min(33, w*0.32)
        center = rect.midX + (tiny ? w*0.245 : min(32, w*0.24))
        let cloud = rect.midX - (tiny ? w*0.194 : min(23, w*0.18))
        let half = min(cloud-rect.minX, center-width/2-cloud)
        let order = s.values.indices.sorted { s.values[$0] > s.values[$1] }
        let minRadius: CGFloat = tiny ? 1.15 : 2.45
        var r = tiny ? min(4.6, max(minRadius, min(w*0.063,h*0.094))) : (s.n > 80 ? minRadius : 4.65)
        var result: [DotMark] = []
        var collisions = 0
        // First pack marks in horizontal lanes. Only shrink if the current radius
        // would hide a reading. Coincident observations still enter the plot.
        repeat {
            result.removeAll(keepingCapacity: true)
            collisions = 0
            let inset = r * (s.flags.isEmpty ? 1.05 : 1.7)
            let room = max(0, half-inset-0.55)
            let lanes = min(20, Int(room/(r*2.08)))
            let strideX = lanes > 0 ? min(r*2.35,room/CGFloat(lanes)) : 0
            var occupied = Array(repeating: -CGFloat.infinity, count: 2*lanes+1)
            for i in order {
                let target = y(s.values[i])
                let flagged = s.flags.contains(i)
                let space = r * (flagged ? 3.5 : 2.15)
                let slot: Int
                if let open = occupied.firstIndex(where: { target-$0 >= space }) {
                    slot = open
                } else {
                    slot = occupied.indices.min { occupied[$0] < occupied[$1] } ?? 0
                    if target-occupied[slot] < 1.25*r { collisions += 1 }
                }
                let side = slot.isMultiple(of: 2) ? 1.0 : -1.0
                let jitter = CGFloat((slot+1)/2) * strideX * side
                let offset: CGFloat
                if lanes == 0 && tiny {
                    // Two alternating tracks preserve the separate dots on a side glyph.
                    let safe = max(0, half-r*(flagged ? 1.65 : 1.05)-0.12)
                    offset = (result.count.isMultiple(of: 2) ? -1 : 1)*min(safe,1.15*r)
                } else {
                    offset = slot == 0 ? (CGFloat(i%3)-1)*strideX*0.10 : 0
                }
                occupied[slot] = target
                result.append(DotMark(x: cloud+jitter+offset, y: target, flagged: flagged, index: i))
            }
            if collisions == 0 || r <= minRadius { break }
            r = max(minRadius,r*0.82)
        } while true
        radius = r
        dots = result
        overlapping = collisions
    }
}

struct Plot: View {
    let rows: [Series]
    let bars: Bars
    let tiny: Bool
    let still: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let scale = PlotScale(rows, bars)
            let micro = tiny && size.width < 19
            let left: CGFloat = tiny ? (micro ? 0 : 4) : 66
            let top: CGFloat = tiny ? max(micro ? 2.75 : 3.5, size.height*0.19) : min(42, size.height*0.18)
            let hasFlag = rows.contains { !$0.stats.flags.isEmpty }
            let margin: CGFloat = tiny ? min(10,max(3.5,size.height*(hasFlag ? 0.142 : 0.105))) : 11
            let lower: CGFloat = tiny ? (micro ? 2.75 : margin+1.5) : 36
            let width = max(1, size.width-left-(tiny ? 0 : 6))
            let height = max(1, size.height-top-lower)
            let pitch = width/CGFloat(max(1, rows.count))
            let parts = rows.enumerated().map { i,row in
                PlotColumn(series: row, rect: CGRect(x: left+CGFloat(i)*pitch, y: top, width: pitch, height: height),
                           scale: scale, mode: bars, tiny: tiny)
            }
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ weight: CGFloat, dashed: Bool = false) {
                        var path = Path()
                        path.move(to: a)
                        path.addLine(to: b)
                        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: weight, dash: dashed ? [3,4] : []))
                    }
                    if !micro {
                        let base = top+height+margin
                        let end = left+width-1
                        line(CGPoint(x: left, y: tiny ? 1 : top-12), CGPoint(x: left, y: base), Ink.black, 1.5)
                        line(CGPoint(x: left-0.75, y: base), CGPoint(x: end, y: base), Ink.black, 1.5)
                        for tick in scale.ticks {
                            let y = top + height*(1-scale.fraction(tick))
                            if !tiny {
                                line(CGPoint(x: left+1, y: y), CGPoint(x: end, y: y), Ink.rule, 0.9, dashed: true)
                            }
                            line(CGPoint(x: left-(tiny ? 2.6 : 5), y: y), CGPoint(x: left, y: y), Ink.black, tiny ? 1 : 1.5)
                        }
                    }
                }
                if !tiny {
                    ForEach(scale.ticks.indices, id: \.self) { i in
                        let tick = scale.ticks[i]
                        Text(scale.label(tick))
                            .font(.system(size: 12, weight: .medium)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.84)
                            .frame(width: left-10, alignment: .trailing)
                            .position(x: (left-10)/2, y: top+height*(1-scale.fraction(tick)))
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, series in
                        HStack(spacing: 4) {
                            Text(series.group.name).lineLimit(1).truncationMode(.middle)
                            if parts[i].overlapping > 0 {
                                Text("+\(parts[i].overlapping)").foregroundStyle(Ink.teal).fixedSize()
                                    .help("Additional overlapping measurements")
                            }
                        }.font(.system(size: 13, weight: .semibold))
                            .frame(width: max(1,pitch-5))
                            .position(x: left+pitch*(CGFloat(i)+0.5), y: size.height-10)
                            .help(series.group.name)
                    }
                }
                if tiny, let extra = parts.first?.overlapping, extra > 0, size.width >= 44, top >= 15 {
                    Text("+\(extra)").font(.system(size: 10,weight: .semibold).width(.condensed))
                        .foregroundStyle(Ink.teal).fixedSize().padding(.horizontal,1)
                        .background(Ink.paper).position(x: size.width*0.68,y: 4)
                }
                MovingMarks(columns: parts, tiny: tiny, progress: reduced || still ? 1 : progress)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .onAppear {
            if !still && !reduced {
                withAnimation(.linear(duration: 0.66)) { progress = 1 }
            } else { progress = 1 }
        }
    }
}

struct PlotMotion {
    let time: CGFloat
    var stretch: CGFloat {
        let u = min(1, max(0, (time-0.36)/0.3))
        return 1-(1-u)*(1-u)*(1-u)
    }
    func position(_ dot: DotMark, radius: CGFloat, height: CGFloat, tiny: Bool) -> CGFloat {
        let delay = CGFloat(dot.index%6)*0.022
        let t = max(0,min(1,(time-delay)/0.4))
        let travel = tiny ? min(24, max(10,height*0.5)) : 36+CGFloat(dot.index%5)*11
        let distance = min(max(0, dot.y-radius*(dot.flagged ? 1.85 : 1.1)-1),travel)
        return dot.y - (1-t*t*(3-2*t))*distance
    }
}

struct MovingMarks: View, Animatable {
    let columns: [PlotColumn]
    let tiny: Bool
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { context, size in
            let motion = PlotMotion(time: progress*0.66)
            let stretch = motion.stretch
            for column in columns {
                let r = column.radius
                let x = column.center, y = column.mean
                let extent = column.length ?? 0
                let thickness = tiny ? max(1.15, min(3.0, column.width*0.115,extent*0.42)) : max(1.35,min(2.65,extent*0.36))
                func stroke(_ rect: CGRect) {
                    let shadow = rect.offsetBy(dx: 0, dy: tiny ? 0.28 : 0.52)
                    context.fill(Path(roundedRect: shadow, cornerRadius: 0.65), with: .color(Ink.dark.opacity(0.55)))
                    let gradient = Gradient(colors: [Ink.light,Ink.teal,Ink.dark])
                    context.fill(Path(roundedRect: rect, cornerRadius: 0.65),
                                 with: .linearGradient(gradient, startPoint: CGPoint(x: rect.minX,y: rect.minY),
                                                       endPoint: CGPoint(x: rect.maxX,y: rect.maxY)))
                }
                if extent > 0, stretch > 0 {
                    let dy = extent*stretch
                    let cap = column.width*0.69*stretch
                    stroke(CGRect(x: x-thickness/2, y: y-dy, width: thickness, height: dy*2))
                    for cy in [y-dy,y+dy] {
                        stroke(CGRect(x: x-cap/2, y: cy-thickness/2, width: cap, height: thickness))
                    }
                }
                let band = thickness*1.36
                stroke(CGRect(x: x-column.width/2, y: y-band/2, width: column.width, height: band))
                for dot in column.dots {
                    let py = motion.position(dot,radius: r,height: size.height,tiny: tiny)
                    let box = CGRect(x: dot.x-r,y: py-r,width: r*2,height: r*2)
                    let highlight = CGPoint(x: dot.x-0.34*r, y: py-0.42*r)
                    context.fill(Path(ellipseIn: box.offsetBy(dx: 0,dy: tiny ? 0.4 : 1.1)), with: .color(.black.opacity(0.22)))
                    context.fill(Path(ellipseIn: box), with: .radialGradient(Gradient(colors: [Color(white: 0.38),Ink.black,.black]),
                                                                  center: highlight, startRadius: 0, endRadius: r*1.25))
                    if dot.flagged {
                        let ring = box.insetBy(dx: -r*0.60, dy: -r*0.60)
                        context.stroke(Path(ellipseIn: ring), with: .color(Ink.teal), lineWidth: tiny ? 1.3 : 2)
                    }
                }
            }
        }
    }
}
