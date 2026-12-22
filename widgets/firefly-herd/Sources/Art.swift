import SwiftUI

extension Color {
    init(ink: Int, opacity: Double = 1) {
        self.init(red:Double(ink>>16)/255, green:Double((ink>>8)&255)/255, blue:Double(ink&255)/255, opacity:opacity)
    }
    static let honey = Color(ink:0xffdf8d)
    static let milk = Color(ink:0xfff2cf)
    static let night = Color(ink:0x101d3c)
    static let mist = Color(ink:0xb9cce3)
}

extension GraphicsContext {
    func oval(_ x:Double, _ y:Double, _ w:Double, _ h:Double, _ color: Color, tilt:Double = 0) {
        var g = self
        g.translateBy(x:x,y:y)
        if tilt != 0 { g.rotate(by:.radians(tilt)) }
        g.fill(Path(ellipseIn:CGRect(x:-w/2,y:-h/2,width:w,height:h)),with:.color(color))
    }
    func arc(_ x:Double,_ y:Double,_ cx:Double,_ cy:Double,_ ex:Double,_ ey:Double,_ ink:Color,_ width:Double) {
        var path = Path()
        path.move(to:CGPoint(x:x,y:y))
        path.addQuadCurve(to:CGPoint(x:ex,y:ey),control:CGPoint(x:cx,y:cy))
        stroke(path, with:.color(ink),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }
    func halo(_ x:Double, _ y:Double, _ r:Double, _ color: Color, _ alpha:Double) {
        fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),
             with:.radialGradient(Gradient(stops:[
                .init(color:color.opacity(alpha),location:0),
                .init(color:color.opacity(alpha*0.42),location:0.42),
                .init(color:color.opacity(0),location:1)]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:r))
    }
    func star(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
        var p = Path()
        p.move(to:.init(x:x,y:y-r))
        for (dx,dy) in [(0.76,0.0),(0,1.0),(-0.76,0.0),(0,-1.0)] {
            p.addQuadCurve(to:.init(x:x+dx*r,y:y+dy*r),control:.init(x:x,y:y))
        }
        fill(p,with:.color(color))
    }

    func jar(at center:CGPoint, scale:Double, light:Double, tile:Bool = false) {
        var g = self
        g.translateBy(x:center.x,y:center.y)
        g.scaleBy(x:scale,y:scale)
        let glass = Color(ink:0xccfcff)
        let gold = Color(ink:0xffca47)
        let rim = tile ? 5.2 : 2.1
        g.oval(0,61,110,19,.night.opacity(0.46))
        g.halo(0,7,91,gold,0.08+0.43*light)
        var shape = Path()
        shape.move(to:.init(x:-32,y:-54))
        shape.addCurve(to:.init(x:-44,y:-19),control1:.init(x:-27,y:-30),control2:.init(x:-44,y:-41))
        shape.addLine(to:.init(x:-43,y:42))
        shape.addCurve(to:.init(x:-28,y:60),control1:.init(x:-43,y:54),control2:.init(x:-39,y:59))
        shape.addQuadCurve(to:.init(x:30,y:60),control:.init(x:0,y:64))
        shape.addQuadCurve(to:.init(x:44,y:43),control:.init(x:44,y:59))
        shape.addLine(to:.init(x:44,y:-20))
        shape.addCurve(to:.init(x:32,y:-54),control1:.init(x:44,y:-38),control2:.init(x:28,y:-30))
        shape.closeSubpath()
        g.fill(shape,with:.linearGradient(Gradient(colors:[Color(ink:0x81d9ee,opacity:0.64),Color(ink:0x60b9d8,opacity:0.18),Color(ink:0x69c1e2,opacity:0.08),Color(ink:0x78cfe9,opacity:0.42)]),startPoint:.init(x:-43,y:0),endPoint:.init(x:43,y:0)))
        var inside = g
        inside.clip(to:shape)
        inside.halo(0,21,76,gold,0.08+0.92*light)
        inside.halo(-3,14,52,.milk,0.42*light)
        inside.oval(0,53,82,12,glass.opacity(0.29))
        g.stroke(shape,with:.color(glass.opacity(0.86)),lineWidth:rim)
        g.arc(-32,-17,-34,-11,-33,9,.white.opacity(0.87),rim*1.8)
        g.oval(-33,18,rim*1.55,rim*2.2,.white.opacity(0.8))
        g.arc(35,24,37,48,26,50,glass, rim*1.25)
        g.arc(-27,53,-15,56,5,55,glass.opacity(0.8),rim)
        g.oval(0,-53,75,17,Color(ink:0x73b8cf))
        g.oval(0,-56,75,15,Color(ink:0x15315b))
        g.stroke(Path(ellipseIn:.init(x:-37,y:-63,width:74,height:14)),with:.color(glass),lineWidth:rim*1.25)
        g.arc(-27,-47,-19,-44,-9,-45,.white,rim)
        let coral = Color(ink:0xff8661)
        g.arc(-32,-39,3,-30,32,-39,Color(ink:0x9d4840),rim+4)
        g.arc(-32,-40,3,-32,32,-40,coral,rim+2)
        if !tile {
            g.arc(19,-36,16,-29,17,-22,.honey,1.5)
            g.star(17,-19,8,.honey)
            g.oval(37,-42,21,10,coral,tilt:-0.6)
            g.oval(36,-32,18,9,coral,tilt:0.65)
            g.oval(29,-38,9,10,Color(ink:0xffbe83))
            g.arc(29,-35,27,-23,34,-17,coral,3.5)
            g.arc(32,-35,37,-26,49,-26,coral,3.5)
        }
    }

