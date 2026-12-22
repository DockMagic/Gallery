import SwiftUI

struct Table {
    let size: CGSize
    var w: CGFloat { size.width }
    var h: CGFloat { size.height }
    var k: CGFloat { min(w/668,h/610) }
    var gap: CGFloat { 10*k }
    var edge: CGFloat { 22*k }
    var width: CGFloat { (w-2*edge-5*gap)/6 }
    var height: CGFloat { min(width*1.38, h*0.225) }
    var top: CGFloat { 79*k }
    var lampHeight: CGFloat { 110*k }
    var lampWidth: CGFloat { (w-2*edge-width-5*gap)/4 }
    var start: CGFloat { top+lampHeight+21*k }
    var bottom: CGFloat { h-120*k }
    var step: CGFloat { (bottom-start-height)/5 }
    var jar: CGRect { CGRect(x:w-edge-width,y:top,width:width,height:lampHeight) }
    func lamp(_ i: Int) -> CGRect {
        CGRect(x:edge+CGFloat(i)*(lampWidth+gap),y:top,width:lampWidth,height:lampHeight)
    }
    func slot(_ i: Int) -> CGRect {
        CGRect(x:edge+CGFloat(i)*(width+gap),y:start,width:width,height:height)
    }
    func center(_ id: Int, _ b: Board) -> CGPoint {
        for (i,column) in b.columns.enumerated() {
            if let idx = column.firstIndex(of:id) {
                return CGPoint(x:slot(i).midX,y:slot(i).midY+CGFloat(idx)*step)
            }
        }
        return b.jar == id ? jar.center : lamp(id/9).center
    }
    func target(_ point: CGPoint, _ id: Int, _ b: Board) -> Int? {
        if jar.insetBy(dx:-gap/2,dy:-gap).contains(point) { return 7 }
        if lamp(id/9).insetBy(dx:-gap/2,dy:-gap).contains(point) { return id/9 }
        return nil
    }
}
extension CGRect {
    var center: CGPoint { CGPoint(x:midX,y:midY) }
}

struct LampView: View {
    let s: Species
    let b: Board
    let k: CGFloat
    let highlight: Bool
    var body: some View {
        let i = s.rawValue
        let n = b.lamps[i].count
        let lit = n == 9
        let label = b.last(i).map { String($0) } ?? "Any"
        let outline = RoundedRectangle(cornerRadius:11*k,style:.continuous)
        VStack(spacing:0) {
            HStack(spacing:5*k) {
                Image(systemName:s.mark).font(.system(size:12*k))
                Text(s.name).font(.system(size:16*k,weight:.semibold,design:.serif))
            }.foregroundStyle(s.light)
            Spacer(minLength:0)
            HStack(spacing:7*k) {
                Lantern(colour:s.light,lit:lit)
                    .frame(width:35*k,height:56*k)
                    .shadow(color:s.light.opacity(lit ? 0.9:0.35),radius:lit ? 8:4)
                if lit {
                    Text("Lit").font(.system(size:21*k,weight:.semibold,design:.serif))
                } else {
                    HStack(spacing:2*k) {
                        Image(systemName:b.up(i) ? "arrow.up":"arrow.down").font(.system(size:17*k,weight:.bold))
                            .foregroundStyle(s.light)
                        Text(label).font(.system(size:(label == "Any" ? 16:23)*k,weight:.semibold,design:.serif))
                    }.frame(width:53*k)
                }
            }.foregroundStyle(Color.vellum)
            Spacer(minLength:0)
            HStack(spacing:7*k) {
                ForEach(0..<3) { group in
                    HStack(spacing:3*k) {
                        ForEach(0..<3) { dot in
                            Circle().fill(group*3+dot < n ? s.light : s.light.opacity(0.24))
                                .frame(width:6*k,height:6*k)
                        }
                    }
                }
            }
        }
        .padding(.vertical,10*k)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(outline.fill(LinearGradient(colors:[s.light.opacity(highlight ? 0.3:lit ? 0.22:0.1),Color.night.opacity(0.5)],startPoint:.top,endPoint:.bottom)))
        .overlay(outline.strokeBorder(s.light.opacity(highlight || lit ? 1:0.53),lineWidth:highlight ? 2.5:1))
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("\(s.name) lamp, \(n) of 9. " + (lit ? "Lit" : label == "Any" ? (b.up(i) ? "Start rising" : "Start falling") : (b.up(i) ? "Higher than " : "Lower than ") + label))
    }
}

