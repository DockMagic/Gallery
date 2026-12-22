import SwiftUI

extension Color {
    init(chalk hex: Int) {
        self.init(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
    }
    static let cream = Color(chalk: 0xfffae8)
    static let butter = Color(chalk: 0xffda79)
    static let sea = Color(chalk: 0x90e3ce)
    static let rose = Color(chalk: 0xffa695)
    static let ink = Color(chalk: 0x172e2d)
    static let faded = Color(chalk: 0xb8c9be)
    static func magnet(_ index: Int) -> Color {
        [.rose, .sea, .butter, Color(chalk: 0xb5cafa), Color(chalk: 0xe4bbec)][index % 5]
    }
}
extension Font {
    static func chalk(_ size: CGFloat) -> Font { .custom("Chalkduster", size: size) }
    static func hand(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "ChalkboardSE-Bold" : "ChalkboardSE-Regular", size: size)
    }
}
struct Slate: View {
    var rim: CGFloat = 7
    var radius: CGFloat = 15
    var body: some View {
        let frame = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let face = RoundedRectangle(cornerRadius: radius-rim*0.55, style: .continuous)
        ZStack {
            frame.fill(LinearGradient(colors: [Color(chalk:0xf0bd82),Color(chalk:0xa8683d),Color(chalk:0xd2945a),Color(chalk:0x875130)],startPoint:.topLeading,endPoint:.bottomTrailing))
            Canvas { ctx, size in
                for i in 1..<Int(size.height) {
                    let y = CGFloat(i)
                    var p = Path()
                    p.move(to: CGPoint(x:0,y:y))
                    p.addQuadCurve(to: CGPoint(x:size.width,y:y+sin(y)),control: CGPoint(x:size.width*0.4,y:y+2*cos(y)))
                    ctx.stroke(p,with:.color(i%2 == 0 ? .black.opacity(0.14):.white.opacity(0.18)),lineWidth:0.45)
                }
            }.clipShape(frame)
            frame.strokeBorder(Color.cream.opacity(0.35),lineWidth:0.7)
            ZStack {
                face.fill(RadialGradient(colors: [Color(chalk:0x304c48),Color(chalk:0x233c39),Color(chalk:0x192d2b)],center:UnitPoint(x:0.39,y:0.32),startRadius:0,endRadius:rim > 4 ? 410:80))
                Canvas { ctx, s in
                    var seed = 27
                    func rand() -> CGFloat {
                        seed = (seed * 48271) % 2147483647
                        return CGFloat(seed % 10000)/10000
                    }
                    for _ in 0..<Int(s.width*s.height/30) {
                        let r = CGRect(x:rand()*s.width,y:rand()*s.height,width:rand()*1.6+0.2,height:rand()*0.9+0.1)
                        ctx.fill(Path(r),with:.color(.cream.opacity(rand()*0.12)))
                    }
                    for _ in 0..<Int(s.width/2) {
                        let x = rand()*s.width, y = rand()*s.height
                        var p = Path()
                        p.move(to:.init(x:x-54,y:y+14))
                        p.addQuadCurve(to:.init(x:x+35,y:y-10),control:.init(x:x-3,y:y-6))
                        ctx.stroke(p,with:.color(.white.opacity(0.01)),style:StrokeStyle(lineWidth:rand()*9,lineCap:.round))
                    }
                }.clipShape(face)
                face.strokeBorder(.black.opacity(0.32),lineWidth:rim*0.32)
                face.strokeBorder(Color(chalk:0x482e19).opacity(0.75),lineWidth:rim*0.12)
            }.padding(rim)
        }.allowsHitTesting(false)
    }
}

struct Scribble: View {
    var color: Color = .cream
    var body: some View {
        Canvas { ctx,s in
            for i in 0...1 {
                var p = Path()
                p.move(to: CGPoint(x:0,y:1))
                p.addQuadCurve(to:CGPoint(x:s.width,y:1),control:CGPoint(x:s.width*0.55,y:i == 1 ? 2.6:0))
                ctx.stroke(p,with:.color(color.opacity(i == 1 ? 0.5:0.8)),lineWidth:i == 1 ? 0.55:1.1)
            }
        }.frame(height:3)
    }
}

