import SwiftUI

struct Fader: View {
    let name: String
    let icon: String
    let level: Int
    let change: (Int) -> Void
    @State private var dragging = false
    @State private var offset = 0.0
    @State private var hover = false
    @FocusState private var focus: Bool

    static func value(y: Double, height: Double) -> Int {
        let fraction = (y - 14)/max(1,height-28)
        return Int((100 * (1-min(1,max(0,fraction)))).rounded())
    }
    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 17,weight: .semibold)).frame(height: 20)
            Text(name).font(.system(size: 12,weight: .bold)).lineLimit(1)
            GeometryReader { geo in
                slider(Double(geo.size.width), Double(geo.size.height))
            }
            Text("\(level)%").font(.system(size: 13,weight: .bold,design: .monospaced))
                .foregroundStyle(focus ? Color(0xa03710) : .ink)
        }
        .frame(maxWidth: .infinity)
        .focusable().focused($focus).focusEffectDisabled()
        .onKeyPress(.upArrow) { change(min(100,level+1)); return .handled }
        .onKeyPress(.downArrow) { change(max(0,level-1)); return .handled }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name).accessibilityValue("\(level) percent")
        .accessibilityAdjustableAction { direction in change(max(0,min(100,level + (direction == .increment ? 5 : -5)))) }
    }

    private var cap: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(LinearGradient(colors: [Color(0x75706b),Color(0x2f2c2a),Color(0x161413),Color(0x433e39), Color(0x0f0e0c)], startPoint: .top,endPoint: .bottom))
            .overlay {
                VStack(spacing: 2) {
                    Rectangle().fill(.black.opacity(0.85)).frame(height: 1)
                    Rectangle().fill(.black.opacity(0.85)).frame(height: 1)
                    Rectangle().fill(Color(0xff6d26)).frame(height: 3)
                    Rectangle().fill(.black.opacity(0.85)).frame(height: 1)
                    Rectangle().fill(.black.opacity(0.85)).frame(height: 1)
                }.padding(.horizontal,2)
            }
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.black,lineWidth: 1))
            .frame(width: 42,height: 24).shadow(color: .black.opacity(0.57),radius: 2,y: 3)
            .brightness(dragging || hover ? 0.1 : 0)
    }
    private func slider(_ w: Double, _ h: Double) -> some View {
        let y = 14 + (h-28)*Double(100-level)/100
        return ZStack {
            Canvas { ctx, _ in
                for i in 0...20 {
                    let length: Double = i%5 == 0 ? 15 : (i%2 == 0 ? 10 : 6)
                    let row = 14 + Double(i)/20 * (h-28)
                    for x in [w/2-9-length,w/2+9] {
                        ctx.fill(Path(CGRect(x: x,y: row-0.5,width: length,height: i%5 == 0 ? 1.5 : 0.8)),with: .color(Color.ink.opacity(0.72)))
                    }
                }
            }
            Capsule().fill(Color(0x161412)).frame(width: 8,height: h-20)
                .shadow(color: .white.opacity(0.88),radius: 0.6,x: 0.5,y: 1)
            Capsule().fill(Color(0xc94c1c)).frame(width: 2,height: h-14-y).position(x: w/2,y: (h-14+y)/2)
            cap.position(x: w/2,y: y)
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
            let distance = drag.startLocation.y-y
            if !dragging { offset = abs(distance) <= 12 ? distance : 0 }
            dragging = true
            focus = true
            change(Self.value(y: drag.location.y-offset,height: h))
        }.onEnded { _ in dragging = false })
        .onHover { hover = $0 }
    }
}
