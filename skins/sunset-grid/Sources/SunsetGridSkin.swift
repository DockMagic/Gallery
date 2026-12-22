import DockMagicKit
import SwiftUI

struct SunsetGridSkin: DockSkin {
    let id = "sunset-grid"
    let name = "Sunset Grid"
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: .white.opacity(0.07), text: .white, secondaryText: .white, separator: .white.opacity(0.7))
    }
    func background(_ c: SkinContext) -> some View { SunsetScene(c: c) }
}
struct SunsetScene: View {
    let c: SkinContext

    let pink = Color(red: 1, green: 0.07, blue: 0.68)
    let ice = Color(red: 0.04, green: 1, blue: 1)
    let night = Color(red: 0.045, green: 0.012, blue: 0.115)
    var body: some View {
        ZStack {
            Canvas { g,s in
                Landscape(side:c.edge != .bottom).terrain(&g,CGRect(origin:.zero,size:s))
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,s in Landscape(side:c.edge != .bottom).grid(&g,s,Double(t)) }
            }
            SolarView(blocked:c.tiles + [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0?.insetBy(dx:-1.5,dy:-1.5) }, side:c.edge != .bottom)
            Canvas { g,_ in
                for (i,r) in c.tiles.enumerated() {
                    plate(&g,r,c.hoveredIndex == i,c.pressedIndex == i,true)
                }
                if let r = c.addButton { plate(&g,r,c.hoveredControl == .add,c.pressedControl == .add,false) }
                if let r = c.settingsButton { plate(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings,false) }
                if let r = c.pinButton { plate(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin,false) }
                if let r = c.separator { g.fill(Path(r.insetBy(dx:-0.5,dy:-0.5)),with:.color(night)) }
            }
        }
    }
    func plate(_ g:inout GraphicsContext,_ r:CGRect,_ hover:Bool,_ pressed:Bool,_ tile:Bool) {
        let round = min(6,r.height*0.22)
        let path = Path(roundedRect:r,cornerRadius:round)
        let shade = tile ? r.insetBy(dx:1,dy:1.5) : r
        g.fill(Path(roundedRect:shade,cornerRadius:round),with:.color(night.opacity(tile ? (r.width < 1.3*r.height ? 0.59 : 0.52) : 0.72)))
        guard hover || pressed else { return }
        if tile {
            let w = min(r.width*0.66,r.height*1.45)
            var cell = Path()
            cell.move(to:CGPoint(x:r.midX-w*0.35,y:r.maxY-min(8,r.height*0.19)))
            cell.addLine(to:CGPoint(x:r.midX+w*0.35,y:r.maxY-min(8,r.height*0.19)))
            cell.addLine(to:CGPoint(x:r.midX+w/2,y:r.maxY+1))
            cell.addLine(to:CGPoint(x:r.midX-w/2,y:r.maxY+1))
            cell.closeSubpath()
            g.stroke(cell,with:.color(ice.opacity(0.13)),lineWidth:4)
            g.fill(cell,with:.linearGradient(Gradient(colors:[ice.opacity(0.13),ice.opacity(0.64)]),startPoint:CGPoint(x:r.midX,y:r.maxY-min(8,r.height*0.19)),endPoint:CGPoint(x:r.midX,y:r.maxY)))
            g.stroke(cell,with:.color(ice.opacity(0.86)),lineWidth:1)
        }
        g.stroke(path,with:.color(ice.opacity(0.18)),lineWidth:tile ? 5 : 3)
        g.stroke(path,with:.color(pressed ? .white : ice),lineWidth:tile ? 1.8 : 1.2)
    }
}

