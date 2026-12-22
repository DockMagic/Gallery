import SwiftUI
import AppKit

func fittedName(_ title: String, font: NSFont, width: CGFloat) -> String {
    func fits(_ value: String) -> Bool {
        (value as NSString).size(withAttributes: [.font: font]).width <= width
    }
    if fits(title) { return title }
    var prefix = ""
    for character in title {
        if !fits(prefix + String(character) + "…") { break }
        prefix.append(character)
    }
    return prefix.trimmingCharacters(in: .whitespaces) + "…"
}


let graphite = Color(red: 0.13, green: 0.19, blue: 0.22)
let lead = Color(red: 0.32, green: 0.35, blue: 0.34)
let paper = Color(red: 0.976, green: 0.958, blue: 0.886)
let vermilion = Color(red: 0.76, green: 0.24, blue: 0.11)

func lettering(_ size: CGFloat = 11, _ weight: Font.Weight = .medium) -> Font {
    .system(size: size, weight: weight, design: .monospaced)
}
func serif(_ size: CGFloat) -> Font { .custom("Baskerville-Bold", size: size) }

extension Kind {
    var ink: Color {
        switch self {
        case .focus: Color(red: 0.09, green: 0.35, blue: 0.40)
        case .meeting: Color(red: 0.58, green: 0.24, blue: 0.16)
        case .pause: Color(red: 0.47, green: 0.32, blue: 0.06)
        case .personal: Color(red: 0.29, green: 0.31, blue: 0.53)
        }
    }
    var wash: Color {
        switch self {
        case .focus: Color(red: 0.70, green: 0.84, blue: 0.81)
        case .meeting: Color(red: 0.95, green: 0.77, blue: 0.65)
        case .pause: Color(red: 0.96, green: 0.86, blue: 0.56)
        case .personal: Color(red: 0.81, green: 0.80, blue: 0.87)
        }
    }
}

extension Path {
    mutating func line(_ x: CGFloat, _ y: CGFloat, _ xx: CGFloat, _ yy: CGFloat) {
        move(to: CGPoint(x: x, y: y))
        addLine(to: CGPoint(x: xx, y: yy))
    }
}

struct Vellum: View {
    var body: some View {
        Canvas { ctx, s in
            for n in 1...2 {
                var p = Path()
                let step = CGFloat(n == 1 ? 14 : 70)
                for x in stride(from: 0.0, through: s.width, by: step) { p.line(x, 0, x, s.height) }
                for y in stride(from: 0.0, through: s.height, by: step) { p.line(0, y, s.width, y) }
                ctx.stroke(p, with: .color(Kind.focus.ink.opacity(0.10)), lineWidth: 0.6)
            }
            var grain = Path()
            for i in 1...1700 {
                let x = CGFloat(i * 7919 % 997) / 997 * s.width
                let y = CGFloat(i * i * 313 % 2347) / 2347 * s.height
                grain.line(x, y, x + CGFloat(i % 5), y - 0.6)
            }
            ctx.stroke(grain, with: .color(lead.opacity(0.08)), lineWidth: 0.5)
        }
        .background(LinearGradient(colors: [paper, Color(red: 0.955, green: 0.928, blue: 0.84)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .allowsHitTesting(false)
    }
}

struct Hatch: View {
    var kind: Kind
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var p = Path()
            if kind == .pause {
                for y in stride(from: 2.0, through: h, by: 4) { p.line(0,y,w,y) }
            } else {
                let step: CGFloat = kind == .meeting ? 7 : 5
                for x in stride(from: -h, through: w+h, by: step) {
                    if kind != .personal { p.line(x, h, x+h, 0) }
                    if kind != .focus { p.line(x, 0, x+h, h) }
                    if kind == .personal { p.line(x+1.6,0,x+h+1.6,h) }
                }
            }
            ctx.stroke(p, with: .color(kind.ink.opacity(0.9)), lineWidth: 0.85)
        }
        .background(kind.wash)
        .clipped()
    }
}

// A scale triangle with a sharpened red pencil.
struct Tools: View {
    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width/48, y: s.height/48)
            var p = Path()
            p.line(4, 3, 4, 43)
            p.addLine(to: .init(x: 44, y: 43))
            p.closeSubpath()
            p.line(11, 20, 11, 36)
            p.addLine(to: .init(x: 27, y: 36))
            p.closeSubpath()
            ctx.fill(p, with: .color(Kind.pause.wash), style: FillStyle(eoFill: true))
            for i in 1...8 {
                let x = CGFloat(i*4 + 4)
                p.line(x,43,x,i%2 == 0 ? 39 : 41)
            }
            ctx.stroke(p, with: .color(graphite), lineWidth: 1.35)
            ctx.translateBy(x: 42, y: 4)
            ctx.rotate(by: .degrees(41))
            var pen = Path(CGRect(x:-3,y:0,width:6,height:35))
            ctx.fill(pen, with: .color(vermilion))
            pen.line(-3,35,0,43)
            pen.addLine(to: CGPoint(x: 3,y: 35))
            pen.line(-3,5,3,5)
            pen.line(-1,40,1,40)
            ctx.stroke(pen, with: .color(graphite), lineWidth: 1.4)
            var glint = Path()
            glint.line(-1.3,6,-1.3,34)
            ctx.stroke(glint, with: .color(paper.opacity(0.8)), lineWidth: 1)
        }
        .aspectRatio(1,contentMode: .fit)
    }
}

struct Needle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.line(0,0,rect.width,0)
        p.addLine(to: .init(x:rect.midX,y:rect.height))
        p.closeSubpath()
        return p
    }
}

struct DraftButton: ButtonStyle {
    var dark = false
    var danger = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 10).frame(height: 29)
            .foregroundStyle(dark ? paper : (danger ? vermilion : graphite))
            .background(dark ? graphite : paper)
            .border(danger ? vermilion : graphite, width: 1)
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