enum Sketch {
    case plate, pot, broom, shirt, bin, plant, list, wait, house, check, cloth, chalk
    static func forChore(_ s: String) -> Sketch {
        let word = s.lowercased()
        for (pic, keys): (Sketch,[String]) in [
            (.plate,["dish","plate","cup"]),(.plant,["water","plant","garden"]),
            (.shirt,["wash","laundry","cloth","fold"]),(.bin,["bin","trash","recycl","garbage"]),
            (.pot,["cook","meal","lunch","dinner","prep","kitchen"]),(.broom,["floor","sweep","clean","mop","vacuum","dust"])
        ] where keys.contains(where: { word.contains($0) }) { return pic }
        return .list
    }
}

struct Doodle: View {
    let kind: Sketch
    var size: CGFloat
    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x:s.width/48,y:s.height/48)
            func paint(_ p: Path, _ color: Color, _ w: CGFloat = 2.3, _ fill: Color? = nil) {
                if let fill { ctx.fill(p, with:.color(fill)) }
                ctx.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
                var ghost = ctx
                ghost.translateBy(x:0.7,y:-0.8)
                ghost.stroke(p,with:.color(color.opacity(0.48)),lineWidth:0.9)
            }
            func line(_ a: [CGFloat], _ c: Color = .cream, _ w: CGFloat = 2.3, _ fill: Color? = nil) {
                var p = Path()
                for i in stride(from:0,to:a.count,by:2) {
                    let point = CGPoint(x:a[i],y:a[i+1])
                    if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                paint(p,c,w,fill)
            }
            func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Color = .cream) {
                paint(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),color,2)
            }
            func sparkle(_ x: CGFloat,_ y: CGFloat) {
                line([x-3,y,x+3,y],.butter,1.8)
                line([x,y-4,x,y+4],.butter,1.8)
            }
            switch kind {
            case .pot:
                line([9,21,11,36,15,40,33,40,37,36,39,21,9,21],.cream,2.6)
                line([6,20,13,16,32,16,42,20],.cream)
                line([20,15,20,12,27,12,27,15],.butter)
                line([9,25,3,25,5,29,10,29],.rose)
                line([39,25,45,25,43,29,38,29],.rose)
                line([15,25,16,33,18,35],.sea,1.7)
                for x: CGFloat in [13,24,34] { line([x,9,x-1.5,6,x+1,3],.cream,1.7) }
                line([11,44,36,44],.butter,1.4)
            case .plate:
                oval(4,11,32,32)
                oval(9,16,22,22,.sea)
                line([14,27,15,24,18,22],.cream,1.8)
                oval(30,4,8,8,.sea)
                oval(39,15,5,5,.sea)
                sparkle(8,7)
                sparkle(39,34)
            case .broom:
                line([20,24,35,4,38,6,24,26],.butter,2.8)
                line([4,34,14,29,17,22,27,28,24,38,19,44,10,40,4,34])
                line([17,27,25,32],.rose)
                line([11,38,16,33],.butter,1.6)
                line([16,40,20,35],.butter,1.6)
                sparkle(9,14)
                sparkle(37,32)
            case .plant:
                line([12,26,36,26,32,42,16,42,12,26],.rose)
                line([13,31,34,31],.rose)
                line([24,25,24,17,28,10,39,6,36,16,30,20,24,20],.sea)
                line([23,22,13,20,8,10,18,12,23,18],.sea)
                sparkle(16,5)
            case .shirt:
                line([18,7,11,9,3,19,11,25,15,21,14,41,35,41,34,21,38,25,45,18,36,9,30,7,27,12,21,12,18,7],.sea)
                line([24,21,30,21,30,26,27,28,24,26,24,21],.butter,1.7)
            case .bin:
                line([10,14,14,42,34,42,38,14,10,14])
                line([6,13,42,13],.butter,3)
                line([18,11,19,6,29,6,30,11],.butter)
                for x: CGFloat in [19,25,31] { line([x,20,x-1,35],.sea) }
            case .list:
                line([15,8,8,8,8,43,39,43,39,8,33,8])
                line([17,5,31,5,31,12,17,12,17,5],.butter)
                for y: CGFloat in [21,32] {
                    line([13,y,16,y+3,21,y-4],.sea,2.8)
                    line([26,y,33,y],.cream)
                }
            case .house:
                line([3,23,24,5,45,23],.butter,3.5)
                line([9,23,9,41,39,41,39,23],.cream,3)
                line([24,34,16,26,18,22,21,22,24,25,27,22,30,22,32,26,24,34],.rose,2,.rose)
            case .wait:
                line([10,6,38,6,33,17,19,31,14,41,35,41,31,32,16,17,10,6])
                line([18,15,29,15,24,21,18,15],.butter,2,.butter)
                line([19,37,24,33,29,37],.butter,2,.butter)
            case .check:
                line([6,24,19,37,43,9],.sea,6)
            case .cloth:
                line([5,8,40,4,44,34,36,42,5,39,5,8],.cream,2,.sea)
                line([11,9,13,38,18,38,16,8],.ink,1.6)
                line([6,30,41,26,42,31,6,35],.ink,1.6)
            case .chalk:
                line([4,37,33,6,42,13,12,44,4,37],.cream,2,.cream)
                line([10,34,16,39],.butter,2)
            }
        }.frame(width:size,height:size).accessibilityHidden(true)
    }
}

