import SwiftUI

let printInk = Color(red:0.17,green:0.12,blue:0.09)
let cream = Color(red:1,green:0.92,blue:0.74)
let vermilion = Color(red:0.79,green:0.105,blue:0.095)

struct Stock: Shape {
    var radius: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect:r,cornerRadius:radius*0.65)
        for x in [r.minX,r.maxX] {
            p.addEllipse(in:CGRect(x:x-radius,y:r.midY-radius,width:radius*2,height:radius*2))
        }
        return p
    }
}

extension View {
    func stock(_ red:Bool = false, radius:CGFloat = 8) -> some View {
        let paper = LinearGradient(colors:red ? [vermilion,Color(red:0.64,green:0.045,blue:0.055)] : [Color(red:1,green:0.96,blue:0.84),cream],startPoint:.topLeading,endPoint:.bottomTrailing)
        return self.foregroundStyle(red ? Color.white : printInk)
            .background(Stock(radius:radius).fill(paper,style:FillStyle(eoFill:true)).clipped())
            .compositingGroup()
    }
}

struct Stamp: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    var primary = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:12,weight:.bold))
            .padding(.horizontal,10).frame(minHeight:primary ? 34 : 27)
            .foregroundStyle(primary ? printInk : cream)
            .background(primary ? cream : cream.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(cream.opacity(0.32)))
            .opacity(configuration.isPressed ? 0.65 : enabled ? 1 : 0.48)
    }
}

struct TornCircle: Shape {
    let seed: Int
    func path(in rect:CGRect) -> Path {
        var path = Path()
        let steps = 64
        for i in 0..<steps {
            let angle = Double(i) * 2 * .pi / Double(steps)
            let tooth = Double((i*37 + i*i*11 + seed*17) % 23) / 22
            let radius = min(rect.width,rect.height) * (0.45 + tooth*0.05)
            let point = CGPoint(x:rect.midX+cos(angle)*radius,y:rect.midY+sin(angle)*radius)
            if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
        }
        path.closeSubpath()
        return path
    }
}

struct Spot: View {
    let number:Int
    let cut:Bool
    let size:CGFloat
    var showNumber = true
    var body: some View {
        ZStack {
            if cut {
                let edge = TornCircle(seed:number)
                let lip = max(0.65,size*0.075)
                edge.fill(.linearGradient(colors:[printInk.opacity(0.85),cream,.white],startPoint:.top,endPoint:.bottom))
                edge.fill(.linearGradient(stops:[
                    .init(color:.black,location:0),
                    .init(color:.black,location:0.22),
                    .init(color:Color(white:0.085),location:0.52),
                    .init(color:Color(white:0.145),location:1)
                ],startPoint:.top,endPoint:.bottom))
                .padding(lip*0.68).offset(y:-lip*0.36)
                edge.stroke(.linearGradient(colors:[.black,.clear],startPoint:.top,endPoint:.center),lineWidth:lip)
                    .padding(lip)
            } else {
                let dash = min(3,size*0.2)
                Circle().strokeBorder(style:StrokeStyle(lineWidth:size > 16 ? 1.4 : 1,dash:[dash,dash*0.73]))
                if showNumber && size >= 15 && size < 28 {
                    Text("\(number)").font(.system(size:size > 20 ? 13 : 10,weight:.bold,design:.monospaced))
                }
            }
        }.frame(width:size,height:size)
    }
}

struct InkStamp: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:15,weight:.bold))
            .frame(minWidth:32,minHeight:32)
            .foregroundStyle(cream)
            .background(printInk,in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(cream.opacity(0.45)).padding(2))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.51)
    }
}

struct Press: View {
    let red:Bool
    @State private var down = false
    @State private var released = false
    @State private var faded = false
    @State private var falling = false
    var body: some View {
        ZStack {
            if released {
                Circle().fill(red ? vermilion : cream)
                    .overlay(Circle().strokeBorder(.white.opacity(0.65)))
                    .frame(width:21,height:21)
                    .rotation3DEffect(.degrees(falling ? 570 : 0),axis:(1,0.32,0))
                    .rotationEffect(.degrees(falling ? 95 : 0))
                    .shadow(color:.black.opacity(0.5),radius:3,y:3)
                    .offset(x:falling ? 25 : 0,y:falling ? 156 : 0)
                    .opacity(faded ? 0 : 1)
            }
            VStack(spacing:0) {
                Rectangle().fill(.linearGradient(colors:[.gray,.white,.gray,.black],startPoint:.leading,endPoint:.trailing)).frame(width:18,height:28)
                RoundedRectangle(cornerRadius:4).fill(.linearGradient(colors:[.white,.gray,.black],startPoint:.top,endPoint:.bottom)).frame(width:32,height:14)
                Capsule().fill(.black).frame(width:22,height:6)
            }.shadow(radius:4,y:3).offset(y:down ? -14 : -69).opacity(down ? 1 : 0)
        }.frame(width:28,height:28).allowsHitTesting(false)
        .task {
            try? await Task.sleep(for:.milliseconds(16))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration:0.15)) { down = true }
            try? await Task.sleep(for:.milliseconds(150))
            guard !Task.isCancelled else { return }
            released = true
            withAnimation(.easeOut(duration:0.19)) { down = false }
            try? await Task.sleep(for:.milliseconds(25))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration:0.60)) { falling = true }
            withAnimation(.linear(duration:0.12).delay(0.48)) { faded = true }
        }
    }
}

