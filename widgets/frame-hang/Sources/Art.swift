import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double(rgb >> 16)/255,green:Double((rgb >> 8)&255)/255,blue:Double(rgb&255)/255)
    }
}
let cream = Color(0xfff1cf), brass = Color(0xffca75), ink = Color(0x102c31), coral = Color(0xff9874)
struct Wall: View {
    var body: some View {
        LinearGradient(colors:[Color(0x35716d),Color(0x183c42),ink],startPoint:.topLeading,endPoint:.bottomTrailing)
        .overlay {
            Canvas { g,s in
                for i in stride(from:0.0,to:s.width,by:19) {
                    g.fill(Path(CGRect(x:i,y:0,width:1,height:s.height)),with:.color(.black.opacity(0.09)))
                    g.fill(Path(CGRect(x:i+1,y:0,width:1,height:s.height)),with:.color(.white.opacity(0.04)))
                }
            }
        }
    }
}
struct PrintArt: View {
    var index: Int
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height, u = min(w,h)
            let warm = index%3 == 1
            func box(_ inset:Double,_ color:Color) {
                g.fill(Path(CGRect(origin:.zero,size:s).insetBy(dx:u*inset,dy:u*inset)),with:.color(color))
            }
            box(0,Color(0x65371f))
            box(0.019,brass)
            box(0.055,Color(0x9a5227))
            box(0.083,cream)
            let r = CGRect(origin:.zero,size:s).insetBy(dx:u*0.16,dy:u*0.16)
            g.clip(to:Path(r))
            box(0,warm ? Color(0xffad77):Color(0x9bd8d6))
            let x = r.minX+r.width*(index%2 == 0 ? 0.68:0.34)
            g.fill(Path(ellipseIn:CGRect(x:x-u*0.115,y:r.minY+r.height*0.12,width:u*0.23,height:u*0.23)),with:.color(warm ? cream:Color(0xff6342)))
            for k in 0...2 {
                let y = r.minY+r.height*(0.51+Double(k)*0.19)
                var p = Path()
                p.move(to:CGPoint(x:0,y:y))
                for j in 0...36 {
                    let t = Double(j)/36
                    let wave = sin(t*7+Double(index)+Double(k)*2.1)*0.14 + cos(t*15)*0.022
                    p.addLine(to:CGPoint(x:t*w,y:y+wave*r.height))
                }
                p.addLine(to:CGPoint(x:w,y:h))
                p.addLine(to:CGPoint(x:0,y:h))
                p.closeSubpath()
                let shades = warm ? [0xd86342,0x964038,0x412f39]:[0x4e9b96,0x236675,0x103445]
                g.fill(p,with:.color(Color(shades[k])))
            }
        }
    }
}
struct Hanging: View {
    var index:Int
    var pivot:Double = 0.05
    var pulse:Int
    var preview:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var angle = 0.0
    var body: some View {
        PrintArt(index:index)
            .overlay {
                Canvas { g, size in
                    let w = size.width, h = size.height
                    guard min(w,h) >= 10 else { return }
                    let y = h * pivot
                    let side = pivot > 0.7 ? y-h*0.26 : y+h*0.26
                    var wire = Path()
                    wire.move(to:CGPoint(x:w*0.08,y:side))
                    wire.addLine(to:CGPoint(x:w/2,y:y))
                    wire.addLine(to:CGPoint(x:w*0.92,y:side))
                    g.stroke(wire,with:.color(ink.opacity(0.9)),lineWidth:w > 28 ? 2:1)
                    g.stroke(wire,with:.color(brass),lineWidth:w > 28 ? 0.85:0.45)
                }
            }
            .shadow(color:.black.opacity(0.5),radius:2.3,x:1.4,y:2.6)
            .rotationEffect(.degrees(reduced ? 0:angle),anchor:UnitPoint(x:0.5,y:pivot))
            .task(id:pulse) {
                guard !preview && !reduced else { return }
                withAnimation(.easeOut(duration:0.16)) { angle = index.isMultiple(of:2) ? 14 : -14 }
                try? await Task.sleep(for:.milliseconds(165))
                guard !Task.isCancelled else { return }
                withAnimation(.interpolatingSpring(mass:1,stiffness:175,damping:7,initialVelocity:0)) { angle = 0 }
            }
    }
}
struct Spirit: View {
    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius:h*0.22).fill(LinearGradient(colors:[cream,brass,Color(0xd58a21)],startPoint:.top,endPoint:.bottom))
                HStack {
                    ForEach(0..<2) { i in
                        Circle().fill(ink).frame(width:h*0.5,height:h*0.5)
                        if i == 0 { Spacer() }
                    }
                }.padding(.horizontal,h*0.35)
                Capsule().fill(Color(0xbbe458)).overlay(Capsule().strokeBorder(ink,lineWidth:1))
                    .frame(width:h*2.9,height:h*0.81)
                Capsule().fill(.white).frame(width:h*0.78,height:h*0.46)
                HStack(spacing:h*0.96) {
                    Rectangle().fill(ink).frame(width:1)
                    Rectangle().fill(ink).frame(width:1)
                }.frame(height:h*0.78)
            }
        }
    }
}
struct Nail: View {
    var body: some View {
        Circle().fill(LinearGradient(colors:[cream,brass,Color(0xb57524)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Circle().strokeBorder(ink,lineWidth:0.8))
            .shadow(color:.black.opacity(0.55),radius:1,y:1)
    }
}
struct NailIcon: View {
    var body: some View {
        ZStack {
            Capsule().fill(brass).frame(width:2,height:8)
            Capsule().fill(cream).frame(width:7,height:2).offset(y:-3)
        }.rotationEffect(.degrees(37))
    }
}
struct Vacancy: View {
    var body: some View {
        GeometryReader { geo in
            let u = min(geo.size.width,geo.size.height)
            let d = min(9,max(3,u*0.18))
            Rectangle().strokeBorder(cream.opacity(0.85),style:StrokeStyle(lineWidth:u > 40 ? 1.6:1,dash:[max(2,u*0.08),max(1,u*0.05)]))
                .overlay { Nail().frame(width:d,height:d).position(x:geo.size.width/2,y:geo.size.height*0.24) }
        }
    }
}
struct TileRow {
    let shown:[Mark]
    let scale, spacing, width: Double
    init(_ marks:[Mark], _ w:Double, _ h:Double) {
        let gap = min(4,max(1,w*0.04))
        var items = Array(marks.prefix(max(1,Int(w/9))))
        var ratio = 0.0
        var span = 0.0
        while !items.isEmpty {
            let height = items.map(\.h).max() ?? 1
            let total = items.reduce(0){ $0+$1.w }
            let gaps = Double(items.count-1)*gap
            ratio = min(h*0.68/height,(w*0.89-gaps)/(total+height*0.42))
            span = total*ratio+gaps
            if items.count == 1 || ratio*height >= min(9,h*0.46) { break }
            items.removeLast()
        }
        shown = items
        scale = ratio
        spacing = gap
        width = span
    }
    func x(_ i:Int)->Double {
        shown.prefix(i).reduce(0.0){$0+$1.w*scale+spacing}+shown[i].w*scale/2-width/2
    }
}
struct Miniature: View {
    let marks:[Mark]
    var pulse:Int
    var preview:Bool
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width,h = geo.size.height
            let level = h >= 31 && w >= 45
            let row = TileRow(marks,w,level ? h*0.81:h)
            let y = h*(level ? 0.57:0.47)
            if marks.isEmpty {
                Vacancy().frame(width:min(w*0.7,h*0.72),height:h*0.72).position(x:w/2,y:h/2)
            } else {
                ForEach(row.shown.indices,id:\.self) { i in
                    let m = row.shown[i]
                    let x = w/2+row.x(i)
                    let d = min(6,max(2,m.w*row.scale*0.18))
                    Hanging(index:i,pivot:m.drop/m.h,pulse:pulse,preview:preview)
                        .frame(width:m.w*row.scale,height:m.h*row.scale).position(x:x,y:y)
                    Nail().frame(width:d,height:d).position(x:x,y:y+(m.drop-m.h/2)*row.scale)
                }
                if level {
                    let t = min(w/7,h*0.115)
                    Spirit().frame(width:t*5.7,height:t).position(x:w/2,y:h*0.125)
                }
            }
        }
    }
}