// The old ink disappears under a swaying cloth. Fresh strokes follow the chalk tip.
private struct Wipe: AnimatableModifier {
    var progress: CGFloat
    let writing: Bool
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func body(content: Content) -> some View {
        content.mask { if progress == (writing ? 1:0) { Color.white } else { maskView } }.overlay {
            if progress > 0 && progress < 1 {
                GeometryReader { g in tool(g.size) }.clipped().allowsHitTesting(false)
            }
        }
    }
    var maskView: some View {
            Canvas { ctx,s in
                let edge = progress * (s.width+12) - 6
                var area = Path()
                let side = writing ? 0.0 : s.width
                area.move(to:CGPoint(x:side,y:0))
                for i in 0...Int(s.height)+1 {
                    let y = CGFloat(i)
                    let x = edge + sin(y*1.8)*1.5 + cos(y*0.29)*3
                    area.addLine(to:CGPoint(x:x,y:y))
                }
                area.addLine(to:CGPoint(x:side,y:s.height))
                ctx.fill(area,with:.color(.white))
            }
    }
    func tool(_ size: CGSize) -> some View {
        let d: CGFloat = min(size.height*0.84, writing ? (size.height > 100 ? 38:22):(size.height > 100 ? 69:34))
        let x: CGFloat = progress * size.width + (writing ? d*0.30:0)
        let amplitude: CGFloat = size.height > 100 ? 0.40 : writing ? 0.19:0.1
        let y: CGFloat = size.height * (0.5 + amplitude*sin(progress*24))
        let angle = Double(12*sin(progress*14))
        let opacity = Double(min(1, min(progress,1-progress)*8))
        return ZStack {
            Canvas { ctx,s in
                for i in 0..<7 {
                    let dy: CGFloat = sin(CGFloat(i)*4+progress*14)*d*0.38
                    let r = CGRect(x:x-d*0.5-CGFloat(i)*1.6,y:y+dy,width:1.6,height:1.6)
                    ctx.fill(Path(ellipseIn:r),with:.color(.cream.opacity(0.54)))
                }
            }
            Doodle(kind:writing ? .chalk:.cloth,size:d)
                .rotationEffect(.degrees(angle)).position(x:x,y:y)
        }.opacity(opacity)
    }
}
extension View {
    func rewrite(_ key: String, enabled: Bool) -> some View {
        let draw = AnyTransition.modifier(active: Wipe(progress:0,writing:true),identity:Wipe(progress:1,writing:true))
        let erase = AnyTransition.modifier(active: Wipe(progress:1,writing:false),identity:Wipe(progress:0,writing:false))
        return ZStack {
            self.id(key).transition(enabled ? .asymmetric(insertion:draw.animation(.easeInOut(duration:0.39).delay(0.19)),removal:erase.animation(.easeInOut(duration:0.32))) : .identity)
        }.animation(enabled ? .linear(duration:0.58):nil,value:key)
    }
}
