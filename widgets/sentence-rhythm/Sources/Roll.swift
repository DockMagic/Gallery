import SwiftUI

enum Ink {
    static let blue = Color(red:0.066,green:0.19,blue:0.29)
    static let tint = Color(red:0.29,green:0.51,blue:0.61)
    static let red = Color(red:0.73,green:0.205,blue:0.12)
    static let paper = Color(red:0.975,green:0.943,blue:0.835)
    static let light = Color(red:1,green:0.985,blue:0.925)
    static func color(_ length: Length) -> Color {
        switch length { case .short: tint; case .medium: blue; case .long: red }
    }
}

struct Stock: View {
    var body: some View {
        LinearGradient(colors:[Ink.light,Ink.paper,Ink.paper,Ink.light], startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay {
                Canvas { ctx,size in
                    var seed: UInt64 = 337
                    func random() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1
                        return CGFloat(seed >> 40) / 16777216
                    }
                    var fibers = Path()
                    for _ in 0..<Int(size.width * size.height / 25) {
                        let x = random()*size.width, y = random()*size.height
                        fibers.move(to: CGPoint(x:x,y:y))
                        fibers.addLine(to: CGPoint(x:x+1+random()*3,y:y+random()-0.5))
                    }
                    ctx.stroke(fibers,with:.color(Ink.blue.opacity(0.055)),lineWidth:0.6)
                }.allowsHitTesting(false)
            }
    }
}

// The keybed and ruled paper stay fixed behind the moving ink.
struct Keybed: View {
    let keys: Int
    let width: CGFloat
    var offset = 0
    var hasNext = false
    var body: some View {
        Canvas { ctx,size in
            let pitch = size.height / CGFloat(max(1,keys))
            let w = min(width,size.width)
            let bottom = size.height
            func rect(_ x: CGFloat,_ y: CGFloat,_ ww: CGFloat,_ hh: CGFloat,_ color: Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:ww,height:hh)),with:.color(color))
            }
            let space = max(5,(size.width-w)/(size.width > 200 ? 20 : 8))
            for m in 0..<Int(max(0,(size.width-w)/space)) {
                rect(w + CGFloat(m)*space,0,m%4 == 0 ? 1 : 0.65,bottom,Ink.blue.opacity(m%4 == 0 ? 0.21 : 0.11))
            }
            rect(0,0,w,bottom,Ink.blue)
            for i in 0..<keys {
                let y = CGFloat(i)*pitch
                let key = CGRect(x:0.7,y:y+0.35,width:w-1.4,height:pitch-0.7)
                ctx.fill(Path(key),with:.linearGradient(Gradient(colors:[Ink.blue.opacity(0.25),Ink.paper,Ink.light,Ink.paper,Ink.light]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:w,y:y)))
                rect(w-2.6,y+0.35,1.9,pitch-0.7,Ink.blue.opacity(0.21))
                rect(w,y,size.width-w,0.75,Ink.blue.opacity(0.24))
                if (i+offset)%7 == 2 || (i+offset)%7 == 5 { rect(w,y,size.width-w,pitch,Ink.blue.opacity(0.045)) }
            }
            ctx.clip(to: Path(CGRect(origin:.zero,size:size)))
            for i in 0...keys where (i < keys || hasNext) && ![0,4].contains((i+offset)%7) {
                let h = pitch * 0.59, y = CGFloat(i)*pitch-h/2
                let body = CGRect(x:0,y:y,width:w*0.64,height:h)
                ctx.fill(Path(roundedRect:body.offsetBy(dx:0.6,dy:0.65),cornerRadius:1),with:.color(Ink.blue.opacity(0.35)))
                ctx.fill(Path(roundedRect:body,cornerRadius:1),with:.color(Ink.blue))
                rect(0,y+0.5,w*0.54,max(0.45,h*0.17),Ink.light.opacity(0.26))
                rect(w*0.54,y+0.4,w*0.06,h-0.8,Ink.light.opacity(0.17))
            }
            rect(w,0,1,bottom,Ink.red.opacity(0.75))
        }
    }
}

struct Note: View {
    let row: Measure
    let width: CGFloat
    let height: CGFloat
    let preview: Bool
    var selected = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var drawn = false
    var body: some View {
        let color = Ink.color(Length(row.words))
        let shape = RoundedRectangle(cornerRadius:min(2,height/4))
        shape.fill(color)
            .overlay(alignment:.top) {
                shape.fill(Ink.light.opacity(0.29)).frame(height:height*0.23)
            }
            .overlay { shape.strokeBorder(Ink.blue.opacity(0.38),lineWidth:0.6) }
            .overlay {
                if selected { shape.strokeBorder(Ink.light,lineWidth:1.5).padding(1) }
            }
            .shadow(color:Ink.blue.opacity(0.21),radius:0.45,x:0,y:0.8)
            .frame(width:max(1,width),height:height)
            .animation(reduced || preview ? nil : .easeInOut(duration:0.3),value:width)
            .scaleEffect(x:drawn || reduced || preview ? 1 : 0,y:1,anchor:.leading)
            .task(id: reduced) {
                guard !drawn else { return }
                if preview || reduced { drawn = true; return }
                // Give the leading-edge anchor one frame at zero width before unfolding.
                try? await Task.sleep(for:.milliseconds(20))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration:0.4)) { drawn = true }
            }
    }
}

enum RollScale {
    static func capacity(_ height: CGFloat) -> Int { max(3, Int(height/5)) }
    static func fraction(_ row: Measure, longest: Int) -> CGFloat {
        let scale = max(20, Double(longest) + 2)
        return CGFloat(Double(row.words)/scale)
    }
}

struct MiniRoll: View {
    let p: Passage
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let cap = RollScale.capacity(size.height)
            let rows = Array(p.rows.prefix(cap))
            let count = max(min(cap,5),rows.count)
            let key = min(29,max(11,min(size.width*0.24,size.height*0.52)))
            let step = size.height/CGFloat(count)
            let more = p.rows.count - rows.count
            let spare: CGFloat = more == 0 || size.width < 51 ? 0 : min(size.width*0.42,CGFloat(10+String(more).count*6))
            let available = max(1,size.width-key-spare-5)
            ZStack(alignment:.topLeading) {
                Keybed(keys: count,width:key)
                ForEach(rows) { r in
                    let i = r.index
                    let y = step * (CGFloat(i)+0.5)
                    let length = available * RollScale.fraction(r,longest:p.longest)
                    Note(row:r,width:length,height:step*0.63,preview:preview)
                        .offset(x:key+3,y:y-step*0.315)
                        .animation(reduced || preview ? nil : .easeInOut(duration:0.3),value:y)
                    if r.flagged {
                        Rectangle().fill(Ink.red).frame(width:2.3,height:step*0.8)
                            .offset(x:key-3.5,y:y-step*0.4)
                    }
                }
                if spare > 0 {
                    Text("+\(more)").font(.system(size:10,weight:.bold).width(.condensed))
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(width:spare,height:size.height).background(Ink.paper)
                        .offset(x:size.width-spare)
                }
            }
        }
    }
}