struct MothCard: View {
    let m: Moth
    let table: Table
    let front: Bool
    let hover: Bool
    var body: some View {
        let s = m.species
        let k = table.k
        let shape = RoundedRectangle(cornerRadius:8*k,style:.continuous)
        let head = front ? min(32*k,table.step) : table.step
        VStack(spacing:0) {
            HStack(spacing:4*k) {
                Text(String(m.rank)).font(.system(size:21*k,weight:.bold,design:.serif))
                Image(systemName:s.mark).font(.system(size:13*k,weight:.semibold))
                Spacer(minLength:0)
                HStack(spacing:2*k) {
                    ForEach(0..<3) { j in
                        Capsule().fill(s.pigment).frame(width:3*k,height:(j == 1 ? 12:7)*k)
                    }
                }
            }.foregroundStyle(s.ink)
            .padding(.horizontal,10*k).frame(height:head)
            if front {
                Specimen(kind:s)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .padding(.horizontal,5*k)
                    .rotationEffect(.degrees(hover ? -6:0))
                HStack(spacing:4*k) {
                    ForEach(0..<2) { side in
                        Rectangle().fill(s.ink.opacity(0.55)).frame(width:18*k,height:0.8)
                        if side == 0 { Rectangle().fill(s.ink).frame(width:4*k,height:4*k).rotationEffect(.degrees(45)) }
                    }
                }.frame(height:18*k).padding(.bottom,4*k)
            } else { Spacer(minLength:0) }
        }
        .frame(width:table.width,height:table.height)
        .background(shape.fill(LinearGradient(colors:[Color(ink:0xfff5d9),Color(ink:0xf1deb8),Color(ink:0xffefce)],startPoint:.topLeading,endPoint:.bottomTrailing)))
        .overlay(shape.strokeBorder(hover ? .white : Color(ink:0xaf865a),lineWidth:hover ? 2:1))
        .overlay(shape.inset(by:3*k).stroke(s.ink.opacity(0.45),lineWidth:0.7))
        .shadow(color:.black.opacity(0.43),radius:front ? 4:1.6,y:front ? 4:-1)
    }
}

// Animate the wing beat independently from the arcing path.
struct Departure: View, Animatable {
    var progress: CGFloat
    let kind: Species
    let k: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        ZStack {
            ForEach(0..<3) { j in moth(j) }
        }.allowsHitTesting(false)
    }
    func moth(_ j: Int) -> some View {
        let t: CGFloat = max(0,min(1,progress*1.25-CGFloat(j)*0.12))
        let side = CGFloat(j-1)
        let beat: CGFloat = cos(t * CGFloat.pi * (5+CGFloat(j)))
        let x: CGFloat = k*(side*47*t+sin(t*10)*10)
        let y: CGFloat = k*(-105*t+side*8*sin(t*6))
        let angle: CGFloat = 22*side+12*sin(t*9)
        let alpha: CGFloat = min(1,t*10,(1-t)*3)
        return Specimen(kind:kind,spread:0.26+0.74*abs(beat))
            .frame(width:38*k,height:32*k)
            .rotationEffect(.degrees(Double(angle)))
            .scaleEffect(0.55+0.6*sin(t * CGFloat.pi))
            .opacity(Double(alpha)).offset(x:x,y:y)
    }
}

struct Flight: View {
    let kind: Species
    let k: CGFloat
    @State private var progress: CGFloat = 0
    var body: some View {
        Departure(progress:progress,kind:kind,k:k)
            .onAppear { withAnimation(.linear(duration:1.65).delay(0.22)) { progress = 1 } }
    }
}
