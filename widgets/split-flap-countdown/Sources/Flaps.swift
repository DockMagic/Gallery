import SwiftUI

extension Color {
    static let cream = Color(red: 1, green: 0.958, blue: 0.835)
    static let signal = Color(red: 1, green: 0.793, blue: 0.195)
    static let housing = Color(red: 0.072, green: 0.077, blue: 0.083)
    static let secondaryInk = Color(red: 0.70, green: 0.70, blue: 0.67)
}

struct FlapStrip: View {
    let text: String
    let count: Int
    let pitch: CGFloat
    let height: CGFloat
    let font: CGFloat
    var ink: Color = .cream
    var delay: Double = 0
    var centered = false
    var trailing = false
    var active = true

    static func cells(_ text: String, count: Int, centered: Bool, trailing: Bool) -> [String] {
        let letters = text.prefix(count).map(String.init)
        let extra = count - letters.count
        let start = centered ? extra / 2 : trailing ? extra : 0
        return Array(repeating: "", count: start) + letters + Array(repeating: "", count: extra-start)
    }

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var previous: String?
    @State private var turn = 0
    var plain = false

    var body: some View {
        let letters = Self.cells(text, count: count, centered: centered, trailing: trailing)
        let old = Self.cells((active && !reduced ? previous : nil) ?? text, count: count, centered: centered, trailing: trailing)
        PrintedStrip(letters: letters, old: old, pitch: pitch, height: height, font: font, ink: ink,
                     plain: plain, turn: turn, phase: Double(turn))
            .frame(width: pitch * CGFloat(count), height: height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .onChange(of: text) { value, _ in
                guard active && !reduced else { previous = nil; return }
                // Advance from the last resting position without a reset frame.
                let id = turn + 1
                withAnimation(.linear(duration: FlapMotion.duration(count)).delay(delay), completionCriteria: .removed) {
                    previous = value
                    turn = id
                } completion: {
                    if turn == id { previous = nil }
                }
            }
    }
}

enum FlapMotion {
    static func duration(_ count: Int) -> Double { 0.24 + Double(count-1)*0.022 }
    static func progress(_ phase: Double, index: Int, count: Int) -> Double {
        min(1,max(0,(phase * duration(count) - Double(index)*0.022) / 0.24))
    }
}

private struct PrintedStrip: View, Animatable {
    let letters: [String]
    let old: [String]
    let pitch: CGFloat
    let height: CGFloat
    let font: CGFloat
    let ink: Color
    let plain: Bool
    let turn: Int
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let w = pitch - min(2, pitch*0.105)
            let h = height / 2
            let bounds = CGRect(x: -w/2, y: -h, width: w, height: height)
            let card = Path(roundedRect: bounds, cornerRadius: min(2.4,w*0.16))
            let paper = GraphicsContext.Shading.linearGradient(Gradient(stops: [
                .init(color: Color(white: 0.254), location: 0),
                .init(color: Color(white: 0.175), location: 0.499),
                .init(color: Color(white: 0.228), location: 0.501),
                .init(color: Color(white: 0.15), location: 1)
            ]), startPoint: CGPoint(x: 0,y: -h), endPoint: CGPoint(x: 0,y: h))
            func face(_ ctx: GraphicsContext, _ value: String, rotating: Bool = false) {
                var layer = ctx
                if plain && rotating {
                    layer.fill(Path(CGRect(x: -pitch/2, y: -h, width: pitch, height: height)), with: .color(.housing))
                } else if !plain {
                    layer.fill(card, with: paper)
                    layer.fill(Path(CGRect(x: -w*0.4,y: -h,width: w*0.8,height: 0.5)), with: .color(.white.opacity(0.14)))
                }
                if !value.isEmpty && value != " " {
                    let label = layer.resolve(Text(verbatim: value)
                        .font(plain ? .system(size: font, weight: .bold, design: .monospaced) : .system(size: font, weight: .bold).width(.condensed))
                        .monospacedDigit().foregroundColor(ink))
                    let extent = label.measure(in: CGSize(width: 500, height: 500))
                    layer.scaleBy(x: min(1,(plain ? pitch : w-min(1, w*0.1))/max(1,extent.width)), y: 1)
                    layer.draw(label, at: .zero, anchor: .center)
                }
            }
            for i in letters.indices {
                var cell = context
                cell.translateBy(x: pitch * (Double(i)+0.5), y: h)
                let t = FlapMotion.progress(phase - Double(turn) + 1, index: i, count: letters.count)
                if old[i] == letters[i] || t >= 1 || t <= 0 {
                    face(cell, t <= 0 ? old[i] : letters[i])
                } else {
                    // Project the swinging half about the centre spindle. Only the
                    // incoming top and outgoing bottom can be seen behind it.
                    let upper = Path(CGRect(x: -pitch/2,y: -h,width: pitch,height: h))
                    let lower = Path(CGRect(x: -pitch/2,y: 0,width: pitch,height: h))
                    var top = cell
                    top.clip(to: upper)
                    face(top,letters[i])
                    var bottom = cell
                    bottom.clip(to: lower)
                    face(bottom,old[i])
                    let front = t < 0.5
                    let angle = pow(min(t,1-t)*2,1.45) * .pi/2
                    var leaf = cell
                    leaf.scaleBy(x: 1 + 0.05*sin(angle), y: max(0.001,cos(angle)))
                    leaf.clip(to: front ? upper : lower)
                    face(leaf,front ? old[i] : letters[i], rotating: true)
                    if !plain { leaf.fill(card, with: .color(.black.opacity(0.42*sin(angle)))) }
                }
                if !plain {
                    let line = height >= 40 ? 1.0 : 0.6
                    cell.fill(Path(CGRect(x: -w/2,y: -line/2,width: w,height: line)), with: .color(.black.opacity(w < 7 ? 0.38 : 0.72)))
                    if w > 11 {
                        for x in [-w/2, w/2-1.1] {
                            cell.fill(Path(CGRect(x: x,y: -2,width: 1.1,height: 4)), with: .color(.black.opacity(0.72)))
                        }
                    }
                }
            }
        }
    }
}
