import SwiftUI

let ink = Color(red:0.035,green:0.17,blue:0.19)
let cream = Color(red:1,green:0.975,blue:0.89)
let amber = Color(red:1,green:0.72,blue:0.26)
let mint = Color(red:0.57,green:0.97,blue:0.82)

struct Wall: View {
    var row: CGFloat = 56
    var body: some View {
        Canvas { g, size in
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(white:0.62)))
            let w = row * 2.3
            for i in 0...Int(size.height/row) {
                for j in -1...Int(size.width/w) {
                    let x = CGFloat(j)*w + (i%2 == 0 ? 0 : w/2) - w*0.21
                    let y = CGFloat(i)*row
                    let r = CGRect(x:x,y:y,width:w,height:row).insetBy(dx:row*0.016,dy:row*0.016)
                    let p = Path(roundedRect:r,cornerRadius:row*0.07)
                    let sea = Color(red:0.09,green:0.46+0.023*Double((i+j+2)%4),blue:0.50)
                    g.fill(p,with:.linearGradient(Gradient(stops:[
                        .init(color:.white.opacity(0.85),location:0),
                        .init(color:sea,location:0.07),.init(color:sea.opacity(0.88),location:0.90),
                        .init(color:ink,location:1)]),startPoint:CGPoint(x:x,y:r.minY),endPoint:CGPoint(x:x,y:r.maxY)))
                    g.stroke(p,with:.color(ink.opacity(0.48)),lineWidth:row*0.02)
                }
            }
        }.overlay(LinearGradient(colors:[.white.opacity(0.09),.clear,ink.opacity(0.32)],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

struct Plate: View {
    let type: String
    let side: CGFloat
    var body: some View {
        Canvas { g, _ in
            g.scaleBy(x:side/100,y:side/100)
            func bevel(_ r: CGRect,_ radius: CGFloat,_ colors:[Color]) {
                g.fill(Path(roundedRect:r,cornerRadius:radius),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
            }
            let taupe = Color(red:0.68,green:0.65,blue:0.57)
            bevel(CGRect(x:1,y:2,width:98,height:98),12,[.white,taupe,.gray])
            bevel(CGRect(x:1,y:0,width:98,height:96),12,[.white,cream,taupe])
            bevel(CGRect(x:4,y:3,width:92,height:90),10,[cream,.white,cream])
            let euro = ["C","E","F"].contains(type)
            if euro {
                bevel(CGRect(x:14,y:12,width:72,height:72),36,[.gray,.white])
                bevel(CGRect(x:16,y:15,width:68,height:68),34,[taupe,cream,.white])
            }
            if side >= 36 {
                for x:CGFloat in [9,91] {
                    bevel(CGRect(x:x-3.4,y:45,width:6.8,height:6.8),4,[.gray,.white])
                    bevel(CGRect(x:x-2.8,y:45.6,width:5.6,height:5.6),3,[.white,taupe,.gray])
                    var s = g
                    s.translateBy(x:x,y:48.4)
                    s.rotate(by:.degrees(x == 9 ? 36 : -24))
                    s.fill(Path(CGRect(x:-2.3,y:-0.5,width:4.6,height:1)),with:.color(.black.opacity(0.65)))
                }
            }
            func slot(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ a:Double = 0,_ round:Bool = false) {
                var s = g
                s.translateBy(x:x,y:y)
                s.rotate(by:.degrees(a))
                let r = CGRect(x:-w/2,y:-h/2,width:w,height:h)
                let p = Path(roundedRect:r,cornerRadius:round ? w/2 : 1.2)
                s.stroke(p,with:.color(taupe),lineWidth:3)
                s.fill(p,with:.linearGradient(Gradient(colors:[.black,Color(white:0.24)]),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
            }
            for pin in Contact.layout(type) {
                slot(pin.x,pin.y,pin.w,pin.h,pin.angle,pin.round)
            }
            if euro {
                if type == "E" {
                    bevel(CGRect(x:44,y:23,width:12,height:15),6,[.white,.gray,.black])
                    bevel(CGRect(x:44,y:22,width:12,height:12),6,[.white,taupe])
                }
                if type == "F" {
                    for y:CGFloat in [14,70] {
                        bevel(CGRect(x:44,y:y,width:12,height:12),2,[.gray,.white,.gray])
                    }
                }
            }
        }.frame(width:side,height:side).shadow(color:.black.opacity(0.46),radius:side*0.042,x:side*0.02,y:side*0.055)
    }
}

struct Contact {
    let x,y,w,h: CGFloat
    let angle: Double
    let round: Bool

    static func layout(_ type:String) -> [Contact] {
        var result = [Contact]()
        func slot(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ angle:Double = 0,_ round:Bool = false) {
            result.append(Contact(x:x,y:y,w:w,h:h,angle:angle,round:round))
        }
        func hole(_ x:CGFloat,_ y:CGFloat,_ d:CGFloat = 12) { slot(x,y,d,d,0,true) }
        switch type {
        case "G":
            slot(50,28,11,19); slot(29,62,19,10); slot(71,62,19,10)
        case "A","B":
            let y:CGFloat = type == "B" ? 37 : 48
            slot(34,y,8,25); slot(66,y,8,22)
            if type == "B" { hole(50,66,15) }
        case "I":
            slot(33,36,8,23,30); slot(67,36,8,23,-30); slot(50,67,8,22)
        case "D","M":
            let m = type == "M"
            hole(50,28,m ? 20 : 16); hole(28,63,m ? 15 : 12); hole(72,63,m ? 15 : 12)
        case "L":
            for x:CGFloat in [32,50,68] { hole(x,48) }
        case "J":
            hole(32,43); hole(68,43); hole(50,57)
        case "C","E","F":
            hole(32,48); hole(68,48)
        default: break
        }
        return result
    }
}

struct Demonstration: View {
    let trip: Trip
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var travel: CGFloat = 0
    @State private var replay = false
    var body: some View {
        ZStack {
            Plate(type:trip.socket ?? "",side:134)
                .offset(x:trip.ready ? 30 : 0)
                .overlay { if trip.socket == nil { Image(systemName:"powerplug.fill").font(.system(size:58)).foregroundStyle(ink) } }
            if trip.ready {
                MovingPlug(kind:trip.plug ?? "",socket:trip.socket ?? "",fits:trip.fits,progress:travel)
                    .allowsHitTesting(false)
            }
        }.frame(maxWidth:.infinity).frame(height:160).clipped()
        .task(id:"\(trip.home ?? "")-\(trip.destination ?? "")-\(trip.plug ?? "")-\(trip.socket ?? "")-\(replay)-\(reduce)") {
            travel = 0
            guard !preview, !reduce, trip.ready else { return }
            do {
                try await Task.sleep(for:.milliseconds(100))
                withAnimation(.easeInOut(duration:0.47)) { travel = 0.78 }
                try await Task.sleep(for:.milliseconds(475))
                withAnimation(.easeIn(duration:0.16)) { travel = 1 }
                try await Task.sleep(for:.milliseconds(165))
                if trip.fits { try await Task.sleep(for:.milliseconds(320)) }
                else {
                    withAnimation(.easeOut(duration:0.12)) { travel = 0.72 }
                    try await Task.sleep(for:.milliseconds(125))
                    withAnimation(.easeIn(duration:0.11)) { travel = 0.84 }
                    try await Task.sleep(for:.milliseconds(115))
                }
                withAnimation(.easeInOut(duration:0.42)) { travel = 0 }
            } catch {}
        }
        .overlay(alignment:.trailing) {
            if trip.ready && !reduce {
                Button { replay.toggle() } label: {
                    Image(systemName:"arrow.clockwise").padding(10).background(ink,in:Circle())
                }.accessibilityLabel("Replay plug motion").padding(.trailing,22)
            }
        }
    }
}

// Project the plug around its vertical axis. At contact the metal tips
// share the plate's coordinate system while the grip is still raised.
struct MovingPlug: View, Animatable {
    let kind, socket: String
    let fits: Bool
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let turn = min(1,progress/0.78)
            let seat = max(0,(progress-0.78)/0.22)
            let yaw = 0.33 + turn * 2.81
            let face = -cos(yaw)
            let width = max(0.025,abs(face))
            let reach = sin(yaw)
            let scale = 1.34
            let lift: CGFloat = fits ? min(1,(1-seat)/0.6) : 1
            let tipX = size.width/2 + 30 - 110*(1-turn) - 26*max(0,1-seat*2.5)
            let contacts = Contact.layout(kind)
            let sockets = Contact.layout(socket)
            let dy = fits ? (sockets.first?.y ?? 48) - (contacts.first?.y ?? 48) : 0
            let center = CGPoint(x:tipX-22*lift,y:size.height/2 + dy*scale*turn + 9*lift)
            var cord = Path()
            cord.move(to:CGPoint(x:-10,y:size.height*0.83))
            cord.addCurve(to:center,control1:CGPoint(x:18,y:150),control2:CGPoint(x:center.x-64,y:center.y))
            g.stroke(cord,with:.color(.black.opacity(0.85)),lineWidth:14)
            g.stroke(cord,with:.color(ink),lineWidth:10)
            g.stroke(cord.offsetBy(dx:0,dy:-3),with:.color(.white.opacity(0.22)),lineWidth:2)
            g.translateBy(x:center.x,y:center.y)
            let narrow = ["C","L"].contains(kind)
            let height:CGFloat = narrow ? 54 : 104
            let radius:CGFloat = ["G","I","B","A"].contains(kind) ? 24 : 52
            func housing(_ back:Bool, _ h:inout GraphicsContext) {
                // Let the holes remain visible through the casing during alignment.
                
                for i in stride(from:back ? 0 : 24,through:back ? 24 : 0,by:back ? 2 : -2) {
                    let dx = -CGFloat(i)*reach
                    let rect = CGRect(x:dx-55*width,y:-height/2,width:110*width,height:height)
                    let path = Path(roundedRect:rect,cornerSize:CGSize(width:radius*width,height:radius))
                    let outer = i == (back ? 24 : 0)
                    let colors:[Color] = outer ? [Color(red:1,green:0.91,blue:0.57),amber,.orange] : [amber,.orange,.brown]
                    h.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:rect.minY),endPoint:CGPoint(x:0,y:rect.maxY)))
                    if outer { h.stroke(path,with:.color(ink.opacity(0.8)),lineWidth:2) }
                }
                if back {
                    h.draw(Text(kind).font(.title.bold()).foregroundColor(ink),at:CGPoint(x:-24*reach,y:0))
                } else if kind == "E" {
                    h.fill(Path(ellipseIn:CGRect(x:-8*width,y:-34,width:16*width,height:16)),with:.color(ink))
                } else if kind == "F" {
                    for y:CGFloat in [-51,39] {
                        h.fill(Path(CGRect(x:-8*width,y:y,width:16*width,height:12)),with:.color(.gray))
                    }
                }
            }
            if face < 0 { housing(false,&g) }
            for pin in contacts {
                let w = pin.w*scale*0.78, h = pin.h*scale*0.78
                let shape = Path(roundedRect:CGRect(x:-w/2,y:-h/2,width:w,height:h),cornerRadius:pin.round ? w/2 : 1)
                for step in 0...20 {
                    let depth = CGFloat(step)/20
                    var s = g
                    s.translateBy(x:(pin.x-50)*scale*face + 22*depth*lift,y:(pin.y-50)*scale - 9*depth*lift)
                    s.scaleBy(x:width,y:1)
                    s.rotate(by:.degrees(face < 0 ? -pin.angle : pin.angle))
                    let colors:[Color] = step == 20 ? [.white,Color(white:0.68)] : [.gray,.white,.gray,Color(white:0.23)]
                    s.fill(shape,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:-w/2,y:-h/2),endPoint:CGPoint(x:w/2,y:h/2)))
                    if step == 20 { s.stroke(shape,with:.color(.black.opacity(0.65)),lineWidth:1.2) }
                }
            }
        }.shadow(color:.black.opacity(0.35),radius:3,y:4)
    }
}