enum Sunset {
    static func height(_ hour:Double)->Double {
        (1+cos((hour-12)*Double.pi/12))/2
    }
    static func sidePhase(_ i:Int,_ t:Double,_ count:Int)->Double {
        (Double(i)+t/4-floor(t/4))/Double(count)
    }
    static func depth(_ i:Int,_ t:Double)->CGFloat {
        let u = (Double(i)+(t/3-floor(t/3)))/7
        return 0.57+0.43*u*u
    }
    static func slot(_ size:CGSize,_ blocked:[CGRect],_ side:Bool)->CGRect? {
        let w = size.width, h = size.height
        let limit = max(54,min(w,h)*1.5)
        var best:CGRect?
        var score:CGFloat = 0
        let starts = [CGFloat(0)] + blocked.map { $0.maxY }
        for y in starts where y<h {
            let span = min(h-y,limit)
            let ends = [y+span] + blocked.map { $0.minY }.filter { $0>y && $0<y+span }
            for end in ends {
                let obstacles = blocked.filter { $0.minY<end && $0.maxY>y }.sorted { $0.minX<$1.minX }
                var x:CGFloat = 0
                for obstacle in obstacles + [CGRect(x:w,y:0,width:0,height:0)] {
                    let gap = obstacle.minX-x
                    let available = end-y-2
                    let d = min(limit,gap-2,available*1.6)
                    let mid = x+gap/2
                    let between = side ? (y > 0 && end < h && gap > w*0.6) : (x > 0 && obstacle.minX < w && available > h*0.6)
                    let rank = d + (d >= 48 ? 10 : 0) + (between ? 2 : 0) - abs(mid-w/2)/w - abs(y/h-0.35)
                    if d>=12 && rank>score {
                        let travel = min(available-d/2,d*0.32)
                        let extent = d/2+travel
                        let bottom = min(end-1,max(y+1+extent,side ? h*0.35 : h*0.57))
                        best = CGRect(x:mid-d/2,y:bottom-extent,width:d,height:extent)
                        score = rank
                    }
                    x = max(x,obstacle.maxX)
                }
            }
        }
        return best
    }
}
struct Landscape {
    let side: Bool
    let pink = Color(red: 1, green: 0.07, blue: 0.68)
    let night = Color(red: 0.045, green: 0.012, blue: 0.115)
    func grid(_ g:inout GraphicsContext,_ size:CGSize,_ t:Double) {
        if side {
            var plane = g
            plane.clip(to:valley(size))
            let count = max(9,Int(size.height/29))
            for i in 0..<count {
                let u = Sunset.sidePhase(i,t,count)
                let y = size.height*(0.35+0.65*u*u)
                var line = Path()
                line.move(to:CGPoint(x:0,y:y))
                line.addLine(to:CGPoint(x:size.width,y:y))
                plane.stroke(line,with:.color(pink.opacity(min(0.86,u*2))),lineWidth:0.95)
            }
            return
        }
        var lines = Path()
        for i in 0..<7 {
            let y = size.height * Sunset.depth(i,t)
            lines.move(to: CGPoint(x:0,y:y))
            lines.addLine(to: CGPoint(x:size.width,y:y))
        }
        g.stroke(lines,with:.color(pink.opacity(0.85)),lineWidth:0.85)
    }
    func terrain(_ g: inout GraphicsContext,_ r:CGRect) {
        if side { canyon(&g,r); return }
        let w = r.width, h = r.height, horizon = h*0.57
        var p = g
        p.translateBy(x:0,y:r.minY)
        p.clip(to:Path(CGRect(origin:.zero,size:r.size)))
        func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
        p.fill(Path(CGRect(origin:.zero,size:r.size)),with:.linearGradient(
            Gradient(stops:[
                .init(color:night,location:0),.init(color:Color(red:0.31,green:0.04,blue:0.54),location:0.32),
                .init(color:pink,location:0.57),.init(color:Color(red:0.32,green:0.01,blue:0.38),location:0.59),
                .init(color:night,location:1)]),startPoint:.zero,endPoint:point(0,h)))
        let n = max(2,Int((w/h*0.77).rounded()))
        let span = w/CGFloat(n)
        let heights:[CGFloat] = [0.21,0.35,0.16,0.29,0.39,0.2,0.32]
        for i in 0..<n {
            let x = CGFloat(i)*span
            let level:CGFloat = h>w ? (i == 0 ? 0.425 : 0.485) : heights[i%heights.count]
            let apex = point(x+span*(i%2 == 0 ? 0.39 : 0.61), h*level)
            let left = point(x-span*0.36,horizon), right = point(x+span*1.36,horizon)
            var mesh = Path()
            mesh.move(to:left)
            mesh.addLine(to:apex)
            mesh.addLine(to:right)
            p.fill(mesh,with:.color(night))
            for j in 1...4 {
                mesh.move(to:apex)
                mesh.addLine(to:point(left.x+(right.x-left.x)*CGFloat(j)/5,horizon))
            }
            for k:CGFloat in [0.42,0.7] {
                let y = apex.y+(horizon-apex.y)*k
                mesh.move(to:point(apex.x+(left.x-apex.x)*k,y))
                mesh.addLine(to:point(apex.x+(right.x-apex.x)*k,y))
            }
            p.stroke(mesh,with:.color(Color(red:0.66,green:0.39,blue:1)),lineWidth:0.8)
        }
        var rails = Path()
        let count = max(3,Int(w/(h*0.75)))
        for j in -count...count {
            let offset = CGFloat(j)*w/CGFloat(count)
            rails.move(to:point(w/2+offset*(h>w ? 0.19 : 0.62),horizon))
            rails.addLine(to:point(w/2+offset,h))
        }
        rails.move(to:point(0,horizon))
        rails.addLine(to:point(w,horizon))
        p.stroke(rails,with:.color(pink),lineWidth:1)
    }

