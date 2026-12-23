import SwiftUI

struct SeedGrid {
    let count, rooted, columns, rows:Int
    init(_ trial:Trial?, limit:Int, aspect:Double) {
        let total = max(1,trial?.tested ?? 8)
        let n = min(total,max(2,limit))
        let sprouts = trial?.sprouts ?? 0
        count = n
        if sprouts == 0 {rooted = 0}
        else if sprouts == total {rooted = n}
        else {rooted = min(n-1,max(1,Int((Double(n)*Double(sprouts)/Double(total)).rounded())))}
        let r = max(1,Int(sqrt(Double(n)/aspect).rounded()))
        columns = (n+r-1)/r
        rows = (n+columns-1)/columns
    }
    func hasRoot(_ i:Int)->Bool {
        ((i+1)*rooted + count/2)/count > (i*rooted + count/2)/count
    }
}

struct Sill:View, Animatable {
    var trial:Trial?
    var wide = false
    var strip = false
    var roots:CGFloat = 1
    var animatableData:CGFloat {
        get {roots}
        set {roots = newValue}
    }
    var body:some View {
        let w:CGFloat = strip ? 300 : wide ? 200 : 120
        return Canvas { g,size in
            let scale = min(size.width/w,size.height/80)
            g.scaleBy(x:scale,y:scale)
            func box(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ color:Color) {
                g.fill(Path(CGRect(x:x,y:y,width:width,height:height)),with:.color(color))
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:width,height:height)),with:.color(color))
            }
            if !strip {
                box(0,0,w,80,Color(red:0.59,green:0.81,blue:0.84))
                oval(w-36,2,20,20,honey)
                oval(-25,12,w,48,Color(red:0.45,green:0.67,blue:0.52))
                oval(w*0.48,16,w,40,Color(red:0.32,green:0.56,blue:0.44))
                for x:CGFloat in [7,w*0.46,w-11] {box(x,0,5,40,.white.opacity(0.83))}
                box(0,30,w,6,.white.opacity(0.85))
                box(0,36,w,44,Color(red:0.88,green:0.66,blue:0.42))
                box(0,36,w,35,Color(red:0.99,green:0.82,blue:0.58))
                box(0,71,w,2,.white.opacity(0.6))
    
            }
            // Each hem undulates independently across the wood.
            func hem(_ y:CGFloat,_ depth:CGFloat,_ shift:CGFloat)->Path {
                Path { p in
                    p.move(to:.init(x:12+shift,y:y))
                    p.addCurve(to:.init(x:w-9+shift,y:y-2),control1:.init(x:w*0.34,y:y-7),control2:.init(x:w*0.74,y:y+5))
                    p.addQuadCurve(to:.init(x:w-5+shift,y:y+depth-2),control:.init(x:w-12+shift,y:y+depth*0.55))
                    p.addCurve(to:.init(x:5+shift,y:y+depth),control1:.init(x:w*0.80,y:y+depth+6),control2:.init(x:w*0.30,y:y+depth-6))
                    p.addQuadCurve(to:.init(x:12+shift,y:y),control:.init(x:12+shift,y:y+depth*0.42))
                }
            }
            let cloth = hem(21,49,0)
            g.fill(hem(26,49,2),with:.color(.brown.opacity(0.42)))
            g.fill(hem(24,49,-2),with:.color(.white.opacity(0.92)))
            let paper = Color(red:0.95,green:0.96,blue:0.92)
            g.fill(cloth,with:.linearGradient(Gradient(colors:[fog,.white,paper,.white]),startPoint:.init(x:0,y:23),endPoint:.init(x:0,y:71)))
            var surface = g
            surface.clip(to:cloth)
            let area:CGFloat = strip ? 166 : w-30
            for i in 0..<5 {
                let x = 18+area*[0.18,0.29,0.65,0.74,0.9][i]
                let y:CGFloat = [44,53,55,48,37][i]
                let r:CGFloat = [23,17,20,17,11][i]
                let wet = Path(ellipseIn:.init(x:x-r,y:y-r,width:r*2,height:r*2))
                surface.fill(wet,with:.radialGradient(Gradient(colors:[pine.opacity(0.22),pine.opacity(0)]),center:.init(x:x,y:y),startRadius:r*0.42,endRadius:r))
            }
            for i in 0..<3 {
                let x = w*[0.12,0.54,0.87][i]
                let lean:CGFloat = [14,-9,-18][i]
                let crease = Path {p in
                    p.move(to:.init(x:x-6,y:73))
                    p.addQuadCurve(to:.init(x:x+lean,y:38),control:.init(x:x+lean*0.63,y:49))
                    p.addLine(to:.init(x:x+6,y:73))
                }
                surface.fill(crease,with:.linearGradient(Gradient(colors:[.clear,pine.opacity(0.17),.white.opacity(0.9),.clear]),startPoint:.init(x:x-6,y:71),endPoint:.init(x:x+6,y:71)))
            }
            g.fill(hem(19,13,-1),with:.color(pine.opacity(0.20)))
            let flap = hem(15,14,-2)
            let shade = Color(red:0.68,green:0.75,blue:0.72)
            g.fill(flap,with:.linearGradient(Gradient(colors:[fog,.white,.white,paper,shade]),startPoint:.init(x:0,y:13),endPoint:.init(x:0,y:29)))
            let roll = CGRect(x:w-17,y:13,width:11,height:14)
            g.fill(Path(ellipseIn:roll),with:.color(.white))
            var curl = Path()
            curl.addArc(center:.init(x:w-11.5,y:20),radius:4,startAngle:.degrees(0),endAngle:.degrees(285),clockwise:false)
            curl.addQuadCurve(to:.init(x:w-12,y:21),control:.init(x:w-8,y:21))
            g.stroke(curl,with:.color(shade),style:StrokeStyle(lineWidth:1.8,lineCap:.round))
            let limit = wide || strip ? 60 : scale < 0.3 ? 3 : scale < 0.65 ? 6 : scale < 0.95 ? 12 : 24
            let grid = SeedGrid(trial,limit:limit,aspect:Double(area)/36)
            let dx = area/CGFloat(grid.columns), dy = 35/CGFloat(grid.rows)
            let unit = min(dx,dy,30)/20
            for i in 0..<grid.count {
                var seed = g
                let noise = sin(Double(i*73+2))
                let row = i/grid.columns
                let slots = min(grid.columns,grid.count-row*grid.columns)
                let offset = CGFloat(grid.columns-slots)/2
                let x = 15+(CGFloat(i%grid.columns)+offset+0.5)*dx
                let y = 32+(CGFloat(row)+0.5)*dy
                seed.translateBy(x:x+unit*noise,y:y+unit*(cos(Double(i*31))-2.4))
                seed.scaleBy(x:unit,y:unit)
                if grid.hasRoot(i) && roots > 0 {
                    var root = Path()
                    let bend:CGFloat = i%2 == 0 ? 1 : -1
                    root.move(to:.init(x:2*bend,y:0))
                    root.addCurve(to:.init(x:-3*bend,y:11+noise),control1:.init(x:13*bend,y:7),control2:.init(x:-7*bend,y:4))
                    let line = root.trimmedPath(from:0,to:min(1,roots))
                    seed.stroke(line,with:.color(pine.opacity(0.52)),style:StrokeStyle(lineWidth:4,lineCap:.round))
                    seed.stroke(line,with:.color(.white),style:StrokeStyle(lineWidth:2.7,lineCap:.round))
                }
                seed.rotate(by:.degrees(noise*54))
                seed.scaleBy(x:1+0.14*noise,y:1+0.13*cos(Double(i*7)))
                let kernel = Path {p in
                    p.move(to:.init(x:6,y:0))
                    p.addCurve(to:.init(x:-5,y:-2),control1:.init(x:2,y:-5),control2:.init(x:-3,y:-5))
                    p.addCurve(to:.init(x:6,y:0),control1:.init(x:-8,y:4),control2:.init(x:2,y:6))
                }
                seed.fill(kernel,with:.linearGradient(Gradient(colors:[Color(red:0.64,green:0.31,blue:0.12),Color(red:0.21,green:0.10,blue:0.04)]),startPoint:.init(x:-2,y:-4),endPoint:.init(x:1,y:2)))
                seed.fill(Path(ellipseIn:CGRect(x:-3,y:-2.5,width:4,height:1.4)),with:.color(honey.opacity(0.78)))
            }
        }.aspectRatio(w/80,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:5))
    }
}