struct PaperCard:View {
    let job:Job
    let punched:Int?
    @State private var pending:Int?
    var slots:Range<Int> {
        let end = max(job.count,job.included)
        return max(0,end-10)..<end
    }
    var body:some View {
        VStack(spacing:8) {
            HStack {
                Text(verbatim:job.client).font(.system(size:22,weight:.bold,design:.serif)).lineLimit(1).help(job.client)
                Spacer()
                Text(job.finished == true ? "FINISHED" : "REVISION CARD").tracking(1.4).fixedSize()
            }
            Rectangle().frame(height:1.5)
            HStack(alignment:.firstTextBaseline) {
                Text("\(job.count) of \(job.included)").font(.system(size:30,weight:.heavy)).fixedSize()
                Spacer()
                let price = job.used ? "+" + job.money(job.total) : job.money(job.rate) + " / extra"
                ViewThatFits(in:.horizontal) {
                    Text(verbatim:price).font(.system(size:job.used ? 36 : 17,weight:.heavy)).fixedSize()
                    Text(verbatim:price).font(.system(size:17,weight:.bold)).lineLimit(1).minimumScaleFactor(0.8)
                }.layoutPriority(1)
            }
            HStack {
                Text(job.used ? "All included rounds used" : "Included rounds")
                Spacer()
                Text(job.used ? "\(job.extra) extra · \(job.money(job.rate)) each" : "No extra charges")
            }.font(.system(size:12,weight:.bold)).fixedSize(horizontal:false,vertical:true)
            Rule()
            HStack(spacing:9) {
                ForEach(slots,id:\.self) { i in
                    VStack(spacing:3) {
                        Text(String(format:"%02d",i+1))
                        Spot(number:i+1,cut:i < job.count && pending != i,size:28)
                    }
                }
            }
        }.font(.system(size:11,weight:.bold,design:.monospaced))
        .padding(.horizontal,19).padding(.vertical,13).stock(job.used,radius:10)
        .overlay(alignment:.bottom) {
            if let punched, slots.contains(punched) {
                Press(red:punched >= job.included)
                    .id(punched).padding(.bottom,13)
                    .offset(x:CGFloat(punched-slots.lowerBound)*37-CGFloat(slots.count-1)*18.5)
            }
        }
        .onChange(of:punched) { _,new in pending = new }
        .task(id:punched) {
            guard punched != nil else { return }
            try? await Task.sleep(for:.milliseconds(165))
            if !Task.isCancelled { pending = nil }
        }
    }
}

struct Rule:View {
    var body:some View {
        GeometryReader { g in
            Path { p in
                p.move(to:.zero)
                p.addLine(to:CGPoint(x:g.size.width,y:0))
            }.stroke(style:StrokeStyle(lineWidth:1,dash:[4,3]))
        }.frame(height:1).opacity(0.65)
    }
}

struct Stub:View {
    let job:Job
    var body:some View {
        VStack(spacing:6) {
            HStack {
                Text("REVISION LOG").tracking(1.5)
                Spacer()
                Text("\(job.count) recorded")
            }.font(.system(size:11,weight:.bold,design:.monospaced))
            Rule()
            ScrollView {
                VStack(spacing:0) {
                    if job.count == 0 { Text("Your dated rounds will appear here.").padding(12) }
                    ForEach(job.entries.indices.reversed(),id:\.self) { i in
                        let e = job.entries[i]
                        HStack(alignment:.firstTextBaseline,spacing:10) {
                            Text(String(format:"%02d",i+1)).font(.system(size:12,weight:.bold,design:.monospaced))
                                .foregroundStyle(i >= job.included ? vermilion : printInk)
                            Text(verbatim:e.change).font(.system(size:15,weight:.medium,design:.serif)).italic()
                                .frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
                            Text(verbatim:e.day).font(.system(size:11,weight:.medium,design:.monospaced)).fixedSize()
                        }.padding(.vertical,5)
                        Rectangle().frame(height:1).opacity(0.24)
                    }
                }
            }
            if job.count <= 2 {
                Rule()
                HStack {
                    Image(systemName:"ticket")
                    Text(job.used ? "Extra rounds" : "Rounds remaining")
                    Spacer()
                    Text("\(job.used ? job.extra : job.included-job.count)").bold()
                }.font(.system(size:12,weight:.medium,design:.monospaced))
            }
        }.padding(.horizontal,18).padding(.vertical,12).stock()
        .background(cream.opacity(0.62).padding(.horizontal,6).offset(y:3))
    }
}
