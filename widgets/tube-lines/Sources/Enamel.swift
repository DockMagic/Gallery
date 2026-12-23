import SwiftUI

extension Color {
    init(pigment n: Int, lift: Double = 0) {
        func channel(_ c: Int) -> Double { Double(c & 255)/255*(1-abs(lift)) + max(0,lift) }
        self.init(red: channel(n >> 16), green: channel(n >> 8), blue: channel(n))
    }
    static let ink = Color(pigment: 0x102842)
    static let steel = Color(pigment: 0x43596A)
    static let fault = Color(pigment: 0xAC301C)
    static let amber = Color(pigment: 0xFFCB50)
}

struct Porcelain: View {
    var radius: CGFloat = 5
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        shape.fill(LinearGradient(colors: [.white, Color(pigment: 0xF7F7F2), Color(pigment: 0xEBEEEC)], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white, .white.opacity(0.7), Color(pigment: 0xA9B5B9)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
    }
}

struct Wall: View {
    var height: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let w = height * 2.32
            let area = CGRect(origin: .zero, size: size)
            ctx.fill(Path(area), with: .color(Color(pigment: 0x9DA9AD)))
            for row in 0...Int(size.height/height) {
                for col in -1...Int(size.width/w) {
                    let x = CGFloat(col)*w + (row.isMultiple(of: 2) ? 0 : w/2)
                    let y = CGFloat(row)*height
                    let rect = CGRect(x: x, y: y, width: w, height: height).insetBy(dx: 0.85, dy: 0.85)
                    let p = Path(roundedRect: rect, cornerRadius: 2)
                    ctx.fill(p, with: .linearGradient(Gradient(colors: [.white, Color(pigment: 0xE4E9E9), Color(pigment: 0xBCC9CE)]), startPoint: CGPoint(x:x,y:y), endPoint: CGPoint(x:x,y:y+height)))
                    ctx.fill(Path(roundedRect: rect.insetBy(dx: 2, dy: 2), cornerRadius: 1),
                        with: .linearGradient(Gradient(colors: [Color(pigment: 0xFCFCF9), Color(pigment: 0xE5EAE9)]), startPoint: CGPoint(x:x,y:y), endPoint: CGPoint(x:x+6,y:y+height)))
                }
            }
        }
    }
}

struct Rail: View {
    var body: some View {
        LinearGradient(colors: [Color(pigment: 0x244866), .ink, Color(pigment: 0x0A2136)], startPoint: .top, endPoint: .bottom)
    }
}
struct Stud: View {
    var body: some View {
        Circle().fill(LinearGradient(colors: [.white, Color(pigment: 0x8799A1)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Capsule().fill(Color.ink).frame(height: 1.5).padding(1.5).rotationEffect(.degrees(-38)))
            .shadow(color: .black.opacity(0.65), radius: 1, y: 1)
            .frame(width: 8, height: 8)
    }
}

// The two rigid pieces share a fracture path in unshifted coordinates.
private struct Shard: Shape {
    var left: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        let x = r.midX, h = r.height, d = min(h * 0.26, r.width * 0.06)
        let end = left ? r.minX : r.maxX
        let inset = end + (left ? 1 : -1) * min(2,h/3)
        let bend = abs(end-inset)
        p.move(to: CGPoint(x: inset, y: 0))
        p.addLine(to: CGPoint(x: x+d, y: 0))
        p.addLine(to: CGPoint(x: x-d, y: h*0.46))
        p.addLine(to: CGPoint(x: x+d*0.65, y: h*0.54))
        p.addLine(to: CGPoint(x: x-d, y: h))
        p.addLine(to: CGPoint(x: inset, y: h))
        p.addQuadCurve(to: CGPoint(x:end, y:h-bend), control: CGPoint(x:end,y:h))
        p.addLine(to: CGPoint(x:end,y:bend))
        p.addQuadCurve(to: CGPoint(x:inset,y:0), control: CGPoint(x:end,y:0))
        p.closeSubpath()
        return p
    }
}

struct Stripe: View {
    let line: Route
    var broken = false
    var event: Date? = nil
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var latest: Date?
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let paint = Color(pigment: line.paint)
            let starting = event.map { $0 != latest && abs($0.timeIntervalSinceNow) < 0.35 } ?? false
            let gap = broken && (reduce || !starting) ? w * 0.12 : 0
            let finish = LinearGradient(stops: [
                .init(color: Color(pigment:line.paint, lift:0.35), location: 0),
                .init(color: paint, location: 0.27),
                .init(color: paint, location: 0.78),
                .init(color: Color(pigment:line.paint, lift:-0.34), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            ZStack {
                if broken {
                    ForEach([true,false], id: \.self) { left in
                        Shard(left: left).fill(finish)
                            .frame(width:w * 0.76,height:h)
                            .offset(x:(left ? -1 : 1) * gap)
                    }
                } else {
                    RoundedRectangle(cornerRadius:min(2,h/3))
                        .fill(finish).frame(width:w * 0.76,height:h)
                }
            }
            .frame(width:w, height:h)
        }
        .task(id: event) {
            guard let stamp = event, broken, !reduce, stamp != latest,
                  abs(stamp.timeIntervalSinceNow) < 0.35 else { return }
            // Commit the joined frame before separating the two paths.
            do { try await Task.sleep(for: .milliseconds(24)) } catch { return }
            withAnimation(reduce ? nil : .easeInOut(duration: 0.5)) { latest = stamp }
        }
    }
}

struct Train: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/32,y:size.height/32)
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ color:Color) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            box(4,1,24,25,7,.white)
            box(11,3,10,2,1,.ink)
            box(7,7,8,10,2,.ink)
            box(17,7,8,10,2,.ink)
            box(7,20,4,4,2,.ink)
            box(21,20,4,4,2,.ink)
            var tracks = Path()
            tracks.move(to:CGPoint(x:10,y:25))
            tracks.addLine(to:CGPoint(x:5,y:31))
            tracks.move(to:CGPoint(x:22,y:25))
            tracks.addLine(to:CGPoint(x:27,y:31))
            tracks.move(to:CGPoint(x:8,y:29))
            tracks.addLine(to:CGPoint(x:24,y:29))
            ctx.stroke(tracks,with:.color(.white),lineWidth:2.2)
        }.aspectRatio(1,contentMode:.fit)
    }
}
