import SwiftUI

let ink = Color(red:0.11,green:0.13,blue:0.16)
let paper = Color(red:0.985,green:0.966,blue:0.92)
let brass = Color(red:0.78,green:0.52,blue:0.15)
let pigments = [Color(red:0.90,green:0.16,blue:0.10),Color(red:0.04,green:0.29,blue:0.78),Color(red:1,green:0.76,blue:0.04),ink,Color(red:0.79,green:0.08,blue:0.14),Color(red:0.06,green:0.18,blue:0.62)]

extension CGPoint {
    func shift(_ dx:CGFloat,_ dy:CGFloat) -> CGPoint { CGPoint(x:x+dx,y:y+dy) }
    func along(_ length:CGFloat,_ radians:Double) -> CGPoint {
        shift(length*cos(radians),length*sin(radians))
    }
}

func line(_ g:inout GraphicsContext,_ a:CGPoint,_ b:CGPoint,_ width:CGFloat,_ color:Color) {
    var path = Path()
    path.move(to:a)
    path.addLine(to:b)
    g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
}
func disc(_ g:inout GraphicsContext,_ pt:CGPoint,_ r:CGFloat,_ color:Color) {
    g.fill(Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2)),with:.color(color))
}
func weight(_ g:inout GraphicsContext,_ center:CGPoint,_ id:Int,_ value:Int,_ width:CGFloat,_ small:Bool) {
    let r = width/2, color = pigments[id]
    let box = CGRect(x:center.x-r,y:center.y-r,width:width,height:width)
    var path = Path()
    switch id {
    case 0: path.addEllipse(in:box)
    case 1: path.addRoundedRect(in:box,cornerSize:CGSize(width:r*0.12,height:r*0.12))
    case 2:
        path.move(to:center.shift(0,-r*1.14))
        path.addLine(to:center.shift(r*1.1,r*0.86))
        path.addLine(to:center.shift(-r*1.1,r*0.86))
        path.closeSubpath()
    case 4:
        for i in 0..<4 {
            let v = center.along(r*1.07,Double(i)*Double.pi/2)
            if i == 0 { path.move(to:v) } else { path.addLine(to:v) }
        }
        path.closeSubpath()
    case 5:
        path.addRoundedRect(in:box.insetBy(dx:0,dy:r*0.16),cornerSize:CGSize(width:r*0.68,height:r*0.68))
    default:
        for i in 0..<6 {
            let v = center.along(r*1.06,Double(i)*Double.pi/3)
            if i == 0 { path.move(to:v) } else { path.addLine(to:v) }
        }
        path.closeSubpath()
    }
    var shadow = g
    shadow.translateBy(x:small ? 0.6 : 6,y:small ? 1 : 10)
    if !small { shadow.addFilter(.blur(radius:4)) }
    shadow.fill(path,with:.color(ink.opacity(0.31)))
    var edge = g
    edge.translateBy(x:0,y:small ? 0.65 : 3)
    edge.fill(path,with:.color(color))
    edge.fill(path,with:.color(.black.opacity(0.36)))
    g.fill(path,with:.linearGradient(Gradient(colors:[color.opacity(0.81),color,color]),startPoint:box.origin,endPoint:center.shift(r,r)))
    if !small {
        g.stroke(path,with:.color(.white.opacity(0.32)),lineWidth:1)
        g.draw(Text(String(value)).font(.system(size:25,weight:.bold,design:.rounded)).foregroundColor(id == 2 ? ink : .white),at:center.shift(0,id == 2 ? 6 : 0))
    }
}

