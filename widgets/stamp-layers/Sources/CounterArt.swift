import SwiftUI

struct Postmark: View {
    let size: CGFloat
    var body: some View {
        Text("SOLVED").font(.system(size:size,weight:.heavy,design:.monospaced))
            .tracking(size*0.06).fixedSize()
            .padding(.horizontal,size*0.32).padding(.vertical,size*0.12)
            .background(paper.opacity(0.96))
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(lineWidth:max(1,size/10)))
            .padding(size/10).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(lineWidth:1))
            .foregroundStyle(redInk).rotationEffect(.degrees(size < 20 ? -4 : -12))
    }
}

struct Rail: View {
    var body: some View {
        Capsule().fill(LinearGradient(colors:[0x704017,0xffdf94,0xb48438,0x633611].map(inkColor),startPoint:.top,endPoint:.bottom))
            .frame(height:7).overlay {
                HStack {
                    ForEach(0..<5) { i in
                        if i > 0 { Spacer() }
                        Circle().fill(RadialGradient(colors:[paper,inkColor(0xd2a451),inkColor(0x65330f)],center:.topLeading,startRadius:1,endRadius:11))
                            .frame(width:11,height:11)
                    }
                }.padding(.horizontal,14)
            }.shadow(color:.black.opacity(0.6),radius:2,y:2)
    }
}

struct InkPad: View {
    var body: some View {
        VStack(spacing:3) {
            Text("INK").tracking(2).font(.system(size:11,weight:.heavy,design:.serif)).foregroundStyle(paper)
            Canvas { g,s in
                for i in 0..<600 {
                    let x = CGFloat((i*731)%997)/997*s.width
                    let y = CGFloat((i*i*17)%991)/991*s.height
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2,height:1)),with:.color(.white.opacity(0.09)))
                }
            }.frame(width:43,height:44).background(inkColor(0x172039))
                .clipShape(RoundedRectangle(cornerRadius:4))
                .overlay(RoundedRectangle(cornerRadius:4).stroke(.black,lineWidth:2))
        }.frame(width:55,height:74).background(navy,in:RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(inkColor(0xd0a05b),lineWidth:2))
        .shadow(radius:3,y:3).rotationEffect(.degrees(-4)).accessibilityHidden(true)
    }
}

struct Turned: Shape {
    func path(in rect:CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:10,y:62))
        p.addCurve(to:CGPoint(x:13,y:38),control1:CGPoint(x:20,y:53),control2:CGPoint(x:21,y:42))
        p.addCurve(to:CGPoint(x:24,y:0),control1:CGPoint(x:-8,y:28),control2:CGPoint(x:-2,y:0))
        p.addCurve(to:CGPoint(x:35,y:38),control1:CGPoint(x:50,y:0),control2:CGPoint(x:56,y:28))
        p.addCurve(to:CGPoint(x:38,y:62),control1:CGPoint(x:27,y:42),control2:CGPoint(x:28,y:53))
        p.closeSubpath()
        return p
    }
}
struct Handle: View, Equatable {
    let id: Int
    var body: some View {
        let ink = inkColor(PrintJob.colors[id])
        let wood = LinearGradient(colors:[0x411d11,0x96512c,0xc9804a,0x9a4d29,0x582514,0x36190e].map(inkColor),startPoint:.leading,endPoint:.trailing)
        ZStack(alignment:.top) {
            Turned().fill(wood).overlay(Timber().opacity(0.42).clipShape(Turned()))
                .frame(width:48,height:62)
            ForEach([39,43,54,58],id:\.self) { y in
                Capsule().fill(wood).frame(width:y>50 ? 34 : 24,height:4)
                    .shadow(color:.black.opacity(0.75),radius:0.6,y:1).offset(y:CGFloat(y))
            }
            Circle().fill(paper).frame(width:31,height:31).overlay {
                Canvas { g,_ in
                    var path = Path()
                    for y in 0..<48 {
                        for x in 0..<48 where PrintJob.contains(id,Double(x-24)/24,Double(y-24)/24) {
                            path.addRect(CGRect(x:Double(x)/2,y:Double(y)/2,width:0.5,height:0.5))
                        }
                    }
                    g.fill(path,with:.color(ink))
                }.frame(width:24,height:24)
            }.overlay(Circle().stroke(inkColor(0x4d200e),lineWidth:1.5)).offset(y:4)
            RoundedRectangle(cornerRadius:2).fill(ink).frame(width:48,height:10)
                .overlay(alignment:.top) { Color.black.opacity(0.5).frame(height:3) }.offset(y:71)
            Timber().frame(width:54,height:13).overlay {
                Smudges(id:id, ink:ink)
            }.clipShape(RoundedRectangle(cornerRadius:3)).offset(y:60)
        }.frame(width:54,height:81,alignment:.top).shadow(color:.black.opacity(0.48),radius:2,y:2)
    }
}

private struct Smudges: View {
    let id: Int
    let ink: Color
    var body: some View {
        Canvas { g,_ in
            for i in 0..<32 {
                let height = CGFloat((i*19+id*5)%13)/3+1
                let x = (i*i*7 + 13*i + id*17) % 51
                let rect = CGRect(x:CGFloat(x), y:13-height, width:CGFloat(i%5+1), height:height+2)
                g.fill(Path(ellipseIn:rect), with:.color(ink.opacity(0.86)))
            }
        }
    }
}
