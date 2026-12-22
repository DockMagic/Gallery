import SwiftUI
import AppKit

let paper=Color(red:1,green:0.975,blue:0.89)
let navy=Ink.blue.color
let rust=Color(red:0.69,green:0.21,blue:0.13)
let mat=Color(red:0.135,green:0.32,blue:0.31)

struct Teeth:Shape {
    var count=18
    func path(in r:CGRect)->Path {
        var p=Path()
        p.addRect(r)
        for side in 0..<4 {
            let horizontal=side<2
            let length=horizontal ? r.width:r.height
            let total=max(2,Int((length/r.width*CGFloat(count)).rounded()))
            let pitch=length/CGFloat(total), radius=pitch*0.29
            for i in 0..<total {
                let a=(CGFloat(i)+0.5)*pitch
                let x=horizontal ? a : (side==2 ? 0:r.width)
                let y=horizontal ? (side==0 ? 0:r.height):a
                p.addEllipse(in:CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2))
            }
        }
        return p
    }
}
struct Code:View,Animatable {
    let matrix:Matrix
    let ink:Color
    var progress:Double=1
    var animatableData:Double {
        get {progress}
        set {progress=newValue}
    }
    var body:some View {
        Canvas { ctx,size in
            let n=matrix.n, unit=size.width/CGFloat(n+6)
            var path=Path()
            for y in 0..<n {
                for x in 0..<n where matrix.dots[y*n+x]<128 {
                    let delay=Double(x+y)/Double(n)*0.32+Double((x*17+y*31)%13)*0.012
                    let t=min(1,max(0,(progress-delay)*5))
                    if t==0 {continue}
                    let a=CGFloat(x+3)*unit, b=CGFloat(y+3)*unit
                    let d=unit*(1-t)*0.5
                    path.addRect(CGRect(x:a+d,y:b+d+(1-t)*5,width:unit*t,height:unit*t))
                }
            }
            ctx.fill(path,with:.color(ink),style:FillStyle(antialiased:false))
        }.background(paper)
    }
}

struct Mark:View {
    var body:some View {
        ZStack {
            Circle().stroke(lineWidth:2)
            Circle().inset(by:4).stroke(lineWidth:1)
            VStack(spacing:1){
                Image(systemName:"airplane").font(.system(size:14))
                Text("POST").font(.system(size:11,weight:.heavy,design:.serif))
            }
        }.frame(width:48,height:48).foregroundStyle(rust).rotationEffect(.degrees(-16))
    }
}
struct Stamp:View {
    let issue:Issue?
    var matrix:Matrix?
    var progress=1.0
    var impact=1.0
    var ink:Color { issue?.ink.color ?? navy }
    var body:some View {
        ZStack {
            Teeth().fill(paper,style:FillStyle(eoFill:true)).clipped()
            Rectangle().stroke(ink,lineWidth:1.5).padding(9)
            VStack(spacing:0) {
                HStack {
                    Image(systemName:"star.fill")
                    Spacer()
                    Text("AIR MAIL").tracking(2).font(.system(size:13,weight:.bold,design:.serif))
                    Spacer()
                    Image(systemName:"star.fill")
                }.font(.system(size:10)).padding(.horizontal,9).frame(height:22).foregroundStyle(paper).background(ink)
                if let matrix {
                    Code(matrix:matrix,ink:ink,progress:progress).frame(width:158,height:158)
                } else {
                    VStack(spacing:10){
                        Image(systemName:"envelope.open.fill").font(.system(size:52))
                        Text("Your first stamp").font(.custom("Georgia-Italic",size:16))
                    }.frame(width:158,height:158)
                }
                HStack {
                    Image(systemName:issue?.kind.icon ?? "paperplane.fill")
                    Text(issue?.kind.rawValue ?? "Postage").font(.custom("Georgia-Bold",size:15))
                    Spacer()
                }.padding(.leading,9).frame(height:42).overlay(alignment:.top){Rectangle().frame(height:1)}
            }.frame(width:168)
            if issue != nil {
                Mark().background(paper.clipShape(Circle())).scaleEffect(1.44-0.44*impact)
                    .opacity(impact).offset(x:62,y:96-10*(1-impact))
            }
        }.foregroundStyle(ink).frame(width:194,height:248)
    }
    @MainActor static func png(_ item:Issue)->Data? {
        guard let m=Matrix(item) else{return nil}
        let renderer=ImageRenderer(content:Stamp(issue:item,matrix:m))
        renderer.scale=6
        guard let image=renderer.cgImage else{return nil}
        return NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
    }
}
struct Printed:View {
    let issue:Issue?
    let animate:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var progress=0.0
    @State private var impact=0.0
    let matrix:Matrix?
    @MainActor init(_ item:Issue?,animate:Bool){
        issue=item
        self.animate=animate
        matrix=item.flatMap { PrintCache.matrix($0) }
    }
    var body:some View {
        let moving=animate && !reduce && issue != nil
        Stamp(issue:issue,matrix:matrix,progress:moving ? progress:1,impact:moving ? impact:1)
            .onAppear {
                if moving {
                    withAnimation(.linear(duration:0.53)){progress=1}
                    withAnimation(.interpolatingSpring(stiffness:340,damping:17).delay(0.54)){impact=1}
                }
            }
    }
}