    func valley(_ s:CGSize)->Path {
        var p = Path()
        p.move(to:CGPoint(x:s.width*0.54,y:s.height*0.35))
        p.addLine(to:CGPoint(x:-s.width*0.9,y:s.height))
        p.addLine(to:CGPoint(x:s.width*1.8,y:s.height))
        p.closeSubpath()
        return p
    }
    func canyon(_ g:inout GraphicsContext,_ r:CGRect) {
        let w = r.width, h = r.height
        func xy(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x*w,y:y*h) }
        g.fill(Path(r),with:.linearGradient(Gradient(stops:[
            .init(color:Color(red:0.24,green:0.03,blue:0.44),location:0),
            .init(color:Color(red:0.57,green:0.05,blue:0.63),location:0.18),
            .init(color:Color(red:0.94,green:0.15,blue:0.47),location:0.34),
            .init(color:Color(red:0.28,green:0.01,blue:0.35),location:0.43),
            .init(color:night,location:0.84)]),startPoint:.zero,endPoint:xy(0,1)))
        g.fill(Path(r),with:.radialGradient(Gradient(colors:[.orange.opacity(0.7),pink.opacity(0)]),center:xy(0.8,0.05),startRadius:0,endRadius:w*1.25))
        for (x,y,length) in [(0.0,0.115,0.64),(0.38,0.145,0.62),(0.0,0.163,0.38),(0.56,0.22,0.44)] {
            var streak = Path()
            streak.move(to:xy(x,y))
            streak.addLine(to:xy(x+length,y))
            g.stroke(streak,with:.color(Color.orange.opacity(0.55)),lineWidth:1.6)
        }
        var rails = Path()
        for i in -6...6 {
            rails.move(to:xy(0.54,0.35))
            rails.addLine(to:xy(0.54+CGFloat(i)*0.21,1))
        }
        g.stroke(rails,with:.linearGradient(Gradient(colors:[pink.opacity(0),pink,pink]),startPoint:xy(0,0.35),endPoint:xy(0,0.65)),lineWidth:1)
        func peak(_ x:CGFloat,_ y:CGFloat,_ edge:CGFloat,_ foot:CGFloat,_ depth:CGFloat) {
            let apex = xy(x,y)
            var mesh = Path()
            mesh.move(to:apex)
            mesh.addLine(to:xy(edge,depth))
            mesh.addLine(to:xy(foot,0.35))
            mesh.closeSubpath()
            g.fill(mesh,with:.linearGradient(Gradient(colors:[Color(red:0.18,green:0.02,blue:0.36),night]),startPoint:apex,endPoint:xy(edge,depth)))
            for j in 1...2 {
                let t = CGFloat(j)/3
                mesh.move(to:apex)
                mesh.addLine(to:xy(edge+(foot-edge)*t,depth+(0.35-depth)*t))
                mesh.move(to:xy(x+(edge-x)*t,y+(depth-y)*t))
                mesh.addLine(to:xy(x+(foot-x)*t,y+(0.35-y)*t))
            }
            g.stroke(mesh,with:.color(Color(red:0.71,green:0.4,blue:1)),lineWidth:0.85)
        }
        peak(0.33,0.235,-0.2,0.54,0.68)
        peak(0.82,0.205,1.18,0.54,0.66)
        peak(0.08,0.17,-0.14,0.4,0.76)
        peak(0.98,0.29,1.18,0.72,0.75)
    }
}
