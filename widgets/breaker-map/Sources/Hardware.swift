import SwiftUI

private func bevel(_ values: [Double], horizontal: Bool = false) -> LinearGradient {
    LinearGradient(colors: values.map { Color(white:$0) }, startPoint: horizontal ? .leading : .top, endPoint: horizontal ? .trailing : .bottom)
}

struct Enclosure: View {
    var mini = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let d = mini ? min(w,h)*0.095 : 7
            ZStack {
                RoundedRectangle(cornerRadius: d*1.4)
                    .fill(bevel([0.95,0.68,0.79,0.64,0.46]))
                    .overlay(RoundedRectangle(cornerRadius:d*1.4).strokeBorder(.white.opacity(0.45)))
                Capsule().fill(bevel([1,0.8,0.54,0.26]))
                    .frame(width:w-d*4,height:d*1.2)
                    .shadow(color:.black.opacity(0.5),radius:d*0.25,y:d*0.22)
                    .position(x:w/2,y:d*1.2)
                ForEach(0..<4) { k in
                    Circle().fill(bevel([0.28,0.9,0.46]))
                        .overlay(Capsule().fill(.black.opacity(0.72)).frame(width:d*0.8,height:d*0.18).rotationEffect(.degrees(k%2 == 0 ? 32 : -42)))
                        .frame(width:d,height:d)
                        .position(x:k%2 == 0 ? d : w-d,y:k<2 ? d : h-d)
                }
            }
        }
    }
}

struct Lever: View {
    var main = false
    var down = false
    var lit = false
    var mini = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let color = main ? Color(red:0.85,green:0.1,blue:0.07) : lit ? amber : Color(white:0.23)
            ZStack {
                RoundedRectangle(cornerRadius:w*0.1).fill(bevel([0.45,0.08,0.25,0.52]))
                    .frame(width:w*0.75)
                VStack(spacing:0) {
                    Rectangle().fill(color).overlay(bevel([1,0.1]).opacity(0.23))
                        .frame(width:w*0.68,height:h*0.24)
                    RoundedRectangle(cornerRadius:w*0.06).fill(color)
                        .overlay(bevel([1,0.45,0.06,0.12]).opacity(0.28))
                        .overlay {
                            if !mini {
                                VStack(spacing:2) {
                                    ForEach(0..<3) { _ in
                                        Capsule().fill(.black.opacity(0.42)).frame(width:w*0.78,height:1)
                                            .shadow(color:.white.opacity(0.7),radius:0,y:1)
                                    }
                                }
                            }
                        }.frame(height:h*0.4)
                        .shadow(color:.black.opacity(0.65),radius:mini ? 0.4 : 1.6,y:mini ? 0.6 : 3)
                }.scaleEffect(x:1,y:down ? 1 : -1)
                .animation(nil,value:down)
                .offset(y:h*(down ? 0.16 : -0.16))
                .animation(reduce ? nil : .easeInOut(duration:0.14),value:down)
            }.frame(width:w,height:h)
        }
    }
}

struct Module: View {
    let number: Int?
    var item = Circuit()
    var lit = false
    var down = false
    var match = false
    var body: some View {
        VStack(spacing:1) {
            HStack(spacing:2) {
                if let number {
                    Text("\(number)").bold()
                    if item.filled { Image(systemName:item.tested == nil ? "questionmark.circle" : "checkmark.circle.fill") }
                } else { Text("MAIN").bold() }
            }.font(.system(size:12)).frame(height:16)
            .frame(maxWidth:.infinity).background(lit || match ? amber : .clear)
            HStack(spacing:1) {
                Lever(main:number == nil,down:down,lit:lit).frame(width:number == nil ? 32 : 24,height:38)
                VStack(spacing:11) {
                    Text("ON")
                    Text("OFF")
                }.font(.system(size:10,weight:.bold)).foregroundStyle(Color(white:0.22))
            }.frame(maxWidth:.infinity).frame(height:46)
            .background(bevel([0.53,0.88,0.98,0.83,0.63]))
            Text(number == nil ? "Supply" : item.rating.isEmpty ? "—" : item.rating)
                .font(.system(size:11,weight:.medium)).lineLimit(1).frame(height:15)
        }.frame(width:number == nil ? 58 : 51,height:81)
        .background(bevel([0.62,0.98,0.93,0.88,0.69],horizontal:true))
        .foregroundStyle(.black)
    }
}

struct MiniPanel: View {
    let slot: Int?
    let count: Int
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            VStack(spacing:h*0.04) {
                HStack(spacing:0.6) {
                    ForEach(-1..<count,id:\.self) { i in
                        Lever(main:i == -1,lit:i == slot,mini:true)
                            .padding(.horizontal,w*0.012).padding(.vertical,h*0.045)
                            .frame(width:i == -1 ? w*0.21 : nil)
                            .background(bevel([0.72,1,0.68]))
                    }
                }.background(.black)
                Rectangle().fill(slot == nil ? Color.white : Color(red:1,green:0.88,blue:0.54)).frame(height:max(1,h*0.12))
            }.padding(.horizontal,w*0.07).padding(.top,h*0.22).padding(.bottom,h*0.11)
            .background(Enclosure(mini:true))
        }
    }
}