struct Rig {
    let pivots:[CGPoint]
    let hooks:[CGPoint]
    let pieces:[CGPoint]
    let widths:[CGFloat]
    let shelf:[CGPoint]
    let available:[Int]
    static let size = CGSize(width:720,height:584)
    init(_ m:Mobile,_ angles:[Double],size:CGSize = Rig.size,mini:Bool = false) {
        let p = m.puzzle
        available = p.available
        let w = size.width, h = size.height
        let count = p.weights.count
        let gap = min(132,640/CGFloat(count))
        shelf = (0..<count).map { CGPoint(x:w/2+(CGFloat($0)-CGFloat(count-1)/2)*gap,y:528) }
        var points = shelf, diameters = p.weights.map { 61.5+CGFloat($0)*2.5 }
        var roots = [CGPoint](), tips = [CGPoint]()
        let deep = p.rods == 4
        let step:CGFloat = mini ? h*(deep ? 0.27 : 0.39) : deep ? 154 : 204
        for row in 0..<p.rods {
            let a = angles.indices.contains(row) ? angles[row] : 0
            let level = row == 0 ? 0 : row == 3 ? 2 : 1
            let y = (mini ? h*0.13 : deep ? 46 : 74) + CGFloat(level)*step
            let x = row == 0 ? w/2 : tips[p.anchors[row-1]].x
            let pivot = CGPoint(x:x,y:y)
            roots.append(pivot)
            let unit:CGFloat = row == 0 ? (m.legacy ? 50 : 60) : (m.legacy ? 28 : 35)
            for j in 0..<8 {
                let d = CGFloat(Puzzle.distance(j))
                tips.append(pivot.along(d*unit*w/720,a))
            }
            // Fan adjacent pendants within each span between suspension cords.
            let ids = m.places.indices.filter { m.places[$0] >= 0 && m.places[$0]/8 == row }
                .sorted { m.places[$0] < m.places[$1] }
            let split = (row == 1 || row == 2) && p.rods >= 3
            let low:CGFloat = split && x > w/2 ? w/2 : 0
            let high:CGFloat = split && x < w/2 ? w/2 : w
            let bounds = [low] + p.anchors.filter { $0/8 == row }.map { tips[$0].x }.sorted() + [high]
            for k in 1..<bounds.count {
                let lo = bounds[k-1], hi = bounds[k]
                let group = ids.filter { let x = tips[m.places[$0]].x; return x > lo && x < hi }
                guard !group.isEmpty else { continue }
                let span = (hi-lo)/CGFloat(group.count)
                let spacing = min(mini ? w*0.13 : 91,span)
                var prev = lo-spacing/2
                for (i,id) in group.enumerated() {
                    let pt = tips[m.places[id]]
                    let limit = hi-spacing*(CGFloat(group.count-i)-0.5)
                    let center = min(limit,max(prev+spacing,pt.x))
                    prev = center
                    let bottom = level == (deep ? 2 : 1)
                    let miniDrop:CGFloat = bottom ? (deep ? 0.18 : 0.28) : (deep ? 0.135 : 0.195)
                    let drop:CGFloat = mini ? h*miniDrop : deep ? (bottom ? 70 : 75) : 99
                    points[id] = CGPoint(x:center,y:y+drop+(pt.y-y)*(mini ? (bottom ? 0.82 : 0.45) : 0.35))
                    diameters[id] = mini ? min(spacing*0.92,h*(deep ? 0.165 : 0.255))*(0.72+CGFloat(p.weights[id])*0.03) : min(diameters[id],spacing*0.925)
                }
            }
        }
        pivots = roots
        hooks = tips
        pieces = points
        widths = diameters
    }
    func target(_ point:CGPoint) -> Int? {
        func distance(_ h:Int) -> CGFloat {
            let pt = hooks[h].shift(0,13)
            return hypot(point.x-pt.x,point.y-pt.y)
        }
        guard let h = available.min(by:{distance($0)<distance($1)}),distance(h) <= 33 else { return nil }
        return h
    }
}

func hookArt(_ g:inout GraphicsContext,_ pt:CGPoint,_ selected:Bool) {
    var path = Path()
    path.move(to:pt)
    path.addLine(to:pt.shift(0,12))
    path.addArc(center:pt.shift(5,12),radius:5,startAngle:.degrees(180),endAngle:.degrees(-23),clockwise:true)
    g.stroke(path,with:.color(Color(red:0.37,green:0.20,blue:0.03)),style:StrokeStyle(lineWidth:4.5,lineCap:.round))
    g.stroke(path,with:.color(selected ? pigments[1] : brass),style:StrokeStyle(lineWidth:3,lineCap:.round))
    disc(&g,pt,3.6,brass)
    disc(&g,pt.shift(-0.6,-0.8),1.7,Color.yellow)
    if selected { g.stroke(Path(ellipseIn:CGRect(x:pt.x-12,y:pt.y-3,width:32,height:33)),with:.color(pigments[1]),lineWidth:3) }
}

