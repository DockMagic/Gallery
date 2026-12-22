import DockMagicKit
import SwiftUI

struct BinaryDots: DockWidget {
    let id = "binary-dots"
    let name = "Binary Dots"
    let symbol = "circle.grid.3x3.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 360, height: 368)
        return PopupSizing(preferred: size, min: size, max: size)
    }

    func tile(_ c: TileContext) -> some View {
        let wide = c.edge == .bottom && c.size.width >= 1.45 * c.size.height
        return ClockFace(seconds: wide, preview: c.isPreview, visible: c.dockVisible) { time in
            Board(time: time, count: wide ? 6 : 4, selection: nil, animateSeconds: c.isHovered && !c.isPreview)
                .tileValue(time.label(seconds: wide))
        }
        .overlay {
            RoundedRectangle(cornerRadius: c.size.height * 0.15)
                .strokeBorder(c.isPopupOpen ? Color.orange : Color.white.opacity(c.isHovered ? 0.85 : 0),
                              lineWidth: c.isPopupOpen ? 2 : 1)
        }
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.07 : 0)
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .padding(1)
    }

    func popup(_ c: PopupContext) -> some View {
        ClockFace(seconds: true, preview: c.isPreview, visible: true) { time in
            Lesson(time: time)
        }
    }
}

struct DotTime {
    static let weights = [8,4,2,1]
    let digits: [Int]

    init(_ date: Date, zone: TimeZone = .autoupdatingCurrent) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour,.minute,.second], from: date)
        digits = [parts.hour!, parts.minute!, parts.second!].flatMap { [$0 / 10, $0 % 10] }
    }

    func lit(_ column: Int, _ weight: Int) -> Bool { digits[column] & weight != 0 }
    func equation(_ column: Int) -> String {
        let terms = Self.weights.filter { lit(column, $0) }.map(String.init)
        return (terms.isEmpty ? "Empty" : terms.joined(separator: " + ")) + " = " + String(digits[column])
    }
    func label(seconds: Bool) -> String {
        (0..<(seconds ? 3 : 2)).map { "\(digits[$0*2])\(digits[$0*2+1])" }.joined(separator: ":")
    }
}

private struct ClockFace<Content: View>: View {
    let seconds: Bool
    let preview: Bool
    let visible: Bool
    let content: (DotTime) -> Content

    var body: some View {
        if preview {
            content(DotTime(Date(timeIntervalSince1970: 19*3600 + 37*60 + 56), zone: .gmt))
        } else if visible {
            let step: Double = seconds ? 1 : 60
            let start = floor(Date.now.timeIntervalSince1970 / step) * step
            TimelineView(.periodic(from: Date(timeIntervalSince1970: start), by: step)) { tick in
                content(DotTime(tick.date))
            }
        } else {
            content(DotTime(.now))
        }
    }
}

private struct Lesson: View {
    let time: DotTime
    @State private var selected = 1
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Binary Dots").font(.system(size: 18, weight: .semibold, design: .rounded))
                Spacer()
                Text("24 HOUR").font(.system(size: 11, weight: .bold)).tracking(1.3).opacity(0.65)
            }.frame(height: 24)
            Spacer()
            Board(time: time, count: 6, selection: $selected)
                .frame(height: 196)
            HStack(spacing: 0) {
                ForEach(0..<6) { i in
                    if i == 2 || i == 4 { Text(":").opacity(0.5).frame(width: 16) }
                    Button { selected = i } label: {
                        Text(String(time.digits[i]))
                            .frame(width: 40, height: 46)
                            .background(selected == i ? Color.orange.opacity(0.22) : .clear,
                                        in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .accessibilityLabel(columnName(i) + ", " + String(time.digits[i]))
                }
            }.font(.system(size: 34, weight: .medium, design: .rounded).monospacedDigit())
            .padding(.top, 6)
            Spacer()
            Text(time.equation(selected))
                .font(.system(size: 18, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(Color(red: 1, green: 0.77, blue: 0.44))
            Text("Select a column to add its marble values.")
                .font(.system(size: 13)).opacity(0.78).padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(Color(red: 0.11, green: 0.085, blue: 0.08))
    }
}

private func columnName(_ i: Int) -> String {
    ["Hours", "Minutes", "Seconds"][i/2] + (i.isMultiple(of: 2) ? " tens" : " ones")
}

enum DotMotion {
    static func animates(column: Int, interactive: Bool, reduced: Bool) -> Bool {
        !reduced && (column < 4 || interactive)
    }
}

private struct Board: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let time: DotTime
    let count: Int
    let selection: Binding<Int>?
    var animateSeconds = true
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let lesson = selection != nil
            let dx = lesson ? 40 : w / (count == 6 ? 7.4 : 4.9)
            let dy = lesson ? 38 : h / 4.55
            let diameter = min(dx,dy) * 0.82
            let gap = lesson ? 16 : dx * 0.46
            let radius = h * (lesson ? 0.085 : 0.15)
            ZStack {
                BoardArt.wood.resizable()
                if lesson {
                    ForEach(0..<3) { pair in
                        Text(["HOURS","MINUTES","SECONDS"][pair])
                            .tracking(1).position(x: w/2 + CGFloat(pair-1)*(2*dx+gap), y: 18)
                    }
                    ForEach(0..<4) { row in
                        ForEach(0..<2) { side in
                            Text(String(DotTime.weights[row]))
                                .position(x: side == 0 ? 14 : w-14, y: 53 + CGFloat(row)*dy)
                        }
                    }
                }
                ForEach(0..<count, id: \.self) { i in
                    let offset = CGFloat(i) - CGFloat(count-1)/2
                    let group = CGFloat(i/2) - CGFloat(count/2-1)/2
                    VStack(spacing: 0) {
                        ForEach(DotTime.weights, id: \.self) { bit in
                            Socket(on: time.lit(i, bit), amber: i % 2 == 1,
                                   animate: DotMotion.animates(column: i, interactive: animateSeconds, reduced: reduce))
                                .equatable()
                                .frame(width: diameter, height: diameter)
                                .frame(width: dx, height: dy)
                        }
                    }
                    .background {
                        if selection?.wrappedValue == i {
                            Capsule().fill(.white.opacity(0.23))
                                .overlay(Capsule().stroke(.white.opacity(0.82), lineWidth: 1.4))
                                .padding(.vertical,-4)
                        }
                    }
                    .overlay {
                        if let selection {
                            Button { selection.wrappedValue = i } label: {
                                Color.clear.contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel(columnName(i))
                        }
                    }
                    .position(x: w/2 + dx*offset + gap*group, y: lesson ? 110 : h/2)
                }
            }
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(Color(red: 0.24, green: 0.11, blue: 0.05))
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(
                LinearGradient(colors: [.white.opacity(0.64), .brown.opacity(0.3), .black.opacity(0.52)], startPoint: .top, endPoint: .bottom), lineWidth: lesson ? 3 : 1))
        }
    }
}