    func frog(_ frog:Frog) {
        var g = self
        g.oval(frog.ground.x,frog.ground.y+18,62-frog.hop*18,12,.night.opacity(0.66))
        g.translateBy(x:frog.p.x,y:frog.p.y)
        g.scaleBy(x:1-0.13*frog.hop,y:1+0.18*frog.hop)
        let leaf = Color(ink:0x76bb86)
        let moss = Color(ink:0x468e78)
        for sign in [-1.0,1] {
            g.oval(sign*18,8,18,22,moss,tilt:sign*0.59)
            g.oval(sign*20,17,17,5,leaf)
            g.arc(sign*20,17,sign*23,18,sign*25,21,leaf,2)
        }
        g.oval(0,5,39,30,moss)
        g.oval(0,8,29,21,Color(ink:0xf0db91))
        g.oval(0,-4,45,25,leaf)
        g.arc(-7,-2,0,4,7,-2,.night,1.6)
        for s in [-1.0,1] {
            let x = s*13
            g.oval(x,-12,18,18,leaf)
            if frog.blink {
                g.arc(x-4,-12,x,-15,x+4,-12,.night,1.7)
            } else {
                g.oval(x,-13,13,13,.milk)
                g.oval(x-s,-14,7,8,.night)
                g.oval(x-s-1,-16,2.6,2.6,.white)
            }
            g.oval(s*15,-3,7,3,Color(ink:0xffac82))
            g.arc(x,6,s*14,14,s*10,18,leaf,5)
            g.oval(s*10,18,10,4,leaf)
        }
        g.oval(-3,-12,4,3,moss)
        g.oval(2,-10,3,2,moss)
    }

    func firefly(_ p:V, _ brightness:Double, _ wing:Double, _ size:Double = 1, radius:Double? = nil) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:size,y:size)
        g.halo(0,0,radius ?? (19+14*brightness),Color(ink:0xffb823),brightness*0.55)
        g.halo(0,0,min(radius ?? 15,9+5*brightness),Color(ink:0xffde4b),brightness*0.95)
        for s in [-1.0,1] {
            g.oval(s*(3.7+wing),-5.5,4.4,8.6,.milk.opacity(0.76),tilt:s*(0.65+0.33*wing))
        }
        g.oval(0,-4,4,4,Color(ink:0x443441))
        g.oval(0,0,6+brightness*2,6+brightness*2,Color(ink:0xffcb46))
        g.oval(0,-0.4,4+brightness*2,4+brightness*2,.milk.opacity(0.4+brightness*0.6))
    }

    func meadow(_ game:Meadow, pointer:V?) {
        let t = game.t
        let wind = game.breeze
        for j in 0..<9 {
            let i = Double(j)
            let a = 3.7*i
            let x = 80 + (i*193).truncatingRemainder(dividingBy:464) + 46*sin(t*0.52+1.1)
            let y = 111 + (i*97).truncatingRemainder(dividingBy:230) - 34*cos(t*0.71+0.3)
            let alpha = (0.5+0.5*sin(t*1.86+a))*0.55
            arc(x,y,x-wind.x,y-wind.y-6,x-2*wind.x,y-2*wind.y,.mist.opacity(alpha*0.56),1.25)
            oval(x,y,9,3.6,Color(ink:0xa8dec3,opacity:alpha),tilt:atan2(wind.y,wind.x))
        }
        for i in 0..<game.frogCount { frog(game.frog(i)) }
        let count = game.caught
        jar(at:Meadow.jar.point, scale:1, light:Double(count)/Double(game.total))
        star(466,175,6,.honey)
        star(539,164,4,.milk)
        if let p = pointer {
            halo(p.x,p.y,80,.mist,0.13)
        }
        for i in game.flies.indices {
            let b = game.flies[i]
            let u = b.landing ?? 0
            firefly(game.position(i),b.light(t),sin(t*12+b.seed),1.13-0.58*u)
        }
    }
}
