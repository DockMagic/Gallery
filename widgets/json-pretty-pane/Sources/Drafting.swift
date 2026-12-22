import SwiftUI

struct Ruler: View {
    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            for i in 0..<Int(size.width/6) {
                let x = CGFloat(i)*6+1
                path.move(to:CGPoint(x:x,y:0))
                path.addLine(to:CGPoint(x:x,y:i%5 == 0 ? 11 : 5))
            }
            ctx.stroke(path,with:.color(Ink.faint.opacity(0.7)),lineWidth:1)
        }.frame(height:11)
    }
}

struct TitleStencil: View {
    var body: some View {
        Canvas { ctx,size in
            // Each letter is a small template with bridges in the closed forms.
            let strokes: [[[Int]]] = [
                [[2,0,10,0],[8,0,8,12,6,14,2,14,0,12,0,10]],
                [[10,3,10,2,8,0,2,0,0,2,0,5,2,7,8,7,10,9,10,12,8,14,2,14,0,12,0,11]],
                [[4,0,2,0,0,2,0,12,2,14,4,14],[6,0,8,0,10,2,10,12,8,14,6,14]],
                [[0,14,0,0,10,14,10,0]],[],
                [[0,14,0,0,10,0],[0,7,8,7]],
                [[4,0,2,0,0,2,0,12,2,14,4,14],[6,0,8,0,10,2,10,12,8,14,6,14]],
                [[0,0,0,14,10,14]],
                [[0,0,0,14],[2,0,7,0,10,3,10,11,7,14,2,14]],
                [[10,0,0,0,0,14,10,14],[0,7,8,7]],
                [[0,0,0,14],[2,0,8,0,10,2,10,5,8,7,2,7],[5,7,10,14]]
            ]
            var p = Path()
            for (index, letter) in strokes.enumerated() {
                let x = index*16 - (index > 4 ? 6 : 0)
                for line in letter {
                    for i in stride(from:0,to:line.count,by:2) {
                        let point = CGPoint(x:x+line[i]+2,y:line[i+1]+2)
                        if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
                    }
                }
            }
            ctx.stroke(p,with:.color(.white),style:StrokeStyle(lineWidth:2.6,lineJoin:.bevel))
        }.frame(width:168,height:18).accessibilityLabel("JSON Folder")
    }
}

struct Sheet: View {
    var body: some View {
        Canvas { ctx,size in
            var p = Path()
            for x in stride(from:0.5,through:size.width,by:16) {
                p.move(to:CGPoint(x:x,y:0)); p.addLine(to:CGPoint(x:x,y:size.height))
            }
            for y in stride(from:0.5,through:size.height,by:16) {
                p.move(to:CGPoint(x:0,y:y)); p.addLine(to:CGPoint(x:size.width,y:y))
            }
            ctx.stroke(p,with:.color(.white.opacity(0.11)),lineWidth:0.7)
        }.background(Ink.paper)
    }
}

struct FolderDrawing: View {
    var body: some View {
        Canvas { ctx,_ in
            func line(_ pairs:[CGFloat],_ alpha:Double = 1,_ weight:CGFloat = 1,_ dash:[CGFloat] = [],_ fill:Color? = nil) {
                var p = Path()
                for i in stride(from:0,to:pairs.count,by:2) {
                    let point = CGPoint(x:pairs[i],y:pairs[i+1])
                    if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                if let fill { ctx.fill(p,with:.color(fill)) }
                ctx.stroke(p,with:.color(.white.opacity(alpha)),style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round,dash:dash))
            }
            for x: CGFloat in [54,168] {
                line([x,7,x,123],0.55,1,[3,4])
                line([x-4,14,x+4,6])
                line([x-4,118,x+4,110])
            }
            line([37,10,187,10],0.65)
            line([37,114,187,114],0.65)
            line([29,30,29,100],0.65)
            for y: CGFloat in [36,94] {
                line([21,y,48,y],0.6)
                line([25,y+4,33,y-4])
            }
            line([54,94,54,31,59,26,94,26,103,36,152,36,156,40,156,94,54,94],1,2,[],Ink.panel)
            line([67,63,67,42,145,42,145,63,67,63],0.8,1.5,[],Ink.paper)
            line([73,48,108,48],0.8,1.5)
            line([54,94,64,54,168,54,158,94,54,94],1,2,[],Ink.paper)
            line([66,99,153,99],0.7,1,[3,4])
            for i in 0..<7 {
                let x = CGFloat(i*4)+62
                line([x,89,x+5,83],0.65)
            }
            line([178,59,193,44,210,44],0.8)
            line([200,39,210,39],0.8)
        }
        .overlay { Seal(icon:"checkmark",tint:Ink.mint,size:23).offset(x:-8,y:10) }
        .frame(width:236,height:128)
    }
}