struct Sculpture: View, Animatable {
    let mobile:Mobile
    let miniature:Bool
    var angles:[Double]
    var drag:Int? = nil
    var pointer:CGPoint = .zero
    var target:Int? = nil
    var animatableData:AnimatablePair<AnimatablePair<Double,Double>,AnimatablePair<Double,Double>> {
        get {
            let a = angles+[0,0,0,0]
            return .init(.init(a[0],a[1]),.init(a[2],a[3]))
        }
        set { angles = [newValue.first.first,newValue.first.second,newValue.second.first,newValue.second.second] }
    }
    var body:some View {
        Canvas { g,size in
            let s = miniature, p = mobile.puzzle
            let rig = Rig(mobile,angles,size:size,mini:s)
            let thick:CGFloat = s ? min(2,max(1.1,size.height*0.045)) : 7
            let cord:CGFloat = s ? 1 : 3
            if !s {
                for pt in rig.shelf {
                    disc(&g,pt,46,ink.opacity(0.10))
                    disc(&g,pt.shift(0,2),44,paper)
                }
            }
            var shadow = g
            if !s {
                shadow.translateBy(x:7,y:11)
                shadow.addFilter(.blur(radius:3))
            }
            func wire(_ a:CGPoint,_ b:CGPoint,_ width:CGFloat) {
                if !s { line(&shadow,a,b,width+1,ink.opacity(0.25)) }
                line(&g,a,b,width,ink)
            }
            for row in 0..<p.rods {
                let v = rig.pivots[row]
                let from = row == 0 ? CGPoint(x:v.x,y:1) : rig.hooks[p.anchors[row-1]].shift(0,s ? 0 : 15)
                wire(from,v,cord)
                let l = rig.hooks[row*8], r = rig.hooks[row*8+7]
                wire(l,r,thick)
                if !s {
                    line(&g,l.shift(0,2),r.shift(0,2),3,.black)
                    line(&g,l.shift(0,-2),r.shift(0,-2),1.5,.white.opacity(0.4))
                }
                for h in row*8..<(row+1)*8 {
                    let pt = rig.hooks[h]
                    if !s {
                        hookArt(&g,pt,h == target)
                        g.draw(Text(String(abs(Puzzle.distance(h)))).font(.system(size:16,weight:.bold,design:.rounded)).foregroundColor(h == target ? pigments[1] : ink),at:pt.shift(0,-17))
                    } else if size.height >= 35 || mobile.places.allSatisfy({$0 < 0}) {
                        disc(&g,pt,thick*0.55,brass)
                    }
                }
                disc(&g,v,s ? thick : 10,ink)
                disc(&g,v,s ? thick*0.62 : 7,brass)
                if !s { disc(&g,v.shift(-1,-1),3,paper) }
            }
            for (id,h) in mobile.places.enumerated() where id != drag && h >= 0 {
                wire(rig.hooks[h].shift(0,s ? 0 : 15),rig.pieces[id],s ? 1 : 2.6)
            }
            for (id,h) in mobile.places.enumerated() where id != drag && (!s || h >= 0) {
                let pt = rig.pieces[id], width = rig.widths[id], mass = p.weights[id]
                weight(&g,pt,id,mass,width,s)
                if s && width >= 16 {
                    g.draw(Text(String(mass)).font(.system(size:11,weight:.bold)).foregroundColor(id == 2 ? ink : .white),at:pt.shift(0,id == 2 ? 2 : 0))
                }
            }
            if let id = drag, p.weights.indices.contains(id) {
                let mass = p.weights[id]
                let center = CGPoint(x:min(665,max(55,pointer.x)),y:pointer.y+51)
                line(&g,pointer,center,3,ink)
                disc(&g,pointer,6,brass)
                weight(&g,center,id,mass,61.5+CGFloat(mass)*2.5,false)
            }
        }
    }
}