private struct Wood: View, Equatable {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            for i in 0..<104 {
                let n = Double(i)
                var grain = Path()
                for j in 0...32 {
                    let x = Double(j)/32
                    let y = n/100 + 0.012*sin(x*8+n/9) + 0.006*cos(x*13+n/5) + 0.003*sin(n*37+x*4)
                    let point = CGPoint(x: x*w, y: y*h)
                    if j == 0 { grain.move(to: point) } else { grain.addLine(to: point) }
                }
                let ink = i%3 == 0 ? Color.white : Color(red: 0.39, green: 0.16, blue: 0.03)
                context.stroke(grain, with: .color(ink.opacity(0.1+0.08*sin(n*39))), lineWidth: h*0.007)
            }
        }
        .background(LinearGradient(colors: [Color(red: 1, green: 0.8, blue: 0.53),
            Color(red: 0.88, green: 0.57, blue: 0.31), Color(red: 0.96, green: 0.7, blue: 0.4),
            Color(red: 0.74, green: 0.41, blue: 0.21)], startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

// Rasterize the grain and glass once. A tick only changes the affected sprites.
@MainActor
private enum BoardArt {
    static let wood = render(Wood(), width: 672, height: 400)
    static let hole = render(SocketArt(amber: nil))
    static let blue = render(SocketArt(amber: false))
    static let amber = render(SocketArt(amber: true))

    private static func render(_ view: some View, width: CGFloat = 128, height: CGFloat = 128) -> Image {
        let renderer = ImageRenderer(content: view.frame(width: width, height: height))
        guard let bitmap = renderer.cgImage else { return Image(systemName: "circle.fill") }
        return Image(decorative: bitmap, scale: 1)
    }
}

private struct SocketArt: View {
    let amber: Bool?
    var body: some View {
        GeometryReader { g in
            let d = g.size.width / 1.25
            ZStack {
                if let amber {
                    ZStack {
                        Circle().fill(RadialGradient(colors: amber ?
                            [Color.yellow, .orange, Color(red: 0.78, green: 0.26, blue: 0), Color(red: 0.4, green: 0.1, blue: 0)] :
                            [.cyan, .blue, Color(red: 0, green: 0.14, blue: 0.49), Color(red: 0, green: 0.04, blue: 0.19)],
                            center: UnitPoint(x: 0.62,y: 0.8), startRadius: 0, endRadius: d*0.68))
                        Circle().strokeBorder(.white.opacity(0.35), lineWidth: d*0.035)
                        Ellipse().fill(.white.opacity(0.91)).frame(width: d*0.32,height: d*0.17)
                            .rotationEffect(.degrees(-32)).offset(x: -d*0.16,y: -d*0.23)
                        Circle().fill(.white.opacity(0.76)).frame(width: d*0.09).offset(x: d*0.08,y: -d*0.29)
                    }
                    .padding(d*0.025)
                    .shadow(color: .black.opacity(0.6), radius: d*0.045, y: d*0.05)
                } else {
                    Circle().fill(LinearGradient(colors: [.black, Color(red: 0.34, green: 0.16, blue: 0.07), .brown], startPoint: .top, endPoint: .bottom))
                        .shadow(color: .white.opacity(0.65), radius: d*0.02, y: d*0.055)
                    Circle().fill(Color.black.opacity(0.33)).padding(d*0.09)
                }
            }
            .frame(width: d, height: d)
            .position(x: g.size.width/2, y: g.size.height/2)
        }
    }
}

private struct Socket: View, Equatable {
    let on: Bool
    let amber: Bool
    let animate: Bool

    var body: some View {
        GeometryReader { g in
            let d = g.size.width
            ZStack {
                BoardArt.hole.resizable()
                if on || animate {
                    (amber ? BoardArt.amber : BoardArt.blue).resizable()
                        .rotationEffect(.degrees(on ? 0 : -75))
                        .scaleEffect(on ? 1 : 0.25)
                        .offset(y: on ? 0 : d * 0.36)
                        .opacity(on ? 1 : 0)
                        .animation(animate ? .easeInOut(duration: 0.18) : nil, value: on)
                }
            }
            .frame(width: d * 1.25, height: d * 1.25)
            .position(x: d/2, y: d/2)
        }
    }
}
