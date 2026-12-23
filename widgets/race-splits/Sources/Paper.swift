import SwiftUI

extension Color {
    static let ink = Color(red: 0.055, green: 0.104, blue: 0.148)
    static let vermilion = Color(red: 0.92, green: 0.222, blue: 0.098)
    static let brick = Color(red: 0.68, green: 0.135, blue: 0.04)
    static let gold = Color(red: 1, green: 0.811, blue: 0.21)
    static let stock = Color(red: 1, green: 0.982, blue: 0.92)
}
extension Font {
    static func bib(_ size: CGFloat) -> Font { .system(size: size, weight: .black).width(.compressed) }
    static func stamp(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy).width(.condensed) }
}

struct Checks: View {
    var rows = 3
    var body: some View {
        Canvas { ctx, s in
            let side = s.height / CGFloat(rows)
            guard side > 0 else { return }
            for x in 0..<Int(s.width/side) {
                for y in 0..<rows where (x+y).isMultiple(of: 2) {
                    let r = CGRect(x: CGFloat(x)*side, y: CGFloat(y)*side, width: side, height: side)
                    ctx.fill(Path(r), with: .foreground)
                }
            }
        }
    }
}

struct Stock: View {
    var yellow = false
    var body: some View {
        LinearGradient(colors: yellow ?
            [Color.gold, Color(red: 1,green: 0.897,blue: 0.43), .gold, .gold.opacity(0.93)] :
            [.stock, Color(red: 0.955, green: 0.925, blue: 0.852), .stock, .white],
            startPoint: .topLeading, endPoint: .bottomTrailing)
        .overlay {
            Canvas { ctx, size in
                var seed: UInt64 = 23
                func next() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 40)/16777216
                }
                var path = Path()
                for _ in 0..<Int(size.width*size.height/27) {
                    let p = CGPoint(x: next()*size.width, y: next()*size.height)
                    path.move(to: p)
                    path.addLine(to: CGPoint(x: p.x+next()*1.8, y: p.y+next()-0.5))
                }
                ctx.stroke(path, with: .color(.ink.opacity(0.085)), lineWidth: 0.65)
            }
        }
    }
}

struct Pin: View {
    var reverse = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let steel = LinearGradient(colors: [.gray,.white,Color(white: 0.68),.white,.gray], startPoint: .top, endPoint: .bottom)
            ZStack(alignment: .leading) {
                Capsule().strokeBorder(Color.ink.opacity(0.6), lineWidth: w*0.095)
                Capsule().strokeBorder(steel, lineWidth: w*0.06)
                Circle().fill(steel).frame(width: w*0.33,height: w*0.33)
                    .overlay(Circle().fill(Color.ink).padding(w*0.09))
                RoundedRectangle(cornerRadius: w*0.1).fill(steel)
                    .frame(width: w*0.35,height: w*0.32).offset(x: w*0.65)
            }.frame(width: w, height: w*0.34)
                .rotationEffect(.degrees(reverse ? 32 : -32))
                .position(x: w/2, y: g.size.height/2)
                .shadow(color: .black.opacity(0.6), radius: 0.7, y: 1)
        }
    }
}

struct BibTop: View {
    var title: String
    var big = false
    var urgent = false
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let wide = g.size.width > 100
            let pin = min(h * 0.83, big ? 31 : 20)
            let show = g.size.width > 60 && h > 12 && (title.count < 13 || g.size.width > 92)
            let flags = !show && ((g.size.width > 42 && title.count <= 6) || title.count <= 4)
            let flagSize: CGFloat = g.size.width > 42 ? 8 : 4
            HStack(spacing: 1) {
                if show { Pin().frame(width: pin) }
                if flags { Checks(rows:2).frame(width:flagSize,height:4) }
                if big { Checks().frame(width: 36, height: 18) }
                Text(title.uppercased()).font(.bib(max(10,h * (big ? 0.65 : 0.78)))).italic()
                    .lineLimit(1).minimumScaleFactor(0.62).frame(maxWidth: .infinity)
                if big { Checks().frame(width: 36, height: 18) }
                if flags { Checks(rows:2).frame(width:flagSize,height:4) }
                if show { Pin(reverse: true).frame(width: pin) }
            }.foregroundStyle(.white)
                .padding(.horizontal, big ? 12 : wide ? 4 : 2)
                .frame(width: g.size.width, height: h)
                .background(LinearGradient(colors: urgent ? [.ink,.brick] : [.vermilion, .vermilion, .brick],
                                             startPoint: .top, endPoint: .bottom))
        }
    }
}

struct Weave: View {
    var body: some View {
        Color.ink.overlay {
            Canvas { ctx, s in
                var mesh = Path()
                for x in stride(from: -s.height, to: s.width, by: 4) {
                    mesh.move(to: CGPoint(x:x, y:0))
                    mesh.addLine(to: CGPoint(x:x+s.height,y:s.height))
                }
                ctx.stroke(mesh, with: .color(.white.opacity(0.11)), style: StrokeStyle(lineWidth: 1.5, dash: [3,2]))
            }
        }
    }
}

struct Lip: View {
    let turns: CGFloat
    var body: some View {
        GeometryReader { g in
            let d = g.size.height
            let edge = d*0.47
            ZStack(alignment: .trailing) {
                RoundedRectangle(cornerRadius: edge/2).fill(LinearGradient(colors: [
                    Color(red:0.63, green:0.32, blue:0.04), .gold,
                    Color(red:1,green:0.97,blue:0.7), .gold, Color(red:0.8,green:0.45,blue:0.04),.brick
                ], startPoint: .top, endPoint: .bottom))
                Capsule().fill(Color.ink.opacity(0.16)).frame(height: max(0.5,d*0.08))
                    .offset(y: sin(turns*6.283)*d*0.39)
                Ellipse().fill(Color.ink.opacity(0.88))
                    .overlay(Ellipse().strokeBorder(.yellow.opacity(0.85), lineWidth: max(0.5,d*0.085)))
                    .frame(width: edge)
            }
        }.shadow(color: .black.opacity(0.37), radius: 1.4, y: 1)
    }
}

struct TicketButton: ButtonStyle {
    var active = false
    var red = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.stamp(14)).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 6).frame(minHeight: 27)
            .foregroundStyle(active ? .white : Color.ink)
            .background {
                RoundedRectangle(cornerRadius: 5)
                    .fill(active ? (red ? Color.brick : .ink) : .stock)
                    .shadow(color: .ink.opacity(0.26), radius: 0.6, y: configuration.isPressed ? 0 : 1.5)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.ink.opacity(0.28)))
            }.offset(y: configuration.isPressed ? 1 : 0)
    }
}

struct Tear: View {
    var body: some View {
        Canvas { ctx, size in
            var line = Path()
            line.move(to: CGPoint(x: 0,y: 2))
            line.addLine(to: CGPoint(x: size.width,y: 2))
            ctx.stroke(line, with: .color(.ink.opacity(0.35)), style: StrokeStyle(lineWidth: 1.4, dash: [4,3]))
        }.frame(height: 4)
    }
}
